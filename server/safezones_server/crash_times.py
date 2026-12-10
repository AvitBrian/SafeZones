"""When road crashes happen in Kigali, from police records.

Source: Kigali Traffic Police crash reports for 2013 (2,589 crashes), published by
Patel et al., "The epidemiology of road traffic injury hotspots in Kigali, Rwanda
from police data", BMC Public Health 16:697 (2016), dataset DOI
10.6084/m9.figshare.2058630. ``scripts/crash_time_shares.py`` recomputes the shares
below from that file.

The police record light conditions, not the hour. Kigali's sun rises and sets near 06:00 and 18:00 all
year, so dawn is taken as 05:30-06:30 and dusk 17:30-18:30, with every hour in a period equally likely.
These are shares of crashes, not risk per trip: more people travel in the day.
"""

from __future__ import annotations

from typing import Dict, List, Tuple

import numpy as np

# Share of crashes by light condition (2,580 records with a value).
LIGHT_SHARES: Dict[str, float] = {"day": 0.4915, "twilight": 0.1481, "night": 0.3605}

# Local hours of each light condition, as [start, end) intervals.
LIGHT_HOURS: Dict[str, List[Tuple[float, float]]] = {
    "day": [(6.5, 17.5)],
    "twilight": [(5.5, 6.5), (17.5, 18.5)],
    "night": [(18.5, 24.0), (0.0, 5.5)],
}

# Share of crashes by weekday, Monday first (2,577 records with a value).
WEEKDAY_SHARES: Tuple[float, ...] = (0.1591, 0.1506, 0.1366, 0.1374, 0.1529, 0.1362, 0.1273)

LIGHT_PERIODS: Tuple[str, ...] = tuple(LIGHT_SHARES)


def light_period(hour: np.ndarray) -> np.ndarray:
    """Index into ``LIGHT_PERIODS`` for each (fractional) local hour."""
    hour = np.mod(np.asarray(hour, dtype=float), 24.0)
    period = np.full(hour.shape, -1)
    for index, name in enumerate(LIGHT_PERIODS):
        for start, end in LIGHT_HOURS[name]:
            period[(hour >= start) & (hour < end)] = index
    return period


def sample_crash_hours(rng: np.random.Generator, n: int) -> np.ndarray:
    """Fractional local hours drawn with the police records' light-condition shares."""
    shares = np.array([LIGHT_SHARES[name] for name in LIGHT_PERIODS])
    periods = rng.choice(len(LIGHT_PERIODS), size=n, p=shares / shares.sum())
    hours = np.empty(n)
    for index, name in enumerate(LIGHT_PERIODS):
        rows = np.where(periods == index)[0]
        intervals = LIGHT_HOURS[name]
        lengths = np.array([end - start for start, end in intervals])
        pick = rng.choice(len(intervals), size=len(rows), p=lengths / lengths.sum())
        starts = np.array([start for start, _ in intervals])[pick]
        hours[rows] = starts + rng.uniform(0, 1, len(rows)) * lengths[pick]
    return hours


def calibrate_logit(logits: np.ndarray, column: int, period: np.ndarray, weekday: np.ndarray,
                    iterations: int = 50) -> np.ndarray:
    """Shift one class's logits so it splits across light periods and weekdays like the police records,
    keeping its expected total (iterative proportional fitting)."""
    logits = logits.astype(float).copy()
    targets = [(period, np.array([LIGHT_SHARES[name] for name in LIGHT_PERIODS])),
               (weekday, np.array(WEEKDAY_SHARES))]
    total = _expected(logits, column).sum()
    for _ in range(iterations):
        for groups, shares in targets:
            expected = _expected(logits, column)
            for index, share in enumerate(shares / shares.sum()):
                rows = groups == index
                current = expected[rows].sum()
                if current > 0:
                    logits[rows, column] += np.log(share * total / current)
    return logits


def _expected(logits: np.ndarray, column: int) -> np.ndarray:
    proba = np.exp(logits - logits.max(axis=1, keepdims=True))
    return proba[:, column] / proba.sum(axis=1)
