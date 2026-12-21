from __future__ import annotations

import pandas as pd
import pytest

from safezones_server.features import (
    add_time_features,
    add_zone_history,
    get_grid_index,
    haversine_m,
    tag_history,
)

from .conftest import NOW, make_flags


def test_grid_index_uses_floor_on_both_sides_of_the_origin():
    # The notebook's int() put -0.5 and +0.5 cells into the same index 0.
    assert get_grid_index(-1.98 - 0.001, 30.04 + 0.001, 0.01) == (-1, 0)
    assert get_grid_index(-1.98 + 0.001, 30.04 - 0.001, 0.01) == (0, -1)


def test_haversine_one_degree_of_latitude():
    assert haversine_m(0.0, 30.0, 1.0, 30.0) == pytest.approx(111_195, rel=1e-3)


def test_time_features_use_local_time():
    df = pd.DataFrame({"createdAt": [pd.Timestamp("2025-03-07 22:30", tz="UTC")]})  # Sat 00:30 in Kigali
    out = add_time_features(df, "Africa/Kigali")
    row = out.iloc[0]
    assert row["hour"] == 0 and row["day_of_week"] == 5 and row["is_weekend"] == 1
    assert row["is_late_night"] == 1 and row["timeOfDay"] == "night"


def test_tag_history_ignores_flags_at_or_after_the_cutoff():
    times = pd.Series([NOW - pd.Timedelta(days=2), NOW - pd.Timedelta(days=1), NOW + pd.Timedelta(hours=1)])
    mass, shares = tag_history(times, ["Theft", "Assault", "Accident"], NOW, 30, 7)
    assert shares["Accident"] == 0.0
    assert shares["Assault"] > shares["Theft"] > 0  # newer weighs more
    assert sum(shares.values()) == pytest.approx(1.0)


def test_zone_history_never_includes_the_flag_itself():
    flags = make_flags([{"lat": -1.95, "lon": 30.06, "days_ago": 1, "tag": "Assault"},
                        {"lat": -1.95, "lon": 30.06, "days_ago": 1, "tag": "Assault"}])
    out = add_zone_history(flags, 0.005, 30, 7)
    assert (out["hist_mass"] == 0).all()  # both on the same day: neither sees the other
