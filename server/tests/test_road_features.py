from __future__ import annotations

import pandas as pd

from safezones_server.road_features import RoadPlaces
from scripts.fetch_road_features import junction_ids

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


def test_junctions_need_three_segments():
    ways = [{"nodes": [1, 2, 3]}, {"nodes": [2, 4]}, {"nodes": [3, 5]}]
    # Node 2: middle of the first way (2) + end of the second (1) = 3. Node 3: two ends = 2.
    assert junction_ids(ways) == [2]
