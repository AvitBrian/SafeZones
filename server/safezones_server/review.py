"""What the owner reviews: accounts waiting for approval (the app reads ``users/{uid}.approved``) and
reports of wrong map-made warnings (the app hides a warning when ``hiddenHazards/{hazardId}.hidden``).
Only this server writes those fields.
"""

from __future__ import annotations

import logging
import os
import smtplib
from collections import defaultdict
from collections.abc import Callable
from datetime import datetime
from email.message import EmailMessage
from typing import Any
from zoneinfo import ZoneInfo

from .config import REPORTS_TO_HIDE, ServerConfig
from .firestore import BATCH_LIMIT, get_client

log = logging.getLogger(__name__)


def required_env(name: str) -> str:
    # Actions passes an unset secret or variable as an empty string.
    value = os.environ.get(name)
    if not value:
        raise SystemExit(f"{name} is not set")
    return value


def merge_all(client, writes: list[tuple[Any, dict[str, Any]]]) -> None:
    for start in range(0, len(writes), BATCH_LIMIT):
        batch = client.batch()
        for ref, data in writes[start:start + BATCH_LIMIT]:
            batch.set(ref, data, merge=True)
        batch.commit()


def verified_accounts(uids: set[str]) -> dict[str, Any]:
    """Firebase Authentication records of the uids whose email is confirmed; Auth takes at most 100 per request."""
    from firebase_admin import auth

    ids = sorted(uids)
    return {user.uid: user for start in range(0, len(ids), 100)
            for user in auth.get_users([auth.UidIdentifier(uid) for uid in ids[start:start + 100]]).users
            if user.email_verified}


def waiting_accounts(users, verified=verified_accounts) -> list[tuple[str, dict[str, Any], Any]]:
    """(uid, profile, Auth record) of confirmed accounts that are not approved and not yet emailed about."""
    profiles = {doc.id: doc.to_dict() for doc in users.stream()}
    pending = {uid: data for uid, data in profiles.items()
               if data.get("approved") is not True and "approvalRequested" not in data}
    records = verified(set(pending))
    return [(uid, pending[uid], records[uid]) for uid in sorted(records)]


def auto_hide(client) -> list[str]:
    """Hide the warnings reported by ``REPORTS_TO_HIDE`` different people. A warning that already has a
    ``hiddenHazards`` document is left alone, so one the owner restored stays restored."""
    from firebase_admin import firestore

    hidden = client.collection("hiddenHazards")
    decided = {doc.id for doc in hidden.stream()}
    reporters = defaultdict(set)
    for doc in client.collection("hazardReports").stream():
        data = doc.to_dict()
        reporters[data["hazardId"]].add(data["uid"])
    ids = sorted(hazard_id for hazard_id, uids in reporters.items()
                 if len(uids) >= REPORTS_TO_HIDE and hazard_id not in decided)
    merge_all(client, [(hidden.document(hazard_id), {"hidden": True, "by": "reports",
                                                     "count": len(reporters[hazard_id]),
                                                     "at": firestore.SERVER_TIMESTAMP}) for hazard_id in ids])
    log.info("Hid %d reported warnings", len(ids))
    return ids


def set_hidden(config: ServerConfig, hazard_id: str, hidden: bool) -> None:
    """``hide-warning`` / ``restore-warning``: the owner's decision, which auto-hiding never overrides."""
    from firebase_admin import firestore

    get_client(config).collection("hiddenHazards").document(hazard_id).set(
        {"hidden": hidden, "by": "owner", "at": firestore.SERVER_TIMESTAMP})
    log.info("%s %s", "Hid" if hidden else "Restored", hazard_id)


def warning_status(decision: dict[str, Any] | None) -> str:
    if decision is None:
        return "shown"
    if not decision["hidden"]:
        return "restored by you"
    return f"hidden after {decision['count']} reports" if decision["by"] == "reports" else "hidden by you"


def accounts_section(accounts: list[tuple[str, dict[str, Any], Any]], workflows: str, timezone: str) -> str:
    lines = []
    for _, profile, user in accounts:
        signed_up = datetime.fromtimestamp(user.user_metadata.creation_timestamp / 1000, ZoneInfo(timezone))
        who = f"{profile['username']} <{user.email}>" if profile.get("username") else user.email
        lines.append(f"- {who}, signed up {signed_up:%Y-%m-%d %H:%M}, uid {user.uid}")
    return ("Accounts that confirmed their email and are waiting for your approval:\n\n" + "\n".join(lines)
            + f"\n\nTo approve one, run the Approve workflow with its uid:\n{workflows}/approve.yml")


