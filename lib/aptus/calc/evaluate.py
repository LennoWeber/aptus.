"""Safe arithmetic for aptus-calc (surfaces/spotlight.md §4, §9).

The input is normalised (× ÷ − ^, `15% of 80`, implicit function calls like `sqrt 2`) and parsed
with `ast.parse(mode="eval")`; the tree is walked with a fixed list of node types (numbers, the
binary operators + − × ÷ // % **, unary + −, calls of a fixed function table, a fixed constant
table). Everything else (names, attributes, subscripts, comprehensions, lambdas, strings, …) is
refused. Results are `decimal.Decimal` with a bounded precision; exponents, digit counts, nesting
depth and input length are limited so hostile input cannot hang or exhaust the helper.
"""
from __future__ import annotations

from dataclasses import dataclass, field


@dataclass(frozen=True)
class Answer:
    """One answer of aptus-calc (the JSON line on stdout, minus `seq`)."""
    kind: str                  # "number" | "unit" | "base" | "date" | "time"
    title: str                 # the row title ("= 84", "5 km = 3.10686 mi")
    value: str                 # the result as shown
    copy: str                  # what Enter copies (the plain value)
    expr: str                  # the normalised expression ("12 × (3 + 4)")
    detail: tuple[tuple[str, str], ...] = field(default=())   # (label, value) rows of the preview


class CalcError(ValueError):
    """Not something aptus-calc answers: the reply is {"kind": "none"}."""


class LimitError(CalcError):
    """The input exceeds a limit (length, depth, exponent, digits): also {"kind": "none"}."""


@dataclass(frozen=True)
class Limits:
    """The bounds of one evaluation."""
    max_input: int             # characters of the query
    max_depth: int             # nesting depth of the parsed tree
    max_nodes: int             # nodes in the parsed tree
    max_exponent: int          # |exponent| of a power
    max_digits: int            # digits of any intermediate result (before rounding)
    precision: int             # decimal context precision
    shown_digits: int          # significant digits shown in a title
