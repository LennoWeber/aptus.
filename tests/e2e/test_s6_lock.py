"""S6 lock screen in a nested session (surfaces/session.md §1, M-25; brief: the test PAM stack
only, never Lenno's account): lock and unlock, the marker, a wrong password and faillock's text,
the OSD of a media key while locked, the fingerprint beside PAM and hidden without a finger, the built-in pill when the
content is broken, the hyprlock fallback when the lock is refused, P-12 (the shell killed while
locked relocks at once, 10 ×) and 50 lock/unlock cycles."""
from __future__ import annotations

import os
import re
import signal
import time
from collections.abc import Iterator

import pytest

import s6env
from nested import real_signature
from s3bus import setting
from s6env import S6World

# Qt's portal line (as S1/S3/S4), Quickshell's PAM subprocess chatter (debug lines without a
# level), and the lines the refused-lock test causes on purpose.
KNOWN = [re.compile(r"qt\.qpa\.services.*Failed to register with host portal"),
         re.compile(r"test: the session lock is refused"),
         re.compile(r"the session lock failed: hyprlock takes over"),
         re.compile(r"hyprlock exited 1"),
         re.compile(r"the session lock was refused or lost")]


@pytest.fixture(scope="module")
def w(tmp_path_factory: pytest.TempPathFactory) -> Iterator[S6World]:
    if not os.environ.get("APTUS_REAL_HYPRLAND_SIGNATURE"):
        pytest.skip("not inside a Hyprland session")
    real_signature()
    root = tmp_path_factory.mktemp("s6lock")
    with s6env.world(root) as world:
        world.nested.hyprctl("dismissnotify")
        yield world
        (root / "harness.log").write_text("\n".join(world.nested.log))


@pytest.fixture(autouse=True)
def unlocked(w: S6World) -> Iterator[None]:
    """Every test starts and ends unlocked (a failing one must not leave the next locked)."""
    yield
    if w.phase() == "fallback" and w.hyprlock_running():
        w.hyprlock_exit(0)
    if w.phase() == "locked":
        w.lockout(False)
        w.unlock()
    w.nested.wait_for(lambda: w.phase() == "unlocked", 8)


def marker(w: S6World) -> bool:
    return w.nested.paths.locked_marker.exists()


def test_lock_and_unlock(w: S6World) -> None:
    assert w.phase() == "unlocked" and not marker(w)
    w.lock()
    s = w.session()
    assert s["locked"] and not s["instant"] and marker(w)
    assert w.nested.state()["global"]["locked"]
    # the pill had the keyboard from the start: typing needs no click
    w.unlock()
    assert not marker(w)
    assert not w.nested.state()["global"]["locked"]


def test_wrong_password_then_faillock(w: S6World) -> None:
    w.lock()
    assert marker(w)                    # a second lock writes it again
    w.type_password("not-the-password")
    w.nested.wait_for(lambda: w.session()["wrongCount"] == 1, 5)
    s = w.session()
    assert s["authMessage"] == "Wrong password" and s["authError"] and s["phase"] == "locked"
    # faillock's lines, read in minutes
    w.lockout(True)
    w.type_password(s6env.TEST_PASSWORD)
    w.nested.wait_for(lambda: w.session()["wrongCount"] == 2, 5)
    s = w.session()
    assert s["authMessage"] == "Account locked for 1 min" and s["authError"]
    w.lockout(False)
    w.unlock()


def test_media_key_osd_while_locked(w: S6World) -> None:
    w.lock()
    mon = w.nested.state()["global"]["activeMonitor"]
    w.nested.shortcut("vol-up")
    w.nested.wait_for(lambda: any(e["kind"] == "osd" for e in w.nested.state()["monitors"][mon]["passive"]), 5)
    # a mode stays refused while locked
    assert w.nested.msg("session", "sheet") == "closed"
    w.unlock()


def test_fingerprint_beside_pam(w: S6World) -> None:
    setting(w.nested, "lock.fingerprint", True)
    w.fingers(True)
    try:
        w.lock()
        w.nested.wait_for(lambda: w.session()["fingerprint"] == "verify", 5)
        w.nested.wait_for(lambda: w.calls("fprintd-verify"), 5)
        w.finger_result(0)
        w.wait_phase("unlocked", 8)
    finally:
        w.fingers(False)
        setting(w.nested, "lock.fingerprint", None)


