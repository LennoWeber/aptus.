"""The S6 test world in a nested session (brief: never Lenno's account, logind, polkitd or power).

Everything the session code would reach outside the nested Hyprland is a fake in the temporary
HOME: the PAM stack (`$HOME/.aptus-test/pam/aptus-test`, `pam_exec` with a script that compares to
a fixed test password and can print faillock's text; never `pam_unix`), `gdbus` (logind: the lid
and PrepareForSleep come from a file the test appends to), `systemctl`, `loginctl`, `systemd-run`,
`systemd-inhibit`, `fprintd-list` and `fprintd-verify` (each records its calls), `hyprlock` (the
fallback: records and waits until the test lets it go), and the polkit double's request file. The
shell under APTUS_TEST takes tools only from `$HOME/.aptus-test/bin`.
"""
from __future__ import annotations

from collections.abc import Iterator
from contextlib import contextmanager
from dataclasses import dataclass
from pathlib import Path

from nested import Nested

# The test PAM stack's password (the only one it accepts; never a real account's).
TEST_PASSWORD = "aptus-test-pass"
# Faillock's English text, as pam_faillock sends it (the stack prints it once `lockout` is on).
FAILLOCK_TEXT = "The account is locked due to 3 failed logins.\n(1 minute left to unlock)"
# Every fake tool the S6 world writes into $HOME/.aptus-test/bin.
FAKE_TOOLS = ("gdbus", "systemctl", "loginctl", "systemd-run", "systemd-inhibit", "fprintd-list",
              "fprintd-verify", "hyprlock")


@dataclass
class S6World:
    """One nested session prepared for S6: its Nested, the fake tools' folder and their call log
    (one JSON line per call: {"tool", "argv", "t"})."""

    nested: Nested
    bin: Path          # $HOME/.aptus-test/bin
    calls: Path        # $HOME/.aptus-test/calls.jsonl
    pam: Path          # $HOME/.aptus-test/pam (the PAM config directory of the test stack)
    logind: Path       # $HOME/.aptus-test/logind-events (lines the fake `gdbus monitor` prints)
    config: Path       # $HOME/.aptus-test/session.json (Session.testConfig)

    def tool_calls(self, tool: str = "") -> list[dict]:
        """The recorded calls (of one tool, or all), oldest first."""
        raise NotImplementedError

    def set_config(self, **values: object) -> None:
        """Merge values into session.json (the shell watches it)."""
        raise NotImplementedError

    def lid(self, closed: bool) -> None:
        """logind says LidClosed changed (a line for the fake `gdbus monitor`)."""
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

    def session(self) -> dict:
        """`shell state`'s session part."""
        raise NotImplementedError

    def idle(self) -> dict:
        """`shell state`'s idle part."""
        raise NotImplementedError

    def lock(self, timeout: float = 5.0) -> None:
        """Super+L through the shortcut; wait until the session is secure."""
        raise NotImplementedError

    def type_password(self, text: str) -> None:
        """Type into the focused lock surface (wtype on the nested socket) and press Enter."""
        raise NotImplementedError

    def unlock(self, timeout: float = 8.0) -> None:
        """Type the test password; wait until the phase is unlocked again."""
        raise NotImplementedError

    def polkit_request(self, message: str, action_id: str, identities: list[str]) -> None:
        """Hand the polkit double a request (its request file)."""
        raise NotImplementedError

    def polkit_log(self) -> list[dict]:
        """What the polkit double was told (submit, cancel), oldest first."""
        raise NotImplementedError

    def shell_pid(self) -> int:
        """The nested shell's pid (a qs whose environment carries this HOME and APTUS_TEST=1)."""
        raise NotImplementedError


def prepare(nested: Nested) -> S6World:
    """Write the fakes, the PAM stack and session.json into the nested HOME (before its start)."""
    raise NotImplementedError


def pam_stack(world: S6World) -> None:
    """The test PAM config `aptus-test` (pam_exec expose_authtok stdout, its check script)."""
    raise NotImplementedError


def fake_tool(world: S6World, name: str, body: str) -> None:
    """One fake tool: a shell script that records its call and then runs `body`."""
    raise NotImplementedError


@contextmanager
def world(tmp: Path, **config: object) -> Iterator[S6World]:
    """A nested session with the S6 fakes and the shell; stopped at the end."""
    raise NotImplementedError
    yield  # pragma: no cover


def shot(world: S6World, name: str) -> Path:
    """A grim screenshot of the nested output into the test's folder (and $APTUS_E2E_SHOTS)."""
    raise NotImplementedError
