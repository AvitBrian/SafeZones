"""Seeded generator of synthetic danger flags over Kigali. None of this is real incident data.

Writes the 11 columns of the notebook's ``synthetic_danger_data.csv`` (km, lower-case ``danger_tag``, naive
local ``timestamp``) plus ``hospitalDistance``, ``userId`` and ``synthetic_source``. The structure in
``SOURCES`` and ``tag_logits`` was chosen by hand so the evaluation can tell methods apart; the emerging
and fading hotspots test recency, and accidents follow the 2013 police crash records (``crash_times.py``).
The app's sentinel distances (``SENTINELS``) are injected after the tags are drawn, so they carry no signal.
"""

from __future__ import annotations

import hashlib
import math
from collections.abc import Sequence
from dataclasses import dataclass, field

import numpy as np
import pandas as pd

from .crash_times import WEEKDAY_SHARES, calibrate_logit, light_period, sample_crash_hours
from .features import distance_to_nearest
from .locations import BUS_STATIONS, HOSPITALS, KIGALI_BOUNDS, MARKETS, POLICE_STATIONS

OUTPUT_COLUMNS = [
    "latitude", "longitude", "policeDistance", "buildingDistance", "marketDistance", "busStationDistance",
    "roadType", "timestamp", "weather", "danger_tag", "confidence",
    "hospitalDistance", "userId", "synthetic_source",
]
TAGS = ["theft", "assault", "accident", "natural hazard", "other"]
WEATHER = {"clear sky": 0.28, "few clouds": 0.2, "scattered clouds": 0.14, "light rain": 0.16,
           "moderate rain": 0.11, "heavy intensity rain": 0.05, "fog": 0.06}
HEAVY_RAIN = {"moderate rain", "heavy intensity rain"}
BAD_WEATHER = {"moderate rain", "heavy intensity rain", "fog"}
MAJOR_ROADS = {"primary", "trunk", "secondary"}


@dataclass
class Source:
    name: str
    share: float
    centre: tuple[float, float] | None  # None = whole city
    sigma_m: float
    hours: Sequence[tuple[float, float, float]]  # (peak hour, spread, weight)
    roads: dict[str, float]
    building_m: float
    weekend: float = 1.0
    active: tuple[int, int] = (0, 10_000)
    weather_boost: dict[str, float] = field(default_factory=dict)
    line_to: tuple[float, float] | None = None
    # Hours from the police crash records instead of ``hours``.
    crash_times: bool = False
    # Relative activity Monday..Sunday; replaces ``weekend`` when set.
    weekday_weights: Sequence[float] | None = None


SOURCES: list[Source] = [
    Source("market", 0.14, MARKETS[4], 180, [(11, 2.5, 0.5), (18, 1.5, 0.5)],
           {"residential": 0.5, "service": 0.3, "tertiary": 0.2}, 15, weekend=1.2),
    Source("bus_park", 0.12, BUS_STATIONS[6], 200, [(7.5, 1.2, 0.45), (18, 1.5, 0.45), (13, 3, 0.1)],
           {"secondary": 0.4, "primary": 0.3, "service": 0.3}, 25, weekend=0.7),
    Source("nightlife", 0.10, (-1.9560, 30.0990), 150, [(23.5, 2.0, 1.0)],
           {"residential": 0.6, "tertiary": 0.4}, 15, weekend=2.5),
    Source("main_road", 0.10, (-1.9700, 30.1000), 60, [], {"primary": 0.6, "trunk": 0.4}, 60,
           line_to=(-1.9600, 30.1300), weather_boost={"moderate rain": 3, "heavy intensity rain": 3, "fog": 3},
           crash_times=True, weekday_weights=WEEKDAY_SHARES),
    Source("hillside", 0.06, (-1.9900, 30.0600), 250, [(14, 5, 1.0)],
           {"track": 0.6, "path": 0.3, "residential": 0.1}, 180,
           weather_boost={"clear sky": 0.05, "few clouds": 0.05, "scattered clouds": 0.1, "fog": 0.3,
                          "light rain": 2, "moderate rain": 4, "heavy intensity rain": 6}),
    Source("emerging", 0.06, MARKETS[7], 170, [(19, 2.0, 0.7), (12, 3, 0.3)],
           {"residential": 0.5, "service": 0.3, "tertiary": 0.2}, 20, active=(62, 90)),
    Source("fading", 0.06, BUS_STATIONS[2], 200, [(8, 1.5, 0.5), (17.5, 1.5, 0.5)],
           {"secondary": 0.4, "primary": 0.3, "service": 0.3}, 25, active=(0, 40)),
    Source("background", 0.0, None, 0, [(13, 5, 0.8), (22, 3, 0.2)],
           {"residential": 0.35, "tertiary": 0.2, "service": 0.15, "secondary": 0.1, "primary": 0.1,
            "track": 0.07, "path": 0.03}, 45),
]
# column -> [(share of rows, value in km)]
SENTINELS = {"policeDistance": [(0.04, 5.0), (0.02, 0.0)], "hospitalDistance": [(0.04, 5.0), (0.02, 0.0)],
             "buildingDistance": [(0.03, 5.0)]}


