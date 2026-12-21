from __future__ import annotations

import numpy as np

from safezones_server.crash_times import (
    LIGHT_PERIODS,
    LIGHT_SHARES,
    WEEKDAY_SHARES,
    calibrate_logit,
)


def test_calibration_matches_shares_and_keeps_the_total():
    rng = np.random.default_rng(1)
    logits = rng.normal(0, 1, (5000, 3))
    period = rng.integers(0, 3, 5000)
    weekday = rng.integers(0, 7, 5000)

    def expected(z):
        p = np.exp(z - z.max(axis=1, keepdims=True))
        return p[:, 1] / p.sum(axis=1)

    calibrated = calibrate_logit(logits, 1, period, weekday)
    before, after = expected(logits), expected(calibrated)
    assert abs(after.sum() - before.sum()) / before.sum() < 0.02
    for index, name in enumerate(LIGHT_PERIODS):
        assert abs(after[period == index].sum() / after.sum() - LIGHT_SHARES[name]) < 0.01
    for day, share in enumerate(WEEKDAY_SHARES):
        assert abs(after[weekday == day].sum() / after.sum() - share / sum(WEEKDAY_SHARES)) < 0.01
