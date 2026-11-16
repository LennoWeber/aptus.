"""Unit and base conversions for aptus-calc (surfaces/spotlight.md §4: `5 km in mi`, `20c to f`,
`3 gib in mb`, `90 min in h`, `0x1f`, `255 in hex`, `0b1010`).

Dimensions: length, mass, temperature, data, time, speed, area, volume. Every unit converts to its
dimension's base unit by a factor (and an offset for temperature); a conversion goes through the
base unit. Data units keep SI (kB, MB, …) and IEC (KiB, MiB, …) apart.
"""
from __future__ import annotations

import re
from dataclasses import dataclass, field
from decimal import Decimal, localcontext

from .evaluate import DEFAULT_LIMITS, Answer, LimitError, format_number


@dataclass(frozen=True)
class Unit:
    """One unit of the table."""
    symbol: str                # the canonical symbol shown in results ("km", "°F", "MiB")
    dimension: str             # "length" | "mass" | "temperature" | "data" | "time" | "speed" |
                               # "area" | "volume"
    factor: Decimal            # base units per unit (value_in_base = value · factor + offset)
    offset: Decimal = Decimal(0)
    names: tuple[str, ...] = field(default=())   # every spelling it is typed as, lower case


@dataclass(frozen=True)
class Quantity:
    """A number with its unit."""
    value: Decimal
    unit: Unit


@dataclass(frozen=True)
class Conversion:
    """A parsed `<number> <unit> in|to|as <unit>` (target None: show the dimension's common
    units in the preview, the title converts to the first of them)."""
    source: Quantity
    target: Unit | None


def _row(symbol: str, dimension: str, factor: str, names: str, offset: str = "0") -> Unit:
    """One table row; `names` are the spellings separated by spaces ('_' stands for a space).
    Spellings of four or more letters also get their plural with an added `s`."""
    spelled: list[str] = []
    for name in names.split():
        name = name.replace("_", " ")
        spelled.append(name)
        if len(name) >= 4 and name.isalpha():
            spelled.append(name + "s")
    return Unit(symbol, dimension, Decimal(factor), Decimal(offset), tuple(spelled))


# Base units: m, kg, Rankine (temperature, so every offset is an exact decimal), B, s, km/h (so
# every speed factor is exact), m², l. A temperature is value · factor + offset in Rankine.
UNITS: tuple[Unit, ...] = (
    _row("mm", "length", "0.001", "mm millimeter millimetre"),
    _row("cm", "length", "0.01", "cm centimeter centimetre"),
    _row("m", "length", "1", "m meter metre"),
    _row("km", "length", "1000", "km kilometer kilometre"),
    _row("in", "length", "0.0254", "in inch inches"),
    _row("ft", "length", "0.3048", "ft foot feet"),
    _row("yd", "length", "0.9144", "yd yard"),
    _row("mi", "length", "1609.344", "mi mile"),
    _row("nmi", "length", "1852", "nmi nm nauticalmile"),
    _row("mg", "mass", "0.000001", "mg milligram"),
    _row("g", "mass", "0.001", "g gram"),
    _row("kg", "mass", "1", "kg kilo kilogram"),
    _row("t", "mass", "1000", "t tonne"),
    _row("oz", "mass", "0.028349523125", "oz ounce"),
    _row("lb", "mass", "0.45359237", "lb lbs pound"),
    _row("st", "mass", "6.35029318", "st stone"),
    _row("°C", "temperature", "1.8", "c °c ℃ degc celsius", "491.67"),
    _row("°F", "temperature", "1", "f °f ℉ degf fahrenheit", "459.67"),
    _row("K", "temperature", "1.8", "k kelvin"),
    _row("bit", "data", "0.125", "b bit"),
    _row("B", "data", "1", "byte"),
    _row("kB", "data", "1000", "kb kilobyte"),
    _row("MB", "data", "1000000", "mb megabyte"),
    _row("GB", "data", "1000000000", "gb gigabyte"),
    _row("TB", "data", "1000000000000", "tb terabyte"),
    _row("KiB", "data", "1024", "kib kibibyte"),
    _row("MiB", "data", "1048576", "mib mebibyte"),
    _row("GiB", "data", "1073741824", "gib gibibyte"),
    _row("TiB", "data", "1099511627776", "tib tebibyte"),
    _row("kbit", "data", "125", "kbit kilobit"),
    _row("Mbit", "data", "125000", "mbit megabit"),
    _row("Gbit", "data", "125000000", "gbit gigabit"),
    _row("ms", "time", "0.001", "ms millisecond"),
    _row("s", "time", "1", "s sec second"),
    _row("min", "time", "60", "min minute"),
    _row("h", "time", "3600", "h hr hour"),
    _row("d", "time", "86400", "d day"),
    _row("wk", "time", "604800", "wk w week"),
    _row("mo", "time", "2629746", "mo month"),         # 30.436875 days
    _row("y", "time", "31556952", "y yr year"),         # 365.2425 days
    _row("km/h", "speed", "1", "km/h kmh kph kmph"),
    _row("m/s", "speed", "3.6", "m/s mps"),
    _row("mph", "speed", "1.609344", "mph mi/h"),
    _row("kn", "speed", "1.852", "kn kt knot"),
    _row("mm²", "area", "0.000001", "mm² mm2"),
    _row("cm²", "area", "0.0001", "cm² cm2 sq_cm"),
    _row("m²", "area", "1", "m² m2 sqm sq_m"),
    _row("ha", "area", "10000", "ha hectare"),
    _row("km²", "area", "1000000", "km² km2 sq_km"),
    _row("in²", "area", "0.00064516", "in² in2 sq_in"),
    _row("ft²", "area", "0.09290304", "ft² ft2 sqft sq_ft"),
    _row("ac", "area", "4046.8564224", "ac acre"),
    _row("ml", "volume", "0.001", "ml milliliter millilitre"),
    _row("cl", "volume", "0.01", "cl centiliter centilitre"),
    _row("l", "volume", "1", "l liter litre"),
    _row("m³", "volume", "1000", "m³ m3"),
    _row("tsp", "volume", "0.00492892159375", "tsp teaspoon"),
    _row("tbsp", "volume", "0.01478676478125", "tbsp tablespoon"),
    _row("cup", "volume", "0.2365882365", "cup"),
    _row("fl oz", "volume", "0.0295735295625", "floz fl_oz"),
    _row("gal", "volume", "3.785411784", "gal gallon"),
    _row("pt", "volume", "0.473176473", "pt pint"),
)

