"""The two-stage prediction: where (hotspot zones), then what (danger type per zone)."""

from __future__ import annotations

import logging
from dataclasses import dataclass
from typing import Dict, Optional, Tuple

import numpy as np
import pandas as pd

from .classifier import DangerClassifier, train_danger_model
from .config import DANGER_TAGS, ServerConfig
from .features import TIME_WINDOWS, add_time_features, blank_inputs, history_column, prepare_data
from .forecast import Forecast
from .grid_layers import load_grid_layers
from .hotspot import HotspotPredictor, adapt_lookback
from .road_features import load_road_places

log = logging.getLogger(__name__)


@dataclass
class Prediction:
    zones: pd.DataFrame
    method: str


def window_contexts(window: str, now: pd.Timestamp, timezone: str) -> pd.DatetimeIndex:
    """The next occurrence (from the current hour on) of each hour in a time window, as UTC times."""
    local_now = now.tz_convert(timezone).floor("h")
    stamps = [local_now + pd.Timedelta(hours=(hour - local_now.hour) % 24) for hour in TIME_WINDOWS[window]]
    return pd.DatetimeIndex(stamps).tz_convert("UTC")


def recent_weather(flags: pd.DataFrame, now: pd.Timestamp, hours: float = 24.0) -> str:
    """Most common weather among flags of the last ``hours`` hours ("unknown" if none)."""
    age = (now - flags["createdAt"]).dt.total_seconds() / 3600.0
    values = flags.loc[(age > 0) & (age <= hours), "weather"]
    values = values[values != "unknown"]
    return str(values.mode().iloc[0]) if len(values) else "unknown"


def infer_dangers(zones: pd.DataFrame, classifier: DangerClassifier, weather: str, now: pd.Timestamp,
                  config: ServerConfig, forecast: Optional[Forecast] = None) -> pd.DataFrame:
    """Score each zone once per hour of its window's next occurrence, with that hour's forecast (or
    ``weather``), and average the hourly probabilities."""
    rows = []
    for position, zone in zones.reset_index(drop=True).iterrows():
        for stamp in window_contexts(zone["timeOfDay"], now, config.timezone):
            row = zone.to_dict()
            hourly = (forecast.at(stamp) if forecast is not None else None) or weather
            row.update({"createdAt": stamp, "weather": hourly, "zone": position})
            rows.append(row)
    contexts = pd.DataFrame(rows).drop(columns=["timeOfDay"])
    contexts = add_time_features(contexts, config.timezone)
    X, _ = prepare_data(contexts, config.timezone, load_road_places(config.road_features_path),
                        load_grid_layers(config.grid_layers_path))
    X = blank_inputs(X, config.disabled_inputs)
    proba = classifier.predict_proba(X)
    proba["zone"] = contexts["zone"].to_numpy()
    mean = proba.groupby("zone")[list(DANGER_TAGS)].mean()
    zones = zones.reset_index(drop=True).copy()
    zones["dangerTag"] = mean.columns.to_numpy()[mean.to_numpy().argmax(axis=1)]
    zones["tagProbability"] = mean.to_numpy().max(axis=1)
    return zones


def predict_dangers_pipeline(flags: pd.DataFrame, now: pd.Timestamp, config: ServerConfig,
                             feedback: Optional[Dict[Tuple[str, str], int]] = None,
                             forecast: Optional[Forecast] = None) -> Prediction:
    """``confidence`` = zoneProbability x tagProbability, treating the two stages as independent."""
    config = adapt_lookback(flags, now, config)
    zones = HotspotPredictor(config).fit(flags, now, feedback).zones()
    method = "hotspot+zone_history"
    if zones.empty:
        log.warning("No grid cell has %d or more flags in the last %.0f days; nothing to predict",
                    config.min_flags, config.lookback_days)
        return Prediction(zones.assign(dangerTag=[], tagProbability=[], confidence=[]), method)

    classifier = None
    if config.tag_method == "classifier":
        classifier = train_danger_model(flags[flags["createdAt"] <= now], config)
    if classifier is not None:
        zones = infer_dangers(zones, classifier, recent_weather(flags, now), now, config, forecast)
        method = "hotspot+classifier"
    else:
        if config.tag_method == "classifier":
            log.warning("Classifier unavailable; falling back to each zone's most common recent tag")
        zones = zones.copy()
        zones["dangerTag"] = zones["historyTag"]
        zones["tagProbability"] = [row[history_column(row["historyTag"])] for _, row in zones.iterrows()]
    zones["confidence"] = np.clip(zones["zoneProbability"] * zones["tagProbability"], 0.0, 1.0)
    return Prediction(zones, method)


def split_counts(zones: pd.DataFrame) -> Tuple[int, ...]:
    """Number of zones per time window, in window order (for logging)."""
    return tuple(int((zones["timeOfDay"] == w).sum()) for w in TIME_WINDOWS)
