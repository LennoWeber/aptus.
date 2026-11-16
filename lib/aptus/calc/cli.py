"""The aptus-calc program (surfaces/spotlight.md §9): reads JSON lines from stdin, answers each
with one JSON line on stdout, until stdin closes.

A request:  {"seq": int, "q": str}
An answer:  {"seq": int, "kind": str, "title": str, "value": str, "copy": str, "expr": str,
             "detail": [{"label": str, "value": str}, …]}
            or {"seq": int, "kind": "none"} (not a calculation, or refused by a limit)

Every request is answered exactly once and in order; a malformed line is answered with
{"seq": -1, "kind": "none"}. `aptus-calc '<query>'` answers one query and exits (for the CLI and
`aptus doctor`).
"""
from __future__ import annotations

import json
import sys
from datetime import datetime
from typing import Any, TextIO

from . import dates, evaluate, units
from .evaluate import DEFAULT_LIMITS, Answer, CalcError


def _answer_dict(ans: Answer) -> dict[str, Any]:
    """An Answer as the JSON object of the protocol (detail as [{label, value}])."""
    return {"kind": ans.kind, "title": ans.title, "value": ans.value, "copy": ans.copy,
            "expr": ans.expr, "detail": [{"label": a, "value": b} for a, b in ans.detail]}


def respond(q: str, now: datetime) -> dict[str, Any]:
    """The answer to one query without its seq: bases, then units, then dates and time zones,
    then arithmetic; {"kind": "none"} when none applies or a limit refused it. Never raises."""
    _check(now.utcoffset() is not None, "now must be timezone-aware")
    if len(q) > DEFAULT_LIMITS.max_input:
        return {"kind": "none"}
    families = (units.base_answer,
                lambda s: units.answer(s, DEFAULT_LIMITS.shown_digits),
                lambda s: dates.answer(s, now),
                evaluate.answer)
    for family in families:
        try:
            ans = family(q)
        except (CalcError, ArithmeticError, ValueError, RecursionError, MemoryError):
            continue                            # a limit or a refusal: the next family may fit
        except Exception as exc:                # a bug: log it, never take the helper down
            print(f"aptus-calc: {type(exc).__name__}: {exc}", file=sys.stderr, flush=True)
            continue
        if ans is not None:
            return _answer_dict(ans)
    return {"kind": "none"}


def handle(line: str, now: datetime) -> dict[str, Any]:
    """One request line → one answer object (with seq; -1 for a malformed line)."""
    _check(now.utcoffset() is not None, "now must be timezone-aware")
    try:
        req = json.loads(line)
    except (ValueError, RecursionError, MemoryError):
        return {"seq": -1, "kind": "none"}
    seq = req.get("seq") if isinstance(req, dict) else None
    q = req.get("q") if isinstance(req, dict) else None
    if not isinstance(seq, int) or isinstance(seq, bool) or not isinstance(q, str):
        return {"seq": -1, "kind": "none"}
    return {"seq": seq, **respond(q, now)}


def serve(stdin: TextIO, stdout: TextIO) -> int:
    """Answer every line of stdin, flushing after each; 0 when stdin closes."""
    for line in stdin:
        if not line.strip():
            continue                            # an empty line is no request
        out = json.dumps(handle(line, datetime.now().astimezone()), ensure_ascii=False)
        try:
            stdout.write(out + "\n")
            stdout.flush()
        except BrokenPipeError:                 # the shell is gone
            return 0
    return 0


def main(argv: list[str]) -> int:
    """`aptus-calc` serves JSON lines; `aptus-calc <query…>` prints one answer's title and exits
    (1 when there is none)."""
    if argv:
        ans = respond(" ".join(argv), datetime.now().astimezone())
        if ans["kind"] == "none":
            return 1
        print(ans["title"])
        return 0
    return serve(sys.stdin, sys.stdout)


def _check(cond: object, message: str) -> None:
    """Invariants (phase 6): a broken one is a bug, never user input."""
    if not cond:
        raise AssertionError(f"cli invariant: {message}")