# Words that separate source and target: `5 km in mi`, `20c to f`, `3 gib as mb`.
CONNECTORS = ("in", "to", "as", "into", "=")

_BY_NAME: dict[str, Unit] = {}
for _u in UNITS:
    for _n in _u.names:
        _BY_NAME.setdefault(_n, _u)
_BY_SYMBOL = {u.symbol: u for u in UNITS}
_BYTE = _BY_SYMBOL["B"]

# The units shown in the preview of a dimension, and the unit a bare `<n> <unit>` converts to.
COMMON = {
    "length": ("mm", "cm", "m", "km", "in", "ft", "yd", "mi"),
    "mass": ("mg", "g", "kg", "t", "oz", "lb"),
    "temperature": ("°C", "°F", "K"),
    "data": ("B", "kB", "MB", "GB", "KiB", "MiB", "GiB"),
    "time": ("s", "min", "h", "d", "wk", "y"),
    "speed": ("km/h", "m/s", "mph", "kn"),
    "area": ("cm²", "m²", "ha", "km²", "ft²", "ac"),
    "volume": ("ml", "l", "tsp", "tbsp", "cup", "gal"),
}
COUNTERPART = {
    "mm": "in", "cm": "in", "m": "ft", "km": "mi", "in": "cm", "ft": "m", "yd": "m",
    "mi": "km", "nmi": "km", "mg": "g", "g": "oz", "kg": "lb", "t": "kg", "oz": "g",
    "lb": "kg", "st": "kg", "°C": "°F", "°F": "°C", "K": "°C", "bit": "B", "B": "kB",
    "kB": "KiB", "MB": "MiB", "GB": "GiB", "TB": "TiB", "KiB": "kB", "MiB": "MB",
    "GiB": "GB", "TiB": "TB", "kbit": "kB", "Mbit": "MB", "Gbit": "GB", "ms": "s",
    "s": "min", "min": "h", "h": "min", "d": "h", "wk": "d", "mo": "d", "y": "d",
    "m/s": "km/h", "km/h": "mph", "mph": "km/h", "kn": "km/h", "mm²": "cm²", "cm²": "in²",
    "m²": "ft²", "km²": "ha", "ha": "ac", "ac": "ha", "in²": "cm²", "ft²": "m²",
    "ml": "fl oz", "cl": "ml", "l": "gal", "m³": "l", "tsp": "ml", "tbsp": "ml", "cup": "ml",
    "fl oz": "ml", "gal": "l", "pt": "ml",
}

_CONVERSION = re.compile(r"^(-?[\d.,]+)\s*([^\d\s].*?)(?:\s+(?:in|to|as|into|=)\s+(.+))?$")


def find(name: str) -> Unit | None:
    """The unit typed as `name` (case-insensitive except where case matters: `MB` vs `Mb` is not
    distinguished, `m` is metre, `min` minute, `mi` mile; `B` is the byte, `b` the bit)."""
    name = " ".join(name.split())
    if name == "B":
        return _BYTE
    return _BY_NAME.get(name.lower())


def _number(text: str) -> Decimal | None:
    """`12`, `-3.5`, `1,5`, `1,000.5` as a Decimal; None when it is not a number."""
    text = text.replace(",", "") if "." in text else text.replace(",", ".")
    try:
        value = Decimal(text)
    except ArithmeticError:
        return None
    return value if value.is_finite() else None


