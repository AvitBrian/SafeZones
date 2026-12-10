from __future__ import annotations

import io
import json

import pandas as pd
import pytest

from safezones_server.__main__ import main
from safezones_server.config import ServerConfig
from safezones_server.firestore import FlagStore
from safezones_server.runner import RunRefused, delete_legacy_ai, parse_now, run

from .conftest import FakeClient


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


def test_parse_now():
    flags = pd.DataFrame({"createdAt": pd.to_datetime(["2025-01-01T10:00:00Z"])})
    assert parse_now("latest", flags) == pd.Timestamp("2025-01-01T10:00:01Z")
    assert parse_now("2025-02-01T00:00:00") == pd.Timestamp("2025-02-01T00:00:00Z")
    assert parse_now("2025-02-01T02:00:00+02:00") == pd.Timestamp("2025-02-01T00:00:00Z")


def test_dry_run_from_csv_prints_documents_and_needs_no_credentials(synthetic_csv, config):
    out = io.StringIO()
    docs = run(config, dry_run=True, from_csv=synthetic_csv, now="latest", out=out)
    assert docs
    text, printed, decoder, pos = out.getvalue(), [], json.JSONDecoder(), 0
    while text[pos:].strip():
        pos += len(text[pos:]) - len(text[pos:].lstrip())
        obj, pos = decoder.raw_decode(text, pos)
        printed.append(obj)
    assert [d["id"] for d in printed] == list(docs)
    assert all(d["userId"] == "AI" and d["method"] == "hotspot+classifier" for d in docs.values())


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


def test_dry_run_against_firestore_writes_nothing(synthetic_flags, config):
    client = FakeClient(firestore_docs(synthetic_flags))
    before = dict(client.collection("flaggedZones").docs)
    run(config, dry_run=True, now="latest", client=client, out=io.StringIO())
    assert client.collection("flaggedZones").docs == before
    assert client.commits == 0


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


def test_sentinel_distances_are_treated_as_missing(synthetic_flags):
    store = FlagStore(FakeClient(firestore_docs(synthetic_flags.head(5))))
    flags = store.fetch_flags()
    assert flags["hospitalDistance"].isna().all()  # 0.0 = lookup failed
    assert flags["policeDistance"].isna().all()  # 5000 = no result / no key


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
    docs = {f"ai_{i}_0_night": {"userId": "AI", "source": "model"} for i in range(450)}
    FlagStore(client).replace_predictions(docs)
    assert client.commits == 2
    assert len(client.collection("flaggedZones").docs) == 450


def test_zone_history_fallback_method(synthetic_csv):
    config = ServerConfig(tag_method="zone_history", classifier_model="logistic_regression")
    docs = run(config, dry_run=True, from_csv=synthetic_csv, now="latest", out=io.StringIO())
    assert docs and all(d["method"] == "hotspot+zone_history" for d in docs.values())


def test_csv_predictions_are_not_written_without_the_write_flag(synthetic_csv, synthetic_flags, config):
    client = FakeClient()
    with pytest.raises(RunRefused):
        run(config, from_csv=synthetic_csv, now="latest", client=client)
    assert client.commits == 0
    written = run(config, from_csv=synthetic_csv, now="latest", write=True, client=client,
                  wall_now=just_after(synthetic_flags))
    assert written and set(client.collection("flaggedZones").docs) == set(written)


def test_command_line_refuses_csv_writes(synthetic_csv):
    assert main(["run", "--from-csv", synthetic_csv, "--now", "latest"]) == 2


def test_expired_predictions_are_not_written(synthetic_flags, config):
    client = FakeClient(firestore_docs(synthetic_flags))
    before = dict(client.collection("flaggedZones").docs)
    much_later = just_after(synthetic_flags) + pd.Timedelta(days=3)
    with pytest.raises(RunRefused, match="expired"):
        run(config, now="latest", client=client, wall_now=much_later)
    assert client.collection("flaggedZones").docs == before


def test_future_reference_times_are_not_written(synthetic_flags, config):
    client = FakeClient(firestore_docs(synthetic_flags))
    with pytest.raises(RunRefused, match="future"):
        run(config, now="2030-01-01T00:00:00Z", client=client, wall_now=pd.Timestamp("2029-12-31T00:00:00Z"))
    assert client.commits == 0


def test_legacy_ai_documents_are_listed_then_deleted_on_request(config):
    docs = {
        "user-flag": {"userId": "u1", "dangerTag": "Theft", "latitude": -1.95, "longitude": 30.06},
        "old-ai": {"userId": "AI", "dangerTag": "Assault", "latitude": -1.96, "longitude": 30.07},
        "ai_1_1_night": {"userId": "AI", "source": "model", "gridId": "1_1", "timeOfDay": "night"},
    }
    client = FakeClient(docs)
    out = io.StringIO()
    assert delete_legacy_ai(config, dry_run=True, client=client, out=out) == ["old-ai"]
    assert "old-ai\tAssault" in out.getvalue()
    assert set(client.collection("flaggedZones").docs) == set(docs)  # dry run deletes nothing

    delete_legacy_ai(config, client=client, out=io.StringIO())
    assert set(client.collection("flaggedZones").docs) == {"user-flag", "ai_1_1_night"}


def test_legacy_deletion_ignores_ids_that_are_not_legacy():
    client = FakeClient({"user-flag": {"userId": "u1"}, "ai_1_1_night": {"userId": "AI", "source": "model"}})
    assert FlagStore(client).delete_legacy_predictions(["user-flag", "ai_1_1_night"]) == 0
    assert len(client.collection("flaggedZones").docs) == 2
