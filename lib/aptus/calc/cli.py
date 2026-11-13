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
