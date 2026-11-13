"""Test windows and state readers for the S7 e2e tests (switcher, overview, scratch terminal).

Every window here is a kitty started inside the nested session with a class of its own
(`aptus.e2e.s7.<name>`) and a title of its own; the tests focus, move, rename and close only
these windows and the nested session's workspaces (brief: never a window of the real session).
The scratch terminal's ghostty is started by the nested session's own handler, never from here.
"""
from __future__ import annotations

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
        raise NotImplementedError

    def workspace(self) -> int:
        """The id of the workspace it is on."""
        raise NotImplementedError

    def focus(self) -> None:
        raise NotImplementedError

    def to_workspace(self, workspace: int | str) -> None:
        """Move it without following it (a number, or "special:scratch")."""
        raise NotImplementedError

    def close(self) -> None:
        raise NotImplementedError


def spawn(nested: Nested, name: str, title: str, workspace: int | None = None) -> S7Window:
    """Start a kitty with class CLASS_PREFIX + name and the title, on `workspace` (moved there
    without following) or where the focus is; wait until Hyprland lists it. Phase 5: with
    `-o remember_window_size=no` (a kitty opened after a full-size one closed came up maximized)."""
    raise NotImplementedError


def close_all(nested: Nested) -> None:
    """Close every S7 test window (class prefix) and wait until they are gone."""
    raise NotImplementedError


def active(nested: Nested) -> str:
    """The address of the nested session's focused window ("" none)."""
    raise NotImplementedError


def switcher(nested: Nested) -> dict:
    """The Switcher's summary from `shell state` ({ phase, index, monitor, badges, items })."""
    raise NotImplementedError


def overview(nested: Nested, monitor: str | None = None) -> dict | None:
    """OverviewState's entry of `monitor` (default: the active one), None while not loaded."""
    raise NotImplementedError


def surface_open(nested: Nested, surface: str, monitor: str | None = None) -> bool:
    """Whether `surface` ("switcher", "overview") is open on `monitor` (default: active)."""
    raise NotImplementedError


def nested_env(nested: Nested) -> dict[str, str]:
    """The environment of every wtype and grim call: WAYLAND_DISPLAY = the nested socket. Refuses
    (RuntimeError) when there is no nested display or it is the real session's."""
    raise NotImplementedError


def type_text(nested: Nested, text: str) -> None:
    """Type text into the focused surface through wtype on the nested socket (never the real
    one)."""
    raise NotImplementedError


def chord(nested: Nested, mods: list[str], keysym: str) -> None:
    """One key with modifiers held (wtype -M … -k … -m …), e.g. (["shift"], "Return")."""
    raise NotImplementedError


def drag(nested: Nested, x0: int, y0: int, x1: int, y1: int, hold: float = 0.0) -> None:
    """Press at (x0, y0), move in steps to (x1, y1), hold there `hold` seconds, release
    (vpointer.py drag, layout pixels; vpointer takes the hold in ms)."""
    raise NotImplementedError


def layout_box(nested: Nested) -> tuple[int, int, int, int]:
    """The output layout's bounding box (x, y, width, height). Phase 5: a virtual pointer's
    absolute coordinates span this box from its origin, which is not 0 once the headless output
    sits at SHOT_POSITION (the nested window's output moves right of it)."""
    raise NotImplementedError


def at(nested: Nested, output: str, x: int, y: int) -> tuple[int, int]:
    """The vpointer coordinates (inside layout_box) of the output-local point (x, y)."""
    raise NotImplementedError


@contextmanager
def headless(nested: Nested, name: str) -> Iterator[str]:
    """A 1920 × 1080 headless output named `name` for the duration; focused on entry, removed
    on exit (also when the test fails)."""
    raise NotImplementedError
    yield name


def shot(nested: Nested, output: str, path: Path) -> Path:
    """grim of one output of the nested session (nested_env)."""
    raise NotImplementedError
