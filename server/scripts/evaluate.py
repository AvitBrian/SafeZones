"""Evaluate both prediction stages on the synthetic data and write the results.

    python scripts/evaluate.py

Writes ``results/metrics.json`` and the SVG figures in ``docs/figures/``. Generates
``data/synthetic_danger_data.csv`` first if it is missing. The test period is the
last 28 days of the data; every method only ever sees flags from before each run.
A second scenario repeats everything on a 10% sample of the flags (little data).
"""

from __future__ import annotations

import argparse
import json
import logging
import os
import sys
from dataclasses import asdict
from pathlib import Path

os.environ.setdefault("OMP_NUM_THREADS", "1")
ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))

import pandas as pd  # noqa: E402

from safezones_server import __version__  # noqa: E402
from safezones_server.charts import (  # noqa: E402
    BASELINE,
    SERIES,
    calibration_chart,
    confusion_chart,
    grouped_bars,
    line_chart,
)
from safezones_server.config import DANGER_TAGS, ServerConfig  # noqa: E402
from safezones_server.data import load_flags_csv  # noqa: E402
from safezones_server.evaluation import METHOD_LABELS, backtest_where, evaluate_what  # noqa: E402
from safezones_server.grid_layers import load_grid_layers  # noqa: E402
from safezones_server.road_features import load_road_places  # noqa: E402
from safezones_server.synthetic import frame_digest, make_synthetic_data  # noqa: E402

log = logging.getLogger("evaluate")
N_VALUES = (5, 10, 20, 40)
NOTICE = ("All numbers are measured on synthetic flags made by safezones_server/synthetic.py, whose structure "
          "(hotspots, time-of-day and weather patterns, tag rules) was chosen by hand. They show that the code "
          "works and how the methods compare on data with that structure; they say nothing about real-world "
          "accuracy in Kigali.")


def run_scenario(flags: pd.DataFrame, config: ServerConfig, start: pd.Timestamp, end: pd.Timestamp) -> dict:
    what, classifier = evaluate_what(flags, config, start, end)
    where = backtest_where(flags, config, start, end, n_values=N_VALUES, classifier=classifier)
    return {"flags": int(len(flags)), "where": where, "what": what}


def summarise(scenario: dict) -> dict:
    what, where = scenario["what"], scenario["where"]
    warned = where["warned"]
    summary = {
        "classifier_accuracy": what["classifier"]["accuracy"],
        "zone_history_accuracy": what["zone_history"]["accuracy"],
        "most_common_overall_accuracy": what["most_common_overall"]["accuracy"],
        "classifier_beats_zone_history": what["classifier"]["accuracy"] > what["zone_history"]["accuracy"],
        "classifier_beats_most_common_overall":
            what["classifier"]["accuracy"] > what["most_common_overall"]["accuracy"],
        "warned_at_20_zones_per_window": {m: warned[m]["20"]["rate"] for m in warned},
        "deployed_warned_rate": where["deployed"]["warned_rate"],
        "deployed_zones_per_window": where["deployed"]["zones_per_window"],
    }
    if "deployed_zone_tag_accuracy" in where:
        zt = where["deployed_zone_tag_accuracy"]
        summary["deployed_zone_tag_accuracy"] = zt
        summary["classifier_beats_zone_history_at_deployed_zones"] = zt["classifier"] > zt["zone_history"]
    return summary


