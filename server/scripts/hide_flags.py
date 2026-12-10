"""List user flags, and hide test flags so neither the app nor the model uses them.

Hiding sets ``hidden: true`` (as removing a flag in the app does): the flag stays in
Firestore, disappears from every map, and the prediction service skips it. Undo by
deleting the two fields in the Firebase console.

    docker compose run --rm server python scripts/hide_flags.py                 # list
    docker compose run --rm server python scripts/hide_flags.py --before 2026-01-01
    docker compose run --rm server python scripts/hide_flags.py --before 2026-01-01 --apply
"""
from __future__ import annotations

import argparse
import sys
from pathlib import Path

import pandas as pd

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from safezones_server.config import AI_USER_ID, ServerConfig  # noqa: E402
from safezones_server.firestore import get_client  # noqa: E402

COLLECTION = "flaggedZones"


def user_flags(client):
    """(id, data) of every user flag, oldest first."""
    docs = [(d.id, d.to_dict() or {}) for d in client.collection(COLLECTION).stream()]
    flags = [(i, d) for i, d in docs if d.get("userId") != AI_USER_ID]
    return sorted(flags, key=lambda f: _when(f[1]))


def _when(data: dict) -> pd.Timestamp:
    """When the flag was raised; the earliest time for a flag without a date."""
    created = data.get("createdAt")
    return pd.Timestamp(created) if created is not None else pd.Timestamp.min.tz_localize("UTC")


def describe(doc_id: str, data: dict) -> str:
    created = data.get("createdAt")
    when = pd.Timestamp(created).strftime("%Y-%m-%d %H:%M") if created is not None else "no date"
    state = "hidden" if data.get("hidden") is True else "shown"
    return (f"{doc_id[:8]}  {when}  {data.get('dangerTag', '?'):<14} "
            f"{float(data.get('latitude', 0)):.4f}, {float(data.get('longitude', 0)):.4f}  {state}")


def hide_before(client, before: pd.Timestamp, apply: bool, now: pd.Timestamp) -> list:
    """Flags created before ``before`` (or with no date) that are not hidden yet; hides them if ``apply``."""
    chosen = [(i, d) for i, d in user_flags(client) if d.get("hidden") is not True
              and _when(d) < before]
    if apply and chosen:
        batch = client.batch()
        for doc_id, _ in chosen:
            batch.set(client.collection(COLLECTION).document(doc_id),
                      {"hidden": True, "hiddenAt": now.to_pydatetime()}, merge=True)
        batch.commit()
    return chosen


def main(argv=None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--before", help="hide flags created before this date (YYYY-MM-DD, Kigali time)")
    parser.add_argument("--apply", action="store_true", help="really hide them (otherwise only list)")
    args = parser.parse_args(argv)
    config = ServerConfig.from_env()
    client = get_client(config)
    if not args.before:
        for doc_id, data in user_flags(client):
            print(describe(doc_id, data))
        return 0
    before = pd.Timestamp(args.before, tz=config.timezone)
    chosen = hide_before(client, before, args.apply, pd.Timestamp.now(tz="UTC"))
    for doc_id, data in chosen:
        print(describe(doc_id, data))
    verb = "Hid" if args.apply else "Would hide (add --apply to do it)"
    print(f"{verb}: {len(chosen)} flags created before {args.before}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
