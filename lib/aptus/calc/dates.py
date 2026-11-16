"""Dates and time zones for aptus-calc (surfaces/spotlight.md §4: `days until 24 dec`,
`today + 90 days`, `week 12`, `14:00 in tokyo`, `time in new york`).

Dates are local calendar dates (datetime.date) relative to an injectable `now`, so tests are
deterministic (`now` is timezone-aware, in the local zone). Time zones come from zoneinfo; places are found by a small city table plus the
last component of every IANA zone name (`tokyo` → Asia/Tokyo, `new york` → America/New_York).
"""
from __future__ import annotations

import calendar
import re
from dataclasses import dataclass
from datetime import date, datetime, time, timedelta
from functools import cache
from zoneinfo import ZoneInfo, ZoneInfoNotFoundError, available_timezones

from .evaluate import DEFAULT_LIMITS, Answer, LimitError


@dataclass(frozen=True)
class Place:
    """A place a time-zone query names."""
    label: str                 # as shown ("Tokyo", "New York")
    zone: str                  # IANA key ("Asia/Tokyo")


# Places whose zone is not the last component of an IANA name (`new york` is, `munich` is not).
CITIES: dict[str, str] = {
    "munich": "Europe/Berlin", "frankfurt": "Europe/Berlin", "hamburg": "Europe/Berlin",
    "cologne": "Europe/Berlin", "stuttgart": "Europe/Berlin", "germany": "Europe/Berlin",
    "vienna": "Europe/Vienna", "zurich": "Europe/Zurich", "geneva": "Europe/Zurich",
    "milan": "Europe/Rome", "venice": "Europe/Rome", "barcelona": "Europe/Madrid",
    "gothenburg": "Europe/Stockholm", "kyiv": "Europe/Kyiv", "kiev": "Europe/Kyiv",
    "san francisco": "America/Los_Angeles", "sf": "America/Los_Angeles",
    "la": "America/Los_Angeles", "los angeles": "America/Los_Angeles",
    "seattle": "America/Los_Angeles", "portland": "America/Los_Angeles",
    "san diego": "America/Los_Angeles", "las vegas": "America/Los_Angeles",
    "nyc": "America/New_York", "boston": "America/New_York", "washington": "America/New_York",
    "miami": "America/New_York", "atlanta": "America/New_York", "philadelphia": "America/New_York",
    "houston": "America/Chicago", "dallas": "America/Chicago", "austin": "America/Chicago",
    "montreal": "America/Toronto", "silicon valley": "America/Los_Angeles",
    "beijing": "Asia/Shanghai", "china": "Asia/Shanghai", "shenzhen": "Asia/Shanghai",
    "delhi": "Asia/Kolkata", "mumbai": "Asia/Kolkata", "bangalore": "Asia/Kolkata",
    "india": "Asia/Kolkata", "seoul": "Asia/Seoul", "osaka": "Asia/Tokyo", "japan": "Asia/Tokyo",
    "dubai": "Asia/Dubai", "bangkok": "Asia/Bangkok", "melbourne": "Australia/Melbourne",
    "sydney": "Australia/Sydney", "auckland": "Pacific/Auckland",
    "utc": "UTC", "gmt": "UTC", "zulu": "UTC",
}

MONTHS = ("jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec")
_MONTH_NAMES = ("january", "february", "march", "april", "may", "june", "july", "august",
                "september", "october", "november", "december")
_WEEKDAYS = ("monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday")


@cache
def _zone_index() -> dict[str, Place]:
    """Every IANA zone by lower-case last component (`new york`) and by full key."""
    index: dict[str, Place] = {}
    for key in sorted(available_timezones()):
        label = key.rsplit("/", 1)[-1].replace("_", " ")
        index.setdefault(label.lower(), Place(label, key))
        index.setdefault(key.lower(), Place(label, key))
    return index


def find_place(name: str) -> Place | None:
    """The place a name refers to: the city table, then every IANA zone's last component with `_`
    as a space (case-insensitive)."""
    key = " ".join(name.lower().split())
    if not key or len(key) > 60:
        return None
    if key in CITIES:
        place = Place(key.upper() if len(key) <= 3 else key.title(), CITIES[key])
    else:
        place = _zone_index().get(key)
    if place is None:
        return None
    try:
        ZoneInfo(place.zone)
    except (ZoneInfoNotFoundError, ValueError, OSError):
        return None
    return place


def _month(name: str) -> int | None:
    """The month number (1–12) of `dec`, `december`, `sept`; None for anything else."""
    name = name.rstrip(".")
    if len(name) < 3:
        return None
    return next((i + 1 for i, full in enumerate(_MONTH_NAMES) if full.startswith(name)), None)


def _weekday(name: str) -> int | None:
    """The weekday number (Monday 0) of `fri`, `friday`; None for anything else."""
    if len(name) < 3:
        return None
    return next((i for i, full in enumerate(_WEEKDAYS) if full.startswith(name)), None)


