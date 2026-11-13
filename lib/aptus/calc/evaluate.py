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
from decimal import Decimal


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


DEFAULT_LIMITS = Limits(max_input=200, max_depth=24, max_nodes=200, max_exponent=4096,
                        max_digits=2000, precision=50, shown_digits=12)

# The callable names (one Decimal argument unless noted) and the constants.
FUNCTIONS = ("sqrt", "cbrt", "abs", "round", "floor", "ceil", "ln", "log", "log2", "log10",
             "exp", "sin", "cos", "tan", "asin", "acos", "atan", "fact")
CONSTANTS = ("pi", "e", "tau")


# TODO(phase): limits.max_input first; replace ×·→*, ÷→/, −→-, ^→**, ',' between digits → '.',
#   'x' between numbers → '*'; `(\d+(?:\.\d+)?)% of (expr)` → '(a/100*(b))'; trailing `n%` →
#   '(n/100)'; `fn number` → 'fn(number)'; only [0-9.+\-*/%() a-z_] may remain.
def normalise(q: str) -> str:
    """The query as a Python expression: × · ÷ − ^ and `,` decimal marks replaced, `15% of 80` and
    `x%` rewritten, implicit calls (`sqrt 2`) parenthesised. Raises CalcError for anything that is
    obviously not arithmetic."""
    raise NotImplementedError


# TODO(phase): ast.parse(expr, mode='eval'); count nodes and depth; walk: Expression, BinOp (Add
#   Sub Mult Div FloorDiv Mod Pow), UnaryOp (UAdd USub), Constant (int/float as Decimal(str(v))),
#   Call (Name in FUNCTIONS, one arg, no keywords), Name in CONSTANTS; everything else CalcError;
#   Pow: |exponent| ≤ max_exponent and the estimated digits (log10|base|·exp) ≤ max_digits;
#   division by zero → CalcError; decimal localcontext(prec=precision, traps
#   Overflow/InvalidOperation → CalcError).
def evaluate(expr: str, limits: Limits = DEFAULT_LIMITS) -> Decimal:
    """Evaluate a normalised expression with the ast walker. Raises CalcError / LimitError."""
    _check(isinstance(expr, str), "expr is not a string")
    _check(limits.precision >= limits.shown_digits, "precision below the shown digits")
    raise NotImplementedError


# TODO(phase): normalize(); integral and < 1e15 → full digits; else round to digits significant;
#   strip trailing zeros; scientific beyond ±1e15 or below 1e-6.
def format_number(value: Decimal, digits: int) -> str:
    """A result as shown: integers in full (thin-space thousands groups only in titles), others
    rounded to `digits` significant digits, exponent notation beyond ±1e15."""
    _check(value.is_finite(), "a non-finite result")
    _check(digits > 0, "digits must be positive")
    raise NotImplementedError


# TODO(phase): expr = normalise(q); value = evaluate(expr); Answer('number', '= ' + shown, shown,
#   plain, pretty expr, detail: hex/bin for integers < 2^64, the exact value when rounded).
def answer(q: str, limits: Limits = DEFAULT_LIMITS) -> Answer | None:
    """The arithmetic answer of a query (kind "number"); None when it is not arithmetic,
    LimitError when a limit refuses it (every answer() of the package has this form)."""
    _check(isinstance(q, str), "q is not a string")
    raise NotImplementedError


def _check(cond: object, message: str) -> None:
    """Invariants (phase 6): a broken one is a bug, never user input."""
    if not cond:
        raise AssertionError(f"evaluate invariant: {message}")
