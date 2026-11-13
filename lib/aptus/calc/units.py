"""Unit and base conversions for aptus-calc (surfaces/spotlight.md §4: `5 km in mi`, `20c to f`,
`3 gib in mb`, `90 min in h`, `0x1f`, `255 in hex`, `0b1010`).

Dimensions: length, mass, temperature, data, time, speed, area, volume. Every unit converts to its
dimension's base unit by a factor (and an offset for temperature); a conversion goes through the
base unit. Data units keep SI (kB, MB, …) and IEC (KiB, MiB, …) apart.
"""
from __future__ import annotations

from dataclasses import dataclass, field
from decimal import Decimal

from .evaluate import Answer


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


# The table, built once from (symbol, dimension, factor, offset, names) rows.
UNITS: tuple[Unit, ...] = ()

# Words that separate source and target: `5 km in mi`, `20c to f`, `3 gib as mb`.
CONNECTORS = ("in", "to", "as", "into", "=")


def find(name: str) -> Unit | None:
    """The unit typed as `name` (case-insensitive except where case matters: `MB` vs `Mb` is not
    distinguished, `m` is metre, `min` minute, `mi` mile)."""
    raise NotImplementedError


def parse_conversion(q: str) -> Conversion | None:
    """`<number> <unit> [in|to|as <unit>]`; None when the query is not a conversion."""
    raise NotImplementedError


def convert(value: Decimal, source: Unit, target: Unit) -> Decimal:
    """The value in another unit of the same dimension; CalcError across dimensions."""
    raise NotImplementedError


def answer(q: str, digits: int) -> Answer | None:
    """The conversion answer (kind "unit") with the preview listing the dimension's common units;
    None when the query is not a conversion."""
    raise NotImplementedError


def base_answer(q: str) -> Answer | None:
    """`0x1f`, `0b1010`, `0o17`, `255 in hex|bin|oct|dec`: kind "base", the preview lists all four
    bases; None when the query is not one."""
    raise NotImplementedError
