"""Time-based evaluation of both stages against simple baselines.

Stage 1 is replayed once per local midnight, each method seeing only earlier flags and scored on the next
24 hours. A flag is "warned" if a zone for its time of day lies within zone radius + alert radius (the
app's rule in ``_checkProximityToDangerZones``) and a "hit" if it falls in a predicted cell. Stage 2 is
trained before the test period and scored on every flag inside it.
"""

from __future__ import annotations

import logging
from typing import Dict, List, Optional, Sequence, Tuple

import numpy as np
import pandas as pd
from sklearn.metrics import accuracy_score, confusion_matrix, f1_score, precision_recall_fscore_support

from .classifier import DangerClassifier, training_frame
from .config import DANGER_TAGS, ServerConfig
from .features import (
    HISTORY_COLUMNS,
    TIME_WINDOWS,
    add_time_features,
    cell_radius_m,
    get_grid_center,
    grid_ids,
    haversine_m,
)
from .hotspot import HotspotPredictor
from .pipeline import infer_dangers, recent_weather

log = logging.getLogger(__name__)

WINDOWS = list(TIME_WINDOWS)
METHODS = ("hotspot", "hotspot_all_day", "frequency", "uniform")
METHOD_LABELS = {
    "hotspot": "Hotspot, time-aware (deployed)",
    "hotspot_all_day": "Hotspot, ignoring time of day",
    "frequency": "All-time flag count per cell",
    "uniform": "Random cells (uniform)",
}


def frequency_ranking(history: pd.DataFrame, grid_size: float) -> pd.DataFrame:
    """Baseline: cells ranked by their all-time number of flags (no recency or time of day)."""
    cells = pd.Series(grid_ids(history["latitude"].to_numpy(), history["longitude"].to_numpy(), grid_size))
    counts = cells.value_counts().rename_axis("grid_id").reset_index(name="expected")
    return counts.sort_values(["expected", "grid_id"], ascending=[False, True]).reset_index(drop=True)


def _centres(cells: Sequence[str], grid_size: float) -> np.ndarray:
    return np.array([get_grid_center(c, grid_size) for c in cells], dtype=float).reshape(-1, 2)


def _warned(test: pd.DataFrame, centres: np.ndarray, reach_m: float) -> np.ndarray:
    """Whether each test flag lies within ``reach_m`` of any zone centre."""
    if len(centres) == 0 or len(test) == 0:
        return np.zeros(len(test), dtype=bool)
    d = haversine_m(test["latitude"].to_numpy()[:, None], test["longitude"].to_numpy()[:, None],
                    centres[None, :, 0], centres[None, :, 1])
    return (d <= reach_m).any(axis=1)


def _bootstrap_ci(numerators: np.ndarray, denominators: np.ndarray, rng: np.random.Generator,
                  reps: int = 1000) -> List[float]:
    """95% interval of sum(num)/sum(den) when whole days are resampled."""
    if len(numerators) == 0 or denominators.sum() == 0:
        return [float("nan"), float("nan")]
    idx = rng.integers(0, len(numerators), size=(reps, len(numerators)))
    ratios = numerators[idx].sum(axis=1) / np.maximum(denominators[idx].sum(axis=1), 1)
    return [float(np.quantile(ratios, 0.025)), float(np.quantile(ratios, 0.975))]