def write_figures(results: dict, out_dir: Path) -> None:
    out_dir.mkdir(parents=True, exist_ok=True)
    full = results["full"]
    styles = {"hotspot": (SERIES[0], False), "hotspot_all_day": (SERIES[1], False),
              "frequency": (SERIES[2], False), "uniform": (BASELINE, True)}
    series = [{"label": METHOD_LABELS[m], "values": [full["where"]["warned"][m][str(n)]["rate"] for n in N_VALUES],
               "color": color, "dashed": dashed} for m, (color, dashed) in styles.items()]
    dep = full["where"]["deployed"]
    point = {"label": "Deployed thresholds", "x": dep["zones_per_window"], "y": dep["warned_rate"]}
    (out_dir / "warned_rate.svg").write_text(
        line_chart(series, N_VALUES, "Held-out flags with a prediction within alert range (synthetic data)",
                   "Zones per time-of-day window", "Flags warned", point))

    what = full["what"]
    groups = ["Accuracy", "Macro F1"]
    series = [
        {"label": "Classifier (deployed)", "color": SERIES[0],
         "values": [what["classifier"]["accuracy"], what["classifier"]["macro_f1"]]},
        {"label": "Most common tag in zone", "color": SERIES[1],
         "values": [what["zone_history"]["accuracy"], what["zone_history"]["macro_f1"]]},
        {"label": "Most common tag overall", "color": BASELINE,
         "values": [what["most_common_overall"]["accuracy"], what["most_common_overall"]["macro_f1"]]},
    ]
    (out_dir / "tag_accuracy.svg").write_text(
        grouped_bars(groups, series, "Danger-type prediction on held-out flags (synthetic data)",
                     f"{what['test_flags']} test flags"))
    for key, label in (("classifier", "Classifier"), ("zone_history", "Most common tag in zone")):
        (out_dir / f"confusion_{key}.svg").write_text(
            confusion_chart(what[key]["confusion_matrix"], list(DANGER_TAGS), f"{label}: confusion matrix (synthetic)"))
    (out_dir / "calibration.svg").write_text(
        calibration_chart(full["where"]["calibration"], "Zone probability vs outcome (synthetic)"))


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--data", default=str(ROOT / "data" / "synthetic_danger_data.csv"))
    parser.add_argument("--test-days", type=int, default=28)
    parser.add_argument("--small-share", type=float, default=0.1, help="share of flags in the little-data scenario")
    parser.add_argument("--out", default=str(ROOT / "results" / "metrics.json"))
    parser.add_argument("--figures", default=str(ROOT / "docs" / "figures"))
    args = parser.parse_args()
    logging.basicConfig(level=logging.INFO, format="%(levelname)s %(name)s: %(message)s")

    config = ServerConfig()
    data_path = Path(args.data)
    if not data_path.exists():
        log.info("Generating %s", data_path)
        data_path.parent.mkdir(parents=True, exist_ok=True)
        make_synthetic_data().to_csv(data_path, index=False)
    raw = pd.read_csv(data_path)
    flags = load_flags_csv(str(data_path), config.timezone)

    last_local = flags["createdAt"].max().tz_convert(config.timezone)
    end = (last_local.normalize() + pd.Timedelta(days=1)).tz_convert("UTC")
    start = end - pd.Timedelta(days=args.test_days)

    results = {
        "notice": NOTICE,
        "server_version": __version__,
        "data": {"path": os.path.relpath(data_path, ROOT), "rows": int(len(raw)), "sha256": frame_digest(raw),
                 "first_flag": flags["createdAt"].min().isoformat(), "last_flag": flags["createdAt"].max().isoformat()},
        "test_period": {"start": start.isoformat(), "end": end.isoformat(), "days": args.test_days},
        # Without anything secret or account-specific.
        "config": {k: v for k, v in asdict(config).items()
                   if k not in ("credentials_path", "firestore_project", "openweather_api_key")},
        # Places per road-feature kind, or null when geodata/ has no file (distances then missing).
        "road_features": (load_road_places(config.road_features_path).counts()
                          if load_road_places(config.road_features_path).available else None),
        # Grid cells with population and terrain, or null without geodata/kigali_grid_layers.json.
        "grid_layer_cells": len(load_grid_layers(config.grid_layers_path).cells) or None,
    }
    log.info("Scenario: all %d flags", len(flags))
    results["full"] = run_scenario(flags, config, start, end)
    small = flags.sample(frac=args.small_share, random_state=config.seed).sort_values("createdAt")
    log.info("Scenario: %.0f%% sample, %d flags", 100 * args.small_share, len(small))
    results["small_data"] = run_scenario(small.reset_index(drop=True), config, start, end)
    results["summary"] = {"full": summarise(results["full"]), "small_data": summarise(results["small_data"])}

    out = Path(args.out)
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps(results, indent=2) + "\n")
    write_figures(results, Path(args.figures))
    log.info("Wrote %s and figures in %s", out, args.figures)
    print(json.dumps(results["summary"], indent=2))
    return 0


if __name__ == "__main__":
    sys.exit(main())
