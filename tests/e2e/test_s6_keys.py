"""S6 keys (05 §6): every lock and session entry and every hardware key on the lock screen, in a
nested session of its own. The binds are read from the nested Hyprland (`hyprctl binds`); a
virtual keyboard cannot fire binds (probes.md), so a bind's action is dispatched as the bind does
it: `hl.dsp.global` for the shell's shortcuts, the bind's own command for the lock binds.
The last test logs out (Super+M): the nested Hyprland exits, so it runs last."""
from __future__ import annotations

import os
import re
import signal
import time
from collections.abc import Iterator
from pathlib import Path

import pytest

import s6env
import nested as harness
from nested import Nested, real_signature
from s3bus import FakePlayer, settle
from s6env import S6World

KNOWN = [re.compile(r"qt\.qpa\.services.*Failed to register with host portal")]

# 05 §6 "Shell surfaces", the session rows: bind id → (key, modmask, dispatcher kind, locked).
# Super = modmask 64; the lock key is `locked` (it works on the lock screen, where it does nothing).
SESSION_BINDS = {
    "session": ("X", 64, "global", False),
    "lock": ("L", 64, "exec_cmd", False),
    "lock-key": ("XF86ScreenSaver", 0, "exec_cmd", True),
    "logout": ("M", 64, "global", False),
}
# 05 §6 "Hardware keys": every one is `locked`.
HARDWARE_BINDS = ("vol-up", "vol-down", "vol-up-fine", "vol-down-fine", "mute", "mic-mute",
                  "bright-up", "bright-down", "bright-up-f", "bright-down-f", "kbd-up", "kbd-down",
                  "kbd-toggle", "media-play", "media-pause", "media-next", "media-prev", "capslock")


@pytest.fixture(scope="module")
def w(tmp_path_factory: pytest.TempPathFactory) -> Iterator[S6World]:
    if not os.environ.get("APTUS_REAL_HYPRLAND_SIGNATURE"):
        pytest.skip("not inside a Hyprland session")
    real_signature()
    root = tmp_path_factory.mktemp("s6keys")
    with s6env.world(root) as world:
        world.nested.hyprctl("dismissnotify")
        yield world
        (root / "harness.log").write_text("\n".join(world.nested.log))


def binds(n: Nested) -> dict[str, dict]:
    """The nested Hyprland's aptus binds by id (the description's first field)."""
    out = {}
    for b in n.hyprctl("binds", as_json=True) or []:
        d = b.get("description", "")
        if d.startswith("aptus:"):
            out[d.split(" | ")[0][len("aptus:"):]] = b
    return out


def lock_command(n: Nested) -> str:
    """The lock binds' command as hypr/binds.lua builds it with the nested HOME
    (tests/unit/test_binds_lua.py checks the text), with the test bin's fake hyprlock in place of
    the real one: if the shell did not answer, the fallback must never reach the real PAM service."""
    home = str(n.home)
    fake = f"{home}/.aptus-test/bin/hyprlock"
    return (f"{home}/.local/bin/aptus msg session lock || {fake} -c "
            f"{home}/.local/state/aptus/hyprlock.conf || {fake}")


def real_hyprlocks(n: Nested) -> list[int]:
    """Real hyprlock processes of the nested session (none should ever run: the command above
    uses the fake). Never type a password while one runs: it would reach the real account's PAM."""
    found = []
    for pid in harness.test_processes(n.home):
        try:
            exe = os.readlink(f"/proc/{pid}/exe")
        except OSError:
            continue
        if os.path.basename(exe) == "hyprlock":
            found.append(pid)
    return found


def locked_by_the_shell(w: S6World) -> None:
    """The shell holds the lock, no fallback hyprlock runs (else it is ended, by pid, and the test
    fails before anything is typed)."""
    w.wait_phase("locked", 5)
    stray = real_hyprlocks(w.nested)
    for pid in stray:
        os.kill(pid, signal.SIGTERM)
    assert not stray, "a real hyprlock runs in the nested session"
    assert not w.hyprlock_running(), "the lock bind fell through to hyprlock"