def backtest_where(flags: pd.DataFrame, config: ServerConfig, test_start: pd.Timestamp, test_end: pd.Timestamp,
                   n_values: Sequence[int] = (5, 10, 20, 40), classifier: Optional[DangerClassifier] = None,
                   uniform_draws: int = 20) -> Dict[str, object]:
    """Rates per method and top-N, plus the deployed thresholds, calibration and (with a classifier)
    how often the nearest deployed zone's tag matched the flag's."""
    rng = np.random.default_rng(config.seed)
    reach = cell_radius_m(config.grid_size) + config.alert_radius_m
    flags = add_time_features(flags, config.timezone)
    days = pd.date_range(test_start, test_end, freq="D", inclusive="left")
    per_day: List[Dict[str, float]] = []
    calibration: List[Dict[str, float]] = []
    zone_tag_rows: List[Dict[str, object]] = []
    confidences: List[float] = []

    for origin in days:
        history = flags[flags["createdAt"] < origin]
        test = flags[(flags["createdAt"] >= origin) & (flags["createdAt"] < origin + pd.Timedelta(days=1))]
        if test.empty:
            continue
        test = test.assign(grid_id=grid_ids(test["latitude"].to_numpy(), test["longitude"].to_numpy(),
                                            config.grid_size))
        timed = HotspotPredictor(config).fit(history, origin)
        all_day = HotspotPredictor(config, time_aware=False).fit(history, origin)
        frequency = frequency_ranking(history, config.grid_size)
        candidates = frequency["grid_id"].to_numpy()
        row: Dict[str, float] = {"day": str(origin.date()), "flags": float(len(test))}

        for window in WINDOWS:
            in_window = test[test["timeOfDay"] == window]
            if in_window.empty:
                continue
            rankings = {
                "hotspot": timed.ranking(window, min_flags=1)["grid_id"].to_numpy(),
                "hotspot_all_day": all_day.ranking(window, min_flags=1)["grid_id"].to_numpy(),
                "frequency": candidates,
            }
            for n in n_values:
                for method, ranked in rankings.items():
                    top = ranked[:n]
                    warned = _warned(in_window, _centres(top, config.grid_size), reach)
                    row[f"warned_{method}_{n}"] = row.get(f"warned_{method}_{n}", 0.0) + warned.sum()
                    row[f"hit_{method}_{n}"] = row.get(f"hit_{method}_{n}", 0.0) + in_window["grid_id"].isin(top).sum()
                warned_sum, hit_sum = 0.0, 0.0
                for _ in range(uniform_draws):
                    top = rng.choice(candidates, size=min(n, len(candidates)), replace=False)
                    warned_sum += _warned(in_window, _centres(top, config.grid_size), reach).sum()
                    hit_sum += in_window["grid_id"].isin(top).sum()
                row[f"warned_uniform_{n}"] = row.get(f"warned_uniform_{n}", 0.0) + warned_sum / uniform_draws
                row[f"hit_uniform_{n}"] = row.get(f"hit_uniform_{n}", 0.0) + hit_sum / uniform_draws

        # The deployed operating point: thresholds instead of a fixed N.
        zones = timed.zones()
        row["deployed_zones"] = float(len(zones))
        if not zones.empty:
            if classifier is not None:
                zones = infer_dangers(zones, classifier, recent_weather(history, origin), origin, config)
                confidences.extend((zones["zoneProbability"] * zones["tagProbability"]).tolist())
            warned_total = 0
            for window in WINDOWS:
                in_window = test[test["timeOfDay"] == window]
                window_zones = zones[zones["timeOfDay"] == window]
                if in_window.empty:
                    continue
                centres = window_zones[["latitude", "longitude"]].to_numpy(dtype=float)
                warned = _warned(in_window, centres, reach)
                warned_total += warned.sum()
                if len(window_zones) and warned.any():
                    hits = in_window[warned]
                    d = haversine_m(hits["latitude"].to_numpy()[:, None], hits["longitude"].to_numpy()[:, None],
                                    centres[None, :, 0], centres[None, :, 1])
                    nearest = window_zones.iloc[d.argmin(axis=1)]
                    for true_tag, (_, zone) in zip(hits["dangerTag"], nearest.iterrows()):
                        zone_tag_rows.append({"true": true_tag, "zone_history": zone["historyTag"],
                                              "classifier": zone.get("dangerTag", zone["historyTag"])})
                # Calibration: did the zone's cell get at least one flag in this window?
                observed = set(in_window["grid_id"])
                for _, zone in window_zones.iterrows():
                    calibration.append({"p": float(zone["zoneProbability"]), "y": float(zone["grid_id"] in observed)})
            row["deployed_warned"] = float(warned_total)
        else:
            row["deployed_warned"] = 0.0
        per_day.append(row)
        log.info("Backtest %s: %d test flags, %d deployed zones", origin.date(), len(test), len(zones))

    table = pd.DataFrame(per_day).fillna(0.0)
    total = table["flags"].to_numpy()
    results: Dict[str, object] = {"days": len(table), "test_flags": int(total.sum()), "reach_m": round(reach, 1)}
    for metric in ("warned", "hit"):
        block = {}
        for method in METHODS:
            block[method] = {}
            for n in n_values:
                num = table[f"{metric}_{method}_{n}"].to_numpy()
                block[method][str(n)] = {"rate": float(num.sum() / total.sum()),
                                         "ci95": _bootstrap_ci(num, total, rng)}
        results[metric] = block
    deployed_num = table["deployed_warned"].to_numpy()
    results["deployed"] = {
        "warned_rate": float(deployed_num.sum() / total.sum()),
        "warned_ci95": _bootstrap_ci(deployed_num, total, rng),
        "zones_per_run": float(table["deployed_zones"].mean()),
        "zones_per_window": float(table["deployed_zones"].mean() / len(WINDOWS)),
    }
    if confidences:
        conf = np.array(confidences)
        results["deployed"]["confidence_median"] = float(np.median(conf))
        results["deployed"]["confidence_at_least_0_5_share"] = float((conf >= 0.5).mean())
    results["calibration"] = calibration_table(pd.DataFrame(calibration))
    if zone_tag_rows:
        zt = pd.DataFrame(zone_tag_rows)
        results["deployed_zone_tag_accuracy"] = {
            "flags": int(len(zt)),
            "classifier": float((zt["classifier"] == zt["true"]).mean()),
            "zone_history": float((zt["zone_history"] == zt["true"]).mean()),
        }
    return results


