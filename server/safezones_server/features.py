"""Feature engineering. Distances in metres, hours in local time; categories are encoded in the classifier."""

from __future__ import annotations

import math
from typing import Dict, Iterable, List, Optional, Sequence, Tuple

import numpy as np
import pandas as pd

from .calendar_rw import is_public_holiday, is_umuganda
from .config import DANGER_TAGS, GRID_MIN_LAT, GRID_MIN_LON
from .grid_layers import GRID_LAYER_COLUMNS, GridLayers
from .locations import BUS_STATIONS, MARKETS, POLICE_STATIONS
from .road_features import ROAD_COLUMNS, RoadPlaces

EARTH_RADIUS_M = 6_371_000.0  # same constant as Zone.calculateDistance in the app
METRES_PER_DEGREE = 2 * math.pi * EARTH_RADIUS_M / 360.0

# Time-of-day windows, the same as the app's (lib/utils/time_of_day.dart).
TIME_WINDOWS: Dict[str, Tuple[int, ...]] = {
    "morning": tuple(range(5, 12)),
    "afternoon": tuple(range(12, 17)),
    "evening": tuple(range(17, 21)),
    "night": tuple(list(range(21, 24)) + list(range(0, 5))),
}

DISTANCE_COLUMNS = ["policeDistance", "hospitalDistance", "buildingDistance", "marketDistance", "busStationDistance"]
TIME_COLUMNS = ["hour", "day_of_week", "is_weekend", "is_morning_rush", "is_evening_rush", "is_late_night",
                "is_public_holiday", "is_umuganda"]


def history_column(tag: str) -> str:
    """Column holding a tag's share of a zone's recent flags, e.g. ``hist_natural_hazard``."""
    return f"hist_{tag.lower().replace(' ', '_')}"


HISTORY_COLUMNS = ["hist_mass"] + [history_column(tag) for tag in DANGER_TAGS]
ROAD_DISTANCE_COLUMNS = list(ROAD_COLUMNS)
NUMERICAL_COLUMNS = (DISTANCE_COLUMNS + ROAD_DISTANCE_COLUMNS + GRID_LAYER_COLUMNS + TIME_COLUMNS + ["is_urban"]
                     + HISTORY_COLUMNS)
CATEGORICAL_COLUMNS = ["roadType", "weather", "timeOfDay"]
FEATURE_COLUMNS = NUMERICAL_COLUMNS + CATEGORICAL_COLUMNS

# Groups of inputs that can be measured (``input_value.py``) and switched off
# (``SAFEZONES_DISABLED_INPUTS``) together.
INPUT_GROUPS: Dict[str, List[str]] = {
    "weather": ["weather"],
    "calendar": ["is_public_holiday", "is_umuganda"],
    "road_features": ["speedCameraDistance", "junctionDistance", "crossingDistance", "trafficSignalDistance"],
    "places": ["nightlifeDistance", "bankDistance", "schoolDistance", "marketplaceDistance", "litRoadDistance"],
    "population": ["population"],
    "terrain": ["elevation", "slope", "relativeElevation"],
}


def blank_inputs(X: pd.DataFrame, groups: Iterable[str]) -> pd.DataFrame:
    """Copy of ``X`` with the groups' columns emptied, so the model cannot use them."""
    X = X.copy()
    for group in groups:
        for column in INPUT_GROUPS[group]:
            X[column] = "unknown" if column in CATEGORICAL_COLUMNS else np.nan
    return X


def time_of_day(hour: int) -> str:
    if 5 <= hour < 12:
        return "morning"
    if 12 <= hour < 17:
        return "afternoon"
    if 17 <= hour < 21:
        return "evening"
    return "night"


def get_grid_index(lat: float, lon: float, grid_size: float = 0.02,
                   min_lat: float = GRID_MIN_LAT, min_lon: float = GRID_MIN_LON) -> Tuple[int, int]:
    """Floor, so points south or west of the origin get negative indices."""
    lat_idx = math.floor((lat - min_lat) / grid_size)
    lon_idx = math.floor((lon - min_lon) / grid_size)
    return lat_idx, lon_idx


