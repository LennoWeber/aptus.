"""The S6 test world in a nested session (brief: never Lenno's account, logind, polkitd or power).

Everything the session code would reach outside the nested Hyprland is a fake in the temporary
HOME, written by build() before the nested session starts (as s4env.build; the same FAKE template
and the same calls.jsonl, one `[name, *args]` list per call):
  - the PAM stack `$HOME/.aptus-test/pam/aptus-test`: pam_exec (expose_authtok, stdout) with a
    script that accepts only TEST_PASSWORD and prints faillock's text while `lockout` is on, then
    pam_deny; never pam_unix, never a real account;
  - `gdbus` (logind: `monitor` prints the lines the test appends to logind-events, `call … Get
    LidClosed` answers from lid-closed), `systemctl`, `loginctl`, `systemd-run`,
    `systemd-inhibit` (records, then sleeps until killed), `fprintd-list` and `fprintd-verify`
    (answers from fingers, no-reader and finger-result), `hyprlock` (the fallback: records, writes
    hyprlock.pid, waits until hyprlock-exit holds a code and exits with it), `pgrep` (hyprlock:
    from hyprlock.pid), `aptus` (`lid status|start|stop` from lid-inhibitor) and `aptus-session`
    (`stop`: the release step);
  - session.json (Session.testConfig: `fakes: true` lets the shell run them) and the polkit
    double's request file.
The shell under APTUS_TEST takes these tools only from `$HOME/.aptus-test/bin` (Session.tool).
"""
from __future__ import annotations

import json
import os
import shutil
import subprocess
import time
from collections.abc import Iterator
from contextlib import contextmanager
from dataclasses import dataclass
from pathlib import Path

import s4env
from nested import Nested, test_processes
from s7win import S7Window, nested_env, type_text

# The test PAM stack's password (the only one it accepts; never a real account's).
TEST_PASSWORD = "aptus-test-pass"
# Faillock's English text, as pam_faillock sends it (the stack prints it while `lockout` is on).
FAILLOCK_TEXT = "The account is locked due to 3 failed logins.\n(1 minute left to unlock)"
# Every fake tool build() writes into $HOME/.aptus-test/bin.
FAKE_TOOLS = ("gdbus", "systemctl", "loginctl", "systemd-run", "systemd-inhibit", "fprintd-list",
              "fprintd-verify", "hyprlock", "pgrep", "aptus", "aptus-session")
# The class prefix of the S6 test windows (the refusing window of the still-open card).
CLASS_PREFIX = "aptus.e2e.s6."
# The test's internal monitor (the nested window's output plays eDP-1).
INTERNAL = "WAYLAND-1"
# Idle timers far away (seconds): the S6 tests set short ones where they test idle.
IDLE_OFF = {"dim": 100000, "lock": 100000, "screenOff": 100000, "lockedScreenOff": 100000}

BODIES = {
    "gdbus": """
import time
events = os.path.join(base, "logind-events")
if args[:1] == ["monitor"]:
    pos = os.path.getsize(events) if os.path.exists(events) else 0
    while True:
        if os.path.exists(events) and os.path.getsize(events) > pos:
            with open(events) as f:
                f.seek(pos)
                chunk = f.read()
                pos = f.tell()
            sys.stdout.write(chunk)
            sys.stdout.flush()
        time.sleep(0.05)
elif args[:1] == ["call"] and "LidClosed" in args:
    print("(<true>,)" if os.path.exists(os.path.join(base, "lid-closed")) else "(<false>,)")
else:
    code = 1
""",
    "systemctl": "",
    "loginctl": "",
    # as s4env: the guard and clipd units are refused, so aptus-session stays scope-only
    "systemd-run": s4env.BODIES["systemd-run"],
    "systemd-inhibit": """
import time
while True:
    time.sleep(3600)
""",
    "fprintd-list": """
if os.path.exists(os.path.join(base, "no-reader")):
    print("No devices available")
    code = 1
elif os.path.exists(os.path.join(base, "fingers")):
    print("Fingerprints for user %s on Test Reader (press):" % (args[0] if args else "?"))
    print(" - #0: right-index-finger")
else:
    print("User %s has no fingers enrolled for Test Reader." % (args[0] if args else "?"))
""",
    "fprintd-verify": """
import time
f = os.path.join(base, "finger-result")
while not os.path.exists(f):
    time.sleep(0.05)
code = int(open(f).read().strip() or "1")
os.remove(f)
print("Verify result: verify-match (done)" if code == 0 else "Verify result: verify-no-match")
""",
    "hyprlock": """
import time
pid = os.path.join(base, "hyprlock.pid")
ex = os.path.join(base, "hyprlock-exit")
open(pid, "w").write(str(os.getpid()))
while not os.path.exists(ex):
    time.sleep(0.05)
code = int(open(ex).read().strip() or "0")
os.remove(ex)
os.remove(pid)
""",
    "pgrep": """
code = 1
pid = os.path.join(base, "hyprlock.pid")
if args[-1:] == ["hyprlock"] and os.path.exists(pid):
    p = open(pid).read().strip()
    if p and os.path.exists("/proc/" + p):
        print(p)
        code = 0
""",
    "aptus": """
held = os.path.join(base, "lid-inhibitor")
if args[:1] == ["lid"]:
    if args[1:] == ["status"]:
        code = 0 if os.path.exists(held) else 1
    elif args[1:] == ["start"]:
        open(held, "w").close()
    elif args[1:] == ["stop"] and os.path.exists(held):
        os.remove(held)
""",
    "aptus-session": "",
}

