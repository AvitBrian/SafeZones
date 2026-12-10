"""Population and terrain per grid cell, from ``geodata/kigali_grid_layers.json`` (``scripts/fetch_grid_layers.py``).

Population (WorldPop 2020, CC BY 4.0) matters because more people means more flags whatever the danger.
``relativeElevation`` (Copernicus DEM GLO-30) is negative in valleys, where water collects. The file
carries its own grid, so it works with any ``SAFEZONES_GRID_SIZE``.
"""

from __future__ import annotations

import json
import logging
from dataclasses import dataclass, field
from functools import lru_cache
from pathlib import Path
from typing import Dict, Optional

import numpy as np
import pandas as pd

log = logging.getLogger(__name__)

DEFAULT_PATH = Path(__file__).resolve().parents[1] / "geodata" / "kigali_grid_layers.json"
GRID_LAYER_COLUMNS = ["population", "elevation", "slope", "relativeElevation"]


@dataclass
class GridLayers:
    """Values per grid cell, for one grid (size and origin in degrees)."""

    grid_size: float = 0.0
    min_lat: float = 0.0
    min_lon: float = 0.0
    cells: Dict[str, Dict[str, float]] = field(default_factory=dict)

    @classmethod
    def from_json(cls, data: dict) -> GridLayers:
        return cls(float(data["grid_size"]), float(data["min_lat"]), float(data["min_lon"]), data.get("cells", {}))

    @property
    def available(self) -> bool:
        return bool(self.cells)

    def add_values(self, df: pd.DataFrame) -> pd.DataFrame:
        """Copy of ``df`` with one column per layer for the cell of each row's point."""
        df = df.copy()
        if not self.available or df.empty:
            for column in GRID_LAYER_COLUMNS:
                df[column] = np.nan
            return df
        lat_idx = np.floor((df["latitude"].to_numpy(dtype=float) - self.min_lat) / self.grid_size).astype(int)
        lon_idx = np.floor((df["longitude"].to_numpy(dtype=float) - self.min_lon) / self.grid_size).astype(int)
        rows = [self.cells.get(f"{a}_{b}", {}) for a, b in zip(lat_idx, lon_idx)]
        for column in GRID_LAYER_COLUMNS:
            df[column] = [row.get(column, np.nan) for row in rows]
        return df


@lru_cache(maxsize=4)
def load_grid_layers(path: Optional[str] = None) -> GridLayers:
    file = Path(path) if path else DEFAULT_PATH
    if not file.exists():
        log.warning("No grid layers at %s; run scripts/fetch_grid_layers.py", file)
        return GridLayers()
    layers = GridLayers.from_json(json.loads(file.read_text()))
    log.info("Grid layers from %s: %d cells", file, len(layers.cells))
    return layers