def warnings_section(reports: dict[str, list[dict[str, Any]]], decisions: dict[str, dict[str, Any]],
                     workflows: str) -> str:
    items = []
    for hazard_id, hazard_reports in sorted(reports.items()):
        first = hazard_reports[0]
        reasons = "\n".join(f"  - {r['reason']}" + (f": {r['note']}" if r["note"] else "") for r in hazard_reports)
        items.append(f"{first['title']} ({first['kind']}), {warning_status(decisions.get(hazard_id))}\n"
                     f"  Reports ({len(hazard_reports)}):\n{reasons}\n"
                     f"  Map: https://www.google.com/maps/search/?api=1&query={first['lat']},{first['lng']}\n"
                     f"  Id: {hazard_id}\n"
                     f"  Hide: {workflows}/hide-warning.yml\n  Restore: {workflows}/restore-warning.yml")
    return "Map-made warnings people reported as wrong:\n\n" + "\n\n".join(items)


def notify_owner(client, send: Callable[[EmailMessage], None], workflows: str, timezone: str,
                 verified=verified_accounts) -> bool:
    """Send one email with the accounts waiting for approval and the warnings with new reports, then mark
    both so nothing is emailed twice. Sends nothing when neither has anything. ``workflows`` is the URL of
    the repository's Actions workflows."""
    from firebase_admin import firestore

    users, reports_collection = client.collection("users"), client.collection("hazardReports")
    accounts = waiting_accounts(users, verified)
    all_reports = {doc.id: doc.to_dict() for doc in reports_collection.stream()}
    new = sorted(report_id for report_id, data in all_reports.items() if "emailed" not in data)
    reported = {all_reports[report_id]["hazardId"] for report_id in new}
    if not accounts and not reported:
        log.info("Nothing for the owner to review")
        return False

    sections = [accounts_section(accounts, workflows, timezone)] if accounts else []
    if reported:
        reports = defaultdict(list)
        for data in all_reports.values():
            if data["hazardId"] in reported:
                reports[data["hazardId"]].append(data)
        decisions = {doc.id: doc.to_dict() for doc in client.collection("hiddenHazards").stream()}
        sections.append(warnings_section(reports, decisions, workflows))
    message = EmailMessage()
    message["Subject"] = (f"SafeZones: {len(accounts)} account(s) to approve, "
                          f"{len(reported)} reported warning(s)")
    message.set_content("\n\n\n".join(sections) + "\n")
    send(message)

    merge_all(client, [(users.document(uid), {"approvalRequested": firestore.SERVER_TIMESTAMP})
                       for uid, _, _ in accounts]
              + [(reports_collection.document(report_id), {"emailed": firestore.SERVER_TIMESTAMP})
                 for report_id in new])
    log.info("Emailed %d accounts and %d reported warnings", len(accounts), len(reported))
    return True


def notify(config: ServerConfig) -> None:
    """``notify-owner``: hide warnings with enough reports, then email ``APPROVAL_EMAIL`` from ``GMAIL_ADDRESS``."""
    recipient, sender = required_env("APPROVAL_EMAIL"), required_env("GMAIL_ADDRESS")
    password = required_env("GMAIL_APP_PASSWORD")
    workflows = f"https://github.com/{required_env('GITHUB_REPOSITORY')}/actions/workflows"

    def send(message: EmailMessage) -> None:
        message["From"], message["To"] = sender, recipient
        with smtplib.SMTP_SSL("smtp.gmail.com", 465) as smtp:
            smtp.login(sender, password)
            smtp.send_message(message)

    client = get_client(config)
    auto_hide(client)
    notify_owner(client, send, workflows, config.timezone)


def approve(config: ServerConfig, uid: str) -> None:
    """``approve``: let the account with this uid use the map."""
    from firebase_admin import auth

    client = get_client(config)
    # Raises UserNotFoundError for a uid with no account, before anything is written.
    auth.get_user(uid)
    client.collection("users").document(uid).set({"approved": True}, merge=True)
    log.info("Approved %s", uid)
