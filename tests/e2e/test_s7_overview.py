"""S7 acceptance, the overview (overview.md §2, 05 §6): Super+Tab toggles it, typing filters,
arrows select, Enter / a click / a digit go there, F2 renames (workspaces.json in the temporary
HOME), Ctrl+Delete and a middle click close a window, Shift+Enter and a drag move one, a click on
the dimmed area closes it and focuses the window under the pointer, and it unloads after its
exit. A headless 1920 × 1080 output; only kitty windows started here are touched."""
from __future__ import annotations

import json
from collections.abc import Iterator

import pytest

import s7win
from nested import Nested

OUT = "S7OV"
# The layout at 1920 × 1080 (overview.js layoutFor with the default tokens).
ROW_X, ROW_W, ROW_Y, CARD_W, CARD_H, GAP, NEW_W = 22, 1876, 104, 304, 171, 16, 136


def card_x(count: int, i: int) -> float:
    """Card i's left edge among `count` cards (the last one is "new"), row not scrolled."""
    content = (count - 1) * (CARD_W + GAP) + NEW_W
    return ROW_X + (ROW_W - content) / 2 + i * (CARD_W + GAP)


def window_point(nested: Nested, w: s7win.S7Window, cards: list[int]) -> tuple[int, int]:
    """The centre of a window's thumbnail on OUT."""
    c = w.client()
    mon = next(m for m in nested.hyprctl("monitors", as_json=True) if m["name"] == OUT)
    i = cards.index(c["workspace"]["id"])
    x = card_x(len(cards), i) + (c["at"][0] - mon["x"] + c["size"][0] / 2) * CARD_W / 1920
    y = ROW_Y + (c["at"][1] - mon["y"] + c["size"][1] / 2) * CARD_H / 1080
    return (round(x), round(y))


def ov(nested: Nested) -> dict | None:
    return s7win.overview(nested, OUT)


def open_overview(nested: Nested) -> dict:
    nested.shortcut("overview")
    # the edge dropped, the windows made, the thumbnails shown (OverviewState `ready`)
    nested.wait_for(lambda: (e := ov(nested)) is not None and e["ready"], 5)
    return ov(nested)


def gone(nested: Nested) -> None:
    """Closed and unloaded (DrawerSlot drops it after its exit)."""
    nested.wait_for(lambda: not s7win.surface_open(nested, "overview", OUT), 5)
    nested.wait_for(lambda: ov(nested) is None, 5)


def active_workspace(nested: Nested) -> int:
    return next(m for m in nested.hyprctl("monitors", as_json=True) if m["name"] == OUT)["activeWorkspace"]["id"]


@pytest.fixture(scope="module")
def stage(nested: Nested) -> Iterator[dict]:
    """Three workspaces on OUT: a (two windows), b and c (one each)."""
    with s7win.headless(nested, OUT):
        a = active_workspace(nested)
        b, c = a + 1, a + 2
        wins = {"one": s7win.spawn(nested, "ovone", "alpha-one"), "two": s7win.spawn(nested, "ovtwo", "alpha-two"),
                "three": s7win.spawn(nested, "ovthree", "beta-three", b), "four": s7win.spawn(nested, "ovfour", "gamma-four", c)}
        nested.wait_for(lambda: {a, b, c} <= set(nested.state()["services"]["bar"]["strips"][OUT]), 5)
        try:
            yield {"ids": [a, b, c], "wins": wins}
        finally:
            s7win.close_all(nested)


@pytest.fixture(autouse=True)
def closed(nested: Nested, stage: dict) -> Iterator[None]:
    s7win.focus_monitor(nested, OUT)
    nested.hyprctl("dispatch", f'hl.dsp.focus({{ workspace = "{stage["ids"][0]}" }})')
    stage["wins"]["one"].focus()
    s7win.settle(0.3)
    yield
    if s7win.surface_open(nested, "overview", OUT):
        nested.key("Escape")
        nested.key("Escape")
    gone(nested)


def test_super_tab_toggles_and_it_unloads(nested: Nested, stage: dict) -> None:
    a, b, c = stage["ids"]
    e = open_overview(nested)
    assert e["cards"] == [a, b, c, 0]
    assert e["card"] == a and e["address"] == stage["wins"]["one"].address      # the focused window
    assert e["live"] and e["query"] == "" and e["renaming"] == -1
    assert nested.state()["monitors"][OUT]["keyboard"]
    nested.shortcut("overview")
    gone(nested)
    assert s7win.active(nested) == stage["wins"]["one"].address
    open_overview(nested)
    nested.key("Escape")
    gone(nested)


