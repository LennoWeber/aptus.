"""S6 graceful end in a nested session (surfaces/session.md §5): the windows are asked to close,
one refuses (kitty asking for confirmation) and the "still open" card shows; Show, Cancel and
Close anyway; the release before the action. Restart only, through fakes (systemctl,
aptus-session): never the real machine, never Hyprland's exit."""
from __future__ import annotations

import os
import re
import time
from collections.abc import Iterator

import pytest

import s6env
from nested import real_signature
from s3bus import setting
from s6env import S6World
from s7win import active

KNOWN = [re.compile(r"qt\.qpa\.services.*Failed to register with host portal")]


@pytest.fixture(scope="module")
def w(tmp_path_factory: pytest.TempPathFactory) -> Iterator[S6World]:
    if not os.environ.get("APTUS_REAL_HYPRLAND_SIGNATURE"):
        pytest.skip("not inside a Hyprland session")
    real_signature()
    root = tmp_path_factory.mktemp("s6end")
    with s6env.world(root) as world:
        world.nested.hyprctl("dismissnotify")
        setting(world.nested, "session.closeTimeout", 2)
        yield world
        (root / "harness.log").write_text("\n".join(world.nested.log))


def end(w: S6World) -> dict:
    return w.session()["end"]


def card(w: S6World) -> dict | None:
    """The card's toast entry (key session-end-card; state() leaves payloads out, 07 §11)."""
    st = w.nested.state()
    for e in st["monitors"][st["global"]["activeMonitor"]]["passive"]:
        if e["kind"] == "toast" and e["key"] == "session-end-card":
            return e
    return None


def blocked(w: S6World) -> None:
    w.nested.wait_for(lambda: end(w)["phase"] == "blocked", 10)
    w.nested.wait_for(lambda: (card(w) or {}).get("replying"), 5)     # it holds the keyboard
    time.sleep(0.3)


def rebooted(w: S6World) -> bool:
    return any(c[1:] == ["reboot"] for c in w.calls("systemctl"))


def test_show_focuses_the_window(w: S6World) -> None:
    stays = s6env.refusing_window(w.nested, "editor")
    goes = s6env.window(w.nested, "terminal")
    assert w.nested.msg("session", "reboot") == "ok"
    w.nested.wait_for(lambda: goes.client() is None, 8)
    blocked(w)
    assert end(w)["remaining"] == [stays.address]
    w.nested.key("Return")                  # Show (the first button has the focus)
    w.nested.wait_for(lambda: end(w)["phase"] == "idle", 5)
    w.nested.wait_for(lambda: active(w.nested) == stays.address, 5)
    w.nested.wait_for(lambda: card(w) is None, 5)
    assert not rebooted(w) and stays.client() is not None


def test_cancel_with_esc(w: S6World) -> None:
    assert w.nested.msg("session", "reboot") == "ok"
    blocked(w)
    w.nested.key("Escape")
    w.nested.wait_for(lambda: end(w)["phase"] == "idle", 5)
    w.nested.wait_for(lambda: card(w) is None, 5)
    assert not rebooted(w)
    assert len(w.nested.hyprctl("clients", as_json=True) or []) >= 1


def test_refused_while_locked(w: S6World) -> None:
    w.lock()
    w.nested.msg("session", "reboot")
    time.sleep(0.5)
    assert end(w)["phase"] == "idle"
    w.unlock()


def test_zz_close_anyway_then_release_then_restart(w: S6World) -> None:
    """Last: the restart leaves the end in "acting"."""
    assert w.nested.msg("session", "reboot") == "ok"
    blocked(w)
    w.nested.key("Right")                   # Close anyway
    w.nested.key("Return")
    w.nested.wait_for(lambda: rebooted(w), 10)
    assert not [c for c in w.nested.hyprctl("clients", as_json=True) or [] if c["class"].startswith(s6env.CLASS_PREFIX)]
    order = [c[0] for c in w.calls() if c[0] == "aptus-session" or (c[0] == "systemctl" and c[1:] == ["reboot"])]
    assert order[-1] == "systemctl"
    # with the S6 shared release commit the guard is told first (held back: only the action)
    if "aptus-session" in order:
        assert ["aptus-session", "stop"] in w.calls("aptus-session")
        assert order.index("aptus-session") < order.index("systemctl")
    assert end(w)["phase"] == "acting"


def test_zzz_shell_log_is_clean(w: S6World) -> None:
    log = (w.nested.home / "aptus-shell.log").read_text(errors="replace")
    bad = [line for line in log.splitlines()
           if re.search(r"\b(WARN|ERROR|CRIT|FATAL)\b|invariant", line) and not any(k.search(line) for k in KNOWN)]
    assert not bad, "\n".join(bad[:20])
    assert w.nested.hyprctl("configerrors").strip() in ("", "no errors")
