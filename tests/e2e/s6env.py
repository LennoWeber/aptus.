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
    (answers from fingers / finger-result), `hyprlock` (the fallback: records, writes
    hyprlock.pid, waits until hyprlock-exit holds a code and exits with it), `pgrep` (hyprlock:
    from hyprlock.pid), `aptus` (`lid status|start|stop` from lid-inhibitor) and `aptus-session`
    (`stop`: the release step);
  - session.json (Session.testConfig) and the polkit double's request file.
The shell under APTUS_TEST takes these tools only from `$HOME/.aptus-test/bin` (Session.tool).
"""
from __future__ import annotations

from collections.abc import Iterator
from contextlib import contextmanager
from dataclasses import dataclass
from pathlib import Path

from nested import Nested
from s7win import S7Window

# The test PAM stack's password (the only one it accepts; never a real account's).
TEST_PASSWORD = "aptus-test-pass"
# Faillock's English text, as pam_faillock sends it (the stack prints it while `lockout` is on).
FAILLOCK_TEXT = "The account is locked due to 3 failed logins.\n(1 minute left to unlock)"
# Every fake tool build() writes into $HOME/.aptus-test/bin.
FAKE_TOOLS = ("gdbus", "systemctl", "loginctl", "systemd-run", "systemd-inhibit", "fprintd-list",
              "fprintd-verify", "hyprlock", "pgrep", "aptus", "aptus-session")
# The class prefix of the S6 test windows (the refusing window of the still-open card).
CLASS_PREFIX = "aptus.e2e.s6."


def build(home: Path, **config: object) -> Path:
    """The S6 fakes, the PAM stack and session.json (`config` merged over the defaults: internal
    "WAYLAND-1", short idle timers off) in `home`; call before Nested.start. Returns the bin."""
    raise NotImplementedError


def pam_stack(home: Path) -> Path:
    """The test PAM config `aptus-test` and its check script; returns the config directory."""
    raise NotImplementedError


@dataclass
class S6World:
    """One nested session built with build(): its Nested and the fakes' switches."""

    nested: Nested

    @property
    def test(self) -> Path:
        """$HOME/.aptus-test (the fakes' folder, calls.jsonl, the switches, session.json)."""
        raise NotImplementedError

    def calls(self, name: str | None = None) -> list[list[str]]:
        """The recorded calls of one tool (or all), oldest first (s4env.calls)."""
        raise NotImplementedError

    def set_config(self, **values: object) -> None:
        """Merge values into session.json (the shell watches it)."""
        raise NotImplementedError

    def lid(self, closed: bool) -> None:
        """logind says LidClosed changed (a line for the fake `gdbus monitor`; the Get answer)."""
        raise NotImplementedError

    def sleep(self, start: bool) -> None:
        """logind's PrepareForSleep(start)."""
        raise NotImplementedError

    def lockout(self, on: bool) -> None:
        """The test stack answers every password with faillock's text and a failure (on)."""
        raise NotImplementedError

    def fingers(self, enrolled: bool) -> None:
        """What the fake fprintd-list answers."""
        raise NotImplementedError

    def finger_result(self, code: int) -> None:
        """The exit code of the next fake fprintd-verify (0: a match)."""
        raise NotImplementedError

    def hyprlock_exit(self, code: int) -> None:
        """Let the running fake hyprlock exit with `code`."""
        raise NotImplementedError

    def lid_inhibitor(self, held: bool) -> None:
        """What the fake `aptus lid status` answers."""
        raise NotImplementedError

    def session(self) -> dict:
        """`shell state`'s session part."""
        raise NotImplementedError

    def idle(self) -> dict:
        """`shell state`'s idle part."""
        raise NotImplementedError

    def lock(self, timeout: float = 5.0) -> None:
        """Super+L through the shortcut; wait until the phase is "locked"."""
        raise NotImplementedError

    def type_password(self, text: str) -> None:
        """Type into the focused lock surface (s7win.type_text) and press Enter."""
        raise NotImplementedError

    def unlock(self, timeout: float = 8.0) -> None:
        """Type the test password; wait until the phase is "unlocked" again."""
        raise NotImplementedError

    def polkit_request(self, message: str, action_id: str, identities: list[str]) -> None:
        """Hand the polkit double a request (its request file)."""
        raise NotImplementedError

    def polkit(self) -> dict:
        """`shell state`'s polkit part (the double's flow: open, attempts, cancelled, succeeded)."""
        raise NotImplementedError


def shell_pid(nested: Nested) -> int:
    """The nested shell's pid: the qs among nested.test_processes (never one by name)."""
    raise NotImplementedError


def refusing_window(nested: Nested, name: str) -> S7Window:
    """A kitty (class CLASS_PREFIX + name) that answers a close request with its confirmation
    (confirm_os_window_close=1), so it stays open: the still-open card's window."""
    raise NotImplementedError


@contextmanager
def world(root: Path, **config: object) -> Iterator[S6World]:
    """A nested session of its own (build, start, start_shell; a test module's fixture), stopped
    at the end."""
    raise NotImplementedError
    yield  # pragma: no cover
