"""aptus-calc dates and time zones (surfaces/spotlight.md §4), with a fixed `now`."""
from __future__ import annotations

from datetime import date, datetime
from zoneinfo import ZoneInfo

import pytest

from aptus.calc import dates
from aptus.calc.evaluate import LimitError

NOW = datetime(2026, 11, 13, 10, 0, tzinfo=ZoneInfo("Europe/Berlin"))   # a Friday
TODAY = NOW.date()


def ans(q: str, now: datetime = NOW):
    return dates.answer(q, now)


def test_days_until_this_year() -> None:
    a = ans("days until 24 dec")
    assert a is not None and a.kind == "date"
    assert (a.title, a.copy) == ("41 days", "41")
    assert ("Date", "Thu 24 Dec 2026") in a.detail


def test_days_until_a_past_day_means_next_year() -> None:
    a = ans("days until 1 jan")
    assert a is not None and a.title == "49 days"     # 1 Jan 2027
    a = ans("days until 12 nov")
    assert a is not None and a.title == "364 days"


def test_days_until_today_and_singular() -> None:
    a = ans("days until 13 nov")
    assert a is not None and a.title == "0 days"
    a = ans("days until tomorrow")
    assert a is not None and a.title == "1 day"


def test_days_until_with_an_explicit_past_year() -> None:
    a = ans("days until 1 jan 2026")
    assert a is not None and a.title == "316 days ago" and a.copy == "-316"


def test_days_since() -> None:
    a = ans("days since 1 jan")
    assert a is not None and a.title == "316 days"
    a = ans("days since 2026-11-01")
    assert a is not None and a.title == "12 days"
    a = ans("days since yesterday")
    assert a is not None and a.title == "1 day"


def test_date_arithmetic() -> None:
    cases = {
        "today + 90 days": "Thu 11 Feb 2027",
        "today - 10 days": "Tue 3 Nov 2026",
        "today + 2 weeks": "Fri 27 Nov 2026",
        "today + 3 months": "Sat 13 Feb 2027",
        "today - 1 month": "Tue 13 Oct 2026",
        "today + 1 year": "Sat 13 Nov 2027",
        "24 dec + 7 days": "Thu 31 Dec 2026",
        "2026-12-24 - 24 d": "Mon 30 Nov 2026",
        "tomorrow + 1 w": "Sat 21 Nov 2026",
    }
    for q, expected in cases.items():
        a = ans(q)
        assert a is not None and a.title == expected, q
    a = ans("today + 90 days")
    assert a is not None and a.copy == "2027-02-11" and a.expr == "today + 90 days"


def test_months_clamp_to_the_month_length() -> None:
    a = ans("31 jan 2027 + 1 month")
    assert a is not None and a.copy == "2027-02-28"
    a = ans("29 feb 2028 + 1 year")
    assert a is not None and a.copy == "2029-02-28"


def test_week_numbers() -> None:
    a = ans("week 12")
    assert a is not None
    assert a.title == "Week 12: 16 Mar – 22 Mar 2026"
    assert ("Monday", "Mon 16 Mar 2026") in a.detail
    a = ans("week")
    assert a is not None and a.title.startswith("Week 46: 9 Nov")
    a = ans("week 1 2027")
    assert a is not None and a.value == "4 Jan – 10 Jan 2027"
    assert ans("week 54") is None and ans("week 0") is None


def test_time_in_a_place() -> None:
    a = ans("14:00 in tokyo")
    assert a is not None and a.kind == "time"
    assert (a.value, a.copy) == ("22:00", "22:00")
    assert ("Offset", "+8 h from local") in a.detail
    a = ans("time in new york")
    assert a is not None and a.title == "04:00 in New York"   # 10:00 Berlin, UTC-5
    assert ("Offset", "-6 h from local") in a.detail


def test_clock_times_with_am_pm_and_day_change() -> None:
    a = ans("2pm in tokyo")
    assert a is not None and a.copy == "22:00"
    a = ans("12am in utc")
    assert a is not None and a.copy == "23:00"
    a = ans("11:30 pm in tokyo")
    assert a is not None and a.value == "07:30 (next day)"
    a = ans("1:00 in los angeles")
    assert a is not None and a.value == "16:00 (previous day)"


def test_summer_time_is_applied() -> None:
    summer = datetime(2026, 7, 1, 10, 0, tzinfo=ZoneInfo("Europe/Berlin"))
    a = ans("time in new york", summer)
    assert a is not None and a.copy == "04:00"          # UTC-4 against UTC+2
    a = ans("time in sydney", summer)
    assert a is not None and a.copy == "18:00"


def test_unknown_place_and_not_dates_are_none() -> None:
    for q in ("time in atlantis", "14:00 in nowhere", "5 in hex", "255 in tokyo", "25:00 in tokyo",
              "days until someday", "days until 31 feb", "today + x days", "week x", "firefox",
              "42", "", "13pm in tokyo", "14:61 in tokyo"):
        assert ans(q) is None, q


def test_places() -> None:
    assert dates.find_place("tokyo") == dates.Place("Tokyo", "Asia/Tokyo")
    assert dates.find_place("New  York").zone == "America/New_York"
    assert dates.find_place("munich").zone == "Europe/Berlin"
    assert dates.find_place("NYC").label == "NYC"
    assert dates.find_place("utc").zone == "UTC"
    assert dates.find_place("europe/paris").zone == "Europe/Paris"
    assert dates.find_place("nowhereville") is None
    assert dates.find_place("") is None


def test_parse_date_forms() -> None:
    p = dates.parse_date
    assert p("24 dec", TODAY) == date(2026, 12, 24)
    assert p("dec 24", TODAY) == date(2026, 12, 24)
    assert p("December 24th, 2027", TODAY) == date(2027, 12, 24)
    assert p("24.12.", TODAY) == date(2026, 12, 24)
    assert p("24.12.2028", TODAY) == date(2028, 12, 24)
    assert p("2026-12-24", TODAY) == date(2026, 12, 24)
    assert p("today", TODAY) == TODAY
    assert p("friday", TODAY) == date(2026, 11, 20)        # the next one, not today
    assert p("fri", TODAY, past=True) == date(2026, 11, 6)
    assert p("29 feb", TODAY) == date(2028, 2, 29)
    assert p("31 feb", TODAY) is None
    assert p("24 foo", TODAY) is None
    assert p("", TODAY) is None


def test_overflowing_dates_are_limit_errors() -> None:
    with pytest.raises(LimitError):
        ans("9999-12-31 + 5 days")


def test_naive_now_is_rejected() -> None:
    with pytest.raises(AssertionError):
        dates.answer("week", datetime(2026, 11, 13, 10, 0))
