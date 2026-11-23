"""`aptus-supervise`: runs and restarts the shell (07-architecture §10)."""
from __future__ import annotations

import glob
import json
import logging
import os
import shutil
import signal
import subprocess
import threading
import time
from collections.abc import Callable, Mapping, Sequence
from dataclasses import dataclass
from pathlib import Path

from . import hypr
from .log import setup
from .paths import Paths, get


@dataclass(frozen=True)
class RestartPolicy:
    delays: tuple[float, ...] = (0.5, 1.0, 2.0)   # after the 1st, 2nd, 3rd crash
    crash_window: float = 10.0                    # three crashes within this many seconds …
    crash_limit: int = 3                          # … switch to the slow retry
    slow_retry: float = 30.0

    def __post_init__(self) -> None:
        # Invariant: a policy that could spin (a zero delay or window) or has no limit is a bug.
        if (not self.delays or any(d <= 0 for d in self.delays) or self.crash_limit < 1
                or self.crash_window <= 0 or self.slow_retry <= 0):
            raise ValueError(f"supervise invariant: bad restart policy {self}")


@dataclass
class CrashLog:
    times: list[float]                            # monotonic times of recent crashes
    streak: int = 0                               # crashes since the last run of ≥ crash_window s
    started: float = 0.0                          # monotonic start of the current run
    slow: bool = False                            # in the slow retry (until a long run)


def shell_command(paths: Paths) -> list[str]:
    """qs -p <repo>/shell --no-duplicate."""
    return ["qs", "-p", str(paths.shell), "--no-duplicate"]


def shell_env(paths: Paths, env: Mapping[str, str]) -> dict[str, str]:
    """The shell's environment: `env` plus APTUS_DEV=1 while <runtime>/dev exists (aptus dev)."""
    out = dict(env)
    if paths.dev_flag.exists():
        out["APTUS_DEV"] = "1"
    else:
        out.pop("APTUS_DEV", None)       # `aptus dev off` must win over an inherited value
    return out


def next_delay(policy: RestartPolicy, crashes: CrashLog, now: float) -> tuple[float, bool]:
    """Record a crash at `now` → (the wait before the next start, whether this crash switched to
    the slow retry). The wait is 0.5, 1, 2 s along a streak of short runs; once crash_limit
    crashes fall inside crash_window, the slow retry for every restart (07 §10). The switch fires
    the lock fallback and the notice, once until a run of ≥ crash_window s starts over (new
    streak, fast again)."""
    if crashes.streak < 0 or now < crashes.started:
        raise ValueError("supervise invariant: negative streak or a crash before the run started")
    if now - crashes.started >= policy.crash_window:
        crashes.streak, crashes.slow = 0, False
    crashes.streak += 1
    crashes.times[:] = [t for t in crashes.times if now - t <= policy.crash_window] + [now]
    if crashes.slow or len(crashes.times) >= policy.crash_limit:
        switched, crashes.slow = not crashes.slow, True
        return policy.slow_retry, switched
    return policy.delays[min(crashes.streak, len(policy.delays)) - 1], False


def hyprlock_command(paths: Paths) -> list[str] | None:
    """The fallback locker: hyprlock (with aptus's hyprlock.conf once it exists); under
    APTUS_TEST only $HOME/.aptus-test/bin/hyprlock (a test must never start the real one: it
    would check the real account's password), None when that fake is missing."""
    exe = "hyprlock"
    if paths.test:
        fake = paths.test_bin / "hyprlock"
        if not (fake.is_file() and os.access(fake, os.X_OK)):
            return None
        exe = str(fake)
    # The aptus hyprlock.conf exists only after the first theme render (S2). --grace 0: never a
    # grace period, even from the user's own hyprlock.conf (as Session.qml's fallback).
    return [exe, "--grace", "0", *(["-c", str(paths.hyprlock_conf)] if paths.hyprlock_conf.exists() else [])]


def fallback_settle(paths: Paths) -> float:
    """surfaces.lock.fallbackSettleMs of tokens.json in seconds (0.5 when unreadable): a hyprlock
    that exits sooner never held the session (Session.qml uses the same token)."""
    try:
        return float(json.loads(paths.tokens.read_text())["surfaces"]["lock"]["fallbackSettleMs"]) / 1000
    except (OSError, ValueError, KeyError, TypeError):
        return 0.5


