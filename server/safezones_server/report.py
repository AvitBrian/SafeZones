"""How published predictions did on the real flags raised while each run was live.

Each write saves a run record in ``predictionRuns`` (Admin SDK only; clients have no access to it).
"""

from __future__ import annotations

from typing import Any, Dict, List

import numpy as np
import pandas as pd

from .config import ServerConfig
from .features import haversine_m, time_of_day

RUNS_COLLECTION = "predictionRuns"
RUN_ZONE_FIELDS = ("gridId", "timeOfDay", "latitude", "longitude", "radius", "dangerTag", "zoneProbability")


def run_record(documents: Dict[str, Dict[str, Any]], now: pd.Timestamp, config: ServerConfig) -> Dict[str, Any]:
    """What to keep about one published run: when it was live and its zones."""
    expires = now + pd.Timedelta(hours=config.prediction_lifetime_hours)
    return {
        "createdAt": now.tz_convert("UTC").to_pydatetime(),
        "expiresAt": expires.tz_convert("UTC").to_pydatetime(),
        "zones": [{key: doc[key] for key in RUN_ZONE_FIELDS} for doc in documents.values()],
    }


def score_run(run: Dict[str, Any], flags: pd.DataFrame, config: ServerConfig) -> Dict[str, Any]:
    """Counts for one run: its zones, the flags raised while it was live, how many were warned and typed right."""
    start = pd.Timestamp(run["createdAt"]).tz_convert("UTC")
    end = pd.Timestamp(run["expiresAt"]).tz_convert("UTC")
    live = flags[(flags["createdAt"] > start) & (flags["createdAt"] <= end)]
    zones = pd.DataFrame(run.get("zones") or [], columns=list(RUN_ZONE_FIELDS))
    warned = right = 0
    for _, flag in live.iterrows():
        window = time_of_day(flag["createdAt"].tz_convert(config.timezone).hour)
        candidates = zones[zones["timeOfDay"] == window]
        if candidates.empty:
            continue
        to_centre = haversine_m(flag["latitude"], flag["longitude"], candidates["latitude"].to_numpy(dtype=float),
                                candidates["longitude"].to_numpy(dtype=float))
        # Measured to the zone's edge, as the app's alert does.
        edge = to_centre - candidates["radius"].to_numpy(dtype=float)
        nearest = int(np.argmin(edge))
        if edge[nearest] <= config.alert_radius_m:
            warned += 1
            right += int(candidates["dangerTag"].iloc[nearest] == flag["dangerTag"])
    return {"run": start.strftime("%Y-%m-%d %H:%M UTC"), "zones": len(zones), "flags": len(live),
            "warned": warned, "rightType": right}


def score_runs(runs: List[Dict[str, Any]], flags: pd.DataFrame, config: ServerConfig) -> pd.DataFrame:
    """One row per run, oldest first."""
    rows = [score_run(run, flags, config) for run in sorted(runs, key=lambda r: pd.Timestamp(r["createdAt"]))]
    return pd.DataFrame(rows, columns=["run", "zones", "flags", "warned", "rightType"])


def summary(table: pd.DataFrame) -> str:
    flags, warned, right = (int(table[c].sum()) for c in ("flags", "warned", "rightType"))
    if flags == 0:
        return f"{len(table)} runs, no flags raised while they were live: nothing to score yet."
    text = f"{len(table)} runs, {flags} flags raised while they were live: {warned} warned ({warned / flags:.0%})"
    if warned:
        text += f", danger type right for {right} of them ({right / warned:.0%})"
    return text + "."
