"""Rwanda's public holidays and Umuganda, as features.

Holidays (Presidential Order on official holidays; dates checked against
officeholidays.com for 2024-2027): New Year (1 and 2 January), Heroes' Day
(1 February), Genocide against the Tutsi Memorial Day (7 April), Labour Day
(1 May), Independence Day (1 July), Liberation Day (4 July), Assumption (15 August),
Christmas and Boxing Day (25 and 26 December); Good Friday and Easter Monday;
Umuganura on the first Friday of August; Eid al-Fitr and Eid al-Adha, which follow
the moon, listed below for 2024-2027 (other years: not marked). Days given off in
lieu of a holiday on a weekend are not marked.

Umuganda: community work on the last Saturday of each month, 08:00 to 11:00.
"""

from __future__ import annotations

from datetime import date, timedelta
from functools import lru_cache
from typing import FrozenSet

import numpy as np
import pandas as pd

FIXED_HOLIDAYS = ((1, 1), (1, 2), (2, 1), (4, 7), (5, 1), (7, 1), (7, 4), (8, 15), (12, 25), (12, 26))
EID_DATES = {
    2024: ("2024-04-10", "2024-06-17"),
    2025: ("2025-03-31", "2025-06-07"),
    2026: ("2026-03-20", "2026-05-27"),
    2027: ("2027-03-09", "2027-05-16"),
}
UMUGANDA_HOURS = (8, 11)


def easter_sunday(year: int) -> date:
    """Western Easter (anonymous Gregorian algorithm)."""
    a, b, c = year % 19, year // 100, year % 100
    d, e = b // 4, b % 4
    f = (b + 8) // 25
    g = (b - f + 1) // 3
    h = (19 * a + b - d - g + 15) % 30
    i, k = c // 4, c % 4
    m = (32 + 2 * e + 2 * i - h - k) % 7
    n = (a + 11 * h + 22 * m) // 451
    month = (h + m - 7 * n + 114) // 31
    day = (h + m - 7 * n + 114) % 31 + 1
    return date(year, month, day)


@lru_cache(maxsize=64)
def public_holidays(year: int) -> FrozenSet[date]:
    days = {date(year, month, day) for month, day in FIXED_HOLIDAYS}
    easter = easter_sunday(year)
    days |= {easter - timedelta(days=2), easter + timedelta(days=1)}
    first_august = date(year, 8, 1)
    days.add(first_august + timedelta(days=(4 - first_august.weekday()) % 7))  # Umuganura: first Friday
    days |= {date.fromisoformat(d) for d in EID_DATES.get(year, ())}
    return frozenset(days)


def is_public_holiday(local: pd.Series) -> np.ndarray:
    return np.array([int(t.date() in public_holidays(t.year)) for t in local], dtype=int)


def is_umuganda(local: pd.Series) -> np.ndarray:
    last_saturday = (local.dt.dayofweek == 5) & (local.dt.day + 7 > local.dt.days_in_month)
    hours = (local.dt.hour >= UMUGANDA_HOURS[0]) & (local.dt.hour < UMUGANDA_HOURS[1])
    return (last_saturday & hours).astype(int).to_numpy()
