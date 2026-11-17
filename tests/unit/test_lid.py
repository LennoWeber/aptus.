"""aptus lid (lib/aptus/lid): the handle-lid-switch inhibitor unit, bound to the guard (S6).
Every tool is a recording fake in the temporary HOME (s2_fakes.tool); nothing reaches the real
user manager or logind."""
from __future__ import annotations

from pathlib import Path

import pytest

from aptus import cli, lid
from aptus.paths import get
from s2_fakes import calls, tool

# A systemctl whose `is-active` answers from the file lid-active (the fake systemd-run makes it).
SYSTEMCTL = """\
f = os.path.join(base, "lid-active")
if args[:2] == ["--user", "is-active"]:
    code = 0 if os.path.exists(f) else 3
elif args[:2] == ["--user", "stop"]:
    if os.path.exists(f):
        os.remove(f)
"""
SYSTEMD_RUN = """\
if any(a.startswith("--unit=aptus-lid") for a in args):
    if os.path.exists(os.path.join(base, "refuse")):
        out.append("Failed to start transient service unit: Unit aptus-guard.service not found.")
        code = 1
    else:
        open(os.path.join(base, "lid-active"), "w").close()
"""


@pytest.fixture
def fakes(test_home: Path) -> Path:
    tool(test_home, "systemctl", SYSTEMCTL)
    tool(test_home, "systemd-run", SYSTEMD_RUN)
    return test_home


def test_start_binds_the_unit_to_the_guard(fakes: Path) -> None:
    assert lid.start(get())
    run = calls(fakes, "systemd-run")
    assert len(run) == 1
    argv = run[0][1:]
    assert "--unit=aptus-lid" in argv and "--user" in argv and "--collect" in argv
    assert "--property=BindsTo=aptus-guard.service" in argv
    assert "--property=After=aptus-guard.service" in argv
    inner = argv[argv.index("--") + 1:]
    assert inner[0] == "systemd-inhibit"
    assert "--what=handle-lid-switch" in inner and "--mode=block" in inner
    assert lid.held(get())


def test_start_twice_runs_one_unit(fakes: Path) -> None:
    assert lid.start(get()) and lid.start(get())
    assert len(calls(fakes, "systemd-run")) == 1


def test_no_guard_no_inhibitor(fakes: Path) -> None:
    (fakes / ".aptus-test" / "refuse").touch()
    assert not lid.start(get())
    assert not lid.held(get())


def test_stop(fakes: Path) -> None:
    assert lid.stop(get())                      # nothing runs: nothing to stop
    assert not [c for c in calls(fakes, "systemctl") if c[1:3] == ["--user", "stop"]]
    lid.start(get())
    assert lid.stop(get())
    assert ["systemctl", "--user", "stop", "aptus-lid.service"] in calls(fakes, "systemctl")
    assert not lid.held(get())


def test_without_tools_nothing_is_held(test_home: Path) -> None:
    # APTUS_TEST and no fakes: lease.system skips the call, the unit counts as not held
    assert not lid.held(get())
    assert not lid.start(get())


def test_cli_exit_codes(fakes: Path, capsys: pytest.CaptureFixture[str]) -> None:
    assert cli.main(["lid", "status"]) == 1
    assert "not held" in capsys.readouterr().out
    assert cli.main(["lid", "start"]) == 0
    assert cli.main(["lid", "status"]) == 0
    assert cli.main(["lid", "stop"]) == 0
    assert cli.main(["lid", "status"]) == 1
    assert lid.main(["bogus"]) == 2
