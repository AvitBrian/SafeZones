"""One prediction run: read flags, predict, publish (or print with ``dry_run``)."""

from __future__ import annotations

import logging
import sys
from typing import Any, Dict, List, Optional, TextIO

import pandas as pd

from .config import ServerConfig
from .data import load_flags_csv, user_flags
from .documents import build_documents, to_json
from .firestore import FlagStore, get_client
from .forecast import fetch_forecast
from .input_value import describe, measure_inputs
from .pipeline import predict_dangers_pipeline, split_counts
from .report import run_record, score_runs, summary

log = logging.getLogger(__name__)


def parse_now(value: Optional[str], flags: Optional[pd.DataFrame] = None) -> pd.Timestamp:
    """UTC time from None/"now", "latest" (one second after the newest flag) or ISO 8601 (UTC if no offset)."""
    if value is None or value == "now":
        return pd.Timestamp.now(tz="UTC")
    if value == "latest":
        if flags is None or flags.empty:
            raise ValueError("--now latest needs at least one flag")
        return flags["createdAt"].max() + pd.Timedelta(seconds=1)
    stamp = pd.Timestamp(value)
    return stamp.tz_localize("UTC") if stamp.tzinfo is None else stamp.tz_convert("UTC")


class RunRefused(Exception):
    """A run that would write something to Firestore it should not."""


def check_writable(reference: pd.Timestamp, config: ServerConfig, wall_now: pd.Timestamp) -> None:
    """Refuse to publish predictions that are already expired or that start in the future."""
    expires = reference + pd.Timedelta(hours=config.prediction_lifetime_hours)
    if expires <= wall_now:
        raise RunRefused(f"These predictions would have expired at {expires.isoformat()}; not writing them. "
                         "Use --dry-run to look at them.")
    if reference > wall_now + pd.Timedelta(hours=1):
        raise RunRefused(f"--now {reference.isoformat()} is in the future; not writing.")


def run(config: ServerConfig, dry_run: bool = False, from_csv: Optional[str] = None, now: Optional[str] = None,
        write: bool = False, client: Any = None, out: TextIO = sys.stdout,
        wall_now: Optional[pd.Timestamp] = None) -> Dict[str, Dict[str, Any]]:
    """CSV predictions are written only with ``write``; ``wall_now`` is the real time (for tests)."""
    if from_csv and not dry_run and not write:
        raise RunRefused("--from-csv only prints predictions with --dry-run; add --write to publish them to Firestore.")
    store, feedback = None, None
    if from_csv:
        flags = load_flags_csv(from_csv, config.timezone)
    else:
        store = FlagStore(client if client is not None else get_client(config), config.collection)
        flags = store.fetch_flags()
        feedback = store.fetch_feedback()

    reference = parse_now(now, flags)
    if not dry_run:
        check_writable(reference, config, wall_now if wall_now is not None else pd.Timestamp.now(tz="UTC"))
    flags = user_flags(flags, reference)
    # A replay from a CSV has no real tomorrow to forecast.
    forecast = None if from_csv else fetch_forecast(config.openweather_api_key)
    prediction = predict_dangers_pipeline(flags, reference, config, feedback=feedback, forecast=forecast)
    documents = build_documents(prediction.zones, prediction.method, reference, config)
    log.info("Method %s: %d zones (morning, afternoon, evening, night = %s) from %d flags",
             prediction.method, len(documents), split_counts(prediction.zones), len(flags))

    if dry_run:
        for doc_id, doc in documents.items():
            out.write(to_json(doc, doc_id) + "\n")
        return documents

    if store is None:
        store = FlagStore(client if client is not None else get_client(config), config.collection)
    store.replace_predictions(documents)
    if not from_csv:
        store.save_run(run_record(documents, reference, config))
    return documents


def report(config: ServerConfig, days: float = 14, client: Any = None, out: TextIO = sys.stdout) -> pd.DataFrame:
    """Score the published runs of the last ``days`` days against the real flags (see ``report.py``)."""
    store = FlagStore(client if client is not None else get_client(config), config.collection)
    since = pd.Timestamp.now(tz="UTC") - pd.Timedelta(days=days)
    table = score_runs(store.fetch_runs(since), store.fetch_flags(), config)
    out.write((table.to_string(index=False) if len(table) else "No published runs in this period.") + "\n")
    out.write(summary(table) + "\n")
    return table


def delete_legacy_ai(config: ServerConfig, dry_run: bool = False, client: Any = None,
                     out: TextIO = sys.stdout) -> List[str]:
    """List (``dry_run``) or delete AI documents without ``source == "model"``."""
    store = FlagStore(client if client is not None else get_client(config), config.collection)
    legacy = store.legacy_predictions()
    for doc_id, data in legacy:
        out.write(f"{doc_id}\t{data.get('dangerTag', '')}\t{data.get('latitude', '')},{data.get('longitude', '')}\n")
    log.info("%d legacy AI documents%s", len(legacy), " (dry run, nothing deleted)" if dry_run else "")
    ids = [doc_id for doc_id, _ in legacy]
    if not dry_run:
        store.delete_legacy_predictions(ids)
    return ids


def input_value(config: ServerConfig, from_csv: Optional[str] = None, client: Any = None,
                out: TextIO = sys.stdout) -> pd.DataFrame:
    """Measure which input groups help the classifier on the flags (see ``input_value.py``)."""
    if from_csv:
        flags = load_flags_csv(from_csv, config.timezone)
    else:
        flags = FlagStore(client if client is not None else get_client(config), config.collection).fetch_flags()
    table = measure_inputs(flags, config)
    out.write(describe(table) + "\n")
    return table