def _day_month(day: int, month: int, today: date, past: bool) -> date | None:
    """The nearest such day from today on (or back from today with `past`), leap days included."""
    step = -1 if past else 1
    for year in range(today.year, today.year + 9 * step, step):
        try:
            d = date(year, month, day)
        except ValueError:
            continue
        if (d <= today) if past else (d >= today):
            return d
    return None


_ISO = re.compile(r"(\d{4})-(\d{1,2})-(\d{1,2})")
_DOTTED = re.compile(r"(\d{1,2})\.(\d{1,2})\.(?:(\d{4}))?")
_DAY_NAME = re.compile(r"(\d{1,2})(?:st|nd|rd|th)?\.?\s+([a-z]{3,9})\.?(?:,?\s+(\d{4}))?")
_NAME_DAY = re.compile(r"([a-z]{3,9})\.?\s+(\d{1,2})(?:st|nd|rd|th)?(?:,?\s+(\d{4}))?")


def parse_date(text: str, today: date, *, past: bool = False) -> date | None:
    """`24 dec`, `dec 24`, `24.12.`, `24.12.2026`, `2026-12-24`, `today`, `tomorrow`, a weekday
    (the next one): the date (a day-month without year is the next such day from today; with
    `past` the most recent one, and a weekday the last one)."""
    _check(isinstance(today, date), "today is not a date")
    t = " ".join(text.lower().split())
    if t in ("today", "now"):
        return today
    if t in ("tomorrow", "yesterday"):
        return today + timedelta(days=1 if t == "tomorrow" else -1)
    if t.isalpha() and (wd := _weekday(t)) is not None and _month(t) is None:
        gap = (today.weekday() - wd) % 7 or 7 if past else (wd - today.weekday()) % 7 or 7
        return today + timedelta(days=-gap if past else gap)
    if m := _ISO.fullmatch(t):
        year, month, day = (int(g) for g in m.groups())
        return _build(year, month, day)
    if m := _DOTTED.fullmatch(t):
        day, month = int(m[1]), int(m[2])
    elif m := _DAY_NAME.fullmatch(t):
        day, month = int(m[1]), _month(m[2])
    elif m := _NAME_DAY.fullmatch(t):
        day, month = int(m[2]), _month(m[1])
    else:
        return None
    if month is None:
        return None
    if m[3]:
        return _build(int(m[3]), month, day)
    return _day_month(day, month, today, past)


def _build(year: int, month: int, day: int) -> date | None:
    """date(year, month, day), None when invalid."""
    try:
        return date(year, month, day)
    except ValueError:
        return None


def _fmt(d: date) -> str:
    """`Thu 24 Dec 2026`."""
    return f"{_WEEKDAYS[d.weekday()][:3].title()} {d.day} {MONTHS[d.month - 1].title()} {d.year}"


def _add_months(d: date, n: int) -> date:
    """d plus n calendar months, the day clamped to the month's length (31 Jan + 1 → 28 Feb)."""
    year, month = divmod(d.year * 12 + d.month - 1 + n, 12)
    return date(year, month + 1, min(d.day, calendar.monthrange(year, month + 1)[1]))


def _plural(n: int, word: str) -> str:
    return f"{n} {word}" if n == 1 else f"{n} {word}s"


def _date_answer(title: str, value: str, copy: str, expr: str, d: date, today: date,
                 extra: tuple[tuple[str, str], ...] = ()) -> Answer:
    """A date answer with the common detail rows (the date, its ISO week, distance to today)."""
    delta = (d - today).days
    near = ("today" if delta == 0 else f"in {_plural(delta, 'day')}" if delta > 0
            else f"{_plural(-delta, 'day')} ago")
    detail = extra + (("Date", _fmt(d)), ("ISO week", f"Week {d.isocalendar().week}"),
                      ("Distance", near))
    return Answer("date", title, value, copy, expr, detail)


_UNTIL = re.compile(r"(?:how many )?days? (?:until|till|to|left until) (.+)")
_SINCE = re.compile(r"days? since (.+)")
_OFFSET = re.compile(r"(.+?)\s*([+-])\s*(\d{1,6})\s*(days?|d|weeks?|w|months?|mo|years?|y)")
_WEEK = re.compile(r"(?:week|kw|cw)(?: (\d{1,2}))?(?: (\d{4}))?")
_TIME_NOW = re.compile(r"(?:the )?(?:current )?time (?:in|at) (.+)")
_TIME_AT = re.compile(r"(\d{1,2})(?::(\d{2}))?\s*(am|pm)?\s+(?:in|to|at)\s+(.+)")


