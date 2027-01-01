from __future__ import annotations

import io

import pandas as pd
import pytest

from safezones_server.firestore import FlagStore
from safezones_server.runner import RunRefused, run

from .conftest import NOW, FakeClient


def firestore_docs(flags: pd.DataFrame):
    """Turn canonical flags into documents shaped like the app's addFlaggedZone."""
    docs = {}
    for row in flags.itertuples():
        docs[row.id] = {
            "latitude": row.latitude, "longitude": row.longitude, "dangerTag": row.dangerTag,
            "createdAt": row.createdAt.to_pydatetime(), "userId": row.userId, "timeOfDay": "morning",
            "policeDistance": 5000.0, "hospitalDistance": 0.0, "buildingDistance": 25.0,
            "weatherData": {"weather": [{"description": row.weather}]},
        }
    return docs


def just_after(flags: pd.DataFrame) -> pd.Timestamp:
    """A wall-clock time at which predictions made with --now latest are still valid."""
    return flags["createdAt"].max() + pd.Timedelta(hours=1)


def test_run_replaces_only_model_predictions(synthetic_flags, config):
    docs = firestore_docs(synthetic_flags)
    user_ids = set(docs)
    docs["old-model"] = {"userId": "AI", "source": "model", "latitude": -1.9, "longitude": 30.0,
                         "gridId": "9_9", "timeOfDay": "night"}
    docs["manual-ai"] = {"userId": "AI", "latitude": -1.9, "longitude": 30.0}  # no source: not ours
    client = FakeClient(docs)

    written = run(config, now="latest", client=client, wall_now=just_after(synthetic_flags))

    stored = client.collection("flaggedZones").docs
    assert "old-model" not in stored
    assert "manual-ai" in stored
    assert user_ids <= set(stored)
    assert all(stored[k] == docs[k] for k in user_ids)  # user flags untouched
    assert set(written) <= set(stored)
    assert all(stored[k]["source"] == "model" for k in written)


def test_rerun_keeps_votes_on_the_same_prediction(synthetic_flags, config):
    client = FakeClient(firestore_docs(synthetic_flags))
    first = run(config, now="latest", client=client, wall_now=just_after(synthetic_flags))
    doc_id = sorted(first)[0]
    stored = client.collection("flaggedZones").docs
    stored[doc_id] = dict(stored[doc_id], upVotes=2, downVotes=1, voteIds={"u1": "yes", "u2": "yes", "u3": "no"})

    second = run(config, now="latest", client=client, wall_now=just_after(synthetic_flags))

    assert doc_id in second
    kept = client.collection("flaggedZones").docs[doc_id]
    assert (kept["upVotes"], kept["downVotes"]) == (2, 1)
    assert kept["voteIds"] == {"u1": "yes", "u2": "yes", "u3": "no"}


def test_flags_removed_by_their_owners_are_not_used(synthetic_flags):
    docs = firestore_docs(synthetic_flags.head(6))
    removed = sorted(docs)[:2]
    for doc_id in removed:
        docs[doc_id] = dict(docs[doc_id], hidden=True)
    flags = FlagStore(FakeClient(docs)).fetch_flags()
    assert len(flags) == 4


def test_store_never_overwrites_a_foreign_document_with_the_same_id():
    client = FakeClient({"ai_1_1_night": {"userId": "someone", "dangerTag": "Theft"}})
    store = FlagStore(client)
    written, deleted = store.replace_predictions({"ai_1_1_night": {"userId": "AI", "source": "model"}})
    assert (written, deleted) == (0, 0)
    assert client.collection("flaggedZones").docs["ai_1_1_night"]["userId"] == "someone"


def test_store_splits_large_writes_into_batches():
    client = FakeClient()
    docs = {f"ai_{i}_0_night": {"userId": "AI", "source": "model"} for i in range(550)}
    FlagStore(client).replace_predictions(docs)
    assert client.commits == 2
    assert len(client.collection("flaggedZones").docs) == 550


def test_csv_predictions_are_not_written_without_the_write_flag(synthetic_csv, synthetic_flags, config):
    client = FakeClient()
    with pytest.raises(RunRefused):
        run(config, from_csv=synthetic_csv, now="latest", client=client)
    assert client.commits == 0
    written = run(config, from_csv=synthetic_csv, now="latest", write=True, client=client,
                  wall_now=just_after(synthetic_flags))
    assert written and set(client.collection("flaggedZones").docs) == set(written)


