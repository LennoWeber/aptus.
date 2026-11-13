"""Safe arithmetic for aptus-calc (surfaces/spotlight.md §4, §9).

The input is normalised (× ÷ − ^, `15% of 80`, implicit function calls like `sqrt 2`) and parsed
with `ast.parse(mode="eval")`; the tree is walked with a fixed list of node types (numbers, the
binary operators + − × ÷ // % **, unary + −, calls of a fixed function table, a fixed constant
table). Everything else (names, attributes, subscripts, comprehensions, lambdas, strings, …) is
refused. Results are `decimal.Decimal` with a bounded precision; exponents, digit counts, nesting
depth and input length are limited so hostile input cannot hang or exhaust the helper.
"""
from __future__ import annotations

import ast
import math
import re
from dataclasses import dataclass, field
from decimal import (ROUND_CEILING, ROUND_FLOOR, ROUND_HALF_UP, Decimal, DecimalException,
                     localcontext)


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


_NUM = r"\d+(?:\.\d+)?"
_TOKEN = re.compile(rf"{_NUM}|[a-z_0-9]+|\*\*|//|[-+*/%()]")
_ALLOWED = re.compile(r"[0-9.+\-*/%() a-z_]*")
_ONLY_VALUE = re.compile(rf"[+-]?(?:{_NUM}|[a-z]+)")
_FUNC_ARG = re.compile(rf"\b({'|'.join(sorted(FUNCTIONS, key=len, reverse=True))})\s+"
                       rf"(-?{_NUM}|pi|tau|e)\b")
_PERCENT_OF = re.compile(rf"({_NUM})\s*%\s*of\s+(.+)")
_PERCENT_END = re.compile(rf"({_NUM})\s*%$")
_OPERATORS = {"+": "+", "-": "−", "*": "×", "/": "÷", "//": "//"}

_CONST_VALUES = {
    "pi": Decimal("3.14159265358979323846264338327950288419716939937510"),
    "e": Decimal("2.71828182845904523536028747135266249775724709369995"),
    "tau": Decimal("6.28318530717958647692528676655900576839433879875021"),
}
_THIN = " "                               # thousands separator in titles


def _symbols(q: str, limits: Limits) -> str:
    """The query lower-cased, typographic and locale symbols replaced, nothing rewritten yet."""
    if len(q) > limits.max_input:
        raise LimitError("input too long")
    s = q.strip().lower().lstrip("=").strip()
    for old, new in (("×", "*"), ("·", "*"), ("÷", "/"), ("−", "-"), ("–", "-"), ("^", "**")):
        s = s.replace(old, new)
    s = re.sub(r"(?<=\d),(?=\d)", ".", s)
    return re.sub(r"(?<=[\d)])\s*x\s*(?=[\d(])", "*", s)


def normalise(q: str, limits: Limits = DEFAULT_LIMITS) -> str:
    """The query as a Python expression: × · ÷ − ^ and `,` decimal marks replaced, `15% of 80` and
    `x%` rewritten, implicit calls (`sqrt 2`) parenthesised. Raises CalcError for anything that is
    obviously not arithmetic."""
    s = _symbols(q, limits)
    s = _PERCENT_OF.sub(r"(\1/100*(\2))", s)
    s = _PERCENT_END.sub(r"(\1/100)", s)
    s = _FUNC_ARG.sub(r"\1(\2)", s)
    if not s or not _ALLOWED.fullmatch(s):
        raise CalcError("not arithmetic")
    return s


def pretty(q: str, limits: Limits = DEFAULT_LIMITS) -> str:
    """The expression for display: `12 × (3 + 4)`, `2^10`, `15% of 80`."""
    s = _symbols(q, limits)
    toks = _TOKEN.findall(s)
    if "".join(toks) != s.replace(" ", ""):
        return " ".join(s.split())
    out, prev = "", ""
    for i, tok in enumerate(toks):
        nxt = toks[i + 1] if i + 1 < len(toks) else ""
        value_end = bool(prev) and (prev[0].isalnum() or prev in (")", "%"))
        if tok == "**":
            out += "^"
        elif tok in ("+", "-") and not value_end:      # a sign sticks to its operand
            out += _OPERATORS[tok]
        elif tok in _OPERATORS:
            out += f" {_OPERATORS[tok]} "
        elif tok == "%":
            postfix = value_end and (not nxt or nxt == "of" or nxt in (")", "+", "-", "*", "/"))
            out += "%" if postfix else " % "
            if not postfix:
                tok = "*"                          # an operator for the next token's spacing
        elif tok == "(":
            out += ("" if prev in FUNCTIONS or not value_end else " ") + "("
        elif tok == ")":
            out += ")"
        else:
            out += (" " if value_end else "") + tok
        prev = tok
    return out.strip()


