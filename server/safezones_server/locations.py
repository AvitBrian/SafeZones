"""Fixed reference places in Kigali used to compute distance features.

Bus stations and markets are the same lists as ``lib/utils/locations.dart`` in the
app (its offline fallback). Police stations come from the exploration notebook
(``plot_danger_map``). Hospitals are approximate positions of large Kigali
hospitals, added for the synthetic data; real flags carry the hospital distance
the app measured with Google Places.

All points are (latitude, longitude).
"""

from __future__ import annotations

POLICE_STATIONS = [
    (-1.9444, 30.1268), (-1.9551, 30.1077), (-1.9439, 30.1315),
    (-1.9485, 30.0838), (-1.9681, 30.0773), (-1.9701, 30.0871),
    (-1.9326, 30.0833), (-1.9660, 30.0564), (-1.9327, 30.0736),
    (-1.9439, 30.0551), (-1.9220, 30.0570), (-1.9376, 30.0524),
    (-1.9127, 30.0642),
]

BUS_STATIONS = [
    (-1.9259, 30.1359), (-1.9265, 30.1387), (-1.9553, 30.1190),
    (-1.9988, 30.0898), (-1.9494, 30.0925), (-1.9332, 30.0813),
    (-1.9439, 30.0713), (-1.9608, 30.0587), (-1.9496, 30.0559),
    (-1.9762, 30.2238),
]

MARKETS = [
    (-1.9702, 30.1821), (-1.9750, 30.2231), (-1.9684, 30.1822),
    (-1.9336, 30.1743), (-1.9453, 30.1264), (-1.9674, 30.1268),
    (-1.9595, 30.1101), (-1.9770, 30.1040), (-1.9676, 30.0736),
    (-1.9370, 30.0477),
]

# Approximate; used by the synthetic data generator only.
HOSPITALS = [
    (-1.9437, 30.0606), (-1.9441, 30.0937), (-1.9273, 30.1130),
    (-1.9655, 30.1340), (-1.9425, 30.0560), (-1.9990, 30.1880),
]

# Rough bounding box of the study area (south, west, north, east).
KIGALI_BOUNDS = (-2.02, 30.02, -1.90, 30.20)