def grid_indices(lat: np.ndarray, lon: np.ndarray, grid_size: float,
                 min_lat: float = GRID_MIN_LAT, min_lon: float = GRID_MIN_LON) -> Tuple[np.ndarray, np.ndarray]:
    """Vectorised ``get_grid_index`` for arrays of points."""
    lat_idx = np.floor((np.asarray(lat, dtype=float) - min_lat) / grid_size).astype(int)
    lon_idx = np.floor((np.asarray(lon, dtype=float) - min_lon) / grid_size).astype(int)
    return lat_idx, lon_idx


def make_grid_id(lat_idx: int, lon_idx: int) -> str:
    """Join two indices into the notebook's grid id format, e.g. ``"3_-1"``."""
    return f"{int(lat_idx)}_{int(lon_idx)}"


def grid_ids(lat: np.ndarray, lon: np.ndarray, grid_size: float) -> np.ndarray:
    return np.array([make_grid_id(*get_grid_index(a, b, grid_size)) for a, b in zip(lat, lon)], dtype=object)


def get_grid_center(grid_id: str, grid_size: float = 0.02,
                    min_lat: float = GRID_MIN_LAT, min_lon: float = GRID_MIN_LON) -> Tuple[float, float]:
    lat_idx, lon_idx = map(int, grid_id.split("_"))
    center_lat = min_lat + (lat_idx + 0.5) * grid_size
    center_lon = min_lon + (lon_idx + 0.5) * grid_size
    return round(center_lat, 6), round(center_lon, 6)


def cell_radius_m(grid_size: float, lat: float = -1.95) -> float:
    """Radius of the circle that covers a grid cell (half its diagonal), in metres."""
    height = grid_size * METRES_PER_DEGREE
    width = height * math.cos(math.radians(lat))
    return 0.5 * math.hypot(height, width)


def haversine_m(lat1, lon1, lat2, lon2) -> np.ndarray:
    """Great-circle distance in metres; works on scalars and broadcastable arrays."""
    p1, p2 = np.radians(lat1), np.radians(lat2)
    dlat = p2 - p1
    dlon = np.radians(lon2) - np.radians(lon1)
    a = np.sin(dlat / 2) ** 2 + np.cos(p1) * np.cos(p2) * np.sin(dlon / 2) ** 2
    return 2 * EARTH_RADIUS_M * np.arcsin(np.sqrt(np.clip(a, 0.0, 1.0)))


def distance_to_nearest(lat, lon, places: Sequence[Tuple[float, float]]) -> np.ndarray:
    """Distance in metres from each point to the nearest of ``places``."""
    lat = np.atleast_1d(np.asarray(lat, dtype=float))
    lon = np.atleast_1d(np.asarray(lon, dtype=float))
    anchors = np.asarray(places, dtype=float)
    d = haversine_m(lat[:, None], lon[:, None], anchors[None, :, 0], anchors[None, :, 1])
    return d.min(axis=1)


def fill_anchor_distances(df: pd.DataFrame) -> pd.DataFrame:
    """Fill missing police, market and bus-station distances from the fixed place lists."""
    df = df.copy()
    for column, places in (("policeDistance", POLICE_STATIONS), ("marketDistance", MARKETS),
                           ("busStationDistance", BUS_STATIONS)):
        if column not in df:
            df[column] = np.nan
        df[column] = pd.to_numeric(df[column], errors="coerce")
        # The app writes 0.0 when a lookup failed; treat that as unknown.
        missing = df[column].isna() | (df[column] <= 0)
        if missing.any():
            df.loc[missing, column] = distance_to_nearest(df.loc[missing, "latitude"], df.loc[missing, "longitude"],
                                                          places)
    return df


def add_time_features(df: pd.DataFrame, timezone: str = "Africa/Kigali") -> pd.DataFrame:
    """Add hour, weekday, the notebook's rush-hour flags, public holidays and Umuganda, in local time."""
    df = df.copy()
    local = pd.to_datetime(df["createdAt"], utc=True).dt.tz_convert(timezone)
    df["hour"] = local.dt.hour
    df["day_of_week"] = local.dt.dayofweek
    df["is_weekend"] = (df["day_of_week"] >= 5).astype(int)
    df["is_morning_rush"] = ((df["hour"] >= 6) & (df["hour"] < 9)).astype(int)
    df["is_evening_rush"] = ((df["hour"] >= 17) & (df["hour"] < 20)).astype(int)
    df["is_late_night"] = (df["hour"] < 6).astype(int)
    df["is_public_holiday"] = is_public_holiday(local)
    df["is_umuganda"] = is_umuganda(local)
    df["timeOfDay"] = df["hour"].map(time_of_day)
    return df


