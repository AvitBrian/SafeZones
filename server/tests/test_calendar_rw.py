from __future__ import annotations

from datetime import date

import pandas as pd

from safezones_server.calendar_rw import easter_sunday, is_umuganda, public_holidays


def test_easter_and_the_holidays_that_follow_it():
    assert easter_sunday(2026) == date(2026, 4, 5)
    assert easter_sunday(2027) == date(2027, 3, 28)
    days = public_holidays(2026)
    assert {date(2026, 4, 3), date(2026, 4, 6)} <= days  # Good Friday, Easter Monday


def test_umuganda_is_the_last_saturday_morning():
    local = pd.Series(pd.to_datetime([
        "2026-11-28 09:00",  # last Saturday of November, during Umuganda
        "2026-11-28 12:00",  # same day, after 11:00
        "2026-11-21 09:00",  # a Saturday, but not the last one
        "2026-11-29 09:00",  # Sunday
    ]).tz_localize("Africa/Kigali"))
    assert is_umuganda(local).tolist() == [1, 0, 0, 0]
