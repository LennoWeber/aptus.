"""`aptus lid status|start|stop`: logind's handle-lid-switch block inhibitor for
power.lidAction = lock (surfaces/session.md §3) as the transient user unit `aptus-lid`, bound to
the guard (02-isolation §7 step 6): it ends with the guard, so with Hyprland, and never outlives
the session or reaches Umbriel. Without a running guard (scope-only, or held back) systemd-run
refuses the unit and logind's own lid policy applies; the shell's PrepareForSleep lock still
covers a suspend.

The shell (Session) runs `start` or `stop` at its start and whenever power.lidAction changes,
then `status`. Exit codes: 0 held (status) / done (start, stop), 1 not held / failed, 2 usage.
Every tool goes through lease.system (under APTUS_TEST only $HOME/.aptus-test/bin).
"""
from __future__ import annotations

import logging
import sys
from collections.abc import Sequence

from ..lease import guard, system
from ..paths import Paths, get

UNIT = "aptus-lid"
WHY = "aptus locks the session when the lid closes"

_log = logging.getLogger("aptus.lid")


def start_command() -> list[str]:
    """The systemd-run argv of the unit: bound to (and ordered after) the guard, collected when it
    ends, running `systemd-inhibit --what=handle-lid-switch --mode=block sleep infinity`."""
    return ["systemd-run", "--user", f"--unit={UNIT}", "--collect", "--quiet",
            f"--property=BindsTo={guard.UNIT}.service", f"--property=After={guard.UNIT}.service",
            "--", "systemd-inhibit", "--what=handle-lid-switch", "--who=aptus", f"--why={WHY}",
            "--mode=block", "sleep", "infinity"]


def held(paths: Paths) -> bool:
    """The unit runs (`systemctl --user is-active --quiet aptus-lid.service`)."""
    return system.run(paths, ["systemctl", "--user", "is-active", "--quiet", f"{UNIT}.service"]).ok


def start(paths: Paths) -> bool:
    """Start the unit unless it runs; True when it runs afterwards."""
    if held(paths):
        return True
    r = system.run(paths, start_command())
    if not r.ok:
        _log.warning("aptus-lid did not start: %s", r.stderr.strip() or (
            "systemd-run not available" if r.skipped else f"systemd-run exit {r.code}"))
        return False
    return True


def stop(paths: Paths) -> bool:
    """Stop the unit (nothing to do when it does not run); True when it no longer runs."""
    if not held(paths):
        return True
    r = system.run(paths, ["systemctl", "--user", "stop", f"{UNIT}.service"])
    if not r.ok:
        _log.warning("aptus-lid did not stop: %s", r.stderr.strip() or f"systemctl exit {r.code}")
    return r.ok


def main(argv: Sequence[str]) -> int:
    if len(argv) != 1 or argv[0] not in ("status", "start", "stop"):
        print("usage: aptus lid status|start|stop", file=sys.stderr)
        return 2
    p = get()
    if argv[0] == "status":
        on = held(p)
        print("held" if on else "not held")
        return 0 if on else 1
    ok = start(p) if argv[0] == "start" else stop(p)
    return 0 if ok else 1