def determine_urban_status(row) -> int:
    urban_roads = ["residential", "service", "tertiary"]
    rural_roads = ["track", "path"]

    if row["roadType"] in urban_roads:
        return 1
    if row["roadType"] in rural_roads:
        return 0

    building = row["buildingDistance"]
    if (pd.notna(building) and building < 50) or row["busStationDistance"] < 1500:
        return 1
    if (pd.notna(building) and building > 150) or row["marketDistance"] > 3000:
        return 0

    return 1 if pd.notna(building) and building < 100 else 0


def tag_history(times: np.ndarray, tags: Iterable[str], cutoff: pd.Timestamp,
                lookback_days: float, half_life_days: float) -> Tuple[float, Dict[str, float]]:
    """(weighted flag mass, share of each tag) of the flags in the look-back window before ``cutoff``."""
    times = pd.to_datetime(pd.Series(times), utc=True)
    age_days = (cutoff - times).dt.total_seconds().to_numpy() / 86400.0
    keep = (age_days > 0) & (age_days <= lookback_days)
    weights = np.power(0.5, age_days[keep] / half_life_days)
    tags = np.asarray(list(tags), dtype=object)[keep]
    mass = float(weights.sum())
    shares = {tag: 0.0 for tag in DANGER_TAGS}
    if mass > 0:
        for tag, w in zip(tags, weights):
            shares[tag] = shares.get(tag, 0.0) + w / mass
    return mass, shares


def history_features(mass: float, shares: Dict[str, float]) -> Dict[str, float]:
    values = {"hist_mass": float(np.log1p(mass))}
    for tag in DANGER_TAGS:
        values[history_column(tag)] = float(shares.get(tag, 0.0))
    return values


def add_zone_history(df: pd.DataFrame, grid_size: float, lookback_days: float, half_life_days: float,
                     timezone: str = "Africa/Kigali") -> pd.DataFrame:
    """Zone history as of local midnight of the flag's day, so no flag sees itself or its own day."""
    df = df.copy()
    df["grid_id"] = grid_ids(df["latitude"].to_numpy(), df["longitude"].to_numpy(), grid_size)
    created = pd.to_datetime(df["createdAt"], utc=True)
    cutoffs = created.dt.tz_convert(timezone).dt.normalize().dt.tz_convert("UTC")
    rows: List[Dict[str, float]] = [{}] * len(df)
    positions = {idx: pos for pos, idx in enumerate(df.index)}
    for _, group in df.groupby("grid_id"):
        group_times = created.loc[group.index]
        group_tags = group["dangerTag"].to_numpy()
        for idx in group.index:
            mass, shares = tag_history(group_times, group_tags, cutoffs.loc[idx], lookback_days, half_life_days)
            rows[positions[idx]] = history_features(mass, shares)
    history = pd.DataFrame(rows, index=df.index)
    for column in HISTORY_COLUMNS:
        df[column] = history[column]
    return df


def prepare_data(df: pd.DataFrame, timezone: str = "Africa/Kigali", road_places: Optional[RoadPlaces] = None,
                 grid_layers: Optional[GridLayers] = None) -> Tuple[pd.DataFrame, pd.Series]:
    """(X, y) from canonical flags with zone history added; y is None without ``dangerTag``.

    Distances and population are log-scaled; road and grid-layer columns are missing without their data.
    """
    df = fill_anchor_distances(df)
    df = (road_places or RoadPlaces()).add_distances(df)
    df = (grid_layers or GridLayers()).add_values(df)
    if "hour" not in df or "is_umuganda" not in df:
        df = add_time_features(df, timezone)
    for column in ("roadType", "weather"):
        if column not in df:
            df[column] = "unknown"
        df[column] = df[column].fillna("unknown").astype(str)
    for column in DISTANCE_COLUMNS:
        if column not in df:
            df[column] = np.nan
        df[column] = pd.to_numeric(df[column], errors="coerce")
    df["is_urban"] = df.apply(determine_urban_status, axis=1)
    X = df[FEATURE_COLUMNS].copy()
    for column in DISTANCE_COLUMNS + ROAD_DISTANCE_COLUMNS + ["population"]:
        X[column] = np.log1p(X[column].clip(lower=0))
    y = df["dangerTag"] if "dangerTag" in df else None
    return X, y
