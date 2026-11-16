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

from dataclasses import dataclass
from pathlib import Path

from nested import Nested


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
