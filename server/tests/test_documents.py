from __future__ import annotations

from datetime import datetime, timedelta

import pandas as pd
from google.cloud.firestore import GeoPoint

from safezones_server.config import ServerConfig
from safezones_server.documents import (
    build_documents,
    document_id,
    to_firestore_document,
)

NOW = pd.Timestamp("2025-03-01T00:00:00Z")
NUMBER = (int, float)

# What the app's reader (Zone.fromMap in lib/models/zone_model.dart) accepts for each field:
# _toDouble -> int or float, _toInt -> int, ?.toString() -> str, `is Map` -> dict,
# _toDateTime -> Timestamp (a timezone-aware datetime on the Python side).
APP_FIELDS = {
    "latitude": NUMBER, "longitude": NUMBER, "radius": NUMBER, "dangerLevel": NUMBER,
    "policeDistance": NUMBER, "hospitalDistance": NUMBER, "buildingDistance": NUMBER,
    "confidence": NUMBER, "zoneProbability": NUMBER, "tagProbability": NUMBER,
    "count": (int,), "upVotes": (int,), "downVotes": (int,),
    "dangerTag": (str,), "timeOfDay": (str,), "userId": (str,), "source": (str,),
    "voteIds": (dict,), "createdAt": (datetime,), "expiresAt": (datetime,),
}
ZONE = {"grid_id": "1_4", "timeOfDay": "evening", "latitude": -1.9725, "longitude": 30.0625, "count": 4,
        "confidence": 0.4321, "zoneProbability": 0.6, "tagProbability": 0.72, "dangerTag": "Natural Hazard",
        "policeDistance": 812.34, "hospitalDistance": float("nan"), "buildingDistance": 12.0}


def make_doc(**changes):
    return to_firestore_document(dict(ZONE, **changes), "hotspot+classifier", NOW, ServerConfig())


def test_document_has_every_field_the_app_reads_with_a_type_it_accepts():
    doc = make_doc()
    for name, kinds in APP_FIELDS.items():
        assert name in doc, name
        assert isinstance(doc[name], kinds) and not isinstance(doc[name], bool), f"{name}: {type(doc[name]).__name__}"
    assert doc["location"] == GeoPoint(-1.9725, 30.0625)  # the app's nearby query filters on it


def test_expiry_follows_the_run_schedule():
    doc = make_doc()
    assert doc["createdAt"].tzinfo is not None
    assert doc["expiresAt"] - doc["createdAt"] == timedelta(hours=ServerConfig().prediction_lifetime_hours)


def test_ids_are_deterministic_per_cell_and_window():
    assert document_id(ZONE) == "ai_1_4_evening"
    docs = build_documents(pd.DataFrame([ZONE, dict(ZONE, timeOfDay="night")]), "m", NOW, ServerConfig())
    assert set(docs) == {"ai_1_4_evening", "ai_1_4_night"}
