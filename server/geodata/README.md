# Map data

Files the prediction job reads, written by scripts and meant to be committed (both licences allow it with credit):

- `kigali_road_features.json`, from `python scripts/fetch_road_features.py`: speed cameras, junctions, pedestrian crossings, traffic signals, bars and nightclubs, banks and ATMs, schools, marketplaces and points along lit roads in Kigali, as `[latitude, longitude]` lists. Map data © OpenStreetMap contributors, available under the [Open Database License](https://www.openstreetmap.org/copyright).
- `kigali_grid_layers.json`, from `python scripts/fetch_grid_layers.py`: per grid cell, population (WorldPop 2020, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)) and elevation, slope and relative height (Copernicus DEM GLO-30, © DLR e.V. 2010-2014 and © Airbus Defence and Space GmbH 2014-2018, provided under COPERNICUS by the European Union and ESA).
