"""Stage 1 (where): a time-aware hotspot model over a lat/lon grid (see docs/model.md).

Votes never scale a cell below a quarter, so a disputed zone fades instead of flickering on and off.
"""

from __future__ import annotations

import logging
import math
from dataclasses import replace
from typing import Dict, List, Optional, Tuple

import numpy as np
import pandas as pd

from .config import DANGER_TAGS, GRID_MIN_LAT, GRID_MIN_LON, ServerConfig
from .features import (
    DISTANCE_COLUMNS,
    HISTORY_COLUMNS,
    TIME_WINDOWS,
    add_time_features,
    fill_anchor_distances,
    get_grid_center,
    grid_ids,
    grid_indices,
    haversine_m,
    history_features,
    make_grid_id,
    tag_history,
)

WINDOWS = list(TIME_WINDOWS)

log = logging.getLogger(__name__)


def flag_weights(flags: pd.DataFrame, now: pd.Timestamp, half_life_days: float,
                 use_recency: bool = True) -> np.ndarray:
    """Recency weight of each flag: halves every ``half_life_days``."""
    if not use_recency:
        return np.ones(len(flags))
    age_days = (now - flags["createdAt"]).dt.total_seconds().to_numpy() / 86400.0
    return np.power(0.5, age_days / half_life_days)


def adapt_lookback(flags: pd.DataFrame, now: pd.Timestamp, config: ServerConfig) -> ServerConfig:
    """Double the look-back (and half-life) until it holds ``min_recent_flags``, so a young app with
    few flags still gets predictions."""
    age_days = (now - flags["createdAt"]).dt.total_seconds() / 86400.0

    def count(days: float) -> int:
        return int(((age_days > 0) & (age_days <= days)).sum())

    lookback = config.lookback_days
    while count(lookback) < config.min_recent_flags and lookback < config.max_lookback_days:
        lookback = min(lookback * 2, config.max_lookback_days)
    if lookback == config.lookback_days:
        return config
    half_life = config.half_life_days * lookback / config.lookback_days
    log.info("Only %d flags in the last %.0f days; looking back %.0f days (half-life %.0f days, %d flags)",
             count(config.lookback_days), config.lookback_days, lookback, half_life, count(lookback))
    return replace(config, lookback_days=lookback, half_life_days=half_life)


def effective_days(lookback_days: float, half_life_days: float, use_recency: bool = True) -> float:
    """Number of 'full-weight' days in the decayed look-back window."""
    if not use_recency:
        return lookback_days
    return half_life_days / math.log(2) * (1 - 0.5 ** (lookback_days / half_life_days))


def spread_over_cells(lat: np.ndarray, lon: np.ndarray, grid_size: float, bandwidth_m: float) -> pd.DataFrame:
    """One row per (point, cell): ``point`` index, ``grid_id`` and Gaussian ``share`` (summing to 1 per point)."""
    lat = np.asarray(lat, dtype=float)
    lon = np.asarray(lon, dtype=float)
    cell_m = grid_size * 111_195.0
    reach = int(min(3, max(1, math.ceil(3 * bandwidth_m / cell_m))))
    offsets = np.arange(-reach, reach + 1)
    dlat, dlon = np.meshgrid(offsets, offsets, indexing="ij")
    dlat, dlon = dlat.ravel(), dlon.ravel()

    lat_idx, lon_idx = grid_indices(lat, lon, grid_size)
    cell_lat_idx = lat_idx[:, None] + dlat[None, :]
    cell_lon_idx = lon_idx[:, None] + dlon[None, :]
    centre_lat = GRID_MIN_LAT + (cell_lat_idx + 0.5) * grid_size
    centre_lon = GRID_MIN_LON + (cell_lon_idx + 0.5) * grid_size
    dist = haversine_m(lat[:, None], lon[:, None], centre_lat, centre_lon)
    kernel = np.exp(-0.5 * (dist / bandwidth_m) ** 2)
    kernel /= kernel.sum(axis=1, keepdims=True)

    points = np.repeat(np.arange(len(lat)), len(dlat))
    ids = [make_grid_id(a, b) for a, b in zip(cell_lat_idx.ravel(), cell_lon_idx.ravel())]
    return pd.DataFrame({"point": points, "grid_id": ids, "share": kernel.ravel()})


def _mode(values: pd.Series, default: str = "unknown") -> str:
    values = values.dropna()
    values = values[values != "unknown"]
    return str(values.mode().iloc[0]) if len(values) else default


