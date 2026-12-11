"""Download population and terrain for Kigali and reduce them to the prediction grid.

    python scripts/fetch_grid_layers.py

Writes ``geodata/kigali_grid_layers.json`` (read by ``safezones_server/grid_layers.py``):
per grid cell, the people living there and the cell's elevation, slope and height
relative to its surroundings.

Sources (both free; credit them where the data is shown):
- WorldPop, Rwanda 2020, 100 m: www.worldpop.org, CC BY 4.0.
- Copernicus DEM GLO-30, (c) DLR e.V. 2010-2014 and (c) Airbus Defence and Space GmbH
  2014-2018, provided under COPERNICUS by the European Union and ESA.

Needs ``tifffile`` and ``imagecodecs`` (in requirements-dev.txt).
"""

from __future__ import annotations

import argparse
import json
import math
import sys
import tempfile
import urllib.request
from datetime import datetime, timezone
from pathlib import Path
from typing import Dict, Iterable, Tuple

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))

from safezones_server.config import GRID_MIN_LAT, GRID_MIN_LON  # noqa: E402
from safezones_server.features import METRES_PER_DEGREE, grid_indices  # noqa: E402
from safezones_server.grid_layers import DEFAULT_PATH  # noqa: E402

# south, west, north, east: Kigali and its edges (as in fetch_road_features.py).
BBOX = (-2.08, 29.98, -1.85, 30.25)
GRID_SIZE = 0.005
WORLDPOP_URL = "https://data.worldpop.org/GIS/Population/Global_2000_2020/2020/RWA/rwa_ppp_2020.tif"
DEM_URL = ("https://copernicus-dem-30m.s3.amazonaws.com/Copernicus_DSM_COG_10_{ns}{lat:02d}_00_{ew}{lon:03d}_00_DEM/"
           "Copernicus_DSM_COG_10_{ns}{lat:02d}_00_{ew}{lon:03d}_00_DEM.tif")
# Cells within this many cells of each other count as the surroundings (4 x 550 m, about 2 km).
NEIGHBOURHOOD = 4


def read_geotiff(path: str) -> Tuple[np.ndarray, float, float, float, float]:
    """(values, west, north, pixel width, pixel height) of a north-up GeoTIFF in degrees; no-data as NaN."""
    import tifffile

    with tifffile.TiffFile(path) as tif:
        page = tif.pages[0]
        values = page.asarray().astype(float)
        scale = page.tags["ModelPixelScaleTag"].value
        tie = page.tags["ModelTiepointTag"].value
        nodata = page.tags.get("GDAL_NODATA")
    if nodata is not None:
        values[values == float(str(nodata.value).strip("\x00"))] = np.nan
    west = tie[3] - tie[0] * scale[0]
    north = tie[4] + tie[1] * scale[1]
    return values, west, north, scale[0], scale[1]


def pixel_cells(values: np.ndarray, west: float, north: float, dx: float, dy: float,
                bbox=BBOX) -> Tuple[np.ndarray, np.ndarray, np.ndarray]:
    """(lat index, lon index, value) of every pixel whose centre is inside ``bbox``."""
    rows = np.arange(values.shape[0])
    cols = np.arange(values.shape[1])
    lats = north - (rows + 0.5) * dy
    lons = west + (cols + 0.5) * dx
    keep_r = np.where((lats >= bbox[0]) & (lats <= bbox[2]))[0]
    keep_c = np.where((lons >= bbox[1]) & (lons <= bbox[3]))[0]
    if not len(keep_r) or not len(keep_c):
        return np.array([], int), np.array([], int), np.array([])
    block = values[np.ix_(keep_r, keep_c)]
    lat_grid, lon_grid = np.meshgrid(lats[keep_r], lons[keep_c], indexing="ij")
    lat_idx, lon_idx = grid_indices(lat_grid, lon_grid, GRID_SIZE)
    return lat_idx.ravel(), lon_idx.ravel(), block.ravel()


