from __future__ import annotations

import pytest

from safezones_server.config import ServerConfig


def test_defaults_need_no_environment():
    config = ServerConfig.from_env({})
    assert config.collection == "flaggedZones"
    assert config.tag_method == "classifier"
    assert config.alert_radius_m == 300.0  # settings_provider.dart default


def test_environment_values_are_cast():
    config = ServerConfig.from_env({"SAFEZONES_GRID_SIZE": "0.01", "SAFEZONES_MIN_FLAGS": "3",
                                    "GOOGLE_CLOUD_PROJECT": "demo", "SAFEZONES_TAG_METHOD": "zone_history"})
    assert config.grid_size == 0.01 and config.min_flags == 3
    assert config.firestore_project == "demo"
    assert config.tag_method == "zone_history"


def test_overrides_win_over_environment():
    config = ServerConfig.from_env({"SAFEZONES_TAG_METHOD": "zone_history"}, tag_method="classifier")
    assert config.tag_method == "classifier"


@pytest.mark.parametrize("env", [{"SAFEZONES_GRID_SIZE": "abc"}, {"SAFEZONES_TAG_METHOD": "magic"},
                                 {"SAFEZONES_LOOKBACK_DAYS": "0"}, {"SAFEZONES_MIN_CONFIDENCE": "1.5"}])
def test_invalid_values_are_rejected(env):
    with pytest.raises(ValueError):
        ServerConfig.from_env(env)
