"""aptus-calc protocol: JSON lines in and out, order and seq kept, one-shot mode."""
from __future__ import annotations

import io
import json
import subprocess
import sys
from datetime import datetime
from pathlib import Path
from zoneinfo import ZoneInfo

import pytest

from aptus.calc import cli

NOW = datetime(2026, 11, 13, 10, 0, tzinfo=ZoneInfo("Europe/Berlin"))
REPO = Path(__file__).resolve().parents[2]


def run_serve(lines: list[str]) -> list[dict]:
    out = io.StringIO()
    assert cli.serve(io.StringIO("".join(line + "\n" for line in lines)), out) == 0
    return [json.loads(line) for line in out.getvalue().splitlines()]


def test_serve_answers_every_line_in_order() -> None:
    answers = run_serve([
        json.dumps({"seq": 7, "q": "12*(3+4)"}),
        json.dumps({"seq": 3, "q": "5 km in mi"}),
        "this is not json",
        json.dumps({"seq": 9, "q": "firefox"}),
        json.dumps({"seq": 10, "q": "255 in hex"}),
        json.dumps({"seq": 11, "q": "9^9^9"}),
        json.dumps({"seq": 12, "q": "time in tokyo"}),
    ])
    assert [a["seq"] for a in answers] == [7, 3, -1, 9, 10, 11, 12]
    assert [a["kind"] for a in answers] == \
        ["number", "unit", "none", "none", "base", "none", "time"]
    assert answers[0]["title"] == "= 84"
    assert answers[0]["detail"][0] == {"label": "Hex", "value": "0x54"}
    assert set(answers[0]) == {"seq", "kind", "title", "value", "copy", "expr", "detail"}
    assert answers[2] == {"seq": -1, "kind": "none"}
    assert answers[3] == {"seq": 9, "kind": "none"}


def test_serve_keeps_non_ascii_unescaped() -> None:
    out = io.StringIO()
    cli.serve(io.StringIO('{"seq": 1, "q": "6 × 7"}\n'), out)
    assert "×" in out.getvalue() and "\\u" not in out.getvalue()


@pytest.mark.parametrize("line", [
    "", "[]", "42", "null", '"q"', "{}", '{"seq": 1}', '{"q": "1+1"}', '{"seq": "1", "q": "1+1"}',
    '{"seq": true, "q": "1+1"}', '{"seq": 1, "q": 5}', "{", '{"seq": 1, "q": "1+1"',
    "[" * 5000, '{"seq": 1.5, "q": "1+1"}',
])
def test_malformed_lines_answer_seq_minus_one(line: str) -> None:
    assert cli.handle(line, NOW) == {"seq": -1, "kind": "none"}


def test_serve_skips_blank_lines_and_survives_a_huge_query() -> None:
    answers = run_serve(["", json.dumps({"seq": 1, "q": "1" * 100_000}),
                         json.dumps({"seq": 2, "q": "1+1"})])
    assert answers == [{"seq": 1, "kind": "none"}, answers[1]]
    assert answers[1]["seq"] == 2 and answers[1]["title"] == "= 2"


def test_respond_orders_the_families() -> None:
    assert cli.respond("0x1f", NOW)["kind"] == "base"
    assert cli.respond("20c to f", NOW)["title"] == "20 °C = 68 °F"
    assert cli.respond("days until 24 dec", NOW)["title"] == "41 days"
    assert cli.respond("14:00 in tokyo", NOW)["kind"] == "time"
    assert cli.respond("2^10", NOW)["title"] == "= 1024"
    assert cli.respond("1/0", NOW) == {"kind": "none"}


def test_respond_never_raises_on_a_bug(monkeypatch: pytest.MonkeyPatch,
                                       capsys: pytest.CaptureFixture[str]) -> None:
    def boom(q: str) -> None:
        raise KeyError("bug")
    monkeypatch.setattr(cli.units, "base_answer", boom)
    assert cli.respond("1+1", NOW)["title"] == "= 2"        # the next family still answers
    assert "KeyError" in capsys.readouterr().err


def test_naive_now_is_an_invariant_violation() -> None:
    with pytest.raises(AssertionError):
        cli.respond("1+1", datetime(2026, 1, 1))


def test_main_one_shot(capsys: pytest.CaptureFixture[str]) -> None:
    assert cli.main(["2^10"]) == 0
    assert capsys.readouterr().out == "= 1024\n"
    assert cli.main(["5", "km", "in", "mi"]) == 0
    assert capsys.readouterr().out == "5 km = 3.10685596119 mi\n"
    assert cli.main(["firefox"]) == 1
    assert capsys.readouterr().out == ""


def test_main_without_arguments_serves_stdin(monkeypatch: pytest.MonkeyPatch,
                                             capsys: pytest.CaptureFixture[str]) -> None:
    monkeypatch.setattr(sys, "stdin", io.StringIO('{"seq": 4, "q": "2+2"}\n'))
    assert cli.main([]) == 0
    assert json.loads(capsys.readouterr().out)["seq"] == 4


def test_launcher_end_to_end() -> None:
    proc = subprocess.run([sys.executable, "-I", str(REPO / "bin" / "aptus-calc")],
                          input='{"seq": 1, "q": "15% of 80"}\nbad\n', capture_output=True,
                          text=True, timeout=10, check=True)
    lines = [json.loads(line) for line in proc.stdout.splitlines()]
    assert lines[0]["title"] == "= 12" and lines[1] == {"seq": -1, "kind": "none"}
