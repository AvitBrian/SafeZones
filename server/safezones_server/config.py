"""Settings for the prediction job, read from environment variables; every one has a default.

Firestore needs ``GOOGLE_APPLICATION_CREDENTIALS`` or Application Default Credentials (Cloud Run).
"""

from __future__ import annotations

import os
from dataclasses import dataclass, field, fields
from typing import Mapping, Optional, Tuple

# Tags exactly as the app spells them (map_provider.dart, dangerTypes).
DANGER_TAGS = ("Theft", "Assault", "Accident", "Natural Hazard", "Other")

# How the app recognises a prediction (map_provider.dart: zone.userId == 'AI').
AI_USER_ID = "AI"
# Marks documents this server owns; only these are ever deleted or replaced.
MODEL_SOURCE = "model"

# Grid origin, as in the exploration notebook (get_grid_index / get_grid_center).
GRID_MIN_LAT = -1.98
GRID_MIN_LON = 30.04

TAG_METHODS = ("classifier", "zone_history")
# Classifier candidates, simplest first; "auto" picks one on a time-ordered validation split.
MODEL_KINDS = ("logistic_regression", "random_forest", "gradient_boosting")


def names_list(raw: str) -> Tuple[str, ...]:
    """Comma-separated names, e.g. "calendar, terrain"."""
    return tuple(name.strip() for name in raw.split(",") if name.strip())


_ENV = {
    "FIRESTORE_PROJECT": ("firestore_project", str),
    "GOOGLE_APPLICATION_CREDENTIALS": ("credentials_path", str),
    "OPENWEATHER_API_KEY": ("openweather_api_key", str),
    "SAFEZONES_COLLECTION": ("collection", str),
    "SAFEZONES_TAG_METHOD": ("tag_method", str),
    "SAFEZONES_CLASSIFIER_MODEL": ("classifier_model", str),
    "SAFEZONES_GRID_SIZE": ("grid_size", float),
    "SAFEZONES_LOOKBACK_DAYS": ("lookback_days", float),
    "SAFEZONES_HALF_LIFE_DAYS": ("half_life_days", float),
    "SAFEZONES_BANDWIDTH_M": ("bandwidth_m", float),
    "SAFEZONES_PREDICTION_LIFETIME_HOURS": ("prediction_lifetime_hours", float),
    "SAFEZONES_MAX_ZONES_PER_WINDOW": ("max_zones_per_window", int),
    "SAFEZONES_MIN_FLAGS": ("min_flags", int),
    "SAFEZONES_MIN_CONFIDENCE": ("min_confidence", float),
    "SAFEZONES_TIME_SHRINKAGE": ("time_shrinkage", float),
    "SAFEZONES_ALERT_RADIUS_M": ("alert_radius_m", float),
    "SAFEZONES_VOTE_WEIGHT": ("vote_weight", float),
    "SAFEZONES_MIN_TRAINING_FLAGS": ("min_training_flags", int),
    "SAFEZONES_TIMEZONE": ("timezone", str),
    "SAFEZONES_SEED": ("seed", int),
    "SAFEZONES_MIN_RECENT_FLAGS": ("min_recent_flags", int),
    "SAFEZONES_MAX_LOOKBACK_DAYS": ("max_lookback_days", float),
    "SAFEZONES_MIN_ZONES_PER_WINDOW": ("min_zones_per_window", int),
    "SAFEZONES_ROAD_FEATURES": ("road_features_path", str),
    "SAFEZONES_GRID_LAYERS": ("grid_layers_path", str),
    "SAFEZONES_DISABLED_INPUTS": ("disabled_inputs", names_list),
}


@dataclass
class ServerConfig:
    firestore_project: Optional[str] = None
    credentials_path: Optional[str] = None
    # OpenWeather key for the forecast (forecast.py); without it the recent weather is used.
    openweather_api_key: Optional[str] = field(default=None, repr=False)
    collection: str = "flaggedZones"
    # Stage 2 (what): "classifier" or the "zone_history" baseline.
    tag_method: str = "classifier"
    classifier_model: str = "auto"
    # Grid cell size in degrees (0.005 deg is about 550 m in Kigali).
    grid_size: float = 0.005
    # Only flags from the last N days feed the hotspot model.
    lookback_days: float = 30.0
    # A flag's weight halves every N days.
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
    road_features_path: Optional[str] = None
    # Population and terrain per cell (scripts/fetch_grid_layers.py); None means
    # geodata/kigali_grid_layers.json.
    grid_layers_path: Optional[str] = None
    # Input groups the classifier ignores (features.INPUT_GROUPS), for inputs that
    # did not earn their place on real flags (python -m safezones_server input-value).
    disabled_inputs: Tuple[str, ...] = ()

    def __post_init__(self) -> None:
        if self.tag_method not in TAG_METHODS:
            raise ValueError(f"tag_method must be one of {TAG_METHODS}, got {self.tag_method!r}")
        if self.classifier_model not in ("auto",) + MODEL_KINDS:
            raise ValueError(f"classifier_model must be 'auto' or one of {MODEL_KINDS}")
        for name in ("grid_size", "lookback_days", "half_life_days", "bandwidth_m", "prediction_lifetime_hours"):
            if getattr(self, name) <= 0:
                raise ValueError(f"{name} must be positive")
        if self.max_zones_per_window < 1 or self.min_flags < 1:
            raise ValueError("max_zones_per_window and min_flags must be at least 1")
        if not 0 <= self.min_confidence < 1:
            raise ValueError("min_confidence must be in [0, 1)")
        if self.time_shrinkage < 0:
            raise ValueError("time_shrinkage must not be negative")
        if self.max_lookback_days < self.lookback_days:
            raise ValueError("max_lookback_days must be at least lookback_days")
        if self.min_zones_per_window < 0 or self.min_recent_flags < 0:
            raise ValueError("min_zones_per_window and min_recent_flags must not be negative")
        from .features import INPUT_GROUPS  # here, to avoid an import cycle

        unknown = set(self.disabled_inputs) - set(INPUT_GROUPS)
        if unknown:
            raise ValueError(f"Unknown input groups {sorted(unknown)}; choose from {sorted(INPUT_GROUPS)}")

    @classmethod
    def from_env(cls, env: Optional[Mapping[str, str]] = None, **overrides) -> ServerConfig:
        """Keyword overrides win over the environment."""
        env = os.environ if env is None else env
        values = {}
        for key, (name, cast) in _ENV.items():
            raw = env.get(key)
            if raw is None or raw == "":
                continue
            try:
                values[name] = cast(raw)
            except ValueError as exc:
                raise ValueError(f"{key}={raw!r} is not a valid {cast.__name__}") from exc
        if "firestore_project" not in values and env.get("GOOGLE_CLOUD_PROJECT"):
            values["firestore_project"] = env["GOOGLE_CLOUD_PROJECT"]
        known = {f.name for f in fields(cls)}
        values.update({k: v for k, v in overrides.items() if k in known and v is not None})
        return cls(**values)
