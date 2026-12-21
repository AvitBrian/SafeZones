# Model notes

## Prediction document

One document per cell and time window. A sample from `python -m safezones_server run --dry-run --from-csv data/synthetic_danger_data.csv --now 2025-04-01T00:00:00+02:00` (126 documents in that run):

```json
{
  "id": "ai_0_12_evening",
  "latitude": -1.9775,
  "longitude": 30.1025,
  "location": {"latitude": -1.9775, "longitude": 30.1025},
  "userId": "AI",
  "dangerTag": "Theft",
  "confidence": 0.76,
  "dangerLevel": 1.0,
  "radius": 393.0,
  "count": 250,
  "timeOfDay": "evening",
  "policeDistance": 1989.5,
  "hospitalDistance": 3627.6,
  "buildingDistance": 20.9,
  "upVotes": 0,
  "downVotes": 0,
  "voteIds": {},
  "source": "model",
  "modelVersion": "hotspot+classifier-0.1.0",
  "createdAt": "2025-03-31T22:00:00+00:00",
  "expiresAt": "2025-04-01T23:00:00+00:00",
  "method": "hotspot+classifier",
  "zoneProbability": 0.929,
  "tagProbability": 0.818,
  "windowStartHour": 17,
  "windowEndHour": 21,
  "gridId": "0_12"
}
```

In Firestore `location` is a GeoPoint (the app's nearby query filters on it) and `createdAt`/`expiresAt` are Timestamps. Distances and `radius` are metres; unknown distances are written as 0.0, as the app does. `count` is the number of user flags in the cell over the look-back window (30 days, or longer when the last 30 days hold fewer than 30 flags). `dangerLevel` is `count × 0.15` clamped to 0.1–1, like the app's own danger zones. `windowEndHour` is exclusive.

## Hotspot model

For each flag in the look-back window (30 days), weight = `0.5 ** (age_days / 7)`. The weight is spread over the cells within three bandwidths with a Gaussian kernel (250 m) whose shares sum to 1. Summed per cell and time window and divided by the effective number of days in the decayed window (`7 / ln 2 × (1 − 0.5 ** (30 / 7))`), this is the expected number of flags in one occurrence of that window.

A cell with few flags in one window is pulled towards its all-day total split by the city-wide time-of-day profile: `(own + β × all_day × city_share) / (1 + β)`, with β = `time_shrinkage` in `config.py` (1.0). β = 0 uses only the cell's own window; a very large β ignores time of day (the "all day" column in the results).

Votes on a published prediction scale its expected count by `clip(1 + 0.25 × (up − down), 0.25, 3)`. Users cannot vote on flags, only on predictions. The evaluation does not cover this feedback because the synthetic data has no votes on predictions.

## Classifier

Features per flag: log distances to police, hospital and buildings (as the app recorded them) and to markets and bus stations (from the app's place lists in `lib/utils/locations.dart`); hour, weekday, weekend, morning rush (6–9), evening rush (17–20) and late night (0–6) in Kigali time; public holidays and Umuganda (`calendar_rw.py`); time-of-day window; road type; weather (the flag's own; for a published zone, the OpenWeather forecast for each hour of its window, `forecast.py`); log distances to the nearest speed camera, junction, pedestrian crossing, traffic signal, bar or nightclub, bank or ATM, school, marketplace and lit road mapped in OpenStreetMap (`geodata/kigali_road_features.json`); the cell's log population, elevation, slope and height relative to the cells within about 2 km (`geodata/kigali_grid_layers.json`; Copernicus DEM is a surface model, so buildings and trees add to the heights); map values are missing, and imputed, without their files; urban/rural; and the zone's recency-weighted tag mix over the 30 days before the flag's day, so a flag never sees itself or other flags from its own day.

For a published zone, the context is the median of its recent flags, each hour of the window's next occurrence and the most common weather of the last 24 hours. The hourly class probabilities are averaged.

## Data quality

The app writes 5000 m for police, hospital and building distances when a lookup found nothing or had no API key, and 0.0 when it failed. Both are treated as missing: the police distance is then computed from the fixed police-station list, the others are imputed with the training median. The app does not store road type, so real flags have `roadType = "unknown"` until it does.

## Changes from the exploration notebook

- `infer_dangers` failed with "X has 23 features, but ColumnTransformer is expecting 12" and `predict_dangers_pipeline` with XGBoost rejecting the object columns `roadType`, `weather` and `grid_id`. One feature function (`features.prepare_data`) now serves training and prediction, and encoding happens inside the scikit-learn pipeline. XGBoost is not needed.
- `run_pipeline` stopped at a missing `import joblib`. Nothing is pickled now: the classifier is retrained at each run, which takes seconds.
- `get_grid_index` used `int()`, which truncates towards zero, so cells on both sides of the origin shared index 0, and three grid sizes were in use (0.01, 0.018, 0.02). It now uses `floor` and one configurable size.
- Distances were stored in km but `determine_urban_status` compared them with metre thresholds, so nearly every row was urban. Everything is in metres.
- `prepare_data` fitted KMeans clusters and label encoders on whatever data it got, including at prediction time. The cluster feature is dropped and encoders are fitted on training rows only.
- The location model predicted a cell from distances that are computed from the location itself, so its 70.2% accuracy mostly measured that link. The hotspot model replaces it.
- Random train/test splits are replaced by time splits, and both stages are compared with simple baselines.
- SMOTE is dropped: the classes are not badly imbalanced.
