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


def respond(q: str, now: datetime) -> dict[str, Any]:
    """The answer to one query without its seq: bases, then units, then dates and time zones,
    then arithmetic; {"kind": "none"} when none applies or a limit refused it."""
    raise NotImplementedError


def handle(line: str, now: datetime) -> dict[str, Any]:
    """One request line → one answer object (with seq; -1 for a malformed line)."""
    raise NotImplementedError


def serve(stdin: TextIO, stdout: TextIO) -> int:
    """Answer every line of stdin, flushing after each; 0 when stdin closes."""
    raise NotImplementedError


def main(argv: list[str]) -> int:
    """`aptus-calc` serves JSON lines; `aptus-calc <query…>` prints one answer's title and exits
    (1 when there is none)."""
    raise NotImplementedError