def parse_conversion(q: str) -> Conversion | None:
    """`<number> <unit> [in|to|as <unit>]`; None when the query is not a conversion."""
    m = _CONVERSION.match(q.strip())
    if m is None:
        return None
    number, source_text, target_text = m.groups()
    value, source = _number(number), find(source_text)
    if value is None or source is None:
        return None
    if target_text is None:
        # `10m` is a timer and `5` is a number: a bare quantity needs a space before its unit.
        return Conversion(Quantity(value, source), None) if q.strip()[len(number)].isspace() \
            else None
    target = find(target_text)
    if target is None or target.dimension != source.dimension:
        return None
    return Conversion(Quantity(value, source), target)


def convert(value: Decimal, source: Unit, target: Unit) -> Decimal:
    """The value in another unit of the same dimension (parse_conversion guarantees it)."""
    _check(source.dimension == target.dimension, "conversion across dimensions")
    _check(source.factor > 0 and target.factor > 0, "a unit without factor")
    with localcontext(prec=30):
        result = (value * source.factor + source.offset - target.offset) / target.factor
    with localcontext(prec=20):                    # cut repeating-decimal noise
        return +result


def answer(q: str, digits: int) -> Answer | None:
    """The conversion answer (kind "unit") with the preview listing the dimension's common units;
    None when the query is not a conversion."""
    if len(q) > DEFAULT_LIMITS.max_input:
        raise LimitError("input too long")
    conv = parse_conversion(q)
    if conv is None:
        return None
    src = conv.source.unit
    dst = conv.target or _BY_SYMBOL[COUNTERPART.get(src.symbol, COMMON[src.dimension][0])]
    value = conv.source.value
    result = convert(value, src, dst)
    shown_in, shown_out = format_number(value, digits), format_number(result, digits)
    detail = tuple(
        (u.symbol, format_number(convert(value, src, u), digits))
        for u in (_BY_SYMBOL[s] for s in COMMON[src.dimension]) if u not in (src, dst))[:6]
    text = f"{shown_out} {dst.symbol}"
    return Answer("unit", f"{shown_in} {src.symbol} = {text}", text, text,
                  f"{shown_in} {src.symbol} → {dst.symbol}", detail)


_BASE_WORDS = {"hex": 16, "hexadecimal": 16, "bin": 2, "binary": 2, "oct": 8, "octal": 8,
               "dec": 10, "decimal": 10}
_PREFIXES = {16: "0x", 2: "0b", 8: "0o", 10: ""}
_LITERAL = re.compile(r"^([+-]?)0([xbo])([0-9a-f]+)$")
_TO_BASE = re.compile(r"^([+-]?(?:0[xbo][0-9a-f]+|\d+))\s+(?:in|to|as|into)\s+([a-z]+)$")
_LITERAL_BASE = {"x": 16, "b": 2, "o": 8}
MAX_BASE_INT = 2 ** 128


def _int_text(sign: str, digits: str, base: int) -> int:
    """The integer of a digit string in `base` (ValueError when a digit does not fit)."""
    n = int(digits, base)
    if n >= MAX_BASE_INT:
        raise LimitError("integer too large")
    return -n if sign == "-" else n


def _in_base(n: int, base: int) -> str:
    sign = "-" if n < 0 else ""
    return sign + _PREFIXES[base] + format(abs(n), {16: "x", 2: "b", 8: "o", 10: "d"}[base])


def base_answer(q: str) -> Answer | None:
    """`0x1f`, `0b1010`, `0o17`, `255 in hex|bin|oct|dec`: kind "base", the preview lists all four
    bases; None when the query is not one."""
    if len(q) > DEFAULT_LIMITS.max_input:
        raise LimitError("input too long")
    s = q.strip().lower()
    base = 10
    if m := _LITERAL.match(s):
        sign, prefix, digits = m.groups()
        try:
            n = _int_text(sign, digits, _LITERAL_BASE[prefix])
        except LimitError:
            raise
        except ValueError:
            return None                            # `0b102`: not a literal
        shown, title_left = str(n), s
    elif m := _TO_BASE.match(s):
        number, word = m.groups()
        if word not in _BASE_WORDS:
            return None
        base = _BASE_WORDS[word]
        lit = _LITERAL.match(number)
        try:
            n = (_int_text(lit[1], lit[3], _LITERAL_BASE[lit[2]]) if lit
                 else _int_text("", number.lstrip("+-"), 10) * (-1 if number[0] == "-" else 1))
        except LimitError:
            raise
        except ValueError:
            return None
        shown, title_left = _in_base(n, base), number
    else:
        return None
    detail = tuple((label, _in_base(n, b)) for label, b in
                   (("Decimal", 10), ("Hex", 16), ("Binary", 2), ("Octal", 8)))
    return Answer("base", f"{title_left} = {shown}", shown, shown, f"{title_left} → {shown}",
                  detail)


def _check(cond: object, message: str) -> None:
    """Invariants (phase 6): a broken one is a bug, never user input."""
    if not cond:
        raise AssertionError(f"units invariant: {message}")