def test_fingerprint_hidden_without_a_finger_or_a_reader(w: S6World) -> None:
    """P-22's hidden path: the setting on, but no finger enrolled (as on this machine), then no
    reader at all: no glyph, no fprintd-verify, the password unlocks, nothing hangs."""
    setting(w.nested, "lock.fingerprint", True)
    try:
        for present in (True, False):
            w.reader(present)
            before = len(w.calls("fprintd-list"))
            verifies = len(w.calls("fprintd-verify"))
            w.lock()
            w.nested.wait_for(lambda: len(w.calls("fprintd-list")) > before, 5)
            time.sleep(0.5)
            assert w.session()["fingerprint"] == "off"
            assert len(w.calls("fprintd-verify")) == verifies
            w.unlock()
    finally:
        w.reader(True)
        setting(w.nested, "lock.fingerprint", None)


def test_broken_content_leaves_the_builtin_pill(w: S6World) -> None:
    w.set_config(brokenContent=True)
    try:
        time.sleep(0.5)
        w.lock()
        time.sleep(0.6)
        w.type_password("wrong")
        w.nested.wait_for(lambda: w.session()["wrongCount"] >= 1, 5)
        w.unlock()
    finally:
        w.set_config(brokenContent=False)


def test_refused_lock_falls_back_to_hyprlock(w: S6World) -> None:
    w.set_config(refuseLock=True)
    try:
        time.sleep(0.5)
        w.nested.shortcut("lock")
        w.wait_phase("fallback", 5)
        w.nested.wait_for(w.hyprlock_running, 5)
        assert marker(w) and w.session()["locked"]
        # hyprlock crashed: started again, still locked
        w.hyprlock_exit(1)
        w.nested.wait_for(lambda: w.session()["fallbackTries"] == 2, 5)
        w.nested.wait_for(w.hyprlock_running, 5)
        assert w.session()["locked"]
        # hyprlock unlocked (after a moment: an exit 0 sooner than fallbackSettleMs never held
        # the session and counts as a crash)
        time.sleep(0.8)
        w.hyprlock_exit(0)
        w.wait_phase("unlocked", 5)
        assert not marker(w)
        assert len(w.calls("hyprlock")) == 2
    finally:
        w.set_config(refuseLock=False)
        time.sleep(0.5)


def test_p12_shell_killed_while_locked_relocks(w: S6World) -> None:
    """P-12: the nested shell is killed while locked; the supervisor restarts it, it finds the
    marker and locks again at once (instant), 10 times. Meanwhile Hyprland keeps the session
    locked (allow_session_lock_restore; the phase-5 probe saw it with grim): hyprctl has no lock
    status, so this test checks the shell's side, the marker and the relock.
    The kills are 11 s apart: three crashes within 10 s would switch the supervisor to its slow
    retry (07 §10)."""
    w.lock()
    times = []
    for i in range(10):
        pid = s6env.shell_pid(w.nested)
        assert pid
        t0 = time.monotonic()
        os.kill(pid, signal.SIGKILL)
        w.nested.wait_for(lambda: s6env.shell_pid(w.nested) not in (0, pid), 10)

        def relocked() -> bool:
            try:
                s = w.session()
            except Exception:
                return False
            return s["phase"] == "locked" and s["instant"]
        w.nested.wait_for(relocked, 10)
        times.append(time.monotonic() - t0)
        assert marker(w)
        if i < 9:
            time.sleep(max(0.0, 11.0 - (time.monotonic() - t0)))
    print("P-12 relock times (s):", [round(t, 2) for t in times])
    assert max(times) < 5
    w.unlock()
    assert not marker(w)


def test_lock_unlock_50_times(w: S6World) -> None:
    for i in range(50):
        w.lock(5)
        assert marker(w), f"cycle {i}: no marker"
        w.unlock(8)
    assert not marker(w)


def test_zz_shell_log_is_clean(w: S6World) -> None:
    log = (w.nested.home / "aptus-shell.log").read_text(errors="replace")
    bad = [line for line in log.splitlines()
           if re.search(r"\b(WARN|ERROR|CRIT|FATAL)\b|invariant", line) and not any(k.search(line) for k in KNOWN)]
    assert not bad, "\n".join(bad[:20])
    assert w.nested.hyprctl("configerrors").strip() in ("", "no errors")
