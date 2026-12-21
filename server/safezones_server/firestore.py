"""Read user flags from and write predictions to the ``flaggedZones`` collection.

Only documents with ``userId == "AI"`` and ``source == "model"`` are ever changed, apart from the
explicit ``delete_legacy_predictions``. The client is injected so tests can use a fake.
"""

from __future__ import annotations

import logging
from collections.abc import Iterable
from typing import Any

import pandas as pd

from .config import AI_USER_ID, DELETED_ACCOUNT_DAYS, MODEL_SOURCE, ServerConfig
from .data import from_app_records
from .documents import VOTE_FIELDS
from .report import RUNS_COLLECTION

log = logging.getLogger(__name__)

# Firestore allows 500 writes per batch.
BATCH_LIMIT = 500


def get_client(config: ServerConfig):
    import firebase_admin
    from firebase_admin import credentials, firestore

    if not firebase_admin._apps:
        cred = (credentials.Certificate(config.credentials_path) if config.credentials_path
                else credentials.ApplicationDefault())
        options = {"projectId": config.firestore_project} if config.firestore_project else None
        firebase_admin.initialize_app(cred, options)
    return firestore.client()


def is_model_document(data: dict[str, Any]) -> bool:
    return data.get("userId") == AI_USER_ID and data.get("source") == MODEL_SOURCE


def is_legacy_prediction(data: dict[str, Any]) -> bool:
    """True for AI documents written by the previous server (no ``source == "model"``)."""
    return data.get("userId") == AI_USER_ID and data.get("source") != MODEL_SOURCE


def missing_accounts(uids: set[str]) -> set[str]:
    """The uids with no Firebase Authentication account; Auth takes at most 100 per request."""
    from firebase_admin import auth

    ids = sorted(uids)
    return {identifier.uid for start in range(0, len(ids), 100)
            for identifier in auth.get_users([auth.UidIdentifier(uid) for uid in ids[start:start + 100]]).not_found}


