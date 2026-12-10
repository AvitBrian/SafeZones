"""Distances from each flag to places in ``geodata/kigali_road_features.json`` (``scripts/fetch_road_features.py``).

Map data (c) OpenStreetMap contributors, ODbL. Without the file the job still runs but learns nothing from roads.
"""

from __future__ import annotations

import json
import logging
import math
from dataclasses import dataclass, field
from functools import lru_cache
from pathlib import Path
from typing import Dict, Optional

import numpy as np
import pandas as pd
from sklearn.neighbors import KDTree

log = logging.getLogger(__name__)

DEFAULT_PATH = Path(__file__).resolve().parents[1] / "geodata" / "kigali_road_features.json"

# Feature column -> key of the place list in the JSON file.
ROAD_COLUMNS: Dict[str, str] = {
    "speedCameraDistance": "speed_camera",
    "junctionDistance": "junction",
    "crossingDistance": "crossing",
    "trafficSignalDistance": "traffic_signals",
    "nightlifeDistance": "nightlife",
    "bankDistance": "bank",
    "schoolDistance": "school",
    "marketplaceDistance": "marketplace",
    "litRoadDistance": "lit_road",
}

# A flat projection around Kigali's latitude is accurate to well under 1% at city scale.
_REFERENCE_LAT = -1.95
_METRES_PER_DEGREE = 2 * math.pi * 6_371_000.0 / 360.0


def _project(lat, lon) -> np.ndarray:
    lat = np.asarray(lat, dtype=float)
    lon = np.asarray(lon, dtype=float)
    x = lon * _METRES_PER_DEGREE * math.cos(math.radians(_REFERENCE_LAT))
    y = lat * _METRES_PER_DEGREE
    return np.column_stack([x, y])


@dataclass
class RoadPlaces:
    """Road features by kind, as (lat, lon) arrays."""

    places: Dict[str, np.ndarray] = field(default_factory=dict)
    fetched: Optional[str] = None
    _trees: Dict[str, KDTree] = field(default_factory=dict, repr=False, compare=False)

    @classmethod
    def from_json(cls, data: dict) -> RoadPlaces:
        places = {key: np.asarray(data.get(key) or [], dtype=float).reshape(-1, 2)
                  for key in ROAD_COLUMNS.values()}
        return cls(places=places, fetched=data.get("fetched"))

    @property
    def available(self) -> bool:
        return any(len(points) for points in self.places.values())

    def counts(self) -> Dict[str, int]:
        return {key: int(len(points)) for key, points in self.places.items()}

    def add_distances(self, df: pd.DataFrame) -> pd.DataFrame:
        """Copy of ``df`` with one distance column (metres) per road feature."""
        df = df.copy()
        query = _project(df["latitude"], df["longitude"]) if len(df) else np.empty((0, 2))
        for column, key in ROAD_COLUMNS.items():
            points = self.places.get(key)
            if points is None or len(points) == 0 or len(df) == 0:
                df[column] = np.nan
                continue
            if key not in self._trees:
                self._trees[key] = KDTree(_project(points[:, 0], points[:, 1]))
            distance, _ = self._trees[key].query(query, k=1)
            df[column] = distance[:, 0]
        return df


@lru_cache(maxsize=4)
def load_road_places(path: Optional[str] = None) -> RoadPlaces:
    file = Path(path) if path else DEFAULT_PATH
    if not file.exists():
        log.warning("No road features at %s; run scripts/fetch_road_features.py", file)
        return RoadPlaces()
    places = RoadPlaces.from_json(json.loads(file.read_text()))
    log.info("Road features from %s (fetched %s): %s", file, places.fetched, places.counts())
    return places
