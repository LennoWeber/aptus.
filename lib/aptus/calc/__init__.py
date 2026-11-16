"""aptus-calc: Spotlight's calculator helper (surfaces/spotlight.md §4, §9).

A persistent child of the shell: JSON lines on stdin ({"seq", "q"}) and stdout ({"seq", "kind",
"title", "value", "copy", "expr", "detail"} or {"seq", "kind": "none"}). Stdlib only; it never
calls eval or exec: arithmetic goes through an ast walker with a fixed node list (evaluate.py),
units through a table (units.py), dates and time zones through datetime and zoneinfo (dates.py).
No currency (it would need the network).
"""