def tag_logits(near_hub: np.ndarray, rush: np.ndarray, building_m: np.ndarray, late_night: np.ndarray,
               weekend_night: np.ndarray, police_m: np.ndarray, major_road: np.ndarray, bad_weather: np.ndarray,
               heavy_rain: np.ndarray, rough_road: np.ndarray) -> np.ndarray:
    """Context scores for (theft, assault, accident, natural hazard, other)."""
    theft = 0.3 + 1.5 * near_hub + 1.0 * near_hub * rush + 0.8 * (building_m < 40)
    assault = 0.0 + 2.2 * late_night + 0.6 * weekend_night + 0.5 * (police_m > 1500)
    accident = -0.2 + 1.6 * major_road + 1.2 * major_road * bad_weather + 0.6 * rush
    hazard = -1.5 + 2.5 * heavy_rain + 1.2 * rough_road + 0.8 * (building_m > 150)
    other = np.full(len(theft), 0.2)
    return np.column_stack([theft, assault, accident, hazard, other]).astype(float)


def _sample_hours(rng: np.random.Generator, profile, n: int) -> np.ndarray:
    weights = np.array([w for _, _, w in profile], dtype=float)
    pick = rng.choice(len(profile), size=n, p=weights / weights.sum())
    peaks = np.array([p for p, _, _ in profile])[pick]
    spreads = np.array([s for _, s, _ in profile])[pick]
    return np.mod(rng.normal(peaks, spreads), 24.0)