def per_cell(lat_idx: np.ndarray, lon_idx: np.ndarray, values: np.ndarray, how: str) -> Dict[Tuple[int, int], float]:
    """Sum or mean of the finite values in each cell."""
    finite = np.isfinite(values)
    keys = np.stack([lat_idx[finite], lon_idx[finite]], axis=1)
    if not len(keys):
        return {}
    cells, inverse = np.unique(keys, axis=0, return_inverse=True)
    totals = np.bincount(inverse.ravel(), weights=values[finite])
    if how == "mean":
        totals = totals / np.bincount(inverse.ravel())
    return {(int(a), int(b)): float(v) for (a, b), v in zip(cells, totals)}


def slope_degrees(elevation: np.ndarray, dx_deg: float, dy_deg: float, lat: float) -> np.ndarray:
    """Slope of each pixel, from the elevation differences to its neighbours."""
    pixel_height_m = dy_deg * METRES_PER_DEGREE
    pixel_width_m = dx_deg * METRES_PER_DEGREE * math.cos(math.radians(lat))
    gy, gx = np.gradient(elevation, pixel_height_m, pixel_width_m)
    return np.degrees(np.arctan(np.hypot(gx, gy)))


def relative_elevation(elevation: Dict[Tuple[int, int], float]) -> Dict[Tuple[int, int], float]:
    """Each cell's elevation minus the mean of the cells around it."""
    result = {}
    for (a, b), height in elevation.items():
        around = [elevation[(a + i, b + j)] for i in range(-NEIGHBOURHOOD, NEIGHBOURHOOD + 1)
                  for j in range(-NEIGHBOURHOOD, NEIGHBOURHOOD + 1) if (a + i, b + j) in elevation]
        result[(a, b)] = height - float(np.mean(around))
    return result


def dem_tiles(bbox=BBOX) -> Iterable[str]:
    """URLs of the 1-degree Copernicus tiles covering ``bbox`` (named by their south-west corner)."""
    for lat in range(math.floor(bbox[0]), math.floor(bbox[2]) + 1):
        for lon in range(math.floor(bbox[1]), math.floor(bbox[3]) + 1):
            yield DEM_URL.format(ns="S" if lat < 0 else "N", lat=abs(lat), ew="W" if lon < 0 else "E", lon=abs(lon))


def download(url: str, folder: str) -> str:
    path = str(Path(folder) / url.rsplit("/", 1)[1])
    print(f"Downloading {url}")
    urllib.request.urlretrieve(url, path)
    return path


def build(population_tif: str, dem_tifs: Iterable[str]) -> Dict[str, Dict[str, float]]:
    """The cells of the output file from the downloaded rasters."""
    values, west, north, dx, dy = read_geotiff(population_tif)
    population = per_cell(*pixel_cells(values, west, north, dx, dy), how="sum")
    elevation: Dict[Tuple[int, int], float] = {}
    slope: Dict[Tuple[int, int], float] = {}
    for path in dem_tifs:
        heights, west, north, dx, dy = read_geotiff(path)
        steepness = slope_degrees(heights, dx, dy, (BBOX[0] + BBOX[2]) / 2)
        elevation.update(per_cell(*pixel_cells(heights, west, north, dx, dy), how="mean"))
        slope.update(per_cell(*pixel_cells(steepness, west, north, dx, dy), how="mean"))
    relative = relative_elevation(elevation)
    cells: Dict[str, Dict[str, float]] = {}
    for key in set(population) | set(elevation):
        row = {"population": population.get(key), "elevation": elevation.get(key),
               "slope": slope.get(key), "relativeElevation": relative.get(key)}
        cells[f"{key[0]}_{key[1]}"] = {k: round(v, 2) for k, v in row.items() if v is not None}
    return cells


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--output", default=str(DEFAULT_PATH))
    args = parser.parse_args()
    with tempfile.TemporaryDirectory() as folder:
        population_tif = download(WORLDPOP_URL, folder)
        dem_tifs = [download(url, folder) for url in dem_tiles()]
        cells = build(population_tif, dem_tifs)
    output = {
        "sources": {"population": "WorldPop 2020, 100 m (CC BY 4.0)",
                    "terrain": "Copernicus DEM GLO-30 (ESA, European Union)"},
        "fetched": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "grid_size": GRID_SIZE, "min_lat": GRID_MIN_LAT, "min_lon": GRID_MIN_LON,
        "cells": cells,
    }
    path = Path(args.output)
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(output, separators=(",", ":")))
    print(f"Wrote {path}: {len(cells)} cells")
    return 0


if __name__ == "__main__":
    sys.exit(main())
