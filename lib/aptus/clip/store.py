"""aptus-clip-store: store one clipboard offer in the history (surfaces/spotlight.md §9).

`wl-paste --watch aptus-clip-store` runs it once per selection change with the offer's data on
stdin and CLIPBOARD_STATE in the environment (wl-clipboard ≥ 2.2: "data", "nil", "clear",
"sensitive"). It skips sensitive offers (x-kde-passwordManagerHint), empty or whitespace-only text,
and copies made while a window of `clipboard.ignoreClasses` is focused; otherwise it runs
`cliphist -db-path <state>/clipboard.db -max-items <clipboard.maxItems> store`, re-stores pinned
entries the store trimmed, keeps the database 0600 and touches <runtime>/clip.changed.
"""
from __future__ import annotations

from dataclasses import dataclass, field
from enum import Enum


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
