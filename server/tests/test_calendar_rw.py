from __future__ import annotations

from datetime import date

import pandas as pd

from safezones_server.calendar_rw import easter_sunday, is_public_holiday, is_umuganda, public_holidays


def test_easter_and_the_holidays_that_follow_it():
    assert easter_sunday(2026) == date(2026, 4, 5)
    assert easter_sunday(2027) == date(2027, 3, 28)
    days = public_holidays(2026)
    assert {date(2026, 4, 3), date(2026, 4, 6)} <= days  # Good Friday, Easter Monday


def test_holidays_match_the_published_lists():
    assert {date(2026, 2, 1), date(2026, 4, 7), date(2026, 7, 4), date(2026, 12, 26)} <= public_holidays(2026)
    # Umuganura: the first Friday of August.
    assert date(2024, 8, 2) in public_holidays(2024)
    assert date(2025, 8, 1) in public_holidays(2025)
    assert date(2026, 8, 7) in public_holidays(2026)
    # Eid, as announced.
    assert {date(2026, 3, 20), date(2026, 5, 27)} <= public_holidays(2026)
    # Days off in lieu are not marked, nor ordinary days.
    assert date(2026, 2, 2) not in public_holidays(2026)
    assert date(2026, 3, 10) not in public_holidays(2026)


def test_flags_on_local_times():
    local = pd.Series(pd.to_datetime(["2026-04-07 10:00", "2026-04-08 10:00"]).tz_localize("Africa/Kigali"))
    assert is_public_holiday(local).tolist() == [1, 0]


def test_umuganda_is_the_last_saturday_morning():
    local = pd.Series(pd.to_datetime([
        "2026-11-28 09:00",  # last Saturday of November, during Umuganda
        "2026-11-28 12:00",  # same day, after 11:00
        "2026-11-21 09:00",  # a Saturday, but not the last one
        "2026-11-29 09:00",  # Sunday
    ]).tz_localize("Africa/Kigali"))
    assert is_umuganda(local).tolist() == [1, 0, 0, 0]
