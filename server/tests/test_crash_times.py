from __future__ import annotations

import numpy as np
import pandas as pd

from safezones_server.crash_times import (
    LIGHT_PERIODS,
    LIGHT_SHARES,
    WEEKDAY_SHARES,
    calibrate_logit,
    light_period,
    sample_crash_hours,
)
from safezones_server.synthetic import make_synthetic_data


def test_every_hour_has_one_light_period():
    hours = np.arange(0, 24, 0.25)
    periods = light_period(hours)
    assert (periods >= 0).all()
    assert LIGHT_PERIODS[light_period(np.array([12.0]))[0]] == "day"
    assert LIGHT_PERIODS[light_period(np.array([6.0]))[0]] == "twilight"
    assert LIGHT_PERIODS[light_period(np.array([18.0]))[0]] == "twilight"
    assert LIGHT_PERIODS[light_period(np.array([23.0]))[0]] == "night"


def test_sampled_hours_follow_the_police_shares():
    hours = sample_crash_hours(np.random.default_rng(0), 20_000)
    shares = np.bincount(light_period(hours), minlength=3) / len(hours)
    for index, name in enumerate(LIGHT_PERIODS):
        assert abs(shares[index] - LIGHT_SHARES[name]) < 0.01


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


def test_synthetic_accidents_happen_when_police_crashes_do():
    df = make_synthetic_data()
    stamps = pd.to_datetime(df["timestamp"])
    accidents = (df["danger_tag"] == "accident").to_numpy()
    periods = light_period((stamps.dt.hour + stamps.dt.minute / 60).to_numpy())[accidents]
    for index, name in enumerate(LIGHT_PERIODS):
        assert abs((periods == index).mean() - LIGHT_SHARES[name]) < 0.05
