"""Which input groups earn their place: accuracy on the newest 20% of flags with and without each group,
with a paired-bootstrap 95% interval on the gain.

Run it on real flags only: on synthetic data every input the generator ignores looks useless.
"""

from __future__ import annotations

from typing import Dict, List

import numpy as np
import pandas as pd

from .classifier import DangerClassifier, training_frame
from .config import ServerConfig
from .features import INPUT_GROUPS, blank_inputs

# Below this many labelled flags the test set is too small for any verdict.
MIN_FLAGS = 300
TEST_SHARE = 0.2


def _available(X: pd.DataFrame, columns: List[str]) -> bool:
    for column in columns:
        values = X[column]
        if values.dtype == object:
            if (values != "unknown").any():
                return True
        elif values.notna().any() and values.nunique() > 1:
            return True
    return False


def _verdict(low: float, high: float) -> str:
    """Read the 95% interval of the gain: above zero helps, below zero hurts."""
    if low > 0:
        return "helps"
    if high < 0:
        return "hurts"
    return "no measurable help"


def measure_inputs(flags: pd.DataFrame, config: ServerConfig, resamples: int = 1000,
                   min_flags: int = MIN_FLAGS) -> pd.DataFrame:
    """One row per input group: accuracy with and without it, the gain, its interval and a verdict."""
    flags = flags.dropna(subset=["dangerTag"]).sort_values("createdAt").reset_index(drop=True)
    if len(flags) < min_flags:
        raise ValueError(f"Only {len(flags)} labelled flags; need at least {min_flags} to measure inputs.")
    X, y = training_frame(flags, config)
    cut = int(len(X) * (1 - TEST_SHARE))
    X_train, y_train, X_test, y_test = X.iloc[:cut], y.iloc[:cut], X.iloc[cut:], y.iloc[cut:].to_numpy()

    # One model kind for every comparison, chosen once on the training flags.
    kind = config.classifier_model
    if kind == "auto":
        kind = DangerClassifier("auto", config.seed).fit(X_train, y_train).kind
    full = DangerClassifier(kind, config.seed).fit(X_train, y_train)
    right_with = full.predict(X_test) == y_test

    rng = np.random.default_rng(config.seed)
    picks = rng.integers(0, len(y_test), size=(resamples, len(y_test)))
    rows: List[Dict[str, object]] = []
    for group, columns in INPUT_GROUPS.items():
        if group in config.disabled_inputs:
            rows.append({"group": group, "verdict": "switched off"})
            continue
        if not _available(X, columns):
            rows.append({"group": group, "verdict": "not available"})
            continue
        without = DangerClassifier(kind, config.seed).fit(blank_inputs(X_train, [group]), y_train)
        right_without = without.predict(blank_inputs(X_test, [group])) == y_test
        diff = right_with.astype(float) - right_without.astype(float)
        low, high = np.percentile(diff[picks].mean(axis=1), [2.5, 97.5])
        rows.append({"group": group, "with": right_with.mean(), "without": right_without.mean(),
                     "gain": diff.mean(), "low": low, "high": high, "verdict": _verdict(low, high)})
    table = pd.DataFrame(rows, columns=["group", "with", "without", "gain", "low", "high", "verdict"])
    table.attrs.update(model=kind, train_flags=cut, test_flags=len(y_test))
    return table


def describe(table: pd.DataFrame) -> str:
    def share(value) -> str:
        return "" if pd.isna(value) else f"{100 * value:.1f}%"

    def change(value) -> str:
        return "" if pd.isna(value) else f"{100 * value:+.1f}%"

    shown = table.copy()
    for column in ("with", "without"):
        shown[column] = shown[column].map(share)
    for column in ("gain", "low", "high"):
        shown[column] = shown[column].map(change)
    header = (f"Model: {table.attrs.get('model')}; trained on {table.attrs.get('train_flags')} flags, "
              f"tested on the newest {table.attrs.get('test_flags')}.\n")
    return header + shown.rename(columns={"low": "gain low", "high": "gain high"}).to_string(index=False)