CHECK = """#!/bin/sh
# The S6 test PAM stack's check (pam_exec expose_authtok: the password arrives on stdin).
base="$(dirname "$(dirname "$(readlink -f "$0")")")"
if [ -e "$base/lockout" ]; then
    printf '%s\\n' "The account is locked due to 3 failed logins."
    printf '%s\\n' "(1 minute left to unlock)"
    exit 1
fi
pw="$(tr -d '\\000')"
[ "$pw" = "{password}" ]
"""


def build(home: Path, **config: object) -> Path:
    """The S6 fakes, the PAM stack and session.json (`config` merged over the defaults: internal
    "WAYLAND-1", idle timers far away) in `home`; call before Nested.start. Returns the bin."""
    test = home / ".aptus-test"
    bindir = test / "bin"
    bindir.mkdir(parents=True, exist_ok=True)
    for name in FAKE_TOOLS:
        s4env._script(bindir / name, s4env.FAKE.format(body=BODIES[name]))
    pam_stack(home)
    values = {"fakes": True, "internal": INTERNAL, "idle": dict(IDLE_OFF)}
    values.update(config)
    (test / "session.json").write_text(json.dumps(values))
    return bindir


def pam_stack(home: Path) -> Path:
    """The test PAM config `aptus-test` and its check script; returns the config directory."""
    pam = home / ".aptus-test" / "pam"
    pam.mkdir(parents=True, exist_ok=True)
    check = pam / "check"
    s4env._script(check, CHECK.replace("{password}", TEST_PASSWORD))
    (pam / "aptus-test").write_text(
        "# The S6 test stack: only the test password, never a real account (pam_unix is absent).\n"
        f"auth [success=done default=ignore] pam_exec.so quiet stdout expose_authtok {check}\n"
        "auth requisite pam_deny.so\n"
        "account required pam_permit.so\n")
    return pam


@dataclass
class S6World:
    """One nested session built with build(): its Nested and the fakes' switches."""

    nested: Nested

    @property
    def test(self) -> Path:
        """$HOME/.aptus-test (the fakes' folder, calls.jsonl, the switches, session.json)."""
        return self.nested.home / ".aptus-test"

    def calls(self, name: str | None = None) -> list[list[str]]:
        """The recorded calls of one tool (or all), oldest first (s4env.calls)."""
        return s4env.calls(self.nested.home, name)

    def set_config(self, **values: object) -> None:
        """Merge values into session.json (the shell watches it)."""
        f = self.test / "session.json"
        data = json.loads(f.read_text()) if f.exists() else {}
        data.update(values)
        tmp = f.with_suffix(".tmp")
        tmp.write_text(json.dumps(data))
        tmp.replace(f)

    def _switch(self, name: str, on: bool, text: str = "") -> None:
        f = self.test / name
        if on:
            f.write_text(text)
        else:
            f.unlink(missing_ok=True)

    def _event(self, line: str) -> None:
        with open(self.test / "logind-events", "a") as f:
            f.write(line + "\n")

    def lid(self, closed: bool) -> None:
        """logind says LidClosed changed (a line for the fake `gdbus monitor`; the Get answer)."""
        self._switch("lid-closed", closed)
        v = "true" if closed else "false"
        self._event("/org/freedesktop/login1: org.freedesktop.DBus.Properties.PropertiesChanged "
                    f"('org.freedesktop.login1.Manager', {{'LidClosed': <{v}>}}, @as [])")

    def sleep(self, start: bool) -> None:
        """logind's PrepareForSleep(start)."""
        v = "true" if start else "false"
        self._event(f"/org/freedesktop/login1: org.freedesktop.login1.Manager.PrepareForSleep ({v},)")

    def lockout(self, on: bool) -> None:
        """The test stack answers every password with faillock's text and a failure (on)."""
        self._switch("lockout", on)

    def fingers(self, enrolled: bool) -> None:
        """What the fake fprintd-list answers."""
        self._switch("fingers", enrolled)

    def reader(self, present: bool) -> None:
        """Whether the fake fprintd-list finds a reader (absent: "No devices available", exit 1)."""
        self._switch("no-reader", not present)

    def finger_result(self, code: int) -> None:
        """The exit code of the next fake fprintd-verify (0: a match)."""
        self._switch("finger-result", True, str(code))

    def hyprlock_exit(self, code: int) -> None:
        """Let the running fake hyprlock exit with `code`."""
        self._switch("hyprlock-exit", True, str(code))

    def hyprlock_running(self) -> bool:
        return (self.test / "hyprlock.pid").exists()

    def lid_inhibitor(self, held: bool) -> None:
        """What the fake `aptus lid status` answers."""
        self._switch("lid-inhibitor", held)

    def session(self) -> dict:
        """`shell state`'s session part."""
        return self.nested.state()["services"]["session"]

    def idle(self) -> dict:
        """`shell state`'s idle part."""
        return self.nested.state()["services"]["idle"]

    def phase(self) -> str:
        return self.session()["phase"]

    def wait_phase(self, phase: str, timeout: float = 5.0) -> None:
        self.nested.wait_for(lambda: self.phase() == phase, timeout)

    def lock(self, timeout: float = 5.0) -> None:
        """Super+L through the shortcut; wait until the phase is "locked"."""
        self.nested.shortcut("lock")
        self.wait_phase("locked", timeout)

    def type_password(self, text: str) -> None:
        """Type into the focused lock surface (s7win.type_text) and press Enter."""
        if text:
            type_text(self.nested, text)
        self.nested.key("Return")

    def unlock(self, timeout: float = 8.0) -> None:
        """Type the test password; wait until the phase is "unlocked" again."""
        self.type_password(TEST_PASSWORD)
        self.wait_phase("unlocked", timeout)

    def polkit_request(self, message: str, action_id: str, identities: list[str]) -> None:
        """Hand the polkit double a request (its request file)."""
        f = self.test / "polkit-request.json"
        tmp = f.with_suffix(".tmp")
        tmp.write_text(json.dumps({"serial": time.time(), "message": message, "actionId": action_id,
                                   "identities": identities, "password": TEST_PASSWORD}))
        tmp.replace(f)

    def polkit(self) -> dict:
        """`shell state`'s polkit part (the double's flow: open, attempts, cancelled, succeeded)."""
        return self.session()["polkit"]