def calibration_table(calibration: pd.DataFrame, bins: Sequence[float] = (0.0, 0.2, 0.4, 0.6, 0.8, 1.0)) -> List[Dict]:
    """Mean predicted zone probability vs observed share of zones that got a flag, per bin."""
    if calibration.empty:
        return []
    calibration = calibration.assign(bin=pd.cut(calibration["p"], bins=list(bins), include_lowest=True))
    rows = []
    for interval, group in calibration.groupby("bin", observed=True):
        rows.append({"bin": f"{max(interval.left, 0.0):.1f}-{interval.right:.1f}", "zones": int(len(group)),
                     "predicted": float(group["p"].mean()), "observed": float(group["y"].mean())})
    return rows


def _tag_report(y_true: pd.Series, y_pred: np.ndarray) -> Dict[str, object]:
    labels = list(DANGER_TAGS)
    precision, recall, f1, support = precision_recall_fscore_support(y_true, y_pred, labels=labels, zero_division=0)
    return {
        "accuracy": float(accuracy_score(y_true, y_pred)),
        "macro_f1": float(f1_score(y_true, y_pred, labels=labels, average="macro", zero_division=0)),
        "per_class": {tag: {"precision": float(p), "recall": float(r), "f1": float(f), "support": int(s)}
                      for tag, p, r, f, s in zip(labels, precision, recall, f1, support)},
        "confusion_matrix": confusion_matrix(y_true, y_pred, labels=labels).tolist(),
    }


def evaluate_what(flags: pd.DataFrame, config: ServerConfig, test_start: pd.Timestamp,
                  test_end: pd.Timestamp) -> Tuple[Dict[str, object], DangerClassifier]:
    """Train the classifier before ``test_start``; score it and both baselines on the test period."""
    flags = flags.sort_values("createdAt").reset_index(drop=True)
    X, y = training_frame(flags, config)
    created = flags["createdAt"]
    train = (created < test_start).to_numpy()
    test = ((created >= test_start) & (created < test_end)).to_numpy()

    classifier = DangerClassifier(kind=config.classifier_model, seed=config.seed).fit(X[train], y[train])
    overall = y[train].value_counts().idxmax()

    history_shares = X.loc[test, HISTORY_COLUMNS[1:]].to_numpy()
    has_history = X.loc[test, "hist_mass"].to_numpy() > 0
    zone_tag = np.array(DANGER_TAGS, dtype=object)[history_shares.argmax(axis=1)]
    zone_tag = np.where(has_history, zone_tag, overall)

    y_test = y[test]
    return {
        "train_flags": int(train.sum()),
        "test_flags": int(test.sum()),
        "model": classifier.kind,
        "validation": classifier.validation,
        "zones_with_history": float(has_history.mean()),
        "classifier": _tag_report(y_test, classifier.predict(X[test])),
        "zone_history": _tag_report(y_test, zone_tag),
        "most_common_overall": dict(_tag_report(y_test, np.full(len(y_test), overall, dtype=object)), tag=overall),
    }, classifier
