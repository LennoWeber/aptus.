"""Dates and time zones for aptus-calc (surfaces/spotlight.md §4: `days until 24 dec`,
`today + 90 days`, `week 12`, `14:00 in tokyo`, `time in new york`).

Dates are local calendar dates (datetime.date) relative to an injectable `now`, so tests are
deterministic. Time zones come from zoneinfo; places are found by a small city table plus the
last component of every IANA zone name (`tokyo` → Asia/Tokyo, `new york` → America/New_York).
"""
from __future__ import annotations

from dataclasses import dataclass


@dataclass(frozen=True)
class Place:
    """A place a time-zone query names."""
    label: str                 # as shown ("Tokyo", "New York")
    zone: str                  # IANA key ("Asia/Tokyo")