def shell_pid(nested: Nested) -> int:
    """The nested shell's pid: the qs among nested.test_processes (never one by name)."""
    for pid in test_processes(nested.home):
        try:
            argv = (Path("/proc") / str(pid) / "cmdline").read_bytes().split(b"\0")
        except OSError:
            continue
        if argv and os.path.basename(argv[0].decode()) in ("qs", "quickshell"):
            return pid
    return 0


def refusing_window(nested: Nested, name: str) -> S7Window:
    """A kitty (class CLASS_PREFIX + name) that answers a close request with its confirmation
    (confirm_os_window_close=1, a running child), so it stays open: the still-open card's window."""
    w = _Window(nested, name, name)
    shutil.rmtree(nested.home / ".cache" / "kitty", ignore_errors=True)
    nested.exec(f"kitty --class {w.cls} --title {name} -o confirm_os_window_close=1 -o remember_window_size=no sleep 3600")
    c = nested.wait_for(w.client, 15)
    w.address = c["address"]
    return w


def window(nested: Nested, name: str) -> S7Window:
    """A kitty (class CLASS_PREFIX + name) that closes when asked."""
    w = _Window(nested, name, name)
    shutil.rmtree(nested.home / ".cache" / "kitty", ignore_errors=True)
    nested.exec(f"kitty --class {w.cls} --title {name} -o confirm_os_window_close=0 -o remember_window_size=no")
    c = nested.wait_for(w.client, 15)
    w.address = c["address"]
    return w


class _Window(S7Window):
    @property
    def cls(self) -> str:
        return CLASS_PREFIX + self.name


def close_all(nested: Nested) -> None:
    """Kill every S6 test window (class prefix) and wait until they are gone."""
    def ours() -> list[dict]:
        return [c for c in nested.hyprctl("clients", as_json=True) or [] if c["class"].startswith(CLASS_PREFIX)]
    for c in ours():
        nested.hyprctl("dispatch", f'hl.dsp.window.kill({{ window = "address:{c["address"]}" }})')
    nested.wait_for(lambda: not ours(), 10)


def grim(nested: Nested, output: str, path: Path) -> Path:
    """grim of one output while the session is locked (the lock surface is what shows)."""
    path.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run(["grim", "-o", output, str(path)], env=nested_env(nested), check=True, timeout=10)
    return path


@contextmanager
def world(root: Path, **config: object) -> Iterator[S6World]:
    """A nested session of its own (build, start, start_shell; a test module's fixture), stopped
    at the end."""
    home = root / "home"
    home.mkdir(parents=True, exist_ok=True)
    s4env.build(home)
    build(home, **config)
    n = Nested(root, home)
    try:
        n.start()
        n.start_shell(20)
        yield S6World(n)
    finally:
        n.stop()
