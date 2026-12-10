from __future__ import annotations

import io
from dataclasses import replace

import pandas as pd
import pytest

from safezones_server.config import ServerConfig
from safezones_server.features import INPUT_GROUPS, blank_inputs
from safezones_server.input_value import describe, measure_inputs
from safezones_server.runner import input_value


@pytest.fixture
def sample(synthetic_flags):
    # Enough flags for a verdict, few enough for a quick test.
    return synthetic_flags.sort_values("createdAt").tail(600)


def test_every_group_gets_a_verdict(sample, config):
    table = measure_inputs(sample, config, resamples=200)
    assert list(table["group"]) == list(INPUT_GROUPS)
    by_group = table.set_index("group")
    # Without the map files those groups cannot be measured.
    for group in ("road_features", "places", "population", "terrain"):
        assert by_group.loc[group, "verdict"] == "not available"
    # Weather is in the synthetic data, so it is measured, with an interval around the gain.
    weather = by_group.loc["weather"]
    assert weather["verdict"] in {"helps", "hurts", "no measurable help"}
    assert weather["low"] <= weather["gain"] <= weather["high"]
    assert "tested on the newest 120" in describe(table)


def test_too_few_flags_gives_no_verdict(sample, config):
    with pytest.raises(ValueError, match="need at least 300"):
        measure_inputs(sample.head(50), config)


def test_switched_off_groups_are_ignored(sample, config):
    off = replace(config, disabled_inputs=("weather",))
    table = measure_inputs(sample, off, resamples=100).set_index("group")
    assert table.loc["weather", "verdict"] == "switched off"


def test_blanking_empties_only_that_group():
    X = pd.DataFrame({"weather": ["light rain"], "is_public_holiday": [1], "is_umuganda": [0], "hour": [9]})
    out = blank_inputs(X, ["calendar"])
    assert out["is_public_holiday"].isna().all() and out["is_umuganda"].isna().all()
    assert out.loc[0, "weather"] == "light rain" and out.loc[0, "hour"] == 9
    assert blank_inputs(X, ["weather"]).loc[0, "weather"] == "unknown"


def test_unknown_group_names_are_refused():
    assert ServerConfig.from_env({"SAFEZONES_DISABLED_INPUTS": "calendar, terrain"}).disabled_inputs == \
        ("calendar", "terrain")
    with pytest.raises(ValueError, match="Unknown input groups"):
        ServerConfig(disabled_inputs=("moon",))


def test_command_reads_a_csv(synthetic_csv, config):
    out = io.StringIO()
    table = input_value(config, from_csv=synthetic_csv, out=out)
    assert len(table) == len(INPUT_GROUPS)
    assert "Model:" in out.getvalue()