def _need(cond: bool, message: str) -> None:
    """Refuse an expression (CalcError) unless `cond` holds."""
    if not cond:
        raise CalcError(message)


class _Walker:
    """The fixed-node evaluator of one expression (the only code that computes)."""

    def __init__(self, limits: Limits) -> None:
        self.limits = limits

    def size(self, v: Decimal) -> Decimal:
        """A finite result within the digit limit, else CalcError / LimitError."""
        _need(v.is_finite(), "non-finite result")
        if v.adjusted() >= self.limits.max_digits:
            raise LimitError("result too large")
        return v

    def node(self, n: ast.AST, depth: int) -> Decimal:
        """The value of one node; only the allow-listed node types are understood."""
        if depth > self.limits.max_depth:
            raise LimitError("nested too deeply")
        if isinstance(n, ast.Expression):
            return self.node(n.body, depth + 1)
        if isinstance(n, ast.Constant):
            _need(type(n.value) in (int, float), "unsupported constant")
            return self.size(Decimal(str(n.value)))
        if isinstance(n, ast.Name):
            _need(n.id in CONSTANTS, "unknown name")
            return _CONST_VALUES[n.id]
        if isinstance(n, ast.UnaryOp):
            _need(isinstance(n.op, (ast.UAdd, ast.USub)), "unsupported operator")
            v = self.node(n.operand, depth + 1)
            return -v if isinstance(n.op, ast.USub) else v
        if isinstance(n, ast.BinOp):
            return self.binop(n, depth)
        if isinstance(n, ast.Call):
            _need(isinstance(n.func, ast.Name) and n.func.id in FUNCTIONS, "unknown function")
            _need(len(n.args) == 1 and not n.keywords, "one argument only")
            v = self.call(n.func.id, self.node(n.args[0], depth + 1))
            return v if n.func.id == "fact" else self.size(v)    # fact(1000) is long but exact
        raise CalcError("unsupported syntax")

    def binop(self, n: ast.BinOp, depth: int) -> Decimal:
        """+ − × ÷ // % ** of two operands."""
        a = self.node(n.left, depth + 1)
        b = self.node(n.right, depth + 1)
        op = n.op
        if isinstance(op, ast.Add):
            return self.size(a + b)
        if isinstance(op, ast.Sub):
            return self.size(a - b)
        if isinstance(op, ast.Mult):
            return self.size(a * b)
        if isinstance(op, ast.Pow):
            return self.size(self.power(a, b))
        _need(isinstance(op, (ast.Div, ast.FloorDiv, ast.Mod)), "unsupported operator")
        _need(b != 0, "division by zero")
        if isinstance(op, ast.Div):
            return self.size(a / b)
        quot, rem = a // b, a % b                  # Decimal truncates; Python floors
        if rem != 0 and (rem < 0) != (b < 0):
            quot, rem = quot - 1, rem + b
        return self.size(quot if isinstance(op, ast.FloorDiv) else rem)

    def power(self, a: Decimal, b: Decimal) -> Decimal:
        """a ** b with bounded exponent and size (non-integer powers at the lower precision)."""
        if abs(b) > self.limits.max_exponent:
            raise LimitError("exponent too large")
        if b > 0 and a != 0 and (a.adjusted() + 1) * b > self.limits.max_digits + 1:
            raise LimitError("result too large")
        if b == b.to_integral_value():
            return a ** b
        with localcontext(prec=self.limits.precision):
            return a ** b

    def call(self, name: str, x: Decimal) -> Decimal:
        """A function of the table (transcendental ones at the lower precision)."""
        if name == "abs":
            return abs(x)
        if name in ("floor", "ceil", "round"):
            mode = {"floor": ROUND_FLOOR, "ceil": ROUND_CEILING, "round": ROUND_HALF_UP}[name]
            return x.to_integral_value(rounding=mode)
        if name == "fact":
            _need(x == x.to_integral_value() and x >= 0, "factorial of a non-integer")
            if x > 1000:
                raise LimitError("factorial too large")
            return Decimal(math.factorial(int(x)))
        with localcontext(prec=self.limits.precision):
            if name == "sqrt":
                _need(x >= 0, "square root of a negative number")
                return x.sqrt()
            if name == "cbrt":
                root = abs(x) ** (Decimal(1) / 3) if x else Decimal(0)
                near = root.to_integral_value()
                root = near if near ** 3 == abs(x) else root      # exact for perfect cubes
                return -root if x < 0 else root
            if name == "exp":
                _need(x < self.limits.max_digits, "exponent too large")
                return x.exp()
            if name in ("ln", "log", "log10", "log2"):
                _need(x > 0, "logarithm of a non-positive number")
                if name == "ln":
                    return x.ln()
                return x.ln() / Decimal(2).ln() if name == "log2" else x.log10()
        # Trigonometry has no Decimal form: through float, rounding noise cut off.
        try:
            y = getattr(math, name)(float(x))
        except (ValueError, OverflowError) as exc:
            raise CalcError("outside the domain") from exc
        return Decimal(0) if abs(y) < 1e-15 else Decimal(repr(y))


