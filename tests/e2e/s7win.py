"""Test windows and state readers for the S7 e2e tests (switcher, overview, scratch terminal).

Every window here is a kitty started inside the nested session with a class of its own
(`aptus.e2e.s7.<name>`) and a title of its own; the tests focus, move, rename and close only
these windows and the nested session's workspaces (brief: never a window of the real session).
The scratch terminal's ghostty is started by the nested session's own handler, never from here.
"""
from __future__ import annotations

import os
import shutil
import subprocess
import time
from collections.abc import Iterator
from contextlib import contextmanager
from dataclasses import dataclass
from pathlib import Path

from nested import Nested

# Every S7 test window's class starts with this (a test cleans up what matches it).
CLASS_PREFIX = "aptus.e2e.s7."
# The headless output of the screenshots and the multi-monitor tests (1920 × 1080, right of the
# nested window's output).
SHOT_MODE = "1920x1080@60"
SHOT_POSITION = "4000x0"


@dataclass
class S7Window:
    """One kitty in the nested session: its class (CLASS_PREFIX + name), its title, and the
    nested session it lives in."""

    nested: Nested
    name: str
    title: str
    # Cached by spawn(): still known after the window has gone (a test asserts it left a list).
    address: str = ""

    @property
    def cls(self) -> str:
        return CLASS_PREFIX + self.name

    def client(self) -> dict | None:
        """Its `hyprctl clients` record, None once it is gone."""
        for c in self.nested.hyprctl("clients", as_json=True) or []:
            if c["class"] == self.cls:
                return c
        return None

    def workspace(self) -> int:
        """The id of the workspace it is on."""
        c = self.client()
        assert c is not None, f"{self.cls} is gone"
        return c["workspace"]["id"]

    def focus(self) -> None:
        """Focus it and wait until Hyprland and the shell's MRU (Switcher summary) both say so."""
        self.nested.hyprctl("dispatch", f'hl.dsp.focus({{ window = "address:{self.address}" }})')
        self.nested.wait_for(lambda: active(self.nested) == self.address, 5)
        self.nested.wait_for(lambda: switcher(self.nested)["focused"] == self.address, 5)

    def to_workspace(self, workspace: int | str) -> None:
        """Move it without following it (a number, or "special:scratch")."""
        self.nested.hyprctl("dispatch", f'hl.dsp.window.move({{ window = "address:{self.address}", workspace = "{workspace}", '
                                        f'follow = false }})')
        want = str(workspace)
        self.nested.wait_for(lambda: (c := self.client()) is not None and want in (str(c["workspace"]["id"]), c["workspace"]["name"]), 5)

    def close(self) -> None:
        self.nested.hyprctl("dispatch", f'hl.dsp.window.close({{ window = "address:{self.address}" }})')
        self.nested.wait_for(lambda: self.client() is None, 5)


def spawn(nested: Nested, name: str, title: str, workspace: int | None = None, run: str = "") -> S7Window:
    """Start a kitty with class CLASS_PREFIX + name and the title, on `workspace` (moved there
    without following) or where the focus is, running `run` (a command line) instead of the
    shell; wait until Hyprland lists it. Phase 5: with
    `-o remember_window_size=no` (a kitty opened after a full-size one closed came up maximized)."""
    w = S7Window(nested, name, title)
    # a kitty that remembered a full-size window would come up maximized
    shutil.rmtree(nested.home / ".cache" / "kitty", ignore_errors=True)
    nested.exec(f"kitty --class {w.cls} --title {title} -o confirm_os_window_close=0 -o remember_window_size=no" + (" " + run if run else ""))
    c = nested.wait_for(w.client, 15)
    w.address = c["address"]
    if workspace is not None and c["workspace"]["id"] != workspace:
        w.to_workspace(workspace)
    return w


def close_all(nested: Nested) -> None:
    """Close every S7 test window (class prefix) and wait until they are gone."""
    def ours() -> list[dict]:
        return [c for c in nested.hyprctl("clients", as_json=True) or [] if c["class"].startswith(CLASS_PREFIX)]
    for c in ours():
        nested.hyprctl("dispatch", f'hl.dsp.window.close({{ window = "address:{c["address"]}" }})')
    nested.wait_for(lambda: not ours(), 10)


def active(nested: Nested) -> str:
    """The address of the nested session's focused window ("" none)."""
    w = nested.hyprctl("activewindow", as_json=True) or {}
    return w.get("address", "")


def switcher(nested: Nested) -> dict:
    """The Switcher's summary from `shell state` ({ phase, index, monitor, badges, items })."""
    return nested.state()["services"]["switcher"]


def overview(nested: Nested, monitor: str | None = None) -> dict | None:
    """OverviewState's entry of `monitor` (default: the active one), None while not loaded."""
    st = nested.state()
    return st["services"]["overview"].get(monitor or st["global"]["activeMonitor"])


def surface_open(nested: Nested, surface: str, monitor: str | None = None) -> bool:
    """Whether `surface` ("switcher", "overview") is open on `monitor` (default: active)."""
    st = nested.state()
    m = st["monitors"][monitor or st["global"]["activeMonitor"]]
    return bool(m["overview"]) if surface == "overview" else m["notch"] == surface


