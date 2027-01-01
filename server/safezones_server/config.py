"""Settings for the prediction job. Only the Firebase project, the service-account key and the
OpenWeather key come from the environment (GitHub Actions secrets and variables); the rest are
the model's constants.
"""

from __future__ import annotations

import os
from dataclasses import dataclass, field

# Tags exactly as the app spells them (map_provider.dart, dangerTypes).
DANGER_TAGS = ("Theft", "Assault", "Accident", "Natural Hazard", "Other")

# How the app recognises a prediction (map_provider.dart: zone.userId == 'AI').
AI_USER_ID = "AI"
# Marks documents this server owns; only these are ever deleted or replaced.
MODEL_SOURCE = "model"
# Flags hidden when their account was deleted are deleted for good after this many days.
DELETED_ACCOUNT_DAYS = 30
# A map-made warning is hidden for everyone once this many different people report it.
REPORTS_TO_HIDE = 3

# Grid origin, as in the exploration notebook (get_grid_index / get_grid_center).
GRID_MIN_LAT = -1.98
GRID_MIN_LON = 30.04

TAG_METHODS = ("classifier", "zone_history")
# Classifier candidates, simplest first; "auto" picks one on a time-ordered validation split.
MODEL_KINDS = ("logistic_regression", "random_forest", "gradient_boosting")


@dataclass
class ServerConfig:
    firestore_project: str | None = None
    credentials_path: str | None = None
    # OpenWeather key for the forecast (forecast.py); without it the recent weather is used.
    openweather_api_key: str | None = field(default=None, repr=False)
    collection: str = "flaggedZones"
    tag_method: str = "classifier"
    classifier_model: str = "auto"
    # Grid cell size in degrees (0.005 deg is about 550 m in Kigali).
    grid_size: float = 0.005
    lookback_days: float = 30.0
    half_life_days: float = 7.0
    # Gaussian kernel width that spreads each flag over nearby cells.
    bandwidth_m: float = 250.0
    # Predictions expire N hours after the run (the app hides expired ones).
    # Run the job every 24 h; the extra hour covers a late run.
    prediction_lifetime_hours: float = 25.0
    # Upper bound on zones written per time-of-day window (caps Firestore writes).
    max_zones_per_window: int = 200
    # A cell needs at least N user flags in the look-back window to get predictions.
    min_flags: int = 2
    # A zone is written for a time window only if P(at least one flag) reaches this...
    min_confidence: float = 0.1
    # ...except the strongest N cells per window (with min_flags), which are always
    # written, with their real, possibly low, probability. Keeps a young app with few
    # flags from showing nothing at all; 0 turns it off.
    min_zones_per_window: int = 5
    # With fewer flags than this in the look-back window, the window doubles (and the
    # half-life with it) until it holds enough or reaches max_lookback_days.
    min_recent_flags: int = 30
    max_lookback_days: float = 365.0
    # How strongly a cell's time-of-day profile is pulled towards the city-wide one
    # (0 = use only the cell's own flags in that window).
    time_shrinkage: float = 1.0
    # The app's default alert radius (settings_provider.dart); used by the evaluation.
    alert_radius_m: float = 300.0
    # Each net vote (agree - disagree) on a published prediction changes its score by this fraction.
    vote_weight: float = 0.25
    # Below this many labelled flags the classifier is not trained (baseline is used).
    min_training_flags: int = 100
    timezone: str = "Africa/Kigali"
    seed: int = 42
    # Road features from OpenStreetMap (scripts/fetch_road_features.py); None means
    # geodata/kigali_road_features.json.
    road_features_path: str | None = None
    # Population and terrain per cell (scripts/fetch_grid_layers.py); None means
    # geodata/kigali_grid_layers.json.
    grid_layers_path: str | None = None
    # Input groups the classifier ignores (features.INPUT_GROUPS), for inputs that
    # did not earn their place on real flags (python -m safezones_server input-value).
    disabled_inputs: tuple[str, ...] = ()

    @classmethod
    def from_env(cls, **overrides) -> ServerConfig:
        """The three settings from the environment; overrides that are not None win (command-line flags)."""
        return cls(
            firestore_project=os.environ.get("FIRESTORE_PROJECT") or None,
            credentials_path=os.environ.get("GOOGLE_APPLICATION_CREDENTIALS") or None,
            openweather_api_key=os.environ.get("OPENWEATHER_API_KEY") or None,
            **{name: value for name, value in overrides.items() if value is not None},
        )