def test_typing_filters_and_enter_goes_to_the_match(nested: Nested, stage: dict) -> None:
    a, b, c = stage["ids"]
    open_overview(nested)
    s7win.type_text(nested, "alpha")
    nested.wait_for(lambda: ov(nested)["matches"] == 2, 3)
    s7win.type_text(nested, "-")
    nested.key("BackSpace")
    for _ in range(5):
        nested.key("BackSpace")
    s7win.type_text(nested, "GAMMA")
    nested.wait_for(lambda: ov(nested)["query"] == "GAMMA" and ov(nested)["matches"] == 1, 3)
    e = ov(nested)
    assert e["card"] == c and e["address"] == stage["wins"]["four"].address     # the first match
    assert e["elsewhere"] is None
    nested.key("Return")
    nested.wait_for(lambda: s7win.active(nested) == stage["wins"]["four"].address, 5)
    assert active_workspace(nested) == c
    gone(nested)


def test_arrows_digits_and_a_card_click(nested: Nested, stage: dict) -> None:
    a, b, c = stage["ids"]
    one, two = stage["wins"]["one"], stage["wins"]["two"]
    open_overview(nested)
    nested.key("Up")
    nested.wait_for(lambda: ov(nested)["address"] == "", 3)                    # the card itself
    nested.key("Down")
    nested.key("Down")
    nested.wait_for(lambda: ov(nested)["address"] in (one.address, two.address) and ov(nested)["address"] != "", 3)
    nested.key("Right")
    nested.wait_for(lambda: ov(nested)["card"] == b and ov(nested)["address"] == "", 3)
    nested.key("Right")
    nested.key("Right")
    nested.key("Right")
    nested.wait_for(lambda: ov(nested)["card"] == 0, 3)                         # "new", clamped
    nested.key("Left")
    nested.wait_for(lambda: ov(nested)["card"] == c, 3)
    nested.key("Return")                                                       # the selected card
    nested.wait_for(lambda: active_workspace(nested) == c, 5)
    gone(nested)
    # a digit with no text typed goes to that workspace
    if b <= 10:
        open_overview(nested)
        s7win.type_text(nested, str(b % 10))
        nested.wait_for(lambda: active_workspace(nested) == b, 5)
        gone(nested)
    # a click on a card: the "new" card (empty, so the click lands on the card itself)
    open_overview(nested)
    s7win.click(nested, OUT, round(card_x(4, 3) + NEW_W / 2), ROW_Y + CARD_H // 2)
    gone(nested)
    new = active_workspace(nested)
    assert new not in (a, b, c)                                                # the first free one
    nested.hyprctl("dispatch", f'hl.dsp.focus({{ workspace = "{a}" }})')


def test_f2_renames_the_workspace(nested: Nested, stage: dict) -> None:
    a, b, c = stage["ids"]
    names = nested.paths.state / "workspaces.json"

    def name_of(ws: int) -> str:
        return next(w["name"] for w in nested.hyprctl("workspaces", as_json=True) if w["id"] == ws)
    open_overview(nested)
    nested.key("Right")
    nested.wait_for(lambda: ov(nested)["card"] == b, 3)
    nested.key("F2")
    nested.wait_for(lambda: ov(nested)["renaming"] == b, 3)
    s7win.type_text(nested, "Code")
    nested.key("Escape")                                                       # cancels the rename only
    nested.wait_for(lambda: ov(nested)["renaming"] == -1, 3)
    assert ov(nested)["open"] and name_of(b) != "Code"
    nested.key("F2")
    nested.wait_for(lambda: ov(nested)["renaming"] == b, 3)
    s7win.type_text(nested, "Code")
    nested.key("Return")
    nested.wait_for(lambda: name_of(b) == "Code", 5)
    nested.wait_for(lambda: names.exists() and json.loads(names.read_text())["names"].get(str(b)) == "Code", 5)
    assert str(nested.home) in str(names)                                     # never the real HOME's file
    # the filter finds the workspace by its name
    s7win.type_text(nested, "code")
    nested.wait_for(lambda: ov(nested)["matches"] == 1 and ov(nested)["address"] == stage["wins"]["three"].address, 3)
    for _ in range(4):
        nested.key("BackSpace")
    # an empty name removes it
    nested.wait_for(lambda: ov(nested)["query"] == "", 3)
    nested.key("Up")
    nested.key("F2")
    nested.wait_for(lambda: ov(nested)["renaming"] == b, 3)
    s7win.chord(nested, ["ctrl"], "a")
    nested.key("BackSpace")
    nested.key("Return")
    nested.wait_for(lambda: str(b) not in json.loads(names.read_text())["names"], 5)
    nested.wait_for(lambda: name_of(b) == str(b), 5)
    nested.key("Escape")


def test_shift_enter_and_a_drag_move_windows(nested: Nested, stage: dict) -> None:
    a, b, c = stage["ids"]
    one, two = stage["wins"]["one"], stage["wins"]["two"]
    two.focus()
    s7win.settle(0.3)
    open_overview(nested)
    nested.key("Right")
    nested.key("Right")
    nested.wait_for(lambda: ov(nested)["card"] == c, 3)
    s7win.chord(nested, ["shift"], "Return")                                   # the focused window: two
    nested.wait_for(lambda: two.workspace() == c, 5)
    assert ov(nested)["open"]                                                  # the overview stays
    s7win.settle(0.6)
    # drag it back onto card a (M-15)
    x0, y0 = window_point(nested, two, [a, b, c, 0])
    x1, y1 = round(card_x(4, 0) + CARD_W / 2), ROW_Y + CARD_H // 2
    p0, p1 = s7win.at(nested, OUT, x0, y0), s7win.at(nested, OUT, x1, y1)
    s7win.drag(nested, *p0, *p1, hold=0.2)
    nested.wait_for(lambda: two.workspace() == a, 5)
    nested.wait_for(lambda: ov(nested)["dragging"] == "", 3)
    # a drag onto "new": the first free workspace
    s7win.settle(0.6)
    x0, y0 = window_point(nested, two, [a, b, c, 0])
    x1 = round(card_x(4, 3) + NEW_W / 2)
    p0, p1 = s7win.at(nested, OUT, x0, y0), s7win.at(nested, OUT, x1, y1)
    s7win.drag(nested, *p0, *p1, hold=0.2)
    nested.wait_for(lambda: two.workspace() not in (a, b, c), 5)
    nested.wait_for(lambda: len(ov(nested)["cards"]) == 5, 5)
    nested.key("Escape")
    gone(nested)
    two.to_workspace(a)


def test_closing_windows_and_the_click_on_the_dimmed_area(nested: Nested, stage: dict) -> None:
    a, b, c = stage["ids"]
    x = s7win.spawn(nested, "ovx", "delta-x")
    y = s7win.spawn(nested, "ovy", "delta-y")
    one = stage["wins"]["one"]
    s7win.settle(0.5)
    open_overview(nested)
    fatal = s7win.shell_log(nested).count("fatal error")
    s7win.type_text(nested, "delta-x")
    nested.wait_for(lambda: ov(nested)["address"] == x.address, 3)
    s7win.chord(nested, ["ctrl"], "Delete")
    nested.wait_for(lambda: x.client() is None, 5)
    assert ov(nested)["open"]
    for _ in range(7):
        nested.key("BackSpace")
    nested.wait_for(lambda: ov(nested)["query"] == "", 3)
    s7win.settle(0.6)                                                          # the tiling reflow
    px, py = window_point(nested, y, ov(nested)["cards"])
    s7win.click(nested, OUT, px, py, "mclick")
    nested.wait_for(lambda: y.client() is None, 5)
    s7win.settle(0.6)
    # their captures stopped before the close: no capture request for a window that went, which
    # Hyprland 0.57.1 answers with a protocol error that ends the shell (P-09)
    assert s7win.shell_log(nested).count("fatal error") == fatal
    # a click on a window goes to it (when x or y was focused, the release leaves no window
    # focused and Hypr's replay focuses it again: P-10)
    px, py = window_point(nested, stage["wins"]["two"], ov(nested)["cards"])
    s7win.click(nested, OUT, px, py)
    nested.wait_for(lambda: s7win.active(nested) == stage["wins"]["two"].address, 5)
    gone(nested)
    # the dimmed area: closes, and the focus reaches the window under the pointer
    open_overview(nested)
    c1 = one.client()
    mon = next(m for m in nested.hyprctl("monitors", as_json=True) if m["name"] == OUT)
    s7win.click(nested, OUT, c1["at"][0] - mon["x"] + c1["size"][0] // 2, 800)
    gone(nested)
    nested.wait_for(lambda: s7win.active(nested) == one.address, 5)