def evaluate(expr: str, limits: Limits = DEFAULT_LIMITS) -> Decimal:
    """Evaluate a normalised expression with the ast walker. Raises CalcError / LimitError."""
    _check(isinstance(expr, str), "expr is not a string")
    _check(limits.precision >= limits.shown_digits, "precision below the shown digits")
    if len(expr) > limits.max_input:
        raise LimitError("input too long")
    try:
        tree = ast.parse(expr, mode="eval")
    except (SyntaxError, ValueError, RecursionError, MemoryError) as exc:
        raise CalcError("does not parse") from exc
    if sum(1 for _ in ast.walk(tree)) > limits.max_nodes:
        raise LimitError("too many nodes")
    try:
        # Integer arithmetic is exact up to max_digits; Overflow, InvalidOperation and
        # DivisionByZero trap (the default) and become CalcError.
        with localcontext(prec=limits.max_digits):
            value = _Walker(limits).node(tree, 0)
            if value != value.to_integral_value():
                with localcontext(prec=limits.precision):
                    value = +value
    except RecursionError as exc:
        raise LimitError("nested too deeply") from exc
    except DecimalException as exc:
        raise CalcError("undefined result") from exc
    return value


def _is_int(value: Decimal) -> bool:
    return value == value.to_integral_value()


def format_number(value: Decimal, digits: int) -> str:
    """A result as shown: integers in full (thin-space thousands groups only in titles), others
    rounded to `digits` significant digits, exponent notation beyond ±1e15."""
    _check(value.is_finite(), "a non-finite result")
    _check(digits > 0, "digits must be positive")
    if value == 0:
        return "0"
    if _is_int(value) and value.adjusted() < 15:
        return str(int(value))
    with localcontext(prec=digits):
        r = (+value).normalize()
    if r.adjusted() >= 15 or r.adjusted() < -6:
        return format(r, "e").replace("e+", "e")
    return format(r, "f")


def plain(value: Decimal, digits: int) -> str:
    """The value for the clipboard: integers with every digit (up to 60), others as shown."""
    if _is_int(value) and value.adjusted() < 60:
        return str(int(value))
    return format_number(value, digits)


def answer(q: str, limits: Limits = DEFAULT_LIMITS) -> Answer | None:
    """The arithmetic answer of a query (kind "number"); None when it is not arithmetic,
    LimitError when a limit refuses it (every answer() of the package has this form)."""
    _check(isinstance(q, str), "q is not a string")
    try:
        expr = normalise(q, limits)
        if _ONLY_VALUE.fullmatch(expr.replace(" ", "")):
            return None                            # a bare number or word is no calculation
        value = evaluate(expr, limits)
    except LimitError:
        raise
    except CalcError:
        return None
    shown = format_number(value, limits.shown_digits)
    title_value = shown
    if _is_int(value) and value.adjusted() < 15:   # thousands groups in the title only
        digits = str(abs(int(value)))
        title_value = ("-" if value < 0 else "") + (
            f"{int(digits):,}".replace(",", _THIN) if len(digits) > 4 else digits)
    detail: list[tuple[str, str]] = []
    if _is_int(value) and 0 <= value < 2 ** 64:
        n = int(value)
        detail += [("Hex", f"0x{n:x}"), ("Binary", f"0b{n:b}")]
    exact = plain(value, limits.precision)
    if exact != shown and len(exact) <= 60:
        detail.append(("Exact", exact))
    return Answer("number", f"= {title_value}", shown, plain(value, limits.shown_digits),
                  pretty(q, limits), tuple(detail))


def _check(cond: object, message: str) -> None:
    """Invariants (phase 6): a broken one is a bug, never user input."""
    if not cond:
        raise AssertionError(f"evaluate invariant: {message}")
