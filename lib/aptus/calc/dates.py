"""Dates and time zones for aptus-calc (surfaces/spotlight.md §4: `days until 24 dec`,
`today + 90 days`, `week 12`, `14:00 in tokyo`, `time in new york`).

Dates are local calendar dates (datetime.date) relative to an injectable `now`, so tests are
deterministic (`now` is timezone-aware, in the local zone). Time zones come from zoneinfo; places are found by a small city table plus the
last component of every IANA zone name (`tokyo` → Asia/Tokyo, `new york` → America/New_York).
"""
from __future__ import annotations

from dataclasses import dataclass
from datetime import date, datetime

from .evaluate import Answer


@dataclass(frozen=True)
class Place:
    """A place a time-zone query names."""
    label: str                 # as shown ("Tokyo", "New York")
    zone: str                  # IANA key ("Asia/Tokyo")


# TODO(phase): munich → Europe/Berlin, frankfurt, hamburg, cologne → Europe/Berlin; san
#   francisco, la, los angeles, seattle → America/Los_Angeles; nyc, boston, washington →
#   America/New_York; beijing → Asia/Shanghai; delhi, mumbai → Asia/Kolkata; sydney; utc/gmt → UTC;
#   … (≈ 40 entries).
# Places whose zone is not the last component of an IANA name (`new york` is, `munich` is not).
CITIES: dict[str, str] = {}

MONTHS = ("jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec")


# TODO(phase): CITIES first; then zoneinfo.available_timezones() last components (cached dict),
#   '_' → ' ', case-insensitive.
def find_place(name: str) -> Place | None:
    """The place a name refers to: the city table, then every IANA zone's last component with `_`
    as a space (case-insensitive)."""
    raise NotImplementedError


# TODO(phase): regexes in order; month names (3+ letters); a past day-month without year → next
#   year; invalid dates → None.
def parse_date(text: str, today: date) -> date | None:
    """`24 dec`, `dec 24`, `24.12.`, `24.12.2026`, `2026-12-24`, `today`, `tomorrow`, a weekday
    (the next one): the date (a day-month without year is the next such day from today)."""
    _check(isinstance(today, date), "today is not a date")
    raise NotImplementedError


# TODO(phase): days until/since → (date − today).days with 'n days' title and detail
#   weeks/weekday; ± n days|weeks|months (months via calendar clamping); week n → ISO week n of
#   this year (Mon–Sun dates); `time in <place>` and `HH:MM [am|pm] in <place>` (local → place)
#   with zoneinfo; offset detail.
def answer(q: str, now: datetime) -> Answer | None:
    """`days until <date>`, `days since <date>`, `today|<date> ± <n> days|weeks|months`,
    `week <n>` (its Monday–Sunday), `week` (today's ISO week): kind "date"; `<HH:MM> in <place>`,
    `time in <place>`: kind "time" (with the offset to local time in the detail); None when the
    query is none of these."""
    _check(now.tzinfo is not None, "now must be timezone-aware")
    raise NotImplementedError


def _check(cond: object, message: str) -> None:
    """Invariants (phase 6): a broken one is a bug, never user input."""
    if not cond:
        raise AssertionError(f"dates invariant: {message}")
