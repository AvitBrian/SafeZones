"""Write the synthetic flag dataset used for local runs and the evaluation.

    python scripts/make_synthetic_data.py                 # data/synthetic_danger_data.csv
    python scripts/make_synthetic_data.py --rows 2000 --seed 7 --out /tmp/flags.csv

The rows are made up (see ``safezones_server/synthetic.py`` for every assumption).
The same seed always gives the same file.
"""

from __future__ import annotations

import argparse
import logging
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from safezones_server.synthetic import frame_digest, make_synthetic_data  # noqa: E402

log = logging.getLogger("make_synthetic_data")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--rows", type=int, default=6849, help="number of flags (default: as in the notebook)")
    parser.add_argument("--days", type=int, default=90)
    parser.add_argument("--start", default="2025-01-01", help="first day (local time)")
    parser.add_argument("--seed", type=int, default=42)
    default_out = Path(__file__).resolve().parents[1] / "data" / "synthetic_danger_data.csv"
    parser.add_argument("--out", default=str(default_out))
    args = parser.parse_args()
    logging.basicConfig(level=logging.INFO, format="%(levelname)s %(message)s")

    df = make_synthetic_data(n_rows=args.rows, days=args.days, start=args.start, seed=args.seed)
    out = Path(args.out)
    out.parent.mkdir(parents=True, exist_ok=True)
    df.to_csv(out, index=False)
    log.info("Wrote %d synthetic flags to %s (sha256 %s)", len(df), out, frame_digest(df)[:12])
    return 0


if __name__ == "__main__":
    sys.exit(main())
