"""aptus-calc arithmetic (surfaces/spotlight.md §4, §9): precedence, functions, limits."""
from __future__ import annotations

import time
from datetime import datetime
from decimal import Decimal
from pathlib import Path
from zoneinfo import ZoneInfo

import pytest

from aptus.calc import cli, evaluate
from aptus.calc.evaluate import CalcError, LimitError

NOW = datetime(2026, 11, 13, 10, 0, tzinfo=ZoneInfo("Europe/Berlin"))
CALC = Path(evaluate.__file__).parent


def num(q: str) -> str | None:
    ans = evaluate.answer(q)
    return None if ans is None else ans.value


@pytest.mark.parametrize(("q", "expected"), [
    ("12*(3+4)", "84"),
    ("2+3*4", "14"),                      # precedence
    ("(2+3)*4", "20"),
    ("2^10", "1024"),
    ("2^3^2", "512"),                     # right associative
    ("-3+5", "2"),                        # unary minus
    ("2*-3", "-6"),
    ("-2^2", "-4"),
    ("10/4", "2.5"),
    ("0.1+0.2", "0.3"),                   # decimal, not binary floats
    ("7//2", "3"),
    ("-7//2", "-4"),
    ("-7%3", "2"),                        # floored like Python
    ("1/3", "0.333333333333"),
    ("6 × 7", "42"),
    ("84 ÷ 2", "42"),
    ("10 − 4", "6"),
    ("2 x 3", "6"),
    ("1,5*2", "3"),
])
def test_arithmetic(q: str, expected: str) -> None:
    assert num(q) == expected


@pytest.mark.parametrize(("q", "expected"), [
    ("15% of 80", "12"),
    ("50% of 19.9", "9.95"),
    ("5 + 15% of 80", "17"),
    ("20%", "0.2"),
])
def test_percentages(q: str, expected: str) -> None:
    assert num(q) == expected


@pytest.mark.parametrize(("q", "expected"), [
    ("sqrt 2", "1.41421356237"),
    ("sqrt(16)", "4"),
    ("cbrt 27", "3"),
    ("abs(-4)", "4"),
    ("round 2.5", "3"),
    ("floor(-1.5)", "-2"),
    ("ceil 1.2", "2"),
    ("fact 5", "120"),
    ("log10(1000)", "3"),
    ("log2 8", "3"),
    ("ln(e)", "1"),
    ("sin pi", "0"),
    ("cos(0)", "1"),
    ("exp 0", "1"),
])
def test_functions(q: str, expected: str) -> None:
    assert num(q) == expected


def test_constants() -> None:
    assert num("pi*2") == "6.28318530718"
    assert num("e^1") == "2.71828182846"
    assert num("tau/2") == "3.14159265359"


def test_division_by_zero_is_not_an_answer() -> None:
    for q in ("1/0", "5%0", "5//0", "0^-1", "ln 0", "sqrt(-1)"):
        assert evaluate.answer(q) is None
        assert cli.respond(q, NOW) == {"kind": "none"}


def test_plain_numbers_and_words_are_none() -> None:
    for q in ("42", "-5", "3.14", "firefox", "pi", "", "   ", "firefox 3", "wifi off"):
        assert evaluate.answer(q) is None
        assert cli.respond(q, NOW) == {"kind": "none"}


def test_answer_fields() -> None:
    ans = evaluate.answer("12*(3+4)")
    assert ans is not None
    assert (ans.kind, ans.title, ans.value, ans.copy, ans.expr) == \
        ("number", "= 84", "84", "84", "12 × (3 + 4)")
    assert ("Hex", "0x54") in ans.detail


def test_title_groups_thousands_but_copy_does_not() -> None:
    ans = evaluate.answer("1234*1000")
    assert ans is not None
    assert ans.title == "= 1 234 000"
    assert ans.value == ans.copy == "1234000"


def test_large_integer_keeps_exact_value() -> None:
    ans = evaluate.answer("2^64")
    assert ans is not None
    assert ans.copy == "18446744073709551616"
    assert ("Exact", "18446744073709551616") in ans.detail
    assert "e" in ans.value


