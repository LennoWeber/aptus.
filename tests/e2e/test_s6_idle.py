"""S6 idle in a nested session (surfaces/session.md §2) with short timers from session.json: the
dim (the fake backlight through the fake brightnessctl, never the real one) and its restore on
input, the lock, the screen off (dpms on the nested outputs only) and on again, the locked screen
off, Keep awake (Spotlight's Caffeine: no timer, the fake systemd-inhibit idle), and the
fullscreen idle_inhibit rule."""
from __future__ import annotations

import os
import re
import time
from collections.abc import Iterator

import pytest

import s6env
from nested import real_signature
from s6env import IDLE_OFF, S6World

KNOWN = [re.compile(r"qt\.qpa\.services.*Failed to register with host portal")]


@pytest.fixture(scope="module")
def w(tmp_path_factory: pytest.TempPathFactory) -> Iterator[S6World]:
    if not os.environ.get("APTUS_REAL_HYPRLAND_SIGNATURE"):
        pytest.skip("not inside a Hyprland session")
    real_signature()
    root = tmp_path_factory.mktemp("s6idle")
    with s6env.world(root) as world:
        world.nested.hyprctl("dismissnotify")
        yield world
        (root / "harness.log").write_text("\n".join(world.nested.log))


@pytest.fixture(autouse=True)
def timers_off(w: S6World) -> Iterator[None]:
    yield
    w.set_config(idle=IDLE_OFF)
    w.nested.key("Shift_L")
    if w.phase() != "unlocked":
        w.unlock()


def idle(w: S6World, **short: int) -> None:
    w.set_config(idle={**IDLE_OFF, **short})
    w.nested.key("Shift_L")                 # the idle time starts now


def dpms_on(w: S6World) -> bool:
    return all(m["dpmsStatus"] for m in w.nested.hyprctl("monitors", as_json=True))


def test_dim_and_restore(w: S6World) -> None:
    hw = w.nested.hw
    start = hw.backlight_value()
    idle(w, dim=2)
    w.nested.wait_for(lambda: w.idle()["dimmed"], 6)
    w.nested.wait_for(lambda: hw.backlight_value() < start, 5)
    time.sleep(2.5)                         # idleDimMs
    assert hw.backlight_value() < start * 0.5
    w.nested.key("Shift_L")
    w.nested.wait_for(lambda: not w.idle()["dimmed"], 3)
    w.nested.wait_for(lambda: abs(hw.backlight_value() - start) <= hw.backlight_max // 100, 3)
    assert w.phase() == "unlocked"


def test_lock_after_idle(w: S6World) -> None:
    idle(w, dim=1, lock=3)
    w.wait_phase("locked", 8)
    assert not w.idle()["dimmed"]           # the lock ends the dim
    w.unlock()


def test_screen_off_and_on(w: S6World) -> None:
    idle(w, screenOff=2)
    w.nested.wait_for(lambda: w.idle()["screenOff"] and not dpms_on(w), 6)
    w.nested.key("Shift_L")
    w.nested.wait_for(lambda: not w.idle()["screenOff"] and dpms_on(w), 4)


def test_locked_screen_off(w: S6World) -> None:
    w.lock()
    idle(w, lockedScreenOff=2)
    # session.json is watched: the new timers arrive a moment after the write
    w.nested.wait_for(lambda: w.idle()["timers"]["lockedScreenOff"] == 2, 3)
    assert w.idle()["timers"]["lock"] == 0
    w.nested.wait_for(lambda: w.idle()["screenOff"] and not dpms_on(w), 6)
    w.nested.key("Shift_L")
    w.nested.wait_for(lambda: dpms_on(w), 4)
    w.unlock()


def caffeine(w: S6World, on: bool) -> None:
    """Spotlight's Caffeine command (opened with its query through IPC, then Enter)."""
    w.nested.msg("spotlight", "open", "caffeine on" if on else "caffeine off", "")
    st = w.nested.state
    w.nested.wait_for(lambda: st()["monitors"][st()["global"]["activeMonitor"]]["notch"] == "spotlight", 5)
    time.sleep(1.0)
    w.nested.key("Return")
    w.nested.wait_for(lambda: w.idle()["keepAwake"] is on, 5)


def test_keep_awake(w: S6World) -> None:
    idle(w, dim=2, lock=3)
    caffeine(w, True)
    try:
        assert w.idle()["timers"] == {"dim": 0, "lock": 0, "screenOff": 0, "lockedScreenOff": 0}
        w.nested.wait_for(lambda: w.idle()["inhibitor"], 3)
        assert any("--what=idle" in c for c in w.calls("systemd-inhibit"))
        time.sleep(4.5)                     # past both timers
        assert w.phase() == "unlocked" and not w.idle()["dimmed"]
    finally:
        caffeine(w, False)
    assert not w.idle()["inhibitor"]
    assert w.idle()["timers"]["dim"] == 2


def test_fullscreen_inhibits(w: S6World) -> None:
    win = s6env.window(w.nested, "video")
    try:
        w.nested.hyprctl("dispatch", f"hl.dsp.window.fullscreen({{ window = \"address:{win.address}\", mode = \"fullscreen\" }})")
        w.nested.wait_for(lambda: (win.client() or {}).get("fullscreen", 0) > 0, 5)
        idle(w, dim=2)
        time.sleep(4.0)
        assert not w.idle()["dimmed"]
    finally:
        s6env.close_all(w.nested)
    w.nested.key("Shift_L")
    w.nested.wait_for(lambda: w.idle()["dimmed"], 6)  # no window: the dim comes


def test_zz_shell_log_is_clean(w: S6World) -> None:
    log = (w.nested.home / "aptus-shell.log").read_text(errors="replace")
    bad = [line for line in log.splitlines()
           if re.search(r"\b(WARN|ERROR|CRIT|FATAL)\b|invariant", line) and not any(k.search(line) for k in KNOWN)]
    assert not bad, "\n".join(bad[:20])
    assert w.nested.hyprctl("configerrors").strip() in ("", "no errors")
