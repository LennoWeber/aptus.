"""S7 acceptance, the switcher (overview.md §1, 05 §6): Alt+Tab quick switch below the 150 ms
threshold, the strip above it, Tab / Shift+Tab / arrows, the ways out (release, Enter, click, Esc),
Q closes a window. Binds are fired with hl.dsp.global (virtual keyboards cannot fire binds); keys
inside the strip are typed with wtype on the nested socket. Only kitty windows started here."""
from __future__ import annotations

import json
from collections.abc import Iterator

import pytest

import s7win
from nested import REPO, Nested

OUT = "S7SW"


@pytest.fixture(scope="module")
def wins(nested: Nested) -> Iterator[list[s7win.S7Window]]:
    with s7win.headless(nested, OUT):
        made = [s7win.spawn(nested, n, n) for n in ("swa", "swb", "swc")]
        try:
            yield made
        finally:
            s7win.close_all(nested)


@pytest.fixture(autouse=True)
def idle(nested: Nested, wins: list[s7win.S7Window]) -> Iterator[None]:
    s7win.focus_monitor(nested, OUT)
    yield
    if s7win.switcher(nested)["phase"] != "idle":
        nested.key("Escape")
    nested.wait_for(lambda: s7win.switcher(nested)["phase"] == "idle", 5)
    nested.wait_for(lambda: not s7win.surface_open(nested, "switcher", OUT), 5)


def show(nested: Nested) -> dict:
    """Alt+Tab held past the threshold: the strip."""
    nested.shortcut("switcher-next")
    nested.wait_for(lambda: s7win.surface_open(nested, "switcher", OUT), 5)
    return s7win.switcher(nested)


def test_the_binds_exist(nested: Nested) -> None:
    binds = nested.hyprctl("binds", as_json=True)
    found = {(b["key"], b["modmask"], b["release"]) for b in binds}
    # Alt+Tab, Alt+Shift+Tab, the Alt_L release (commit), Super+Tab
    for want in (("Tab", 8, False), ("Tab", 9, False), ("Alt_L", 8, True), ("Tab", 64, False)):
        assert want in found, want
    assert nested.hyprctl("configerrors").strip() in ("", "no errors")


def test_quick_alt_tab_switches_to_the_previous_window(nested: Nested, wins: list[s7win.S7Window]) -> None:
    wins[1].focus()
    wins[2].focus()
    nested.hyprctl("--batch", 'dispatch hl.dsp.global("aptus:switcher-next") ; dispatch hl.dsp.global("aptus:switcher-commit")')
    nested.wait_for(lambda: s7win.active(nested) == wins[1].address, 5)
    assert s7win.switcher(nested)["phase"] == "idle"
    assert not s7win.surface_open(nested, "switcher", OUT)
    # and back again: the MRU order follows
    nested.hyprctl("--batch", 'dispatch hl.dsp.global("aptus:switcher-next") ; dispatch hl.dsp.global("aptus:switcher-commit")')
    nested.wait_for(lambda: s7win.active(nested) == wins[2].address, 5)


def test_the_strip_moves_and_commits_on_release(nested: Nested, wins: list[s7win.S7Window]) -> None:
    wins[0].focus()
    wins[1].focus()
    wins[2].focus()
    sw = show(nested)
    assert sw["items"][:3] == [wins[2].address, wins[1].address, wins[0].address]
    assert sw["index"] == 1 and sw["monitor"] == OUT and not sw["badges"]
    nested.key("Tab")
    nested.wait_for(lambda: s7win.switcher(nested)["index"] == 2, 3)
    s7win.chord(nested, ["shift"], "Tab")
    nested.wait_for(lambda: s7win.switcher(nested)["index"] == 1, 3)
    nested.key("Right")
    nested.key("Right")
    nested.wait_for(lambda: s7win.switcher(nested)["index"] == 0, 3)      # wrapped
    nested.key("Left")
    nested.wait_for(lambda: s7win.switcher(nested)["index"] == 2, 3)
    nested.shortcut("switcher-prev")
    nested.wait_for(lambda: s7win.switcher(nested)["index"] == 1, 3)
    nested.shortcut("switcher-next")
    nested.wait_for(lambda: s7win.switcher(nested)["index"] == 2, 3)
    nested.shortcut("switcher-commit")
    nested.wait_for(lambda: s7win.active(nested) == wins[0].address, 5)
    nested.wait_for(lambda: not s7win.surface_open(nested, "switcher", OUT), 5)


def test_esc_cancels_and_enter_commits(nested: Nested, wins: list[s7win.S7Window]) -> None:
    wins[0].focus()
    wins[1].focus()
    show(nested)
    nested.key("Escape")
    nested.wait_for(lambda: not s7win.surface_open(nested, "switcher", OUT), 5)
    s7win.settle()
    assert s7win.active(nested) == wins[1].address
    assert s7win.switcher(nested)["phase"] == "idle"
    show(nested)
    nested.key("Return")
    nested.wait_for(lambda: s7win.active(nested) == wins[0].address, 5)
    # a release with nothing open does nothing
    nested.shortcut("switcher-commit")
    s7win.settle()
    assert s7win.active(nested) == wins[0].address


def test_a_click_commits(nested: Nested, wins: list[s7win.S7Window]) -> None:
    wins[0].focus()
    sw = show(nested)
    s7win.settle(0.6)
    n = len(sw["items"])
    # the strip is centred under the bar: n cards of cardPitch plus padding (tokens.json)
    t = json.loads((REPO / "theme" / "tokens.json").read_text())["surfaces"]["switcher"]
    pitch, pad = t["cardPitch"], t["padding"]
    x0 = (1920 - (n * pitch + pad)) // 2 + pad // 2
    target = sw["items"][2]
    s7win.click(nested, OUT, x0 + 2 * pitch + pitch // 2, 70)
    nested.wait_for(lambda: s7win.active(nested) == target, 5)
    nested.wait_for(lambda: not s7win.surface_open(nested, "switcher", OUT), 5)


def test_badges_and_q_closes_the_selected_window(nested: Nested, wins: list[s7win.S7Window]) -> None:
    extra = s7win.spawn(nested, "swx", "swx")
    home = extra.workspace()
    wins[0].to_workspace(home + 20)
    # the shell's window records follow the move (the strip shows a workspace with a window)
    nested.wait_for(lambda: home + 20 in nested.state()["services"]["bar"]["strips"][OUT], 5)
    try:
        wins[1].focus()
        extra.focus()
        sw = show(nested)
        assert sw["badges"]                                  # the windows span workspaces
        assert wins[0].address in sw["items"]
        nested.key("Left")                                   # back to the focused one: extra
        nested.wait_for(lambda: s7win.switcher(nested)["index"] == 0, 3)
        nested.key("q")
        nested.wait_for(lambda: extra.client() is None, 5)
        nested.wait_for(lambda: extra.address not in s7win.switcher(nested)["items"], 5)
        assert s7win.surface_open(nested, "switcher", OUT)   # the strip stays
        nested.key("Escape")
    finally:
        wins[0].to_workspace(home)
