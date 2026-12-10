from __future__ import annotations

import json

import numpy as np
import pandas as pd

from safezones_server.features import HISTORY_COLUMNS, ROAD_DISTANCE_COLUMNS, prepare_data
from safezones_server.road_features import RoadPlaces, load_road_places
from scripts.fetch_road_features import junction_ids, road_features

PLACES = {
    "speed_camera": [[-1.9500, 30.0600]],
    "junction": [[-1.9500, 30.0600], [-1.9600, 30.0700]],
    "crossing": [[-1.9400, 30.0600]],
    "traffic_signals": [],
}


def test_distances_in_metres():
    places = RoadPlaces.from_json(PLACES)
    flags = pd.DataFrame({"latitude": [-1.9500, -1.9509], "longitude": [30.0600, 30.0600]})
    out = places.add_distances(flags)
    assert out["speedCameraDistance"].iloc[0] < 1
    assert 95 < out["speedCameraDistance"].iloc[1] < 105  # 0.0009 deg of latitude is about 100 m
    assert out["trafficSignalDistance"].isna().all()  # none mapped


def test_missing_file_means_missing_distances(tmp_path):
    places = load_road_places(str(tmp_path / "absent.json"))
    assert not places.available
    out = places.add_distances(pd.DataFrame({"latitude": [-1.95], "longitude": [30.06]}))
    assert out[ROAD_DISTANCE_COLUMNS].isna().all(axis=None)


def test_file_round_trip(tmp_path):
    path = tmp_path / "roads.json"
    path.write_text(json.dumps({"fetched": "2026-12-06T00:00:00Z", **PLACES}))
    places = load_road_places(str(path))
    counts = places.counts()
    assert {k: counts[k] for k in PLACES} == {"speed_camera": 1, "junction": 2, "crossing": 1, "traffic_signals": 0}
    assert counts["nightlife"] == 0  # kinds missing from the file are empty


def test_prepare_data_log_scales_road_distances(synthetic_flags):
    places = RoadPlaces.from_json(PLACES)
    flags = synthetic_flags.head(50).assign(**{column: 0.0 for column in HISTORY_COLUMNS})
    X, _ = prepare_data(flags, road_places=places)
    assert set(ROAD_DISTANCE_COLUMNS) <= set(X.columns)
    assert np.isfinite(X["junctionDistance"]).all() and (X["junctionDistance"] < 12).all()


def test_junctions_need_three_segments():
    ways = [{"nodes": [1, 2, 3]}, {"nodes": [2, 4]}, {"nodes": [3, 5]}]
    # Node 2: middle of the first way (2) + end of the second (1) = 3. Node 3: two ends = 2.
    assert junction_ids(ways) == [2]


def test_overpass_elements_become_place_lists():
    elements = [
        {"type": "node", "id": 1, "lat": -1.95, "lon": 30.06, "tags": {"highway": "speed_camera"}},
        {"type": "node", "id": 2, "lat": -1.951, "lon": 30.061},
        {"type": "node", "id": 3, "lat": -1.952, "lon": 30.062},
        {"type": "node", "id": 4, "lat": -1.953, "lon": 30.063},
        {"type": "way", "id": 10, "nodes": [1, 2, 3]},
        {"type": "way", "id": 11, "nodes": [2, 4]},
    ]
    result = road_features(elements)
    assert result["speed_camera"] == [[-1.95, 30.06]]
    assert result["junction"] == [[-1.951, 30.061]]


def test_places_and_lit_roads_from_overpass():
    elements = [
        {"type": "node", "id": 1, "lat": -1.95, "lon": 30.06, "tags": {"amenity": "bar"}},
        {"type": "way", "id": 20, "center": {"lat": -1.951, "lon": 30.061}, "tags": {"amenity": "atm"}},
        {"type": "relation", "id": 30, "center": {"lat": -1.952, "lon": 30.062}, "tags": {"amenity": "university"}},
        {"type": "way", "id": 40, "tags": {"highway": "primary", "lit": "yes"},
         "geometry": [{"lat": -1.96, "lon": 30.07}, {"lat": -1.961, "lon": 30.071}]},
        {"type": "node", "id": 2, "lat": -1.97, "lon": 30.08, "tags": {"amenity": "cafe"}},  # not a kind we keep
    ]
    result = road_features(elements)
    assert result["nightlife"] == [[-1.95, 30.06]]
    assert result["bank"] == [[-1.951, 30.061]]
    assert result["school"] == [[-1.952, 30.062]]
    assert result["lit_road"] == [[-1.96, 30.07], [-1.961, 30.071]]
    assert result["junction"] == []  # a lit road's points are not road nodes
