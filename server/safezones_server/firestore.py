"""Read user flags from and write predictions to the ``flaggedZones`` collection.

Only documents with ``userId == "AI"`` and ``source == "model"`` are ever changed, apart from the
explicit ``delete_legacy_predictions``. The client is injected so tests can use a fake.
"""

from __future__ import annotations

import logging
from typing import Any, Dict, Iterable, List, Tuple

import pandas as pd

from .config import AI_USER_ID, MODEL_SOURCE, ServerConfig
from .data import from_app_records
from .documents import VOTE_FIELDS
from .report import RUNS_COLLECTION

log = logging.getLogger(__name__)

# Firestore allows 500 writes per batch; stay below it.
BATCH_LIMIT = 400


def get_client(config: ServerConfig):
    """Create a Firestore client with firebase-admin (imported here, not at module load)."""
    import firebase_admin
    from firebase_admin import credentials, firestore

    if not firebase_admin._apps:
        cred = (credentials.Certificate(config.credentials_path) if config.credentials_path
                else credentials.ApplicationDefault())
        options = {"projectId": config.firestore_project} if config.firestore_project else None
        firebase_admin.initialize_app(cred, options)
    return firestore.client()


def is_model_document(data: Dict[str, Any]) -> bool:
    """True for documents this server wrote (and may replace)."""
    return data.get("userId") == AI_USER_ID and data.get("source") == MODEL_SOURCE


def is_legacy_prediction(data: Dict[str, Any]) -> bool:
    """True for AI documents written by the previous server (no ``source == "model"``)."""
    return data.get("userId") == AI_USER_ID and data.get("source") != MODEL_SOURCE


class FlagStore:
    def __init__(self, client, collection: str = "flaggedZones"):
        self.client = client
        self.collection = client.collection(collection)
        self._snapshot: List[Tuple[str, Dict[str, Any]]] = []

    def _scan(self) -> List[Tuple[str, Dict[str, Any]]]:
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

    def fetch_feedback(self) -> Dict[Tuple[str, str], int]:
        """Net votes (up - down) users gave the current predictions, by (gridId, timeOfDay)."""
        snapshot = self._snapshot or self._scan()
        feedback = {}
        for _, data in snapshot:
            if is_model_document(data) and data.get("gridId") and data.get("timeOfDay"):
                net = int(data.get("upVotes") or 0) - int(data.get("downVotes") or 0)
                feedback[(str(data["gridId"]), str(data["timeOfDay"]))] = net
        return feedback

    def replace_predictions(self, documents: Dict[str, Dict[str, Any]]) -> Tuple[int, int]:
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

    def save_run(self, record: Dict[str, Any]) -> str:
        """Keep a published run's record (see ``report.py``), id = its UTC time."""
        doc_id = record["createdAt"].strftime("%Y-%m-%dT%H%M%SZ")
        batch = self.client.batch()
        batch.set(self.client.collection(RUNS_COLLECTION).document(doc_id), record)
        batch.commit()
        return doc_id

    def fetch_runs(self, since: pd.Timestamp) -> List[Dict[str, Any]]:
        """Run records created at or after ``since``."""
        runs = [doc.to_dict() or {} for doc in self.client.collection(RUNS_COLLECTION).stream()]
        return [run for run in runs if "createdAt" in run and pd.Timestamp(run["createdAt"]) >= since]

    def legacy_predictions(self) -> List[Tuple[str, Dict[str, Any]]]:
        """AI documents written by the previous server, as (id, data)."""
        return [(doc_id, data) for doc_id, data in (self._snapshot or self._scan()) if is_legacy_prediction(data)]

    def delete_legacy_predictions(self, doc_ids: Iterable[str]) -> int:
        """Delete the given ids, but only those that are legacy AI documents. Returns the number deleted."""
        legacy = {doc_id for doc_id, _ in self.legacy_predictions()}
        deletes = [("delete", doc_id, None) for doc_id in doc_ids if doc_id in legacy]
        self._commit(deletes)
        log.info("Deleted %d legacy AI documents", len(deletes))
        return len(deletes)

    def _commit(self, operations: List[Tuple[str, str, Any]]) -> None:
        """Apply (op, id, data) operations in batches below Firestore's limit."""
        for start in range(0, len(operations), BATCH_LIMIT):
            batch = self.client.batch()
            for op, doc_id, doc in operations[start:start + BATCH_LIMIT]:
                ref = self.collection.document(doc_id)
                if op == "set":
                    batch.set(ref, doc)
                elif op == "update":
                    batch.set(ref, doc, merge=True)
                else:
                    batch.delete(ref)
            batch.commit()
