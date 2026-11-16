"""S7 acceptance, the scratch terminal (overview.md §3, 05 §6): Super+minus toggles
special:scratch, whose first use starts ghostty (class aptus.scratch) floating at 70 % × 60 %,
8 px below the bar; Super+Shift+minus moves a window there. The ghostty runs only inside the
nested session (started by its own workspace handler) and is closed here."""
from __future__ import annotations

import s7win
from nested import Nested

OUT = "S7SCR"
TOGGLE = 'hl.dsp.workspace.toggle_special("scratch")'


def scratch_client(nested: Nested) -> dict | None:
    return next((c for c in nested.hyprctl("clients", as_json=True) or [] if c["class"] == "aptus.scratch"), None)


def special(nested: Nested) -> str:
    return next(m for m in nested.hyprctl("monitors", as_json=True) if m["name"] == OUT)["specialWorkspace"]["name"]


def test_the_binds_exist(nested: Nested) -> None:
    found = {(b["key"], b["modmask"]) for b in nested.hyprctl("binds", as_json=True)}
    assert ("minus", 64) in found and ("minus", 65) in found


def test_toggle_starts_ghostty_floating_below_the_bar(nested: Nested) -> None:
    with s7win.headless(nested, OUT):
        try:
            w = s7win.spawn(nested, "scr", "scr")
            nested.hyprctl("dispatch", TOGGLE)
            c = nested.wait_for(lambda: scratch_client(nested), 15)
            nested.wait_for(lambda: special(nested) == "special:scratch", 5)
            s7win.settle(0.8)
            c = scratch_client(nested)
            mon = next(m for m in nested.hyprctl("monitors", as_json=True) if m["name"] == OUT)
            assert c["floating"] and c["workspace"]["name"] == "special:scratch"
            assert abs(c["size"][0] - 0.7 * 1920) <= 2 and abs(c["size"][1] - 0.6 * 1080) <= 2
            assert abs(c["at"][0] - mon["x"] - (1920 - c["size"][0]) / 2) <= 2      # centred
            assert c["at"][1] - mon["y"] == 32 + 8                                   # 8 px below the bar
            # the switcher lists it wherever it is
            nested.hyprctl("dispatch", TOGGLE)
            nested.wait_for(lambda: special(nested) == "", 5)
            w.focus()
            nested.shortcut("switcher-next")
            nested.wait_for(lambda: s7win.surface_open(nested, "switcher", OUT), 5)
            sw = s7win.switcher(nested)
            assert c["address"] in sw["items"] and sw["badges"]      # scratch counts as a workspace
            nested.key("Escape")
            nested.wait_for(lambda: not s7win.surface_open(nested, "switcher", OUT), 5)
            # a second toggle shows the same terminal (no second ghostty)
            nested.hyprctl("dispatch", TOGGLE)
            nested.wait_for(lambda: special(nested) == "special:scratch", 5)
            s7win.settle(0.5)
            assert len([x for x in nested.hyprctl("clients", as_json=True) if x["class"] == "aptus.scratch"]) == 1
            nested.hyprctl("dispatch", TOGGLE)
            # Super+Shift+minus: a window moves to the scratch workspace
            w.focus()
            nested.hyprctl("dispatch", 'hl.dsp.window.move({ workspace = "special:scratch", follow = false })')
            nested.wait_for(lambda: w.client()["workspace"]["name"] == "special:scratch", 5)
        finally:
            c = scratch_client(nested)
            if c:
                nested.hyprctl("dispatch", f'hl.dsp.window.close({{ window = "address:{c["address"]}" }})')
                nested.wait_for(lambda: scratch_client(nested) is None, 10)
            s7win.close_all(nested)
    assert nested.hyprctl("configerrors").strip() in ("", "no errors")
