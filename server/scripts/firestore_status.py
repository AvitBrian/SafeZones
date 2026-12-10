"""Why the app shows (or doesn't show) predictions: a read-only look at Firestore.

Prints how many user flags there are, which ~550 m squares have enough flags to be
predicted, what predictions are stored now (by time of day, current or expired), and
when the prediction job last ran. Writes nothing.

    docker compose run --rm server python scripts/firestore_status.py
"""
from __future__ import annotations

import sys
from collections import Counter
from pathlib import Path

import pandas as pd

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from safezones_server.config import ServerConfig  # noqa: E402
from safezones_server.features import get_grid_center, grid_ids  # noqa: E402
from safezones_server.firestore import FlagStore, get_client, is_model_document  # noqa: E402
from safezones_server.report import RUNS_COLLECTION  # noqa: E402


def status(client, config: ServerConfig, now: pd.Timestamp) -> str:
    store = FlagStore(client)
    flags = store.fetch_flags()
    lines = [f"User flags: {len(flags)}"]
    if len(flags):
        newest = pd.Timestamp(flags["createdAt"].max())
        lines.append(f"  newest is {(now - newest).days} days old")
        recent = flags[flags["createdAt"] >= now - pd.Timedelta(days=config.max_lookback_days)]
        cells = Counter(grid_ids(recent["latitude"].to_numpy(), recent["longitude"].to_numpy(),
                                 config.grid_size))
        ready = [(cell, n) for cell, n in cells.most_common() if n >= config.min_flags]
        lines.append(f"  in the past {config.max_lookback_days:.0f} days: {len(recent)} flags in "
                     f"{len(cells)} squares; {len(ready)} squares have {config.min_flags}+ flags "
                     "(only these can get predictions)")
        for cell, n in ready[:10]:
            lat, lon = get_grid_center(cell, config.grid_size)
            lines.append(f"    {n} flags around {lat:.4f}, {lon:.4f}")

    windows, expired = Counter(), 0
    for _, data in store._snapshot:
        if not is_model_document(data):
            continue
        expires = data.get("expiresAt")
        if expires is not None and pd.Timestamp(expires) < now:
            expired += 1
        else:
            windows[data.get("timeOfDay") or "all day"] += 1
    current = ", ".join(f"{n} {w}" for w, n in sorted(windows.items())) or "none"
    lines.append(f"Predictions stored: current: {current}; expired: {expired}")

    runs = [doc.to_dict() or {} for doc in client.collection(RUNS_COLLECTION).stream()]
    times = [pd.Timestamp(r["createdAt"]) for r in runs if r.get("createdAt") is not None]
    if times:
        last = max(times)
        lines.append(f"Last prediction run: {(now - last).total_seconds() / 3600:.1f} hours ago "
                     f"({len(times)} runs recorded)")
    else:
        lines.append("Last prediction run: none recorded (make predict has never written)")
    return "\n".join(lines)


if __name__ == "__main__":
    config = ServerConfig.from_env()
    print(status(get_client(config), config, pd.Timestamp.now(tz="UTC")))
