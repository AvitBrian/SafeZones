from __future__ import annotations

import io

import pandas as pd

from safezones_server.firestore import FlagStore
from safezones_server.report import RUNS_COLLECTION, run_record, score_run
from safezones_server.runner import report, run

from .conftest import FakeClient
from .test_runner import firestore_docs, just_after

RUN_AT = pd.Timestamp("2025-03-01 12:00", tz="UTC")  # 14:00 in Kigali


def zone(window="evening", tag="Theft", lat=-1.9500, lon=30.0600):
    return {"gridId": "1_1", "timeOfDay": window, "latitude": lat, "longitude": lon, "radius": 100.0,
            "dangerTag": tag, "zoneProbability": 0.2}


def flags(rows):
    return pd.DataFrame([{"createdAt": RUN_AT + pd.Timedelta(hours=h), "latitude": lat, "longitude": lon,
                          "dangerTag": tag} for h, lat, lon, tag in rows])


def test_scoring_counts_warned_flags_and_right_types(config):
    run_ = run_record({"a": zone()}, RUN_AT, config)
    raised = flags([
        (4, -1.9500, 30.0600, "Theft"),    # 18:00 local, evening, inside: warned, right type
        (5, -1.9520, 30.0600, "Assault"),  # evening, about 220 m from the centre: warned, wrong type
        (6, -1.9700, 30.0600, "Theft"),    # evening but 2 km away: not warned
        (14, -1.9500, 30.0600, "Theft"),   # 04:00 local, night: no night zone
        (30, -1.9500, 30.0600, "Theft"),   # after the run expired: not counted
    ])
    score = score_run(run_, raised, config)
    assert score["flags"] == 4
    assert score["warned"] == 2
    assert score["rightType"] == 1


def test_a_published_run_is_saved_and_reported(synthetic_flags, config):
    client = FakeClient(firestore_docs(synthetic_flags))
    written = run(config, now="latest", client=client, wall_now=just_after(synthetic_flags))
    runs = client.collection(RUNS_COLLECTION).docs
    assert len(runs) == 1
    (record,) = runs.values()
    assert len(record["zones"]) == len(written)

    store = FlagStore(client)
    assert len(store.fetch_runs(pd.Timestamp("2000-01-01", tz="UTC"))) == 1
    out = io.StringIO()
    report(config, days=100000, client=client, out=out)
    assert "1 runs" in out.getvalue()
