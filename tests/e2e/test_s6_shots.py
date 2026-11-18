"""S6 screenshots (grim, headless 1920 × 1080 outputs, dark and light) into tests/e2e/shots: the
lock on the main monitor (the pill) and on a second one (clock and date only), a wrong
password, the session sheet with a countdown running, the "still open" card, the polkit prompt.
Compared by eye with surfaces/session.md."""
from __future__ import annotations

import os
import time
from collections.abc import Iterator
from pathlib import Path

import pytest

import s6env
import s7win
from nested import real_signature
from s3bus import setting
from s6env import S6World

MAIN = "S6SHOT"
SECOND = "S6SHOT2"
SHOTS = Path(__file__).resolve().parent / "shots"


@pytest.fixture(scope="module")
def w(tmp_path_factory: pytest.TempPathFactory) -> Iterator[S6World]:
    if not os.environ.get("APTUS_REAL_HYPRLAND_SIGNATURE"):
        pytest.skip("not inside a Hyprland session")
    real_signature()
    root = tmp_path_factory.mktemp("s6shots")
    with s6env.world(root) as world:
        world.nested.hyprctl("dismissnotify")
        setting(world.nested, "session.closeTimeout", 2)
        yield world
        (root / "harness.log").write_text("\n".join(world.nested.log))


def second_output(w: S6World) -> None:
    n = w.nested
    n.hyprctl("output", "create", "headless", SECOND)
    n.hyprctl("dispatch", f'hl.monitor({{ output = "{SECOND}", mode = "{s7win.SHOT_MODE}", position = "6000x0", scale = 1 }})')
    n.wait_for(lambda: SECOND in n.state()["monitors"], 10)


def test_screenshots_dark_and_light(w: S6World) -> None:
    n = w.nested
    made: list[Path] = []
    with s7win.headless(n, MAIN):
        second_output(w)
        try:
            s7win.focus_monitor(n, MAIN)
            for mode in ("dark", "light"):
                assert n.msg("theme", "mode", mode) == "ok"
                s7win.settle(1.0)

                def shot(tag: str, output: str = MAIN) -> None:
                    made.append(s7win.shot(n, output, SHOTS / f"s6-{tag}-{mode}.png"))
                # the lock, main and second monitor, then a wrong password
                w.lock()
                s7win.settle(1.2)                 # M-25's intro has ended
                shot("lock-main")
                shot("lock-second", SECOND)
                w.type_password("wrong")
                n.wait_for(lambda: w.session()["authError"], 5)
                s7win.settle(0.6)                 # the shake has ended
                shot("lock-wrong")
                w.unlock()
                s7win.settle(0.8)
                # the session sheet with Restart's countdown running
                n.shortcut("session")
                n.wait_for(lambda: s7win.surface_open(n, "session", MAIN), 5)
                s7win.settle(0.6)
                n.key("r")
                s7win.settle(1.2)
                shot("sheet-countdown")
                n.key("Escape")
                n.key("Escape")
                n.wait_for(lambda: not s7win.surface_open(n, "session", MAIN), 5)
                # the still open card
                win = s6env.refusing_window(n, f"editor{mode}")
                assert n.msg("session", "reboot") == "ok"
                n.wait_for(lambda: w.session()["end"]["phase"] == "blocked", 10)
                s7win.settle(1.0)
                shot("still-open")
                n.key("Escape")
                n.wait_for(lambda: w.session()["end"]["phase"] == "idle", 5)
                s6env.close_all(n)
                del win
                s7win.focus_monitor(n, MAIN)
                s7win.settle(0.8)
                # the polkit prompt
                w.polkit_request("Authentication is required to manage system services or other units.",
                                 "org.freedesktop.systemd1.manage-units", ["lenno"])
                n.wait_for(lambda: w.polkit()["open"], 5)
                s7win.settle(0.8)
                shot("polkit")
                n.key("Escape")
                n.wait_for(lambda: not w.polkit()["open"], 5)
                s7win.settle(0.5)
        finally:
            n.msg("theme", "mode", "dark")
            n.hyprctl("output", "remove", SECOND)
    assert not any(w.calls("systemctl")) or not any(c[1:] == ["reboot"] for c in w.calls("systemctl"))
    print("\n".join(str(p) for p in made))
