from __future__ import annotations

import pandas as pd

from safezones_server.grid_layers import GRID_LAYER_COLUMNS, GridLayers

LAYERS = {"grid_size": 0.005, "min_lat": -1.98, "min_lon": 30.04,
          "cells": {"6_4": {"population": 1200.0, "elevation": 1500.0, "slope": 4.0, "relativeElevation": -12.0}}}


def test_points_get_their_cells_values():
    layers = GridLayers.from_json(LAYERS)
    points = pd.DataFrame({"latitude": [-1.9475, -1.90], "longitude": [30.0625, 30.10]})
    out = layers.add_values(points)
    assert out.loc[0, "population"] == 1200.0
    assert out.loc[0, "relativeElevation"] == -12.0
    assert out.loc[1, GRID_LAYER_COLUMNS].isna().all()  # a cell missing from the file