def test_expired_predictions_are_not_written(synthetic_flags, config):
    client = FakeClient(firestore_docs(synthetic_flags))
    before = dict(client.collection("flaggedZones").docs)
    much_later = just_after(synthetic_flags) + pd.Timedelta(days=3)
    with pytest.raises(RunRefused, match="expired"):
        run(config, now="latest", client=client, wall_now=much_later)
    assert client.collection("flaggedZones").docs == before


def test_legacy_deletion_ignores_ids_that_are_not_legacy():
    client = FakeClient({"user-flag": {"userId": "u1"}, "ai_1_1_night": {"userId": "AI", "source": "model"}})
    assert FlagStore(client).delete_legacy_predictions(["user-flag", "ai_1_1_night"]) == 0
    assert len(client.collection("flaggedZones").docs) == 2


def test_dry_run_against_firestore_writes_and_deletes_nothing(synthetic_flags, config):
    hidden = {"userId": "gone", "hidden": True, "hiddenAt": NOW.to_pydatetime()}
    docs = dict(firestore_docs(synthetic_flags), gone=hidden)
    client = FakeClient(docs)
    client.collection("users").docs["gone"] = {}
    run(config, dry_run=True, now="latest", client=client, out=io.StringIO())
    assert client.collection("flaggedZones").docs == docs
    assert client.collection("users").docs == {"gone": {}}
    assert client.commits == 0


def test_sentinel_distances_are_treated_as_missing(synthetic_flags):
    flags = FlagStore(FakeClient(firestore_docs(synthetic_flags.head(5)))).fetch_flags()
    assert flags["hospitalDistance"].isna().all()  # 0.0 = lookup failed
    assert flags["policeDistance"].isna().all()  # 5000 = no result / no key


def test_flags_of_deleted_accounts_go_30_days_after_they_were_hidden():
    now = pd.Timestamp("2026-12-21T00:00:00Z")
    long_ago = (now - pd.Timedelta(days=31)).to_pydatetime()
    recent = (now - pd.Timedelta(days=5)).to_pydatetime()
    client = FakeClient({
        "gone_old": {"userId": "gone", "hidden": True, "hiddenAt": long_ago},
        "gone_recent": {"userId": "gone", "hidden": True, "hiddenAt": recent},
        "gone_undated": {"userId": "gone", "hidden": True},
        "no_profile": {"userId": "alive", "hidden": True, "hiddenAt": long_ago},
        "shown": {"userId": "gone", "dangerTag": "Theft"},
    })
    client.collection("users").docs.update({"gone": {}, "kept": {}})
    client.collection("hazardReports").docs.update({
        "old_gone": {"uid": "gone", "accountGoneAt": long_ago}, "new_gone": {"uid": "gone"},
        "x_reporter": {"uid": "reporter"}})
    asked = []

    def missing(uids):
        asked.append(set(uids))
        return {"gone"} & uids

    assert FlagStore(client).delete_flags_of_deleted_accounts(now, missing) == 1
    assert asked == [{"gone", "alive", "kept", "reporter"}]
    docs = client.collection("flaggedZones").docs
    assert set(docs) == {"gone_recent", "gone_undated", "no_profile", "shown"}
    assert docs["gone_undated"]["hiddenAt"] == now.to_pydatetime()
    assert set(client.collection("users").docs) == {"kept"}
    reports = client.collection("hazardReports").docs
    assert set(reports) == {"new_gone", "x_reporter"} and reports["new_gone"]["accountGoneAt"] == now.to_pydatetime()


def test_nothing_is_deleted_when_auth_cannot_be_read():
    client = FakeClient({"gone_old": {"userId": "gone", "hidden": True,
                                      "hiddenAt": pd.Timestamp("2020-01-01", tz="UTC").to_pydatetime()}})

    def refused(uids):
        raise PermissionError("no Firebase Authentication access")

    with pytest.raises(PermissionError):
        FlagStore(client).delete_flags_of_deleted_accounts(pd.Timestamp("2026-12-21", tz="UTC"), refused)
    assert "gone_old" in client.collection("flaggedZones").docs
