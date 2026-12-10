from __future__ import annotations

import json

import numpy as np
import pandas as pd
import pytest

from safezones_server.grid_layers import GRID_LAYER_COLUMNS, GridLayers, load_grid_layers

LAYERS = {"grid_size": 0.005, "min_lat": -1.98, "min_lon": 30.04,
          "cells": {"6_4": {"population": 1200.0, "elevation": 1500.0, "slope": 4.0, "relativeElevation": -12.0}}}


def test_points_get_their_cells_values():
    layers = GridLayers.from_json(LAYERS)
    points = pd.DataFrame({"latitude": [-1.9475, -1.90], "longitude": [30.0625, 30.10]})
    out = layers.add_values(points)
    assert out.loc[0, "population"] == 1200.0
    assert out.loc[0, "relativeElevation"] == -12.0
    assert out.loc[1, GRID_LAYER_COLUMNS].isna().all()  # a cell missing from the file


def test_missing_file_means_missing_values(tmp_path):
    layers = load_grid_layers(str(tmp_path / "absent.json"))
    out = layers.add_values(pd.DataFrame({"latitude": [-1.95], "longitude": [30.06]}))
    assert out[GRID_LAYER_COLUMNS].isna().all(axis=None)


def test_file_round_trip(tmp_path):
    path = tmp_path / "layers.json"
    path.write_text(json.dumps(LAYERS))
    assert load_grid_layers(str(path)).cells == LAYERS["cells"]


def write_geotiff(path, values, west, north, pixel):
    tifffile = pytest.importorskip("tifffile")
    tifffile.imwrite(path, values.astype("float32"), extratags=[
        (33550, "d", 3, (pixel, pixel, 0.0), True),               # ModelPixelScaleTag
        (33922, "d", 6, (0.0, 0.0, 0.0, west, north, 0.0), True),  # ModelTiepointTag
    ])


def test_rasters_become_cells(tmp_path):
    pytest.importorskip("tifffile")
    from scripts.fetch_grid_layers import build, read_geotiff

    # A 10 x 10 raster of 0.001 deg pixels starting at the grid origin's cell (6_4) corner.
    west, north, pixel = 30.06, -1.945, 0.001
    population = np.full((10, 10), 2.0)
    heights = np.tile(np.linspace(1400, 1490, 10), (10, 1))  # rising to the east
    write_geotiff(tmp_path / "pop.tif", population, west, north, pixel)
    write_geotiff(tmp_path / "dem.tif", heights, west, north, pixel)

    values, w, n, dx, dy = read_geotiff(str(tmp_path / "pop.tif"))
    assert (w, n, dx, dy) == pytest.approx((west, north, pixel, pixel))
    cells = build(str(tmp_path / "pop.tif"), [str(tmp_path / "dem.tif")])
    # 100 pixels of 2 people split over the 0.005 deg cells they fall in.
    assert sum(cell["population"] for cell in cells.values()) == pytest.approx(200.0)
    assert all(cell["slope"] > 0 for cell in cells.values())
    west_cells = [c for k, c in cells.items() if k.endswith("_4")]
    east_cells = [c for k, c in cells.items() if k.endswith("_5")]
    assert max(c["relativeElevation"] for c in west_cells) < 0 < min(c["relativeElevation"] for c in east_cells)
