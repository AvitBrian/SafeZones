from __future__ import annotations

from dataclasses import replace

import pytest

from safezones_server.features import get_grid_index
from safezones_server.hotspot import HotspotPredictor, adapt_lookback

from .conftest import NOW, cluster, make_flags

# Centres of two grid cells (0.005 deg), so small jitter stays inside the cell.
A = (-1.9475, 30.0625)
B = (-1.9675, 30.1125)


def cell(point, grid=0.005):
    return "{}_{}".format(*get_grid_index(point[0], point[1], grid))


def top_cell(predictor, window):
    return predictor.ranking(window, min_flags=1)["grid_id"].iloc[0]


def test_bigger_cluster_ranks_first(config):
    flags = make_flags(cluster(*A, 8) + cluster(*B, 3))
    predictor = HotspotPredictor(config).fit(flags, NOW)
    assert top_cell(predictor, "afternoon") == cell(A)


def test_recent_flags_outweigh_older_ones(config):
    flags = make_flags(cluster(*A, 6, days_ago=25) + cluster(*B, 4, days_ago=1))
    predictor = HotspotPredictor(config).fit(flags, NOW)
    assert top_cell(predictor, "afternoon") == cell(B)


def test_flags_outside_the_lookback_window_are_ignored(config):
    flags = make_flags(cluster(*A, 6, days_ago=40) + cluster(*B, 2, days_ago=2))
    predictor = HotspotPredictor(config).fit(flags, NOW)
    assert cell(A) not in set(predictor.table["grid_id"]) or \
        predictor.table.loc[predictor.table["grid_id"] == cell(A), "count"].max() == 0


def test_zones_respect_minimum_flags_and_confidence(config):
    flags = make_flags(cluster(*A, 10) + cluster(*B, 1))
    strict = replace(config, min_zones_per_window=0)
    zones = HotspotPredictor(strict).fit(flags, NOW).zones()
    assert cell(B) not in set(zones["grid_id"])
    assert (zones["zoneProbability"] >= config.min_confidence).all()
    assert {"latitude", "longitude", "historyTag", "policeDistance"} <= set(zones.columns)


def test_negative_feedback_on_a_prediction_lowers_it(config):
    flags = make_flags(cluster(*A, 6) + cluster(*B, 5))
    base = HotspotPredictor(config).fit(flags, NOW)
    assert top_cell(base, "afternoon") == cell(A)
    voted = HotspotPredictor(config).fit(flags, NOW, feedback={(cell(A), "afternoon"): -3})
    assert top_cell(voted, "afternoon") == cell(B)


def test_strongest_cells_are_published_below_the_confidence_bar(config):
    # Two flags three weeks ago: far below a 10% chance, but still the best cell.
    flags = make_flags(cluster(*A, 2, days_ago=20))
    zones = HotspotPredictor(config).fit(flags, NOW).zones()
    assert cell(A) in set(zones["grid_id"])
    assert (zones["zoneProbability"] < config.min_confidence).all()
    # A single flag is still not enough for a zone.
    assert HotspotPredictor(config).fit(make_flags(cluster(*A, 1, days_ago=2)), NOW).zones().empty
    # With the top-N rule off, nothing passes.
    strict = replace(config, min_zones_per_window=0)
    assert HotspotPredictor(strict).fit(flags, NOW).zones().empty


def test_lookback_grows_when_recent_flags_are_few(config):
    # 30 flags 50 days ago: the window doubles once, to 60 days, and stops.
    month_old = make_flags(cluster(*A, 30, days_ago=50))
    adapted = adapt_lookback(month_old, NOW, config)
    assert adapted.lookback_days == 60
    assert adapted.half_life_days == pytest.approx(config.half_life_days * 2)
    # Three flags never reach 30: the window grows to the limit, a year.
    old = make_flags(cluster(*A, 3, days_ago=100))
    adapted = adapt_lookback(old, NOW, config)
    assert adapted.lookback_days == config.max_lookback_days
    assert not HotspotPredictor(adapted).fit(old, NOW).zones().empty
    # Plenty of recent flags: the usual window is kept.
    busy = make_flags(cluster(*A, 40, days_ago=5))
    assert adapt_lookback(busy, NOW, config) is config
    # Never beyond max_lookback_days.
    ancient = make_flags(cluster(*A, 3, days_ago=900))
    assert adapt_lookback(ancient, NOW, config).lookback_days == config.max_lookback_days