class HotspotPredictor:
    """Ranks grid cells by the expected number of user flags per time-of-day window."""

    def __init__(self, config: ServerConfig, time_aware: bool = True, use_recency: bool = True):
        self.config = config
        self.time_aware = time_aware
        self.use_recency = use_recency
        self.table: Optional[pd.DataFrame] = None
        self.now: Optional[pd.Timestamp] = None

    def fit(self, flags: pd.DataFrame, now: pd.Timestamp,
            feedback: Optional[Dict[Tuple[str, str], int]] = None) -> HotspotPredictor:
        """``feedback`` maps (grid_id, timeOfDay) to the net votes on the current prediction."""
        cfg = self.config
        self.now = now
        age_days = (now - flags["createdAt"]).dt.total_seconds() / 86400.0
        recent = flags.loc[(age_days > 0) & (age_days <= cfg.lookback_days)].reset_index(drop=True)
        if "timeOfDay" not in recent:
            recent = add_time_features(recent, cfg.timezone)
        self.recent = recent
        if recent.empty:
            self.table = pd.DataFrame(columns=["grid_id", "timeOfDay", "expected", "zoneProbability", "count",
                                               "countWindow"])
            return self

        weights = flag_weights(recent, now, cfg.half_life_days, self.use_recency)
        spread = spread_over_cells(recent["latitude"].to_numpy(), recent["longitude"].to_numpy(),
                                   cfg.grid_size, cfg.bandwidth_m)
        spread["mass"] = spread["share"] * weights[spread["point"].to_numpy()]
        spread["timeOfDay"] = recent["timeOfDay"].to_numpy()[spread["point"].to_numpy()]

        by_window = spread.pivot_table(index="grid_id", columns="timeOfDay", values="mass", aggfunc="sum",
                                       fill_value=0.0).reindex(columns=WINDOWS, fill_value=0.0)
        total = by_window.sum(axis=1)
        window_share = by_window.sum(axis=0) / max(total.sum(), 1e-12)
        days = effective_days(cfg.lookback_days, cfg.half_life_days, self.use_recency)
        prior = np.outer(total.to_numpy(), window_share.to_numpy())
        if self.time_aware:
            beta = cfg.time_shrinkage
            expected = (by_window.to_numpy() + beta * prior) / (1.0 + beta) / days
        else:
            expected = prior / days
        table = pd.DataFrame(expected, index=by_window.index, columns=WINDOWS)
        table = table.stack().rename("expected").reset_index()
        table.columns = ["grid_id", "timeOfDay", "expected"]
        if feedback:
            net = np.array([feedback.get((g, w), 0) for g, w in zip(table["grid_id"], table["timeOfDay"])], dtype=float)
            table["expected"] *= np.clip(1.0 + cfg.vote_weight * net, 0.25, 3.0)
        table["zoneProbability"] = 1.0 - np.exp(-table["expected"])

        recent_cells = grid_ids(recent["latitude"].to_numpy(), recent["longitude"].to_numpy(), cfg.grid_size)
        recent = recent.assign(grid_id=recent_cells)
        self.recent = recent
        counts = recent.groupby("grid_id").size().rename("count")
        window_counts = recent.groupby(["grid_id", "timeOfDay"]).size().rename("countWindow")
        table = table.join(counts, on="grid_id").join(window_counts, on=["grid_id", "timeOfDay"])
        table[["count", "countWindow"]] = table[["count", "countWindow"]].fillna(0).astype(int)
        self.table = table
        return self

    def ranking(self, window: str, min_flags: Optional[int] = None) -> pd.DataFrame:
        """Cells for one time window, best first, that have at least ``min_flags`` flags."""
        min_flags = self.config.min_flags if min_flags is None else min_flags
        table = self.table
        rows = table[(table["timeOfDay"] == window) & (table["count"] >= min_flags)]
        return rows.sort_values(["expected", "grid_id"], ascending=[False, True]).reset_index(drop=True)

    def zones(self) -> pd.DataFrame:
        """Per window: cells reaching ``min_confidence``, plus the strongest ``min_zones_per_window`` anyway."""
        cfg = self.config
        parts = []
        for window in WINDOWS:
            rows = self.ranking(window)  # best first, index 0, 1, 2, ...
            keep = (rows["zoneProbability"] >= cfg.min_confidence) | (rows.index < cfg.min_zones_per_window)
            rows = rows[keep].head(cfg.max_zones_per_window)
            parts.append(rows)
        zones = pd.concat(parts, ignore_index=True) if parts else pd.DataFrame()
        if zones.empty:
            return zones
        return zones.merge(self.zone_context(zones["grid_id"].unique()), on="grid_id", how="left")

    def zone_context(self, cells) -> pd.DataFrame:
        """Per-cell context: centre, median distances, road type and recent tag history."""
        cfg = self.config
        recent = fill_anchor_distances(self.recent)
        rows: List[Dict[str, object]] = []
        for grid_id in cells:
            inside = recent[recent["grid_id"] == grid_id]
            lat, lon = get_grid_center(grid_id, cfg.grid_size)
            row: Dict[str, object] = {"grid_id": grid_id, "latitude": lat, "longitude": lon}
            for column in DISTANCE_COLUMNS:
                value = inside[column].median() if len(inside) else np.nan
                row[column] = float(value) if pd.notna(value) else np.nan
            row["roadType"] = _mode(inside["roadType"]) if len(inside) else "unknown"
            mass, shares = tag_history(inside["createdAt"], inside["dangerTag"], self.now,
                                       cfg.lookback_days, cfg.half_life_days)
            row.update(history_features(mass, shares))
            # On a tie, max() keeps the tag listed first in DANGER_TAGS.
            row["historyTag"] = max(DANGER_TAGS, key=lambda tag: shares.get(tag, 0.0))
            rows.append(row)
        return pd.DataFrame(rows, columns=["grid_id", "latitude", "longitude"] + DISTANCE_COLUMNS
                            + ["roadType"] + HISTORY_COLUMNS + ["historyTag"])
