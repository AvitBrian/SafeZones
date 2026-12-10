"""Tomorrow's weather from OpenWeather's free 5-day forecast, in the same descriptions the app stores.

Without a key, or if the request fails, the pipeline falls back to the most common recent weather.
"""

from __future__ import annotations

import json
import logging
import urllib.parse
import urllib.request
from dataclasses import dataclass, field
from typing import List, Optional

import pandas as pd

log = logging.getLogger(__name__)

FORECAST_URL = "https://api.openweathermap.org/data/2.5/forecast"
# One forecast for the whole city: Kigali's weather varies little across 20 km.
KIGALI = (-1.9441, 30.0619)
# Entries are 3 hours apart; a time further than this from every entry has none.
MAX_GAP = pd.Timedelta(hours=3)


@dataclass
class Forecast:
    """Forecast weather descriptions at UTC times, oldest first."""

    times: List[pd.Timestamp] = field(default_factory=list)
    descriptions: List[str] = field(default_factory=list)

    @classmethod
    def from_json(cls, data: dict) -> Forecast:
        entries = []
        for item in data.get("list", []):
            weather = item.get("weather") or [{}]
            description = str(weather[0].get("description", "")).strip().lower()
            if "dt" in item and description:
                entries.append((pd.Timestamp(int(item["dt"]), unit="s", tz="UTC"), description))
        entries.sort()
        return cls([t for t, _ in entries], [d for _, d in entries])

    def at(self, stamp: pd.Timestamp) -> Optional[str]:
        """The description of the entry nearest ``stamp``, or None when none is close."""
        if not self.times:
            return None
        stamp = pd.Timestamp(stamp).tz_convert("UTC")
        gaps = [abs(time - stamp) for time in self.times]
        best = min(range(len(gaps)), key=gaps.__getitem__)
        return self.descriptions[best] if gaps[best] <= MAX_GAP else None


def fetch_forecast(api_key: Optional[str], lat: float = KIGALI[0], lon: float = KIGALI[1],
                   timeout: float = 20.0) -> Optional[Forecast]:
    """The forecast for (lat, lon), or None without a key or when the request fails."""
    if not api_key:
        log.info("No OPENWEATHER_API_KEY; predictions use the recent weather")
        return None
    query = urllib.parse.urlencode({"lat": lat, "lon": lon, "appid": api_key})
    try:
        with urllib.request.urlopen(f"{FORECAST_URL}?{query}", timeout=timeout) as response:
            forecast = Forecast.from_json(json.load(response))
    except (OSError, ValueError) as exc:
        # The URL holds the key, so only the error type is logged.
        log.warning("Weather forecast unavailable (%s); predictions use the recent weather", type(exc).__name__)
        return None
    log.info("Weather forecast: %d entries", len(forecast.times))
    return forecast
