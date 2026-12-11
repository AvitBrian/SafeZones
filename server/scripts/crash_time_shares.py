"""Recompute the crash-time shares in ``safezones_server/crash_times.py`` from the police data.

    python scripts/crash_time_shares.py data/hotspot_epi_rwanda_data_cleaned.csv

Download the CSV from https://doi.org/10.6084/m9.figshare.2058630 (Kigali Traffic
Police crash reports, 2013). It is not in the repository. Exits with 1 if the shares
in ``crash_times.py`` no longer match the file.
"""

from __future__ import annotations

import argparse
import sys
from pathlib import Path

import pandas as pd

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))

from safezones_server.crash_times import LIGHT_SHARES, WEEKDAY_SHARES  # noqa: E402

# The police file's light conditions and day codes (1 = Monday, as the paper's
# table of shares by weekday confirms).
LIGHT_NAMES = {"Day": "day", "Dawn": "twilight", "Night": "night"}


def main(path: str) -> int:
    crashes = pd.read_csv(path, na_values=["NA"])
    light = crashes["hour_crash"].map(LIGHT_NAMES).value_counts(normalize=True)
    weekday = crashes["day_crash"].dropna().astype(int).value_counts(normalize=True).sort_index()
    print(f"{len(crashes)} crashes")
    print("light:", {name: round(float(light.get(name, 0.0)), 4) for name in LIGHT_SHARES})
    print("weekday (Mon..Sun):", [round(float(weekday.get(day, 0.0)), 4) for day in range(1, 8)])

    same = all(abs(light.get(name, 0.0) - share) < 5e-4 for name, share in LIGHT_SHARES.items())
    same &= all(abs(weekday.get(day, 0.0) - share) < 5e-4 for day, share in zip(range(1, 8), WEEKDAY_SHARES))
    print("crash_times.py matches" if same else "crash_times.py does NOT match this file")
    return 0 if same else 1


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("path", help="the police crash CSV (hotspot_epi_rwanda_data_cleaned.csv)")
    sys.exit(main(parser.parse_args().path))
