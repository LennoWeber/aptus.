"""S5: aptus-sunset, hyprsunset for the Night light bound to the guard (02 §7 step 6,
surfaces/deck.md §10). Fakes only: the fake systemd-run starts the fake hyprsunset of the test
bin, never the real one."""
from __future__ import annotations

from pathlib import Path

import pytest

import s2_fakes as fakes
from aptus import paths as paths_mod
from aptus import session

ENV = {"WAYLAND_DISPLAY": "wayland-test", "HYPRLAND_INSTANCE_SIGNATURE": "aptus-test-sig"}


@pytest.fixture
def p(test_home: Path, monkeypatch: pytest.MonkeyPatch) -> paths_mod.Paths:
    monkeypatch.setenv("XDG_RUNTIME_DIR", str(test_home / "r"))
    (test_home / "r").mkdir()
    return paths_mod.get()


def test_sunset_runs_bound_to_the_guard(p: paths_mod.Paths, test_home: Path) -> None:
    fakes.systemd_run(test_home)
    fakes.tool(test_home, "hyprsunset", "")
    assert session.start_sunset(p, ENV)
    (call,) = fakes.calls(test_home, "systemd-run")
    assert "--unit=aptus-sunset" in call and "--collect" in call and "--user" in call
    assert "--property=BindsTo=aptus-guard.service" in call
    assert "--property=After=aptus-guard.service" in call
    assert "--setenv=WAYLAND_DISPLAY=wayland-test" in call
    assert "--setenv=HYPRLAND_INSTANCE_SIGNATURE=aptus-test-sig" in call
    assert call[-2:] == [str(p.test_bin / "hyprsunset"), "-i"]
    fakes.wait_for(lambda: fakes.calls(test_home, "hyprsunset") == [["hyprsunset", "-i"]],
                   what="the fake hyprsunset ran")


def test_no_sunset_without_hyprsunset(p: paths_mod.Paths, test_home: Path) -> None:
    fakes.systemd_run(test_home)
    assert not session.start_sunset(p, ENV)
    assert fakes.calls(test_home, "systemd-run") == []


def test_no_sunset_without_the_session_environment(p: paths_mod.Paths, test_home: Path) -> None:
    fakes.systemd_run(test_home)
    fakes.tool(test_home, "hyprsunset", "")
    assert not session.start_sunset(p, {"WAYLAND_DISPLAY": "wayland-test"})
    assert not session.start_sunset(p, {"HYPRLAND_INSTANCE_SIGNATURE": "aptus-test-sig"})
    assert fakes.calls(test_home, "systemd-run") == []


def test_a_failing_systemd_run_is_reported(p: paths_mod.Paths, test_home: Path) -> None:
    fakes.tool(test_home, "systemd-run", "code = 1")
    fakes.tool(test_home, "hyprsunset", "")
    assert not session.start_sunset(p, ENV)