class FlagStore:
    def __init__(self, client, collection: str = "flaggedZones"):
        self.client = client
        self.collection = client.collection(collection)
        self._snapshot: list[tuple[str, dict[str, Any]]] = []

    def _scan(self) -> list[tuple[str, dict[str, Any]]]:
        self._snapshot = [(doc.id, doc.to_dict() or {}) for doc in self.collection.stream()]
        return self._snapshot

    def fetch_flags(self) -> pd.DataFrame:
        """User flags, without predictions or flags their owners hid (usually mistakes or past dangers)."""
        records, removed = [], 0
        for doc_id, data in self._scan():
            if data.get("userId") == AI_USER_ID:
                continue
            if data.get("hidden") is True:
                removed += 1
                continue
            records.append(dict(data, id=doc_id))
        log.info("Read %d user flags from Firestore (%d removed by their owners skipped)", len(records), removed)
        return from_app_records(records)

    def fetch_feedback(self) -> dict[tuple[str, str], int]:
        """Net votes (up - down) users gave the current predictions, by (gridId, timeOfDay)."""
        snapshot = self._snapshot or self._scan()
        feedback = {}
        for _, data in snapshot:
            if is_model_document(data) and data.get("gridId") and data.get("timeOfDay"):
                net = int(data.get("upVotes") or 0) - int(data.get("downVotes") or 0)
                feedback[(str(data["gridId"]), str(data["timeOfDay"]))] = net
        return feedback

    def replace_predictions(self, documents: dict[str, dict[str, Any]]) -> tuple[int, int]:
        """Write new predictions, then delete stale ones, so the app never sees an empty map.

        Existing predictions are merged without the vote fields so votes survive; ids owned by someone
        else are skipped. Returns (written, deleted).
        """
        snapshot = self._snapshot or self._scan()
        owned = {doc_id for doc_id, data in snapshot if is_model_document(data)}
        foreign = {doc_id for doc_id, data in snapshot if not is_model_document(data)}

        writes = []
        for doc_id, doc in documents.items():
            if doc_id in foreign:
                log.error("Skipping %s: a document with this id exists and is not a model prediction", doc_id)
                continue
            if doc_id in owned:
                writes.append(("update", doc_id, {k: v for k, v in doc.items() if k not in VOTE_FIELDS}))
            else:
                writes.append(("set", doc_id, doc))
        deletes = [("delete", doc_id, None) for doc_id in sorted(owned - set(documents))]

        self._commit(writes + deletes)
        log.info("Wrote %d predictions, deleted %d stale ones", len(writes), len(deletes))
        return len(writes), len(deletes)

    def save_run(self, record: dict[str, Any]) -> str:
        """Keep a published run's record (see ``report.py``), id = its UTC time."""
        doc_id = record["createdAt"].strftime("%Y-%m-%dT%H%M%SZ")
        self.client.collection(RUNS_COLLECTION).document(doc_id).set(record)
        return doc_id

    def fetch_runs(self, since: pd.Timestamp) -> list[dict[str, Any]]:
        runs = [doc.to_dict() or {} for doc in self.client.collection(RUNS_COLLECTION).stream()]
        return [run for run in runs if "createdAt" in run and pd.Timestamp(run["createdAt"]) >= since]

    def legacy_predictions(self) -> list[tuple[str, dict[str, Any]]]:
        return [(doc_id, data) for doc_id, data in (self._snapshot or self._scan()) if is_legacy_prediction(data)]

    def delete_legacy_predictions(self, doc_ids: Iterable[str]) -> int:
        """Delete the given ids, but only those that are legacy AI documents. Returns the number deleted."""
        legacy = {doc_id for doc_id, _ in self.legacy_predictions()}
        deletes = [("delete", doc_id, None) for doc_id in doc_ids if doc_id in legacy]
        self._commit(deletes)
        log.info("Deleted %d legacy AI documents", len(deletes))
        return len(deletes)

    def delete_flags_of_deleted_accounts(self, now: pd.Timestamp, missing=missing_accounts) -> int:
        """Delete flags hidden ``DELETED_ACCOUNT_DAYS`` ago whose Firebase account is gone, and those accounts'
        ``users`` documents. A hidden flag without ``hiddenAt`` gets it now. Returns the number of flags deleted.
        """
        users = self.client.collection("users")
        user_ids = {doc.id for doc in users.stream()}
        hidden = [(doc_id, data) for doc_id, data in (self._snapshot or self._scan())
                  if data.get("hidden") is True and data.get("userId") not in ("", None, AI_USER_ID)]
        gone = missing({data["userId"] for _, data in hidden} | user_ids)
        orphans = [(doc_id, data) for doc_id, data in hidden if data["userId"] in gone]
        cutoff = now - pd.Timedelta(days=DELETED_ACCOUNT_DAYS)
        deletes = [("delete", doc_id, None) for doc_id, data in orphans
                   if "hiddenAt" in data and pd.Timestamp(data["hiddenAt"]) < cutoff]
        marks = [("update", doc_id, {"hiddenAt": now.to_pydatetime()}) for doc_id, data in orphans
                 if "hiddenAt" not in data]
        self._commit(deletes + marks)
        self._commit([("delete", uid, None) for uid in sorted(gone & user_ids)], users)
        log.info("Deleted %d flags and %d profiles of deleted accounts", len(deletes), len(gone & user_ids))
        return len(deletes)

    def _commit(self, operations: list[tuple[str, str, Any]], collection=None) -> None:
        collection = collection or self.collection
        for start in range(0, len(operations), BATCH_LIMIT):
            batch = self.client.batch()
            for op, doc_id, doc in operations[start:start + BATCH_LIMIT]:
                ref = collection.document(doc_id)
                if op == "set":
                    batch.set(ref, doc)
                elif op == "update":
                    batch.set(ref, doc, merge=True)
                else:
                    batch.delete(ref)
            batch.commit()
