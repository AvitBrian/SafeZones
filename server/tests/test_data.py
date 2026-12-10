from __future__ import annotations

import pandas as pd
import pytest

from safezones_server.data import from_app_records, from_notebook_frame, normalise_tag, user_flags

NOTEBOOK_ROW = {"latitude": -1.979185, "longitude": 30.124829, "policeDistance": 3.2857, "buildingDistance": 0.040988,
                "marketDistance": 1.328612, "busStationDistance": 2.733746, "roadType": "residential",
                "timestamp": "2025-03-02T03:38:34.262422", "weather": "clear sky", "danger_tag": "theft",
                "confidence": 0.91}


@pytest.mark.parametrize("raw,tag", [("theft", "Theft"), ("natural hazard", "Natural Hazard"),
                                     ("Natural Hazard", "Natural Hazard"), ("ASSAULT", "Assault"),
                                     ("vandalism", "Other"), (None, "Other")])
def test_tags_use_the_app_spelling(raw, tag):
    assert normalise_tag(raw) == tag


def test_notebook_rows_are_converted_to_metres_and_utc():
    df = from_notebook_frame(pd.DataFrame([NOTEBOOK_ROW]))
    row = df.iloc[0]
    assert row["policeDistance"] == pytest.approx(3285.7)
    assert row["buildingDistance"] == pytest.approx(40.988)
    assert row["dangerTag"] == "Theft"
    # 03:38 in Kigali (UTC+2) is 01:38 UTC
    assert row["createdAt"] == pd.Timestamp("2025-03-02 01:38:34.262422", tz="UTC")


def test_app_records_read_weather_and_defaults():
    records = [{"id": "a", "latitude": -1.95, "longitude": 30.06, "dangerTag": "Accident",
                "createdAt": pd.Timestamp("2025-03-01T10:00:00Z").to_pydatetime(), "userId": "u1",
                "weatherData": {"weather": [{"main": "Rain", "description": "light rain"}]},
                "policeDistance": 500.0}]
    df = from_app_records(records)
    row = df.iloc[0]
    assert row["weather"] == "light rain"
    assert row["policeDistance"] == 500.0
    assert row["roadType"] == "unknown"


def test_user_flags_drop_predictions_and_future_flags():
    df = pd.DataFrame({"userId": ["u1", "AI", "u2"],
                       "createdAt": pd.to_datetime(["2025-01-01", "2025-01-01", "2025-02-01"], utc=True)})
    out = user_flags(df, pd.Timestamp("2025-01-15", tz="UTC"))
    assert list(out["userId"]) == ["u1"]
