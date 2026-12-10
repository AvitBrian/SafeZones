from __future__ import annotations

import logging

import pandas as pd
import pytest

from safezones_server import forecast as forecast_module
from safezones_server import pipeline
from safezones_server.forecast import Forecast, fetch_forecast

# Two OpenWeather entries, 3 hours apart, as the forecast endpoint returns them.
SAMPLE = {"list": [
    {"dt": 1765051200, "weather": [{"description": "Light rain"}]},   # 2025-12-06 20:00 UTC
    {"dt": 1765062000, "weather": [{"description": "clear sky"}]},    # 2025-12-06 23:00 UTC
]}


def test_nearest_entry_and_lowercase():
    forecast = Forecast.from_json(SAMPLE)
    assert forecast.at(pd.Timestamp("2025-12-06 20:40", tz="UTC")) == "light rain"
    assert forecast.at(pd.Timestamp("2025-12-06 22:10", tz="UTC")) == "clear sky"


def test_no_entry_far_from_the_forecast():
    forecast = Forecast.from_json(SAMPLE)
    assert forecast.at(pd.Timestamp("2025-12-08 12:00", tz="UTC")) is None
    assert Forecast().at(pd.Timestamp("2025-12-06 20:00", tz="UTC")) is None


def test_without_a_key_there_is_no_request():
    assert fetch_forecast(None) is None
    assert fetch_forecast("") is None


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
