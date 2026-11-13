"""Unit and base conversions for aptus-calc (surfaces/spotlight.md §4: `5 km in mi`, `20c to f`,
`3 gib in mb`, `90 min in h`, `0x1f`, `255 in hex`, `0b1010`).

Dimensions: length, mass, temperature, data, time, speed, area, volume. Every unit converts to its
dimension's base unit by a factor (and an offset for temperature); a conversion goes through the
base unit. Data units keep SI (kB, MB, …) and IEC (KiB, MiB, …) apart.
"""
from __future__ import annotations

from dataclasses import dataclass, field
from decimal import Decimal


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
