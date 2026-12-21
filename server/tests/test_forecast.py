from __future__ import annotations

import logging

import pandas as pd
import pytest

from safezones_server import forecast as forecast_module
from safezones_server import pipeline
from safezones_server.forecast import Forecast, fetch_forecast


def test_a_failed_request_falls_back_without_logging_the_key(monkeypatch, caplog):
    def refuse(url, timeout):
        raise OSError("network down")

    monkeypatch.setattr(forecast_module.urllib.request, "urlopen", refuse)
    with caplog.at_level(logging.WARNING):
        assert fetch_forecast("secret-key-123") is None
    assert "secret-key-123" not in caplog.text
    assert "OSError" in caplog.text


def test_zones_are_scored_with_the_forecast_weather(monkeypatch, config):
    seen = {}

    class Stop(Exception):
        pass

    def record(contexts, *settings):
        seen["weather"] = set(contexts["weather"])
        raise Stop

    monkeypatch.setattr(pipeline, "prepare_data", record)
    zone = pd.DataFrame([{"grid_id": "1_1", "timeOfDay": "night", "latitude": -1.95, "longitude": 30.06}])
    now = pd.Timestamp("2025-12-06 12:00", tz="UTC")
    always_rain = Forecast([now + pd.Timedelta(hours=h) for h in range(0, 30, 3)], ["heavy rain"] * 10)
    with pytest.raises(Stop):
        pipeline.infer_dangers(zone, None, "clear sky", now, config, always_rain)
    assert seen["weather"] == {"heavy rain"}
    with pytest.raises(Stop):
        pipeline.infer_dangers(zone, None, "clear sky", now, config, None)
    assert seen["weather"] == {"clear sky"}