def answer(q: str, now: datetime) -> Answer | None:
    """`days until <date>`, `days since <date>`, `today|<date> ± <n> days|weeks|months`,
    `week <n>` (its Monday–Sunday), `week` (today's ISO week): kind "date"; `<HH:MM> in <place>`,
    `time in <place>`: kind "time" (with the offset to local time in the detail); None when the
    query is none of these."""
    _check(now.tzinfo is not None, "now must be timezone-aware")
    if len(q) > DEFAULT_LIMITS.max_input:
        raise LimitError("input too long")
    t = " ".join(q.lower().split())
    today = now.date()
    try:
        if m := _UNTIL.fullmatch(t):
            d = parse_date(m[1], today)
            return None if d is None else _days(d, today, (d - today).days, "until")
        if m := _SINCE.fullmatch(t):
            d = parse_date(m[1], today, past=True)
            return None if d is None else _days(d, today, (today - d).days, "since")
        if m := _OFFSET.fullmatch(t):
            return _offset(m, today)
        if m := _WEEK.fullmatch(t):
            return _week(m, today)
        if m := _TIME_NOW.fullmatch(t):
            return _time(None, m[1], now)
        if m := _TIME_AT.fullmatch(t):
            return _time_at(m, now)
    except OverflowError as exc:                # a date beyond year 9999
        raise LimitError("date out of range") from exc
    return None


def _days(d: date, today: date, n: int, word: str) -> Answer:
    """`days until|since <date>`: n is the signed count in the asked direction."""
    if word == "until":
        title = _plural(n, "day") if n >= 0 else f"{_plural(-n, 'day')} ago"
    else:
        title = _plural(n, "day") if n >= 0 else f"in {_plural(-n, 'day')}"
    weeks, rest = divmod(abs(n), 7)
    return _date_answer(title, title, str(n), f"days {word} {_fmt(d)}", d, today,
                        (("Weeks", f"{_plural(weeks, 'week')} {_plural(rest, 'day')}"),))


def _offset(m: re.Match[str], today: date) -> Answer | None:
    """`<date> ± <n> days|weeks|months|years`."""
    base = parse_date(m[1], today)
    if base is None:
        return None
    n = int(m[3]) * (1 if m[2] == "+" else -1)
    unit = m[4]
    if unit.startswith("d"):
        d = base + timedelta(days=n)
    elif unit.startswith("w"):
        d = base + timedelta(weeks=n)
    elif unit.startswith("m"):
        d = _add_months(base, n)
    else:
        d = _add_months(base, 12 * n)
    shown = _fmt(d)
    sign = "+" if n >= 0 else "−"
    expr = f"{m[1]} {sign} {abs(n)} {unit}"
    return _date_answer(shown, shown, d.isoformat(), expr, d, today, (("ISO", d.isoformat()),))


def _week(m: re.Match[str], today: date) -> Answer | None:
    """`week`, `week 12`, `week 12 2027`: the Monday–Sunday of an ISO week."""
    year = int(m[2]) if m[2] else today.isocalendar().year
    number = int(m[1]) if m[1] else today.isocalendar().week
    try:
        monday = date.fromisocalendar(year, number, 1)
    except ValueError:
        return None
    sunday = monday + timedelta(days=6)
    span = (f"{monday.day} {MONTHS[monday.month - 1].title()} – "
            f"{sunday.day} {MONTHS[sunday.month - 1].title()} {sunday.year}")
    return Answer("date", f"Week {number}: {span}", span, span, f"week {number} {year}",
                  (("Monday", _fmt(monday)), ("Sunday", _fmt(sunday))))


def _time_at(m: re.Match[str], now: datetime) -> Answer | None:
    """`14:00 in tokyo`, `2pm in tokyo`: a clock time here, as it reads in a place."""
    hour, minute, meridiem = int(m[1]), int(m[2] or 0), m[3]
    if m[2] is None and meridiem is None:
        return None                             # `5 in hex` and friends are no clock times
    if meridiem:
        if not 1 <= hour <= 12:
            return None
        hour = hour % 12 + (12 if meridiem == "pm" else 0)
    if hour > 23 or minute > 59:
        return None
    return _time((hour, minute), m[4], now)


def _time(clock: tuple[int, int] | None, name: str, now: datetime) -> Answer | None:
    """The time in a place: now (`clock` None) or a local clock time of today."""
    place = find_place(name)
    if place is None:
        return None
    local = now if clock is None else datetime.combine(
        now.date(), time(*clock), tzinfo=now.tzinfo)
    there = local.astimezone(ZoneInfo(place.zone))
    diff = (there.utcoffset() - local.utcoffset()).total_seconds() / 3600   # type: ignore[operator]
    offset = "same as local" if diff == 0 else f"{diff:+g} h from local"
    hhmm = there.strftime("%H:%M")
    day = {1: " (next day)", -1: " (previous day)"}.get((there.date() - local.date()).days, "")
    title = f"{hhmm} in {place.label}{day}" if clock is None else \
        f"{local:%H:%M} here = {hhmm} in {place.label}{day}"
    expr = f"time in {place.label}" if clock is None else f"{local:%H:%M} → {place.label}"
    utc = there.utcoffset().total_seconds() / 3600                          # type: ignore[union-attr]
    detail = (("Offset", offset), ("Date", _fmt(there.date())),
              ("Zone", f"{place.zone} (UTC{utc:+g})"))
    return Answer("time", title, hhmm + day, hhmm, expr, detail)


def _check(cond: object, message: str) -> None:
    """Invariants (phase 6): a broken one is a bug, never user input."""
    if not cond:
        raise AssertionError(f"dates invariant: {message}")
