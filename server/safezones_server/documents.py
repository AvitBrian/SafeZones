"""Predicted zones as ``flaggedZones`` documents, typed as ``Zone.fromMap`` in ``zone_model.dart`` reads them.

``dangerLevel`` and the 40-500 m ``radius`` follow the app's own danger zones. Ids are deterministic, so a
run updates each cell and window in place and keeps its votes (see ``firestore.py``).
"""

from __future__ import annotations

import json
from datetime import datetime
from typing import Any, Dict, NamedTuple, Optional

import pandas as pd

from . import __version__
from .config import AI_USER_ID, DANGER_TAGS, MODEL_SOURCE, ServerConfig
from .features import TIME_WINDOWS, cell_radius_m

# Written as 0 / {} on a new document, never overwritten on an existing one.
VOTE_FIELDS = ("upVotes", "downVotes", "voteIds")


class LocalGeoPoint(NamedTuple):
    """Stand-in for ``google.cloud.firestore.GeoPoint`` when firebase-admin is not installed."""

    latitude: float
    longitude: float


def geopoint_factory():
    try:
        from google.cloud.firestore import GeoPoint
    except ImportError:
        return LocalGeoPoint
    return GeoPoint


def document_id(zone: Dict[str, Any]) -> str:
    """Stable id per cell and time window, e.g. ``ai_3_-1_evening`` (app ids are random, so no clash)."""
    return f"ai_{zone['grid_id']}_{zone['timeOfDay']}"


def _metres(value: Any) -> float:
    """A distance as the app writes it: metres, 0.0 when unknown."""
    return 0.0 if value is None or pd.isna(value) else round(float(value), 1)


def to_firestore_document(zone: Dict[str, Any], method: str, now: pd.Timestamp, config: ServerConfig,
                          geopoint=None) -> Dict[str, Any]:
    geopoint = geopoint or geopoint_factory()
    lat, lon = float(zone["latitude"]), float(zone["longitude"])
    count = int(zone["count"])
    hours = TIME_WINDOWS[zone["timeOfDay"]]
    tag = zone["dangerTag"]
    if tag not in DANGER_TAGS:
        raise ValueError(f"Unknown danger tag {tag!r}")
    created = now.tz_convert("UTC").to_pydatetime()
    expires = (now + pd.Timedelta(hours=config.prediction_lifetime_hours)).tz_convert("UTC").to_pydatetime()
    return {
        "latitude": lat,
        "longitude": lon,
        "location": geopoint(lat, lon),
        "userId": AI_USER_ID,
        "dangerTag": tag,
        "confidence": round(float(zone["confidence"]), 3),
        "dangerLevel": round(min(1.0, max(0.1, count * 0.15)), 2),
        "radius": round(min(500.0, max(40.0, cell_radius_m(config.grid_size, lat))), 1),
        "count": count,
        "timeOfDay": str(zone["timeOfDay"]),
        "policeDistance": _metres(zone.get("policeDistance")),
        "hospitalDistance": _metres(zone.get("hospitalDistance")),
        "buildingDistance": _metres(zone.get("buildingDistance")),
        "upVotes": 0,
        "downVotes": 0,
        "voteIds": {},
        "source": MODEL_SOURCE,
        "modelVersion": f"{method}-{__version__}",
        "createdAt": created,
        "expiresAt": expires,
        "method": method,
        "zoneProbability": round(float(zone["zoneProbability"]), 3),
        "tagProbability": round(float(zone["tagProbability"]), 3),
        "windowStartHour": int(hours[0]),
        "windowEndHour": int((hours[-1] + 1) % 24),
        "gridId": str(zone["grid_id"]),
    }


def build_documents(zones: pd.DataFrame, method: str, now: pd.Timestamp, config: ServerConfig,
                    geopoint=None) -> Dict[str, Dict[str, Any]]:
    docs = {}
    for zone in zones.to_dict("records"):
        docs[document_id(zone)] = to_firestore_document(zone, method, now, config, geopoint)
    return docs


def to_json(doc: Dict[str, Any], doc_id: Optional[str] = None) -> str:
    """Readable JSON for ``--dry-run`` (GeoPoint as a map, timestamps as ISO 8601)."""
    out = {"id": doc_id} if doc_id else {}
    for key, value in doc.items():
        if hasattr(value, "latitude") and hasattr(value, "longitude") and key == "location":
            value = {"latitude": value.latitude, "longitude": value.longitude}
        elif isinstance(value, datetime):
            value = value.isoformat()
        out[key] = value
    return json.dumps(out, indent=2)
