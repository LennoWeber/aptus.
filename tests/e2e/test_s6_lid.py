"""S6 lid and sleep in a nested session (surfaces/session.md §3) through fakes: logind's LidClosed
and PrepareForSleep come from the fake `gdbus monitor`, the lid inhibitor from the fake
`aptus lid`, the sleep delay inhibitor from the fake systemd-inhibit. dpms and the internal
monitor only on the nested outputs (WAYLAND-1 plays eDP-1)."""
from __future__ import annotations

import os
import re
import time
from collections.abc import Iterator

import pytest

import s6env
from nested import real_signature
from s3bus import setting
from s6env import INTERNAL, S6World
from s7win import headless

KNOWN = [re.compile(r"qt\.qpa\.services.*Failed to register with host portal")]


@pytest.fixture(scope="module")
def w(tmp_path_factory: pytest.TempPathFactory) -> Iterator[S6World]:
    if not os.environ.get("APTUS_REAL_HYPRLAND_SIGNATURE"):
        pytest.skip("not inside a Hyprland session")
    real_signature()
    root = tmp_path_factory.mktemp("s6lid")
    with s6env.world(root) as world:
        world.nested.hyprctl("dismissnotify")
        yield world
        (root / "harness.log").write_text("\n".join(world.nested.log))


def monitor(w: S6World, name: str) -> dict | None:
    return next((m for m in w.nested.hyprctl("monitors", as_json=True) if m["name"] == name), None)


def internal_dpms(w: S6World) -> bool | None:
    m = monitor(w, INTERNAL)
    return None if m is None else bool(m["dpmsStatus"])


def test_lid_inhibitor_follows_the_setting(w: S6World) -> None:
    w.nested.wait_for(lambda: ["aptus", "lid", "start"] in w.calls("aptus"), 5)
    w.nested.wait_for(lambda: w.session()["lidInhibitor"], 5)
    setting(w.nested, "power.lidAction", "suspend")
    w.nested.wait_for(lambda: not w.session()["lidInhibitor"], 5)
    assert w.calls("aptus")[-2:][0][1:] == ["lid", "stop"] or ["aptus", "lid", "stop"] in w.calls("aptus")
    # suspend: closing the lid leaves the lock to PrepareForSleep (logind suspends)
    w.lid(True)
    w.nested.wait_for(lambda: w.session()["lidClosed"], 5)
    time.sleep(0.5)
    assert w.phase() == "unlocked"
    w.lid(False)
    w.nested.wait_for(lambda: not w.session()["lidClosed"], 5)
    setting(w.nested, "power.lidAction", "lock")
    w.nested.wait_for(lambda: w.session()["lidInhibitor"], 5)


def test_lid_closed_locks_and_darkens_the_internal(w: S6World) -> None:
    w.lid(True)
    w.wait_phase("locked", 5)
    w.nested.wait_for(lambda: internal_dpms(w) is False, 5)
    w.lid(False)
    w.nested.wait_for(lambda: internal_dpms(w) is True, 5)
    assert w.phase() == "locked"            # opening the lid does not unlock
    w.unlock()


def test_docked_lid_disables_the_internal(w: S6World) -> None:
    with headless(w.nested, "HEADLESS-S6"):
        w.lid(True)
        w.nested.wait_for(lambda: w.session()["internalDisabled"] and monitor(w, INTERNAL) is None, 5)
        assert w.phase() == "unlocked"          # docked: the session goes on on the external one
        w.lid(False)
        w.nested.wait_for(lambda: not w.session()["internalDisabled"] and monitor(w, INTERNAL) is not None, 8)
    assert monitor(w, INTERNAL) is not None and internal_dpms(w)


def test_prepare_for_sleep_locks_at_once(w: S6World) -> None:
    w.nested.wait_for(lambda: w.session()["sleepInhibitor"], 5)
    assert any("--what=sleep" in " ".join(c) for c in w.calls("systemd-inhibit"))
    w.sleep(True)
    w.wait_phase("locked", 3)
    assert w.session()["instant"]
    w.nested.wait_for(lambda: not w.session()["sleepInhibitor"], 3)     # released once secure
    w.sleep(False)
    w.nested.wait_for(lambda: w.session()["sleepInhibitor"], 5)
    w.unlock()


def test_zz_shell_log_is_clean(w: S6World) -> None:
    log = (w.nested.home / "aptus-shell.log").read_text(errors="replace")
    bad = [line for line in log.splitlines()
           if re.search(r"\b(WARN|ERROR|CRIT|FATAL)\b|invariant", line) and not any(k.search(line) for k in KNOWN)]
    assert not bad, "\n".join(bad[:20])
    assert w.nested.hyprctl("configerrors").strip() in ("", "no errors")