def passive(w: S6World, kind: str, key: str | None = None) -> dict | None:
    st = w.nested.state()
    for e in st["monitors"][st["global"]["activeMonitor"]]["passive"]:
        if e["kind"] == kind and (key is None or e["key"] == key):
            return e
    return None


def svc(w: S6World, name: str) -> dict:
    return w.nested.state()["services"][name]


def notch(w: S6World) -> str:
    st = w.nested.state()
    return st["monitors"][st["global"]["activeMonitor"]]["notch"]


@pytest.fixture(autouse=True)
def unlocked(w: S6World) -> Iterator[None]:
    yield
    if w.nested.proc is not None and w.nested.proc.poll() is not None:
        return                                   # the logout test ended the nested session
    if w.phase() == "locked" and not real_hyprlocks(w.nested):
        w.unlock()
    w.nested.wait_for(lambda: w.phase() == "unlocked", 8)


def test_the_binds_of_05_section_6(w: S6World) -> None:
    have = binds(w.nested)
    for id_, (key, mods, kind, locked) in SESSION_BINDS.items():
        b = have.get(id_)
        assert b, f"no bind {id_}"
        assert (b["key"], b["modmask"], b["locked"]) == (key, mods, locked), id_
        assert f"({kind})" in b["dispatcher"], (id_, b["dispatcher"])
    for id_ in HARDWARE_BINDS:
        b = have.get(id_)
        assert b, f"no bind {id_}"
        assert b["locked"], f"{id_} is not locked: it would not work on the lock screen"
    assert have["capslock"]["non_consuming"] and have["capslock"]["release"]


def test_super_l_and_the_lock_key(w: S6World) -> None:
    w.nested.exec(lock_command(w.nested))           # Super+L
    locked_by_the_shell(w)
    assert not w.session()["instant"]
    # XF86ScreenSaver on the lock screen: the same command; the lock stays as it is
    w.nested.exec(lock_command(w.nested))
    settle(0.8)
    s = w.session()
    assert s["phase"] == "locked" and s["fallbackTries"] == 0
    assert not real_hyprlocks(w.nested)
    w.unlock()


def test_super_x_toggles_the_sheet(w: S6World) -> None:
    w.nested.shortcut("session")
    w.nested.wait_for(lambda: notch(w) == "session", 3)
    w.nested.shortcut("session")
    w.nested.wait_for(lambda: notch(w) != "session", 3)


def test_session_keys_do_nothing_while_locked(w: S6World) -> None:
    w.lock()
    w.nested.shortcut("session")
    w.nested.shortcut("logout")
    settle(0.8)
    assert notch(w) != "session"
    assert w.session()["end"]["phase"] == "idle"
    assert w.phase() == "locked"


