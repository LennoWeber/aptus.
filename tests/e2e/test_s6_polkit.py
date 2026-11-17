"""S6 polkit prompt in a nested session (surfaces/session.md §6) with the AuthFlow double (never a
real agent against polkitd under APTUS_TEST): a request opens the prompt, a wrong password stays
open with the agent's message, Esc and a click outside cancel, the right one succeeds, a request
while locked waits for the unlock, and a failed registration posts the toast."""
from __future__ import annotations

import json
import os
import re
import signal
import time
from collections.abc import Iterator

import pytest

import s6env
from nested import real_signature
from s6env import S6World
from s7win import click, type_text

KNOWN = [re.compile(r"qt\.qpa\.services.*Failed to register with host portal")]


@pytest.fixture(scope="module")
def w(tmp_path_factory: pytest.TempPathFactory) -> Iterator[S6World]:
    if not os.environ.get("APTUS_REAL_HYPRLAND_SIGNATURE"):
        pytest.skip("not inside a Hyprland session")
    real_signature()
    root = tmp_path_factory.mktemp("s6polkit")
    with s6env.world(root) as world:
        world.nested.hyprctl("dismissnotify")
        yield world
        (root / "harness.log").write_text("\n".join(world.nested.log))


def notch(w: S6World) -> str:
    st = w.nested.state()
    return st["monitors"][st["global"]["activeMonitor"]]["notch"]


def ask(w: S6World, action: str = "org.freedesktop.systemd1.manage-units") -> None:
    w.polkit_request("Authentication is required to restart a service.", action, ["lenno"])
    w.nested.wait_for(lambda: w.polkit()["open"] and notch(w) == "polkit", 5)
    time.sleep(0.5)                         # the field has the keyboard


def gone(w: S6World) -> None:
    w.nested.wait_for(lambda: not w.polkit()["open"] and notch(w) == "rest", 5)


def test_registered_under_the_double(w: S6World) -> None:
    assert w.polkit()["registered"] is True


def test_wrong_then_right(w: S6World) -> None:
    before = dict(w.polkit()["log"])
    ask(w)
    type_text(w.nested, "wrong")
    w.nested.key("Return")
    w.nested.wait_for(lambda: w.polkit()["wrongCount"] == 1, 5)
    assert w.polkit()["open"]
    type_text(w.nested, s6env.TEST_PASSWORD)
    w.nested.key("Return")
    gone(w)
    log = w.polkit()["log"]
    assert log["attempts"] == before["attempts"] + 2 and log["succeeded"] == before["succeeded"] + 1


def test_esc_cancels(w: S6World) -> None:
    before = w.polkit()["log"]["cancelled"]
    ask(w)
    w.nested.key("Escape")
    gone(w)
    w.nested.wait_for(lambda: w.polkit()["log"]["cancelled"] == before + 1, 3)
    assert w.polkit()["actionId"] == ""


def test_click_outside_cancels(w: S6World) -> None:
    before = w.polkit()["log"]["cancelled"]
    ask(w)
    m = next(m for m in w.nested.hyprctl("monitors", as_json=True) if m["focused"])
    click(w.nested, m["name"], m["width"] // 2, m["height"] - 60)
    gone(w)
    w.nested.wait_for(lambda: w.polkit()["log"]["cancelled"] == before + 1, 3)


def test_waits_for_the_unlock(w: S6World) -> None:
    w.lock()
    w.polkit_request("Authentication is required to mount a disk.", "org.freedesktop.udisks2.filesystem-mount", ["lenno"])
    w.nested.wait_for(lambda: w.polkit()["waiting"], 5)
    time.sleep(0.5)
    assert not w.polkit()["open"]
    w.unlock()
    w.nested.wait_for(lambda: w.polkit()["open"], 5)
    time.sleep(0.5)
    w.nested.key("Escape")
    gone(w)


def test_registration_failure_posts_the_toast(w: S6World) -> None:
    """The double's registration fails (another agent holds the session): the toast."""
    cfg = json.loads((w.test / "session.json").read_text())
    try:
        # the registration is settled once at the start: the supervisor restarts the killed
        # shell (its pid, never one by name) with the hook set
        w.set_config(polkitRegisterFails=True)
        (w.test / "polkit-request.json").unlink(missing_ok=True)
        pid = s6env.shell_pid(w.nested)
        assert pid
        os.kill(pid, signal.SIGKILL)
        w.nested.wait_for(lambda: s6env.shell_pid(w.nested) not in (0, pid), 10)

        def up() -> bool:
            try:
                return "polkit" in w.session()
            except Exception:
                return False
        w.nested.wait_for(up, 15)

        def toast() -> bool:
            st = w.nested.state()
            return any(e["key"] == "polkit-agent" for m in st["monitors"].values() for e in m["passive"])
        w.nested.wait_for(toast, 8)
        assert w.polkit()["registered"] is False
    finally:
        (w.test / "session.json").write_text(json.dumps(cfg))


def test_request_at_the_start_opens_late(w: S6World) -> None:
    """A request waiting when the shell starts (no monitor yet: the open is refused) is retried
    and opens."""
    w.polkit_request("Authentication is required to restart a service.", "org.example.start", ["lenno"])
    w.nested.wait_for(lambda: w.polkit()["open"], 5)
    w.nested.key("Escape")
    gone(w)
    pid = s6env.shell_pid(w.nested)
    w.polkit_request("Authentication is required to restart a service.", "org.example.start", ["lenno"])
    os.kill(pid, signal.SIGKILL)       # the request file stays: the new shell reads it at once
    w.nested.wait_for(lambda: s6env.shell_pid(w.nested) not in (0, pid), 10)

    def opened() -> bool:
        try:
            return w.polkit()["open"] and notch(w) == "polkit"
        except Exception:
            return False
    w.nested.wait_for(opened, 15)
    time.sleep(0.5)
    w.nested.key("Escape")
    gone(w)


def test_zz_shell_log_is_clean(w: S6World) -> None:
    log = (w.nested.home / "aptus-shell.log").read_text(errors="replace")
    known = KNOWN + [re.compile(r"polkit: not registered")]
    bad = [line for line in log.splitlines()
           if re.search(r"\b(WARN|ERROR|CRIT|FATAL)\b|invariant", line) and not any(k.search(line) for k in known)]
    assert not bad, "\n".join(bad[:20])
    assert w.nested.hyprctl("configerrors").strip() in ("", "no errors")
