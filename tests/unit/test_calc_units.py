"""aptus-calc units and bases (surfaces/spotlight.md §4)."""
from __future__ import annotations

from decimal import Decimal

import pytest

from aptus.calc import units
from aptus.calc.evaluate import CalcError, LimitError


def conv(q: str) -> str | None:
    ans = units.answer(q, 12)
    return None if ans is None else ans.title


@pytest.mark.parametrize(("q", "title"), [
    ("5 km in mi", "5 km = 3.10685596119 mi"),
    ("1 mi in km", "1 mi = 1.609344 km"),
    ("12 in in cm", "12 in = 30.48 cm"),
    ("6 ft to m", "6 ft = 1.8288 m"),
    ("2 kg in lb", "2 kg = 4.4092452437 lb"),
    ("16 oz in g", "16 oz = 453.59237 g"),
    ("500 g as kg", "500 g = 0.5 kg"),
    ("90 min in h", "90 min = 1.5 h"),
    ("2 h to s", "2 h = 7200 s"),
    ("1 wk in d", "1 wk = 7 d"),
    ("90 km/h in m/s", "90 km/h = 25 m/s"),
    ("60 mph in km/h", "60 mph = 96.56064 km/h"),
    ("1 ha in m2", "1 ha = 10000 m²"),
    ("1 ac in m²", "1 ac = 4046.8564224 m²"),
    ("1 gal in l", "1 gal = 3.785411784 l"),
    ("250 ml in cup", "250 ml = 1.05668820943 cup"),
])
def test_conversions(q: str, title: str) -> None:
    assert conv(q) == title


@pytest.mark.parametrize(("q", "title"), [
    ("20c to f", "20 °C = 68 °F"),
    ("0 °C in k", "0 °C = 273.15 K"),
    ("98.6 f in c", "98.6 °F = 37 °C"),
    ("-40 f in c", "-40 °F = -40 °C"),
    ("300 k to c", "300 K = 26.85 °C"),
    ("100 celsius in fahrenheit", "100 °C = 212 °F"),
])
def test_temperature_offsets(q: str, title: str) -> None:
    assert conv(q) == title


def test_data_units_keep_si_and_iec_apart() -> None:
    assert conv("3 gib in mb") == "3 GiB = 3221.225472 MB"
    assert conv("1 gb in gib") == "1 GB = 0.931322574615 GiB"
    assert conv("1 kib in B") == "1 KiB = 1024 B"
    assert conv("1 kb in B") == "1 kB = 1000 B"
    assert conv("8 mbit in mb") == "8 Mbit = 1 MB"
    assert conv("1 B in bit") == "1 B = 8 bit"
    assert conv("1 mib in kib") == "1 MiB = 1024 KiB"


def test_find_is_case_insensitive_but_keeps_byte_and_bit() -> None:
    assert units.find("KM") is units.find("km")
    assert units.find("B").symbol == "B"
    assert units.find("b").symbol == "bit"
    assert units.find("m").symbol == "m"            # metre, not minute
    assert units.find("min").symbol == "min"
    assert units.find("mi").symbol == "mi"
    assert units.find("Meters").symbol == "m"
    assert units.find("nonsense") is None


def test_no_target_converts_to_a_counterpart_and_lists_common_units() -> None:
    ans = units.answer("5 km", 12)
    assert ans is not None
    assert ans.title == "5 km = 3.10685596119 mi"
    assert ans.kind == "unit"
    assert len(ans.detail) >= 4
    assert ("m", "5000") in ans.detail


def test_detail_lists_other_units() -> None:
    ans = units.answer("3 gib in mb", 12)
    assert ans is not None
    assert ("MiB", "3072") in ans.detail
    assert all(label not in ("GiB", "MB") for label, _ in ans.detail)


@pytest.mark.parametrize("q", [
    "5 km in kg",          # across dimensions
    "5 apples",
    "42",
    "firefox",
    "10m",                 # a timer, not metres
    "5 km in",
    "km in mi",
    "5 in hex",
    "",
    "1.2.3 km in mi",
])
def test_not_a_conversion(q: str) -> None:
    assert units.answer(q, 12) is None


def test_convert_rejects_other_dimensions() -> None:
    with pytest.raises(AssertionError):
        units.convert(Decimal(1), units.find("km"), units.find("kg"))


def test_convert_cuts_repeating_noise() -> None:
    out = units.convert(Decimal(90), units.find("km/h"), units.find("m/s"))
    assert out == Decimal(25)


@pytest.mark.parametrize(("q", "title", "value"), [
    ("0x1f", "0x1f = 31", "31"),
    ("0b1010", "0b1010 = 10", "10"),
    ("0o17", "0o17 = 15", "15"),
    ("255 in hex", "255 = 0xff", "0xff"),
    ("10 in bin", "10 = 0b1010", "0b1010"),
    ("64 to octal", "64 = 0o100", "0o100"),
    ("0xff in dec", "0xff = 255", "255"),
    ("0xff in bin", "0xff = 0b11111111", "0b11111111"),
    ("-255 in hex", "-255 = -0xff", "-0xff"),
])
def test_bases(q: str, title: str, value: str) -> None:
    ans = units.base_answer(q)
    assert ans is not None
    assert (ans.kind, ans.title, ans.value, ans.copy) == ("base", title, value, value)


def test_base_detail_lists_all_four_bases() -> None:
    ans = units.base_answer("255 in hex")
    assert ans is not None
    assert dict(ans.detail) == {"Decimal": "255", "Hex": "0xff", "Binary": "0b11111111",
                                "Octal": "0o377"}


@pytest.mark.parametrize("q", ["42", "0b102", "0xzz", "255 in kg", "12 in", "hex", "0x", "0x1g"])
def test_not_a_base(q: str) -> None:
    assert units.base_answer(q) is None


def test_base_limits() -> None:
    assert units.base_answer(f"{2 ** 127} in hex") is not None
    with pytest.raises(LimitError):
        units.base_answer(f"{2 ** 128} in hex")
    with pytest.raises(LimitError):
        units.base_answer("1" * 300)
    with pytest.raises(LimitError):
        units.answer("1" * 300 + " km in mi", 12)
    assert issubclass(LimitError, CalcError)