def nested_env(nested: Nested) -> dict[str, str]:
    """The environment of every wtype and grim call: WAYLAND_DISPLAY = the nested socket. Refuses
    (RuntimeError) when there is no nested display or it is the real session's."""
    if not nested.wayland_display or nested.wayland_display == os.environ.get("WAYLAND_DISPLAY"):
        raise RuntimeError("no nested display: refusing to act on the real session")
    return dict(os.environ, WAYLAND_DISPLAY=nested.wayland_display)


def type_text(nested: Nested, text: str) -> None:
    """Type text into the focused surface through wtype on the nested socket (never the real
    one)."""
    subprocess.run(["wtype", text], env=nested_env(nested), check=True, timeout=10)


def chord(nested: Nested, mods: list[str], keysym: str) -> None:
    """One key with modifiers held (wtype -M … -k … -m …), e.g. (["shift"], "Return")."""
    args = ["wtype"]
    for m in mods:
        args += ["-M", m]
    args += ["-k", keysym]
    for m in reversed(mods):
        args += ["-m", m]
    subprocess.run(args, env=nested_env(nested), check=True, timeout=10)


def drag_async(nested: Nested, x0: int, y0: int, x1: int, y1: int, hold: float) -> subprocess.Popen:
    """drag() in the background (a screenshot while the button is held); the same guard as
    every pointer call: only the nested socket."""
    nested_env(nested)
    _, _, w, h = layout_box(nested)
    runtime = os.environ.get("XDG_RUNTIME_DIR", f"/run/user/{os.getuid()}")
    return subprocess.Popen(["python3", "-I", str(Path(__file__).with_name("vpointer.py")),
                             os.path.join(runtime, nested.wayland_display), "drag",
                             *map(str, (x0, y0, x1, y1, w, h, int(hold * 1000)))])


def drag(nested: Nested, x0: int, y0: int, x1: int, y1: int, hold: float = 0.0) -> None:
    """Press at (x0, y0), move in steps to (x1, y1), hold there `hold` seconds, release
    (vpointer.py drag, layout pixels; vpointer takes the hold in ms)."""
    _, _, w, h = layout_box(nested)
    nested.vpointer("drag", x0, y0, x1, y1, w, h, int(hold * 1000))


def layout_box(nested: Nested) -> tuple[int, int, int, int]:
    """The output layout's bounding box (x, y, width, height). Phase 5: a virtual pointer's
    absolute coordinates span this box from its origin, which is not 0 once the headless output
    sits at SHOT_POSITION (the nested window's output moves right of it)."""
    mons = nested.hyprctl("monitors", as_json=True) or []
    x0, y0 = min(m["x"] for m in mons), min(m["y"] for m in mons)
    return (x0, y0, max(m["x"] + m["width"] for m in mons) - x0, max(m["y"] + m["height"] for m in mons) - y0)


def at(nested: Nested, output: str, x: int, y: int) -> tuple[int, int]:
    """The vpointer coordinates (inside layout_box) of the output-local point (x, y)."""
    bx, by, _, _ = layout_box(nested)
    m = next(m for m in nested.hyprctl("monitors", as_json=True) or [] if m["name"] == output)
    return (m["x"] - bx + x, m["y"] - by + y)


@contextmanager
def headless(nested: Nested, name: str) -> Iterator[str]:
    """A 1920 × 1080 headless output named `name` for the duration; focused on entry, removed
    on exit (also when the test fails)."""
    nested.hyprctl("output", "create", "headless", name)
    nested.hyprctl("dispatch", f'hl.monitor({{ output = "{name}", mode = "{SHOT_MODE}", position = "{SHOT_POSITION}", scale = 1 }})')
    try:
        nested.wait_for(lambda: name in nested.state()["monitors"], 10)
        focus_monitor(nested, name)
        yield name
    finally:
        nested.hyprctl("output", "remove", name)
        nested.wait_for(lambda: name not in nested.state()["monitors"], 10)


def shot(nested: Nested, output: str, path: Path) -> Path:
    """grim of one output of the nested session (nested_env)."""
    path.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run(["grim", "-o", output, str(path)], env=nested_env(nested), check=True, timeout=10)
    return path


def focus_monitor(nested: Nested, name: str) -> None:
    """Focus an output of the nested session and wait until the shell follows."""
    nested.hyprctl("dispatch", f'hl.dsp.focus({{ monitor = "{name}" }})')
    nested.wait_for(lambda: nested.state()["global"]["activeMonitor"] == name, 5)


def click(nested: Nested, output: str, x: int, y: int, button: str = "click") -> None:
    """A click ("click", "mclick") at an output-local point."""
    px, py = at(nested, output, x, y)
    _, _, w, h = layout_box(nested)
    nested.vpointer(button, px, py, w, h)


def settle(seconds: float = 0.4) -> None:
    """A short pause for an animation."""
    time.sleep(seconds)


def shell_log(nested: Nested) -> str:
    return (nested.home / "aptus-shell.log").read_text(errors="replace")
