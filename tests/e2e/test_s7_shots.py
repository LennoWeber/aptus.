"""S7 screenshots (grim, a headless 1920 × 1080 output, dark and light) into tests/e2e/shots:
the switcher with six cards, the overview with three workspaces and a typed filter, a rename in
progress, a drag in progress, the scratch terminal. Compared by eye with overview.md."""
from __future__ import annotations

import os
import subprocess
import sys
import time
from pathlib import Path

import pytest

import s7win
from nested import Nested

OUT = "S7SHOT"
SHOTS = Path(__file__).resolve().parent / "shots"
TOGGLE = 'hl.dsp.workspace.toggle_special("scratch")'


def scratch_client(nested: Nested) -> dict | None:
    return next((c for c in nested.hyprctl("clients", as_json=True) or [] if c["class"] == "aptus.scratch"), None)


def test_screenshots_dark_and_light(nested: Nested) -> None:
    made: list[Path] = []
    with s7win.headless(nested, OUT):
        try:
            a = next(m for m in nested.hyprctl("monitors", as_json=True) if m["name"] == OUT)["activeWorkspace"]["id"]
            # something to see in the thumbnails
            show = ["sh -c 'ls -l /usr/share | head -40; exec sleep 600'", "sh -c 'dmesg 2>/dev/null | head -60; ls /usr/bin | head -60; exec sleep 600'",
                    "sh -c 'cal -y; exec sleep 600'", "sh -c 'ls --color=always /usr/lib64 | head -200; exec sleep 600'",
                    "sh -c 'cat /etc/os-release; exec sleep 600'", "sh -c 'ls -l /etc | head -50; exec sleep 600'"]
            spec = [("shot1", "notes", None), ("shot2", "build-log", None), ("shot3", "mail", a + 1),
                    ("shot4", "build-docs", a + 1), ("shot5", "music", a + 2), ("shot6", "chat", a + 2)]
            wins = [s7win.spawn(nested, n, t, ws, run) for (n, t, ws), run in zip(spec, show)]
            nested.hyprctl("dismissnotify")               # Hyprland's own start notice
            # every window was on screen once (a kitty never shown has drawn nothing)
            for ws in (a + 1, a + 2, a):
                nested.hyprctl("dispatch", f'hl.dsp.focus({{ workspace = "{ws}" }})')
                s7win.settle(0.8)
            nested.wait_for(lambda: {a, a + 1, a + 2} <= set(nested.state()["services"]["bar"]["strips"][OUT]), 5)
            for mode in ("dark", "light"):
                assert nested.msg("theme", "mode", mode) == "ok"
                wins[0].focus()
                s7win.settle(1.2)

                def shot(tag: str) -> None:
                    made.append(s7win.shot(nested, OUT, SHOTS / f"s7-{tag}-{mode}.png"))
                # the switcher
                nested.shortcut("switcher-next")
                nested.wait_for(lambda: s7win.surface_open(nested, "switcher", OUT), 5)
                nested.key("Tab")
                s7win.settle(1.0)
                assert len(s7win.switcher(nested)["items"]) >= 5
                shot("switcher")
                nested.key("Escape")
                nested.wait_for(lambda: not s7win.surface_open(nested, "switcher", OUT), 5)
                # the overview with a filter
                nested.shortcut("overview")
                nested.wait_for(lambda: (e := s7win.overview(nested, OUT)) is not None and e["open"], 5)
                s7win.settle(0.8)
                s7win.type_text(nested, "build")
                nested.wait_for(lambda: s7win.overview(nested, OUT)["matches"] == 2, 3)
                s7win.settle(0.6)
                shot("overview-filter")
                for _ in range(5):
                    nested.key("BackSpace")
                # a rename in progress
                nested.key("Right")
                nested.key("F2")
                nested.wait_for(lambda: s7win.overview(nested, OUT)["renaming"] > 0, 3)
                s7win.type_text(nested, "Code")
                s7win.settle(0.5)
                shot("overview-rename")
                nested.key("Escape")
                s7win.settle(0.4)
                # a drag in progress: window 1 held over the third card
                c = wins[0].client()
                mon = next(m for m in nested.hyprctl("monitors", as_json=True) if m["name"] == OUT)
                x0 = 22 + (1876 - (3 * 320 + 136)) / 2
                p0 = s7win.at(nested, OUT, round(x0 + (c["at"][0] - mon["x"] + c["size"][0] / 2) * 304 / 1920),
                              round(104 + (c["at"][1] - mon["y"] + c["size"][1] / 2) * 171 / 1080))
                p1 = s7win.at(nested, OUT, round(x0 + 2 * 320 + 200), 104 + 110)
                _, _, bw, bh = s7win.layout_box(nested)
                runtime = os.environ.get("XDG_RUNTIME_DIR", f"/run/user/{os.getuid()}")
                drag = subprocess.Popen([sys.executable, "-I", str(Path(__file__).with_name("vpointer.py")),
                                         os.path.join(runtime, nested.wayland_display), "drag", *map(str, (*p0, *p1, bw, bh, 1500))])
                nested.wait_for(lambda: s7win.overview(nested, OUT)["dragging"] == wins[0].address, 5)
                time.sleep(0.9)
                shot("overview-drag")
                drag.wait(10)
                nested.wait_for(lambda: wins[0].workspace() == a + 2, 5)
                nested.key("Escape")
                nested.wait_for(lambda: s7win.overview(nested, OUT) is None, 5)
                wins[0].to_workspace(a)
                # the scratch terminal
                nested.hyprctl("dispatch", TOGGLE)
                nested.wait_for(lambda: scratch_client(nested), 15)
                s7win.settle(1.0)
                s7win.type_text(nested, " PS1='$ '; clear")    # no host name or path in the picture
                nested.key("Return")
                s7win.settle(0.8)
                shot("scratch")
                nested.hyprctl("dispatch", TOGGLE)
                s7win.settle(0.5)
        finally:
            nested.msg("theme", "mode", "dark")
            c = scratch_client(nested)
            if c:
                nested.hyprctl("dispatch", f'hl.dsp.window.close({{ window = "address:{c["address"]}" }})')
                nested.wait_for(lambda: scratch_client(nested) is None, 10)
            s7win.close_all(nested)
    assert len(made) == 10
    for p in made:
        head = p.read_bytes()[16:24]
        assert int.from_bytes(head[:4], "big") == 1920 and int.from_bytes(head[4:], "big") == 1080, p
