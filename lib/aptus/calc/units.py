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


# TODO(phase): rows per dimension (base units: m, kg, K, B, s, m/s, m², m³): length mm cm m km in
#   ft yd mi nmi; mass mg g kg t oz lb st; temperature °C °F K (offsets); data b B kB MB GB TB KiB
#   MiB GiB TiB bit kbit Mbit Gbit; time ms s min h d wk mo(30.436875 d) y(365.2425 d); speed m/s
#   km/h mph kn; area mm² cm² m² ha km² in² ft² ac; volume ml cl l m³ tsp tbsp cup floz gal pt.
# The table, built once from (symbol, dimension, factor, offset, names) rows.
UNITS: tuple[Unit, ...] = ()

# Words that separate source and target: `5 km in mi`, `20c to f`, `3 gib as mb`.
CONNECTORS = ("in", "to", "as", "into", "=")


# TODO(phase): lower-case lookup in a names dict built once; case-sensitive pairs only for data
#   (b bit vs B byte) and m/M? (m metre, M not a unit).
def find(name: str) -> Unit | None:
    """The unit typed as `name` (case-insensitive except where case matters: `MB` vs `Mb` is not
    distinguished, `m` is metre, `min` minute, `mi` mile)."""
    raise NotImplementedError


# TODO(phase): regex `^(-?[\d.,]+)\s*([^\d\s].*?)(?:\s+(?:in|to|as|into|=)\s+(.+))?$`; both units
#   must exist and share the dimension (target optional only when the source has a unit and the
#   query has more than the number).
def parse_conversion(q: str) -> Conversion | None:
    """`<number> <unit> [in|to|as <unit>]`; None when the query is not a conversion."""
    raise NotImplementedError


# TODO(phase): (v·f_src + o_src − o_dst) / f_dst in Decimal with prec 30.
def convert(value: Decimal, source: Unit, target: Unit) -> Decimal:
    """The value in another unit of the same dimension; CalcError across dimensions."""
    _check(source.dimension == target.dimension, "conversion across dimensions")
    _check(source.factor > 0 and target.factor > 0, "a unit without factor")
    raise NotImplementedError


# TODO(phase): Answer('unit', f'{v} {src} = {r} {dst}', r, r, expr, detail: the same value in the
#   dimension's 4–6 common units).
def answer(q: str, digits: int) -> Answer | None:
    """The conversion answer (kind "unit") with the preview listing the dimension's common units;
    None when the query is not a conversion."""
    raise NotImplementedError


# TODO(phase): `0x…`/`0b…`/`0o…` literal alone, or `<int> in
#   hex|bin|oct|dec|binary|octal|decimal`; ints up to 2^128; detail rows dec/hex/bin/oct.
def base_answer(q: str) -> Answer | None:
    """`0x1f`, `0b1010`, `0o17`, `255 in hex|bin|oct|dec`: kind "base", the preview lists all four
    bases; None when the query is not one."""
    raise NotImplementedError


def _check(cond: object, message: str) -> None:
    """Invariants (phase 6): a broken one is a bug, never user input."""
    if not cond:
        raise AssertionError(f"units invariant: {message}")
