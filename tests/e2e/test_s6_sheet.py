"""S6 session sheet in a nested session (surfaces/session.md §4, 05 §3 Esc ladder): opening and
closing, a risk tile's countdown cancelled by Esc and by another key, a click outside, Lock at
once, and Enter acting now; the action runs only through fakes (systemctl, aptus-session)."""
from __future__ import annotations

import os
import re
import time
from collections.abc import Iterator

import pytest

import s6env
from nested import real_signature
from s6env import S6World

KNOWN = [re.compile(r"qt\.qpa\.services.*Failed to register with host portal")]


@pytest.fixture(scope="module")
def w(tmp_path_factory: pytest.TempPathFactory) -> Iterator[S6World]:
    if not os.environ.get("APTUS_REAL_HYPRLAND_SIGNATURE"):
        pytest.skip("not inside a Hyprland session")
    real_signature()
    root = tmp_path_factory.mktemp("s6sheet")
    with s6env.world(root) as world:
        world.nested.hyprctl("dismissnotify")
        yield world
        (root / "harness.log").write_text("\n".join(world.nested.log))


def notch(w: S6World) -> str:
    st = w.nested.state()
    return st["monitors"][st["global"]["activeMonitor"]]["notch"]


def open_sheet(w: S6World) -> None:
    w.nested.shortcut("session")
    w.nested.wait_for(lambda: notch(w) == "session", 5)
    time.sleep(0.4)


def closed(w: S6World) -> None:
    w.nested.wait_for(lambda: notch(w) == "rest", 5)


def acted(w: S6World) -> bool:
    return bool(w.calls("systemctl")) and any(c[1:] in (["reboot"], ["poweroff"]) for c in w.calls("systemctl"))


def test_opens_and_esc_closes(w: S6World) -> None:
    open_sheet(w)
    w.nested.key("Escape")
    closed(w)


def test_esc_cancels_a_countdown_first(w: S6World) -> None:
    open_sheet(w)
    w.nested.key("r")
    time.sleep(1.0)
    w.nested.key("Escape")                  # cancels the countdown: the sheet stays
    time.sleep(3.0)                         # past the countdown's end
    assert notch(w) == "session"
    assert not acted(w) and w.session()["end"]["phase"] == "idle"
    w.nested.key("Escape")
    closed(w)


def test_another_key_cancels(w: S6World) -> None:
    open_sheet(w)
    w.nested.key("s")
    time.sleep(0.8)
    w.nested.key("x")
    time.sleep(3.0)
    assert not acted(w) and notch(w) == "session"
    w.nested.key("Escape")
    closed(w)


def test_click_outside_closes(w: S6World) -> None:
    open_sheet(w)
    m = next(m for m in w.nested.hyprctl("monitors", as_json=True) if m["focused"])
    from s7win import click
    click(w.nested, m["name"], m["width"] // 2, m["height"] - 80)
    closed(w)


def test_lock_acts_at_once(w: S6World) -> None:
    open_sheet(w)
    w.nested.key("l")
    w.wait_phase("locked", 5)
    closed(w)
    w.unlock()


def test_zz_enter_acts_now(w: S6World) -> None:
    """Last: the reboot leaves the end in "acting" (the machine would be going down)."""
    open_sheet(w)
    w.nested.key("r")
    time.sleep(0.5)
    w.nested.key("Return")
    w.nested.wait_for(lambda: acted(w), 8)
    order = [c[0] for c in w.calls() if c[0] == "aptus-session" or (c[0] == "systemctl" and c[1:] == ["reboot"])]
    # the release step runs before the action (with the S6 shared release commit; held back,
    # only the action is there)
    assert order[-1] == "systemctl"
    if "aptus-session" in order:
        assert order.index("aptus-session") < order.index("systemctl")
    assert w.session()["end"]["phase"] == "acting"


def test_zzz_shell_log_is_clean(w: S6World) -> None:
    log = (w.nested.home / "aptus-shell.log").read_text(errors="replace")
    bad = [line for line in log.splitlines()
           if re.search(r"\b(WARN|ERROR|CRIT|FATAL)\b|invariant", line) and not any(k.search(line) for k in KNOWN)]
    assert not bad, "\n".join(bad[:20])
    assert w.nested.hyprctl("configerrors").strip() in ("", "no errors")
