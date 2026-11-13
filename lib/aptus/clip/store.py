"""aptus-clip-store: store one clipboard offer in the history (surfaces/spotlight.md §9).

`wl-paste --watch aptus-clip-store` runs it once per selection change with the offer's data on
stdin and CLIPBOARD_STATE in the environment (wl-clipboard ≥ 2.2: "data", "nil", "clear",
"sensitive"). It skips sensitive offers (x-kde-passwordManagerHint), empty or whitespace-only text,
and copies made while a window of `clipboard.ignoreClasses` is focused; otherwise it runs
`cliphist -db-path <state>/clipboard.db -max-items <clipboard.maxItems> store`, re-stores pinned
entries the store trimmed, keeps the database 0600 and touches <runtime>/clip.changed.

It is also the only writer of clip-pins.json: `aptus-clip-store pin <id>` / `unpin <id>` (run by
the shell) and the re-store both change it under an flock on the pins file.
"""
from __future__ import annotations

from collections.abc import Callable, Mapping
from dataclasses import dataclass, field
from enum import Enum
from pathlib import Path
from typing import BinaryIO

from ..paths import Paths


class Verdict(Enum):
    """What happens to an offer."""
    STORE = "store"
    SENSITIVE = "sensitive"        # CLIPBOARD_STATE=sensitive or the password-manager hint type
    EMPTY = "empty"                # no data, or text that is only whitespace
    IGNORED = "ignored"            # the focused window's class is in clipboard.ignoreClasses
    CLEARED = "cleared"            # CLIPBOARD_STATE=nil/clear: nothing to store


@dataclass(frozen=True)
class Offer:
    """One selection as wl-paste hands it over."""
    state: str                     # CLIPBOARD_STATE ("" when wl-paste is older than 2.2)
    types: tuple[str, ...]         # the offered MIME types (wl-paste --list-types)
    data: bytes                    # stdin


@dataclass
class Pins:
    """~/.local/state/aptus/clip-pins.json: the pinned cliphist ids, newest pin first."""
    ids: list[str] = field(default_factory=list)


@dataclass(frozen=True)
class Settings:
    """The settings the store needs (read from settings.json, defaults from the schema)."""
    max_items: int
    ignore_classes: tuple[str, ...]


# The MIME type password managers add to secret offers (KDE convention, also KeePassXC).
SENSITIVE_TYPE = "x-kde-passwordManagerHint"


def read_offer(env: Mapping[str, str], stdin: BinaryIO, list_types: Callable[[], tuple[str, ...]]) -> Offer:
    """The offer: CLIPBOARD_STATE from env, the data from stdin, the types from `list_types`
    (wl-paste --list-types; asked only when the state does not settle it)."""
    raise NotImplementedError


def verdict(offer: Offer, focused_class: str, settings: Settings) -> Verdict:
    """What happens to the offer (§9): sensitive, cleared, empty, ignored, else store."""
    raise NotImplementedError


def load_settings(paths: Paths) -> Settings:
    """clipboard.maxItems and clipboard.ignoreClasses from settings.json (schema defaults when
    absent or malformed)."""
    raise NotImplementedError


def focused_class() -> str:
    """The active window's class from the Hyprland socket ("" when unknown)."""
    raise NotImplementedError


def load_pins(path: Path) -> Pins:
    """clip-pins.json (empty pins for a missing or malformed file)."""
    raise NotImplementedError


def save_pins(path: Path, pins: Pins) -> None:
    """Write clip-pins.json atomically (0600)."""
    raise NotImplementedError


def set_pinned(paths: Paths, entry_id: str, pinned: bool) -> None:
    """`aptus-clip-store pin|unpin <id>`: add the id at the front / remove it, under the flock."""
    raise NotImplementedError


def cliphist(paths: Paths, *args: str, data: bytes | None = None) -> bytes:
    """Run cliphist on the aptus database (-db-path) with args; its stdout. Raises on failure."""
    raise NotImplementedError


def store(offer: Offer, settings: Settings, paths: Paths) -> None:
    """Store the offer (cliphist store with -max-items), re-store pinned entries that fell out
    (decoded before, stored again after; their pin ids updated), chmod the db 0600, touch
    <runtime>/clip.changed."""
    raise NotImplementedError


def main(argv: list[str]) -> int:
    """aptus-clip-store: read the offer, decide, store (0 also when the offer is skipped);
    `pin <id>` / `unpin <id>`: change the pins."""
    raise NotImplementedError
