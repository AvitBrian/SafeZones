from __future__ import annotations

import smtplib
from types import SimpleNamespace

import pytest

from safezones_server.review import auto_hide, notify_owner

from .conftest import FakeClient

WORKFLOWS = "https://github.com/owner/repo/actions/workflows"


def report(hazard_id: str, uid: str, **fields) -> dict:
    return dict({"hazardId": hazard_id, "uid": uid, "kind": "forest", "title": "Forest", "lat": -1.95, "lng": 30.06,
                 "reason": "missing", "note": ""}, **fields)


def review_client() -> tuple[FakeClient, object]:
    client = FakeClient()
    client.collection("users").docs.update({
        "approved": {"approved": True}, "emailed": {"approvalRequested": "yesterday"},
        "unconfirmed": {}, "ana": {"username": "Ana"},
    })
    client.collection("hazardReports").docs.update({
        "hazard_forest_a_ana": report("hazard_forest_a", "ana", note="no trees here"),
        "hazard_forest_b_ana": report("hazard_forest_b", "ana", emailed="yesterday"),
    })
    records = {uid: SimpleNamespace(uid=uid, email=f"{uid}@example.com", email_verified=uid != "unconfirmed",
                                    user_metadata=SimpleNamespace(creation_timestamp=1766930000000))
               for uid in ("approved", "emailed", "unconfirmed", "ana")}

    def verified(uids):
        return {uid: records[uid] for uid in uids if records[uid].email_verified}

    return client, verified


def test_accounts_and_reports_are_emailed_once():
    client, verified = review_client()
    sent = []
    assert notify_owner(client, sent.append, WORKFLOWS, "Africa/Kigali", verified)
    body = sent[0].get_content()
    assert "Ana <ana@example.com>, signed up 2025-12-28 15:53, uid ana" in body and f"{WORKFLOWS}/approve.yml" in body
    assert "unconfirmed@" not in body and "emailed@" not in body
    assert "missing: no trees here" in body and "hazard_forest_a" in body and "hazard_forest_b" not in body
    assert "approvalRequested" in client.collection("users").docs["ana"]
    assert "approvalRequested" not in client.collection("users").docs["unconfirmed"]
    assert "emailed" in client.collection("hazardReports").docs["hazard_forest_a_ana"]
    assert not notify_owner(client, sent.append, WORKFLOWS, "Africa/Kigali", verified)
    assert len(sent) == 1


def test_nothing_is_marked_when_the_email_fails():
    client, verified = review_client()

    def refused(message):
        raise smtplib.SMTPAuthenticationError(535, b"Username and Password not accepted")

    with pytest.raises(smtplib.SMTPAuthenticationError):
        notify_owner(client, refused, WORKFLOWS, "Africa/Kigali", verified)
    assert "approvalRequested" not in client.collection("users").docs["ana"]
    assert "emailed" not in client.collection("hazardReports").docs["hazard_forest_a_ana"]


def test_a_warning_is_hidden_once_three_different_people_report_it():
    client = FakeClient()
    client.collection("hazardReports").docs.update({
        f"three_{uid}": report("three", uid) for uid in ("u1", "u2", "u3")})
    client.collection("hazardReports").docs.update({
        "two_u1": report("two", "u1"), "two_u2": report("two", "u2"), "two_again": report("two", "u2")})
    assert auto_hide(client) == ["three"]
    decision = client.collection("hiddenHazards").docs["three"]
    assert decision["hidden"] is True and decision["by"] == "reports" and decision["count"] == 3


def test_a_warning_the_owner_restored_stays_restored():
    client = FakeClient()
    client.collection("hazardReports").docs.update({f"restored_{uid}": report("restored", uid)
                                                    for uid in ("u1", "u2", "u3", "u4")})
    client.collection("hiddenHazards").docs["restored"] = {"hidden": False, "by": "owner"}
    assert auto_hide(client) == []
    assert client.collection("hiddenHazards").docs["restored"] == {"hidden": False, "by": "owner"}