def test_hardware_keys_on_the_lock_screen(w: S6World) -> None:
    """Volume, mute, mic, brightness, the keyboard light, media and Caps Lock act while locked
    and show their OSD (which the lock surface draws from the passive list, 07 §5)."""
    hw = w.nested.hw
    player = FakePlayer(w.nested, "aptuss6keys", playing=True)
    try:
        w.nested.wait_for(lambda: svc(w, "media")["active"].endswith("aptuss6keys"), 5)
        w.nested.wait_for(lambda: svc(w, "brightness")["hasBacklight"], 5)
        w.lock()
        n = w.nested

        v0 = svc(w, "audio")["volume"]
        n.shortcut("vol-up")
        n.wait_for(lambda: svc(w, "audio")["volume"] > v0, 3)
        n.wait_for(lambda: passive(w, "osd", "volume"), 3)
        v1 = svc(w, "audio")["volume"]
        n.shortcut("vol-down-fine")
        n.wait_for(lambda: abs(svc(w, "audio")["volume"] - (v1 - 0.01)) < 1e-6, 3)
        n.shortcut("vol-up-fine")
        n.wait_for(lambda: abs(svc(w, "audio")["volume"] - v1) < 1e-6, 3)
        n.shortcut("vol-down")
        n.wait_for(lambda: svc(w, "audio")["volume"] < v1, 3)
        for name, field in (("mute", "muted"), ("mic-mute", "micMuted")):
            n.shortcut(name)
            n.wait_for(lambda f=field: svc(w, "audio")[f], 3)
            n.shortcut(name)
            n.wait_for(lambda f=field: not svc(w, "audio")[f], 3)
        n.wait_for(lambda: passive(w, "osd", "mic"), 3)

        raw0 = hw.backlight_value()
        n.shortcut("bright-up")
        n.wait_for(lambda: hw.backlight_value() > raw0, 3)
        n.wait_for(lambda: passive(w, "osd", "brightness"), 3)
        up = hw.backlight_value()
        n.shortcut("bright-down-fine")
        n.wait_for(lambda: hw.backlight_value() < up, 3)
        down = hw.backlight_value()
        n.shortcut("bright-up-fine")
        n.wait_for(lambda: hw.backlight_value() > down, 3)
        n.shortcut("bright-down")
        n.wait_for(lambda: hw.backlight_value() < up, 3)

        n.wait_for(lambda: svc(w, "brightness")["kbdMax"] == hw.kbd_max, 5)
        k0 = hw.kbd_value()
        n.shortcut("kbd-up")
        n.wait_for(lambda: hw.kbd_value() == min(hw.kbd_max, k0 + 1), 3)
        n.wait_for(lambda: passive(w, "osd", "kbd"), 3)
        on = hw.kbd_value()
        n.shortcut("kbd-toggle")
        n.wait_for(lambda: hw.kbd_value() == 0, 3)
        n.shortcut("kbd-toggle")
        n.wait_for(lambda: hw.kbd_value() == on, 3)
        n.shortcut("kbd-down")
        n.wait_for(lambda: hw.kbd_value() == on - 1, 3)

        n.shortcut("media-toggle")
        n.wait_for(lambda: any(c in ("PlayPause", "Pause") for c in player.calls()), 3)
        n.shortcut("media-next")
        n.wait_for(lambda: "Next" in player.calls(), 3)
        n.shortcut("media-prev")
        n.wait_for(lambda: "Previous" in player.calls(), 3)

        n.shortcut("capslock-on")
        n.wait_for(lambda: passive(w, "osd", "caps"), 3)
        n.shortcut("capslock-off")
        kb = next(k for k in n.hyprctl("devices", as_json=True)["keyboards"] if k.get("main"))
        n.hyprctl("switchxkblayout", kb["name"], "next")
        n.wait_for(lambda: passive(w, "osd", "layout"), 3)
        n.hyprctl("switchxkblayout", kb["name"], "next")

        assert w.phase() == "locked"                # no key unlocked anything
    finally:
        player.stop()


def test_zz_shell_log_is_clean(w: S6World) -> None:
    log = (w.nested.home / "aptus-shell.log").read_text(errors="replace")
    bad = [line for line in log.splitlines()
           if re.search(r"\b(WARN|ERROR|CRIT|FATAL)\b|invariant", line) and not any(k.search(line) for k in KNOWN)]
    assert not bad, "\n".join(bad[:20])
    assert w.nested.hyprctl("configerrors").strip() in ("", "no errors")


def test_zzz_super_m_logs_out_gracefully(w: S6World) -> None:
    """Super+M: a window that closes when asked, then the release (the fake aptus-session, with
    the held-back S6 shared commit) and Hyprland's exit of the nested session."""
    win = s6env.window(w.nested, "logout")
    w.nested.shortcut("logout")
    w.nested.wait_for(lambda: win.client() is None, 8)
    w.nested.wait_for(lambda: w.nested.proc.poll() is not None, 15)
    calls = w.calls()
    assert not [c for c in calls if c[0] == "systemctl"]       # a logout is no machine action
    if any(c[0] == "aptus-session" for c in calls):
        assert ["aptus-session", "stop"] in w.calls("aptus-session")
    # the shell's log ends with the exit, not a crash
    time.sleep(0.5)
    log = Path(w.nested.home / "aptus-shell.log").read_text(errors="replace")
    assert "act: logout" in log
