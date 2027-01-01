"""Command line: ``python -m safezones_server run [--dry-run] [--from-csv PATH]``, ``purge``, ``report``,
``delete-legacy-ai``, ``notify-owner``, ``approve UID``,
``hide-warning ID``, ``restore-warning ID``."""

from __future__ import annotations

import argparse
import logging
import sys

from . import __version__
from .config import TAG_METHODS, ServerConfig
from .review import approve, notify, set_hidden
from .runner import RunRefused, delete_legacy_ai, input_value, purge, report, run


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(prog="safezones_server", description="SafeZones danger prediction job")
    parser.add_argument("--version", action="version", version=__version__)
    common = argparse.ArgumentParser(add_help=False)
    common.add_argument("--log-level", default="INFO", choices=["DEBUG", "INFO", "WARNING", "ERROR"])
    sub = parser.add_subparsers(dest="command", required=True)

    run_cmd = sub.add_parser("run", parents=[common], help="predict zones and write them to Firestore")
    run_cmd.add_argument("--dry-run", action="store_true", help="print the documents instead of writing them")
    run_cmd.add_argument("--from-csv", metavar="PATH", help="read flags from a CSV instead of Firestore")
    run_cmd.add_argument("--write", action="store_true",
                         help="with --from-csv: write the predictions to Firestore (off by default)")
    run_cmd.add_argument("--now", metavar="TIME",
                         help='reference time: "now" (default), "latest" (just after the newest flag) or ISO 8601')
    run_cmd.add_argument("--tag-method", choices=TAG_METHODS, help="stage-2 method (default: classifier)")

    sub.add_parser("purge", parents=[common],
                   help="delete the flags of deleted accounts hidden for 30 days, and their profiles")

    sub.add_parser("notify-owner", parents=[common],
                   help="hide warnings with enough reports, then email the owner the accounts and reports to review")
    approve_cmd = sub.add_parser("approve", parents=[common], help="let the account with this uid use the map")
    approve_cmd.add_argument("uid")
    hide = sub.add_parser("hide-warning", parents=[common], help="hide a map-made warning for everyone")
    hide.add_argument("hazard_id")
    restore = sub.add_parser("restore-warning", parents=[common], help="show a hidden map-made warning again")
    restore.add_argument("hazard_id")

    legacy = sub.add_parser("delete-legacy-ai", parents=[common],
                            help='delete the previous server\'s AI documents (userId "AI" without source "model")')
    legacy.add_argument("--dry-run", action="store_true", help="list them without deleting")

    report_cmd = sub.add_parser("report", parents=[common],
                                help="score the published predictions against the real flags that followed")
    report_cmd.add_argument("--days", type=float, default=14, help="how many days of runs to score (default 14)")

    value_cmd = sub.add_parser("input-value", parents=[common],
                               help="measure on real flags which input groups help the danger-type classifier")
    value_cmd.add_argument("--from-csv", metavar="PATH", help="read flags from a CSV instead of Firestore")
    return parser


def main(argv: list[str] | None = None) -> int:
    args = build_parser().parse_args(argv)
    logging.basicConfig(level=args.log_level, stream=sys.stderr,
                        format="%(asctime)s %(levelname)s %(name)s: %(message)s")
    try:
        if args.command == "delete-legacy-ai":
            delete_legacy_ai(ServerConfig.from_env(), dry_run=args.dry_run)
        elif args.command == "purge":
            purge(ServerConfig.from_env())
        elif args.command == "notify-owner":
            notify(ServerConfig.from_env())
        elif args.command == "approve":
            approve(ServerConfig.from_env(), args.uid)
        elif args.command in ("hide-warning", "restore-warning"):
            set_hidden(ServerConfig.from_env(), args.hazard_id, hidden=args.command == "hide-warning")
        elif args.command == "report":
            report(ServerConfig.from_env(), days=args.days)
        elif args.command == "input-value":
            try:
                input_value(ServerConfig.from_env(), from_csv=args.from_csv)
            except ValueError as exc:  # too few flags to measure
                logging.getLogger("safezones_server").error("%s", exc)
                return 2
        else:
            config = ServerConfig.from_env(tag_method=args.tag_method)
            run(config, dry_run=args.dry_run, from_csv=args.from_csv, now=args.now, write=args.write)
    except RunRefused as exc:
        logging.getLogger("safezones_server").error("%s", exc)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