def test_rounded_result_lists_exact_value() -> None:
    ans = evaluate.answer("sqrt 2")
    assert ans is not None and ans.detail[0][0] == "Exact"
    assert ans.detail[0][1].startswith("1.41421356237309504880")


def test_expr_is_normalised_for_display() -> None:
    assert evaluate.pretty("2*3/4-1") == "2 × 3 ÷ 4 − 1"
    assert evaluate.pretty("-3+2") == "−3 + 2"
    assert evaluate.pretty("2**10") == "2^10"
    assert evaluate.pretty("sqrt(2)") == "sqrt(2)"


def test_format_number() -> None:
    f = evaluate.format_number
    assert f(Decimal("1E+3"), 12) == "1000"
    assert f(Decimal("0.5000"), 12) == "0.5"
    assert f(Decimal("1.23456789012345678"), 6) == "1.23457"
    assert f(Decimal("1e20"), 12) == "1e20"
    assert f(Decimal("0.00000001234"), 12) == "1.234e-8"
    assert f(Decimal("-0"), 12) == "0"


def test_evaluate_raises_calc_errors() -> None:
    with pytest.raises(CalcError):
        evaluate.evaluate("1/0")
    with pytest.raises(CalcError):
        evaluate.evaluate("foo")
    with pytest.raises(LimitError):
        evaluate.evaluate("9**9**9")
    with pytest.raises(CalcError):
        evaluate.evaluate("1 +")


def test_limit_error_is_calc_error() -> None:
    assert issubclass(LimitError, CalcError)
    with pytest.raises(LimitError):
        evaluate.answer("1+" * 150 + "1")


HOSTILE = [
    "9**9**9",
    "9^9^9",
    "10^100000",
    "2^4097",
    "(" * 1000 + "1" + ")" * 1000,
    "(" * 90 + "1" + ")" * 90 + "+" + "(1+" * 60 + "1" + ")" * 60,
    "-" * 150 + "1",
    "().__class__",
    "__import__('os').system('true')",
    "open",
    "open('/etc/passwd')",
    "lambda: 1",
    "(lambda x: x)(1)",
    "[x for x in range(10**9)]",
    "'a' * 10**9",
    "'abc'",
    "(1,2)[0]",
    "[1,2][0]",
    "sqrt(x=4)",
    "fact(10**5)",
    "fact 100000",
    "fact(1001)",
    "1" * 5000,
    "1+" * 500 + "1",
    "exp 99999",
    "exp(10^10)",
    "10^10^10",
    "9999999999999999999^999",
    "sqrt(2)^4096^2",
    "1e999999",
    "0^0",
    "(-8)^0.5",
    "{}",
    "1 if 1 else 2",
    "a.b",
    "os.system",
    "print(1)",
    "eval('1')",
    "exec('1')",
    "2**2**2**2**2",
    "\x00",
    "1;2",
]


@pytest.mark.parametrize("q", HOSTILE)
def test_hostile_input_answers_none_quickly(q: str) -> None:
    start = time.perf_counter()
    out = cli.respond(q, NOW)
    elapsed = time.perf_counter() - start
    assert out == {"kind": "none"}, q[:40]
    assert elapsed < 0.05, f"{q[:40]!r} took {elapsed * 1000:.0f} ms"


def test_hostile_input_only_raises_limit_errors() -> None:
    for q in HOSTILE:
        try:
            assert evaluate.answer(q) is None
        except LimitError:
            pass


def test_factorial_of_1000_is_allowed() -> None:
    start = time.perf_counter()
    ans = evaluate.answer("fact 1000")
    assert ans is not None and ans.value.startswith("4.02387260077e2567")
    assert time.perf_counter() - start < 0.05


def test_source_never_calls_eval_or_exec() -> None:
    for path in CALC.glob("*.py"):
        text = path.read_text()
        for line in text.splitlines():
            code = line.split("#", 1)[0]
            assert "eval(" not in code.replace("evaluate(", "").replace("literal_eval", "x") \
                or "`" in code or '"' in code, f"{path.name}: {line}"
            assert "exec(" not in code.replace("`exec(", ""), f"{path.name}: {line}"
        assert "compile(" not in text.replace("re.compile(", ""), path.name
