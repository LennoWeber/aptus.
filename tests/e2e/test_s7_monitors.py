"""S7 acceptance, multi-monitor (overview.md §2 edge cases, 05 §7): an overview shows only its
monitor's workspaces; a filter with no match here offers "N matches on <monitor>" and Enter
jumps there; removing an output with its overview open closes it without a crash."""
from __future__ import annotations

import s7win
from nested import Nested

OUT = "S7MON"
GONE = "S7GONE"


def test_only_this_monitors_workspaces_and_the_jump_elsewhere(nested: Nested) -> None:
    first = nested.state()["global"]["activeMonitor"]
    with s7win.headless(nested, OUT):
        try:
            a = s7win.spawn(nested, "mona", "omega-a")
            b = s7win.spawn(nested, "monb", "omega-b")
            here = a.workspace()
            s7win.settle(0.5)
            nested.shortcut("overview")
            nested.wait_for(lambda: (e := s7win.overview(nested, OUT)) is not None and e["open"], 5)
            other = {w["id"] for w in nested.hyprctl("workspaces", as_json=True) if w["monitor"] != OUT}
            cards = s7win.overview(nested, OUT)["cards"]
            assert cards == [here, 0] and not other & set(cards)
            nested.key("Escape")
            nested.wait_for(lambda: s7win.overview(nested, OUT) is None, 5)
            # on the first output (no test window there): the matches are elsewhere
            s7win.focus_monitor(nested, first)
            nested.shortcut("overview")
            nested.wait_for(lambda: (e := s7win.overview(nested, first)) is not None and e["open"], 5)
            s7win.settle(0.6)
            s7win.type_text(nested, "omega")
            nested.wait_for(lambda: s7win.overview(nested, first)["elsewhere"] == {"monitor": OUT, "count": 2}, 3)
            assert s7win.overview(nested, first)["matches"] == 0
            nested.key("Return")
            nested.wait_for(lambda: (e := s7win.overview(nested, OUT)) is not None and e["open"], 5)
            nested.wait_for(lambda: s7win.overview(nested, first) is None, 5)
            e = s7win.overview(nested, OUT)
            assert e["query"] == "omega" and e["matches"] == 2 and e["address"] in (a.address, b.address)
            assert nested.state()["global"]["activeMonitor"] == OUT
            nested.key("Escape")
            nested.wait_for(lambda: s7win.overview(nested, OUT) is None, 5)
        finally:
            s7win.close_all(nested)


def test_removing_an_output_with_the_overview_open(nested: Nested) -> None:
    before = set(nested.state()["monitors"])
    nested.hyprctl("output", "create", "headless", GONE)
    nested.hyprctl("dispatch", f'hl.monitor({{ output = "{GONE}", mode = "{s7win.SHOT_MODE}", position = "{s7win.SHOT_POSITION}", scale = 1 }})')
    try:
        nested.wait_for(lambda: GONE in nested.state()["monitors"], 10)
        s7win.focus_monitor(nested, GONE)
        w = s7win.spawn(nested, "gone", "gone")
        nested.shortcut("overview")
        nested.wait_for(lambda: (e := s7win.overview(nested, GONE)) is not None and e["open"], 5)
        s7win.settle(0.6)
    finally:
        nested.hyprctl("output", "remove", GONE)
    nested.wait_for(lambda: GONE not in nested.state()["monitors"], 10)
    st = nested.state()                                   # the shell still answers
    assert set(st["monitors"]) == before
    nested.wait_for(lambda: GONE not in nested.state()["services"]["overview"], 5)
    assert not any(m["overview"] for m in st["monitors"].values())
    # the window moved to a remaining output with its workspace; it is ours to close
    assert w.client() is not None
    s7win.close_all(nested)
    # and the overview still opens where the focus is now
    nested.shortcut("overview")
    name = nested.state()["global"]["activeMonitor"]
    nested.wait_for(lambda: (e := s7win.overview(nested, name)) is not None and e["open"], 5)
    nested.key("Escape")
    nested.wait_for(lambda: s7win.overview(nested, name) is None, 5)
