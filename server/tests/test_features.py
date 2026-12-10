from __future__ import annotations

import math

import pandas as pd
import pytest

from safezones_server.features import (
    FEATURE_COLUMNS,
    add_time_features,
    add_zone_history,
    cell_radius_m,
    determine_urban_status,
    get_grid_center,
    get_grid_index,
    grid_ids,
    haversine_m,
    prepare_data,
    tag_history,
    time_of_day,
)

from .conftest import NOW, make_flags


def test_grid_index_uses_floor_on_both_sides_of_the_origin():
    # The notebook's int() put -0.5 and +0.5 cells into the same index 0.
    assert get_grid_index(-1.98 - 0.001, 30.04 + 0.001, 0.01) == (-1, 0)
    assert get_grid_index(-1.98 + 0.001, 30.04 - 0.001, 0.01) == (0, -1)


def test_grid_center_is_inside_its_cell():
    for lat, lon in [(-1.9441, 30.0619), (-2.01, 30.0), (-1.90, 30.2)]:
        lat_idx, lon_idx = get_grid_index(lat, lon, 0.005)
        c_lat, c_lon = get_grid_center(f"{lat_idx}_{lon_idx}", 0.005)
        assert get_grid_index(c_lat, c_lon, 0.005) == (lat_idx, lon_idx)
        assert abs(c_lat - lat) <= 0.0025 + 1e-9 and abs(c_lon - lon) <= 0.0025 + 1e-9


def test_vectorised_grid_ids_match_scalar_version():
    lats, lons = [-1.95, -1.99, -1.9801], [30.05, 30.03, 30.1]
    expected = ["{}_{}".format(*get_grid_index(a, b, 0.005)) for a, b in zip(lats, lons)]
    assert list(grid_ids(lats, lons, 0.005)) == expected


def test_haversine_one_degree_of_latitude():
    assert haversine_m(0.0, 30.0, 1.0, 30.0) == pytest.approx(111_195, rel=1e-3)


def test_cell_radius_covers_the_cell():
    side = 0.005 * 111_195
    assert cell_radius_m(0.005) == pytest.approx(side / math.sqrt(2), rel=0.01)


@pytest.mark.parametrize("hour,label", [(4, "night"), (5, "morning"), (11, "morning"), (12, "afternoon"),
                                        (16, "afternoon"), (17, "evening"), (20, "evening"), (21, "night")])
def test_time_of_day_matches_the_app(hour, label):
    assert time_of_day(hour) == label


def test_time_features_use_local_time():
    df = pd.DataFrame({"createdAt": [pd.Timestamp("2025-03-07 22:30", tz="UTC")]})  # Sat 00:30 in Kigali
    out = add_time_features(df, "Africa/Kigali")
    row = out.iloc[0]
    assert row["hour"] == 0 and row["day_of_week"] == 5 and row["is_weekend"] == 1
    assert row["is_late_night"] == 1 and row["timeOfDay"] == "night"


def test_urban_rule_uses_metres():
    base = {"roadType": "primary", "busStationDistance": 4000.0, "marketDistance": 1000.0}
    assert determine_urban_status(dict(base, buildingDistance=30.0)) == 1
    assert determine_urban_status(dict(base, buildingDistance=400.0)) == 0
    assert determine_urban_status(dict(base, roadType="track", buildingDistance=5.0)) == 0
    assert determine_urban_status(dict(base, roadType="residential", buildingDistance=900.0)) == 1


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


def test_prepare_data_returns_every_feature_without_missing_categories():
    flags = add_zone_history(make_flags([{"lat": -1.95, "lon": 30.06, "days_ago": d} for d in (1, 2, 3)]),
                             0.005, 30, 7)
    X, y = prepare_data(flags)
    assert list(X.columns) == FEATURE_COLUMNS
    assert X[["roadType", "weather", "timeOfDay"]].notna().all().all()
    assert X["marketDistance"].notna().all()  # filled from the place lists
    assert list(y) == ["Theft"] * 3
