"""Shared fixtures: small hand-made flag tables and a fake Firestore client."""

from __future__ import annotations

from typing import Dict, List, Optional

import numpy as np
import pandas as pd
import pytest

from safezones_server.config import ServerConfig
from safezones_server.data import from_notebook_frame
from safezones_server.synthetic import make_synthetic_data

NOW = pd.Timestamp("2025-03-01 00:00", tz="Africa/Kigali").tz_convert("UTC")


def make_flags(points: List[Dict]) -> pd.DataFrame:
    """Canonical flag table from dicts with lat, lon, days_ago, local hour and optional fields."""
    rows = []
    for i, p in enumerate(points):
        created = (NOW.tz_convert("Africa/Kigali") - pd.Timedelta(days=p.get("days_ago", 1))).normalize() \
            + pd.Timedelta(hours=p.get("hour", 12))
        rows.append({
            "id": f"flag-{i}", "latitude": p["lat"], "longitude": p["lon"], "dangerTag": p.get("tag", "Theft"),
            "createdAt": created.tz_convert("UTC"), "userId": p.get("user", "user-1"),
            "policeDistance": 800.0, "hospitalDistance": 1500.0, "buildingDistance": 20.0,
            "marketDistance": np.nan, "busStationDistance": np.nan, "roadType": "residential", "weather": "clear sky",
        })
    return pd.DataFrame(rows)


def cluster(lat: float, lon: float, n: int, **kwargs) -> List[Dict]:
    """n flags within ~30 m of a point."""
    rng = np.random.default_rng(n)
    return [dict(kwargs, lat=lat + rng.normal(0, 0.0002), lon=lon + rng.normal(0, 0.0002)) for _ in range(n)]


@pytest.fixture
def config() -> ServerConfig:
    # A fixed, fast model; model selection itself is tested in test_classifier.py.
    return ServerConfig(min_training_flags=50, classifier_model="logistic_regression")


@pytest.fixture(scope="session")
def synthetic_csv(tmp_path_factory) -> str:
    path = tmp_path_factory.mktemp("data") / "flags.csv"
    make_synthetic_data(n_rows=1200, days=40, seed=3).to_csv(path, index=False)
    return str(path)


@pytest.fixture(scope="session")
def synthetic_flags(synthetic_csv) -> pd.DataFrame:
    return from_notebook_frame(pd.read_csv(synthetic_csv))


class FakeDoc:
    def __init__(self, doc_id: str, data: Dict):
        self.id = doc_id
        self._data = data

    def to_dict(self) -> Dict:
        return dict(self._data)


class FakeRef:
    def __init__(self, collection: FakeCollection, doc_id: str):
        self.collection = collection
        self.id = doc_id


class FakeCollection:
    def __init__(self, docs: Optional[Dict[str, Dict]] = None):
        self.docs: Dict[str, Dict] = dict(docs or {})

    def stream(self):
        return [FakeDoc(k, v) for k, v in self.docs.items()]

    def document(self, doc_id: str) -> FakeRef:
        return FakeRef(self, doc_id)


class FakeBatch:
    def __init__(self, client: FakeClient):
        self.client = client
        self.ops = []

    def set(self, ref: FakeRef, data: Dict, merge: bool = False) -> None:
        self.ops.append(("merge" if merge else "set", ref, data))

    def delete(self, ref: FakeRef) -> None:
        self.ops.append(("delete", ref, None))

    def commit(self) -> None:
        self.client.commits += 1
        for op, ref, data in self.ops:
            if op == "set":
                ref.collection.docs[ref.id] = data
            elif op == "merge":
                ref.collection.docs[ref.id] = dict(ref.collection.docs.get(ref.id, {}), **data)
            else:
                ref.collection.docs.pop(ref.id, None)


class FakeClient:
    """Just enough of google.cloud.firestore.Client for FlagStore."""

    def __init__(self, docs: Optional[Dict[str, Dict]] = None):
        self.collections = {"flaggedZones": FakeCollection(docs)}
        self.commits = 0

    def collection(self, name: str) -> FakeCollection:
        return self.collections.setdefault(name, FakeCollection())

    def batch(self) -> FakeBatch:
        return FakeBatch(self)
