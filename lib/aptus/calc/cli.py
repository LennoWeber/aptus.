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

import sys
from datetime import datetime
from typing import Any, TextIO


# TODO(phase): for fn in (units.base_answer, units.answer, dates.answer, evaluate.answer): try →
#   Answer → asdict with detail as [{label, value}];
#   CalcError/LimitError/ValueError/ArithmeticError → next; nothing → {'kind': 'none'}; never
#   raises (a bug logs to stderr and answers none).
def respond(q: str, now: datetime) -> dict[str, Any]:
    """The answer to one query without its seq: bases, then units, then dates and time zones,
    then arithmetic; {"kind": "none"} when none applies or a limit refused it."""
    _check(now.tzinfo is not None, "now must be timezone-aware")
    raise NotImplementedError


# TODO(phase): json.loads; dict with int seq and str q else {'seq': -1, 'kind': 'none'}; {'seq':
#   seq, **respond(q, now)}.
def handle(line: str, now: datetime) -> dict[str, Any]:
    """One request line → one answer object (with seq; -1 for a malformed line)."""
    _check(now.tzinfo is not None, "now must be timezone-aware")
    raise NotImplementedError


# TODO(phase): for line in stdin: write json.dumps(handle(line, datetime.now().astimezone()),
#   ensure_ascii=False) + '\n'; flush.
def serve(stdin: TextIO, stdout: TextIO) -> int:
    """Answer every line of stdin, flushing after each; 0 when stdin closes."""
    raise NotImplementedError


# TODO(phase): argv → respond(' '.join(argv)) and print the title (1 when none); else
#   serve(sys.stdin, sys.stdout); no log setup needed (stdout is the protocol; stderr goes to the
#   shell's log).
def main(argv: list[str]) -> int:
    """`aptus-calc` serves JSON lines; `aptus-calc <query…>` prints one answer's title and exits
    (1 when there is none)."""
    raise NotImplementedError


def _check(cond: object, message: str) -> None:
    """Invariants (phase 6): a broken one is a bug, never user input."""
    if not cond:
        raise AssertionError(f"cli invariant: {message}")
