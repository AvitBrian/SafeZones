"""Load user flags into one table (metres, UTC, app tag spelling) from Firestore or CSV.

The notebook's ``synthetic_danger_data.csv`` format has kilometres, lower-case ``danger_tag`` and a naive
local ``timestamp``; a CSV with the app's field names is read as-is.
"""

from __future__ import annotations

import logging
from typing import Any, Dict, Iterable, Optional

import numpy as np
import pandas as pd

from .config import AI_USER_ID, DANGER_TAGS

log = logging.getLogger(__name__)

CANONICAL_COLUMNS = [
    "id", "latitude", "longitude", "dangerTag", "createdAt", "userId",
    "policeDistance", "hospitalDistance", "buildingDistance", "marketDistance", "busStationDistance",
    "roadType", "weather",
]
NOTEBOOK_DISTANCE_COLUMNS = ["policeDistance", "buildingDistance", "marketDistance", "busStationDistance",
                             "hospitalDistance"]

# The app writes 5000 m when a lookup found nothing or had no API key, and 0.0 when
# it failed. Both mean "unknown"; they are treated as missing.
SENTINEL_DISTANCE_M = 5000.0
SENTINEL_COLUMNS = ["policeDistance", "hospitalDistance", "buildingDistance"]

_TAG_LOOKUP = {tag.lower(): tag for tag in DANGER_TAGS}
_TAG_LOOKUP.update({"natural_hazard": "Natural Hazard", "hazard": "Natural Hazard"})


def normalise_tag(tag: Any) -> str:
    """Map any spelling of a danger tag to the app's spelling; unknown tags become "Other"."""
    if tag is None or (isinstance(tag, float) and np.isnan(tag)):
        return "Other"
    return _TAG_LOOKUP.get(str(tag).strip().lower(), "Other")


def weather_description(weather_data: Any) -> str:
    """Pull the OpenWeather description (e.g. "light rain") out of the app's weatherData map."""
    try:
        return str(weather_data["weather"][0]["description"]).lower()
    except (KeyError, IndexError, TypeError):
        return "unknown"


def _finish(df: pd.DataFrame) -> pd.DataFrame:
    df = df.copy()
    for column in CANONICAL_COLUMNS:
        if column not in df:
            df[column] = np.nan
    df["dangerTag"] = df["dangerTag"].map(normalise_tag)
    df["createdAt"] = pd.to_datetime(df["createdAt"], utc=True)
    for column in ("latitude", "longitude") + tuple(NOTEBOOK_DISTANCE_COLUMNS):
        df[column] = pd.to_numeric(df[column], errors="coerce")
    for column in SENTINEL_COLUMNS:
        unknown = np.isclose(df[column], SENTINEL_DISTANCE_M) | (df[column] <= 0)
        df.loc[unknown, column] = np.nan
    df["userId"] = df["userId"].fillna("").astype(str)
    df["roadType"] = df["roadType"].fillna("unknown").astype(str).str.lower()
    df["weather"] = df["weather"].fillna("unknown").astype(str).str.lower()
    if df["id"].isna().all():
        df["id"] = [f"row-{i}" for i in range(len(df))]
    df = df.dropna(subset=["latitude", "longitude", "createdAt"])
    return df[CANONICAL_COLUMNS].sort_values("createdAt").reset_index(drop=True)


def from_notebook_frame(df: pd.DataFrame, timezone: str = "Africa/Kigali") -> pd.DataFrame:
    """Convert the notebook's CSV format (kilometres, naive local times) to canonical form."""
    df = df.copy().rename(columns={"danger_tag": "dangerTag"})
    stamps = pd.to_datetime(df.pop("timestamp"))
    if stamps.dt.tz is None:
        stamps = stamps.dt.tz_localize(timezone)
    df["createdAt"] = stamps.dt.tz_convert("UTC")
    for column in NOTEBOOK_DISTANCE_COLUMNS:
        if column in df:
            df[column] = pd.to_numeric(df[column], errors="coerce") * 1000.0  # km -> m
    df = df.drop(columns=["confidence"], errors="ignore")
    return _finish(df)


def from_app_records(records: Iterable[Dict[str, Any]]) -> pd.DataFrame:
    """Convert Firestore documents (``doc.to_dict()`` plus ``id``) to canonical form."""
    rows = []
    for record in records:
        row = {column: record.get(column) for column in CANONICAL_COLUMNS}
        if not row.get("weather"):
            row["weather"] = weather_description(record.get("weatherData"))
        location = record.get("location")
        if row["latitude"] is None and location is not None:
            row["latitude"] = getattr(location, "latitude", None)
            row["longitude"] = getattr(location, "longitude", None)
        rows.append(row)
    return _finish(pd.DataFrame(rows, columns=CANONICAL_COLUMNS))


def load_flags_csv(path: str, timezone: str = "Africa/Kigali") -> pd.DataFrame:
    raw = pd.read_csv(path)
    if "danger_tag" in raw.columns and "timestamp" in raw.columns:
        df = from_notebook_frame(raw, timezone)
    else:
        df = from_app_records(raw.to_dict("records"))
    log.info("Loaded %d flags from %s", len(df), path)
    return df


def user_flags(df: pd.DataFrame, now: Optional[pd.Timestamp] = None) -> pd.DataFrame:
    """Drop the server's own predictions (and, if ``now`` is given, flags from the future)."""
    mask = df["userId"] != AI_USER_ID
    if now is not None:
        mask &= df["createdAt"] <= now
    return df.loc[mask].reset_index(drop=True)