def _offset(lat, lon, north_m: np.ndarray, east_m: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    dlat = north_m / 111_195.0
    dlon = east_m / (111_195.0 * np.cos(np.radians(lat)))
    return lat + dlat, lon + dlon


def make_synthetic_data(n_rows: int = 6849, days: int = 90, start: str = "2025-01-01", seed: int = 42) -> pd.DataFrame:
    rng = np.random.default_rng(seed)
    start_ts = pd.Timestamp(start)
    weather_names = list(WEATHER)
    weather_p = np.array(list(WEATHER.values()))
    block_weather = rng.choice(weather_names, size=(days, 4), p=weather_p / weather_p.sum())

    # A source whose active days fall outside the period gives its rows to the background.
    counts = {}
    for source in SOURCES:
        if source.name == "background":
            continue
        active_in_period = source.active[0] < min(source.active[1], days)
        counts[source.name] = int(round(source.share * n_rows)) if active_in_period else 0
    counts["background"] = n_rows - sum(counts.values())

    parts = []
    for source in SOURCES:
        n = counts[source.name]
        if n == 0:
            continue
        hours = sample_crash_hours(rng, n) if source.crash_times else _sample_hours(rng, source.hours, n)
        lo, hi = source.active[0], min(source.active[1], days)
        day_range = np.arange(lo, hi)
        weekday = np.array([(start_ts + pd.Timedelta(days=int(d))).dayofweek for d in day_range])
        if source.weekday_weights is not None:
            base = np.asarray(source.weekday_weights, dtype=float)[weekday]
        else:
            base = np.where(weekday >= 5, source.weekend, 1.0)
        chosen_days = np.empty(n, dtype=int)
        blocks = (hours // 6).astype(int)
        for block in range(4):
            idx = np.where(blocks == block)[0]
            if len(idx) == 0:
                continue
            boost = np.array([source.weather_boost.get(w, 1.0) for w in block_weather[day_range, block]])
            p = base * boost
            chosen_days[idx] = rng.choice(day_range, size=len(idx), p=p / p.sum())

        if source.centre is None:
            south, west, north, east = KIGALI_BOUNDS
            lat = rng.uniform(south, north, n)
            lon = rng.uniform(west, east, n)
        elif source.line_to is not None:
            t = rng.uniform(0, 1, n)
            lat0 = source.centre[0] + t * (source.line_to[0] - source.centre[0])
            lon0 = source.centre[1] + t * (source.line_to[1] - source.centre[1])
            lat, lon = _offset(lat0, lon0, rng.normal(0, source.sigma_m, n), rng.normal(0, source.sigma_m, n))
        else:
            lat, lon = _offset(source.centre[0], source.centre[1], rng.normal(0, source.sigma_m, n),
                               rng.normal(0, source.sigma_m, n))

        roads = rng.choice(list(source.roads), size=n, p=np.array(list(source.roads.values())))
        building = rng.lognormal(math.log(source.building_m), 0.5, n)
        parts.append(pd.DataFrame({
            "lat": lat, "lon": lon, "day": chosen_days, "hour": hours, "roadType": roads,
            "building_m": building, "synthetic_source": source.name,
            "userId": [f"synthetic-user-{i:03d}" for i in rng.integers(0, 400, n)],
        }))

    df = pd.concat(parts, ignore_index=True)

    df["timestamp"] = [start_ts + pd.Timedelta(days=int(d), hours=float(h))
                       for d, h in zip(df["day"], df["hour"], strict=True)]
    df["timestamp"] = pd.to_datetime(df["timestamp"]).dt.floor("s")
    hour = df["timestamp"].dt.hour.to_numpy()
    weekday = df["timestamp"].dt.dayofweek.to_numpy()
    df["weather"] = block_weather[df["timestamp"].dt.normalize().sub(start_ts).dt.days.clip(0, days - 1), hour // 6]

    police = distance_to_nearest(df["lat"], df["lon"], POLICE_STATIONS)
    market = distance_to_nearest(df["lat"], df["lon"], MARKETS)
    bus = distance_to_nearest(df["lat"], df["lon"], BUS_STATIONS)
    hospital = distance_to_nearest(df["lat"], df["lon"], HOSPITALS)

    late = (hour >= 22) | (hour < 4)
    logits = tag_logits(
        near_hub=(np.minimum(market, bus) < 600).astype(float),
        rush=(((hour >= 6) & (hour < 9)) | ((hour >= 17) & (hour < 20))).astype(float),
        building_m=df["building_m"].to_numpy(),
        late_night=late.astype(float),
        weekend_night=(late & (weekday >= 4)).astype(float),
        police_m=police,
        major_road=df["roadType"].isin(MAJOR_ROADS).to_numpy(float),
        bad_weather=df["weather"].isin(BAD_WEATHER).to_numpy(float),
        heavy_rain=df["weather"].isin(HEAVY_RAIN).to_numpy(float),
        rough_road=df["roadType"].isin({"track", "path"}).to_numpy(float),
    )
    clock = hour + df["timestamp"].dt.minute.to_numpy() / 60.0
    logits = calibrate_logit(logits, TAGS.index("accident"), light_period(clock), weekday)
    proba = np.exp(logits - logits.max(axis=1, keepdims=True))
    proba /= proba.sum(axis=1, keepdims=True)
    # One tag per row from its probabilities: the first tag whose cumulative probability passes a uniform draw.
    cumulative = proba.cumsum(axis=1)
    draws = rng.uniform(0, 1, len(df))[:, None]
    tag_index = np.minimum((draws > cumulative).sum(axis=1), len(TAGS) - 1)
    tags = np.array(TAGS, dtype=object)[tag_index]

    out = pd.DataFrame({
        "latitude": df["lat"].round(6),
        "longitude": df["lon"].round(6),
        "policeDistance": (police / 1000).round(6),
        "buildingDistance": (df["building_m"] / 1000).round(6),
        "marketDistance": (market / 1000).round(6),
        "busStationDistance": (bus / 1000).round(6),
        "roadType": df["roadType"],
        "timestamp": df["timestamp"].dt.strftime("%Y-%m-%dT%H:%M:%S"),
        "weather": df["weather"],
        "danger_tag": tags,
        "confidence": rng.uniform(0.5, 1.0, len(df)).round(2),
        "hospitalDistance": (hospital / 1000).round(6),
        "userId": df["userId"],
        "synthetic_source": df["synthetic_source"],
    })
    for column, rules in SENTINELS.items():
        draw = rng.uniform(0, 1, len(out))
        low = 0.0
        for share, value in rules:
            out.loc[(draw >= low) & (draw < low + share), column] = value
            low += share
    return out.sort_values(["timestamp", "latitude"]).reset_index(drop=True)[OUTPUT_COLUMNS]


def frame_digest(df: pd.DataFrame) -> str:
    """SHA-256 of the CSV text of a frame (identifies a generated dataset)."""
    return hashlib.sha256(df.to_csv(index=False).encode()).hexdigest()