def clear_marker_after(paths: Paths, proc: subprocess.Popen, shell_running: Callable[[], bool],
                       settle: float | None = None) -> threading.Thread:
    """Wait for the fallback hyprlock in a thread: when it exits 0 (it unlocked) while no shell
    runs, remove the locked marker, so the next shell start does not lock a session the user has
    just unlocked. A running shell saw the marker and holds its own lock: the marker stays, the
    shell removes it at its own unlock (session.md §1 Robustness). An exit 0 sooner than `settle`
    seconds (default: fallback_settle) is a hyprlock that was refused and never locked: the marker
    stays, so the restarted shell relocks at once."""
    limit = fallback_settle(paths) if settle is None else settle
    started = time.monotonic()

    def wait() -> None:
        code = proc.wait()
        if code == 0 and time.monotonic() - started < limit:
            logging.getLogger("aptus.supervise").warning("hyprlock exited 0 at once (it never locked): the locked marker stays")
        elif code == 0 and not shell_running():
            paths.locked_marker.unlink(missing_ok=True)
            logging.getLogger("aptus.supervise").info("hyprlock unlocked: the locked marker is removed")
    t = threading.Thread(target=wait, name="hyprlock-wait", daemon=True)
    t.start()
    return t


def on_crash_limit(paths: Paths) -> subprocess.Popen | None:
    """hyprlock when the locked marker exists, then the Hyprland notification of 07 §10; the
    hyprlock started (None when none was)."""
    log = logging.getLogger("aptus.supervise")
    started = None
    if paths.locked_marker.exists():
        running = False
        for comm in glob.glob("/proc/[0-9]*/comm"):
            try:
                running = running or Path(comm).read_text().strip() == "hyprlock"
            except OSError:      # the process ended meanwhile
                pass
        command = hyprlock_command(paths)
        if running:
            log.warning("crash limit while locked: hyprlock is already running")
        elif command is None:
            log.error("crash limit while locked: no hyprlock under APTUS_TEST (no fake in the test bin)")
        else:
            log.warning("crash limit while locked: starting %s", " ".join(command))
            try:
                started = subprocess.Popen(command, stdin=subprocess.DEVNULL, start_new_session=True)
            except OSError as e:
                log.error("cannot start hyprlock: %s", e)
    try:
        hypr.notify("aptus keeps crashing — Super+Return opens a terminal, `aptus logs` shows why",
                    10000)
    except hypr.HyprError as e:
        log.error("cannot show the crash notification: %s", e)
    return started


def run(paths: Paths, policy: RestartPolicy, command: Sequence[str]) -> int:
    """Run and restart until SIGTERM/SIGINT; an exit 0 with the restart flag restarts at once,
    an exit 0 without it ends the supervisor."""
    log = logging.getLogger("aptus.supervise")
    crashes = CrashLog(times=[])
    state: dict = {"stop": False, "child": None}

    def forward(signum: int, _frame: object) -> None:
        state["stop"] = True
        child = state["child"]
        if child is not None and child.poll() is None:
            child.send_signal(signum)

    previous = {sig: signal.signal(sig, forward) for sig in (signal.SIGTERM, signal.SIGINT)}
    paths.make_runtime()
    paths.restart_flag.unlink(missing_ok=True)       # a stale request from an earlier session
    try:
        while not state["stop"]:
            sink, logger = None, None
            if paths.test:
                sink = open(paths.home / "aptus-shell.log", "ab")
            elif shutil.which("systemd-cat"):
                logger = subprocess.Popen(["systemd-cat", "-t", "aptus-shell"],
                                          stdin=subprocess.PIPE)
                sink = logger.stdin
            try:
                log.info("starting the shell: %s", " ".join(command))
                crashes.started = time.monotonic()
                state["child"] = subprocess.Popen(list(command), env=shell_env(paths, os.environ),
                                                  stdin=subprocess.DEVNULL, stdout=sink,
                                                  stderr=sink)
            except OSError as e:
                log.error("cannot start the shell: %s", e)
                state["child"] = None
                rc = 127
            finally:
                if sink is not None:
                    sink.close()      # the shell holds its own copy; the logger ends with it
            if state["child"] is not None:
                rc = state["child"].wait()
            if logger is not None:
                logger.wait()
            if state["stop"]:
                break
            if rc == 0 and paths.restart_flag.exists():
                paths.restart_flag.unlink(missing_ok=True)
                log.info("restart requested")
                continue
            if rc == 0:
                log.info("the shell exited normally; the supervisor ends")
                break
            now = time.monotonic()
            delay, switched = next_delay(policy, crashes, now)
            log.warning("the shell exited with %s; restarting in %g s", rc, delay)
            if switched:
                locker = on_crash_limit(paths)
                if locker is not None:
                    clear_marker_after(paths, locker, lambda: state["child"] is not None
                                       and state["child"].poll() is None)
            end = time.monotonic() + delay
            while not state["stop"] and time.monotonic() < end:
                time.sleep(min(0.1, max(0.0, end - time.monotonic())))
    finally:
        for sig, handler in previous.items():
            signal.signal(sig, handler)
    return 0


def main(argv: Sequence[str]) -> int:
    setup("supervise")
    p = get()
    return run(p, RestartPolicy(), list(argv) or shell_command(p))
