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


# TODO(phase): state = env.get('CLIPBOARD_STATE', ''); data = stdin.read() (cap: 64 MiB, more is
#   skipped as EMPTY? no: stored by cliphist as is); types = list_types() only when state not in
#   ('nil', 'clear', 'sensitive').
def read_offer(env: Mapping[str, str], stdin: BinaryIO, list_types: Callable[[], tuple[str, ...]]) -> Offer:
    """The offer: CLIPBOARD_STATE from env, the data from stdin, the types from `list_types`
    (wl-paste --list-types; asked only when the state does not settle it)."""
    raise NotImplementedError


# TODO(phase): state sensitive or SENSITIVE_TYPE in types → SENSITIVE; nil/clear → CLEARED; not
#   data.strip() → EMPTY; focused class in ignore_classes (case-insensitive) → IGNORED; else STORE.
def verdict(offer: Offer, focused_class: str, settings: Settings) -> Verdict:
    """What happens to the offer (§9): sensitive, cleared, empty, ignored, else store."""
    _check(isinstance(offer.data, bytes), "offer data is not bytes")
    raise NotImplementedError


# TODO(phase): json settings file (paths.settings) keys clipboard.maxItems (clamped 50..5000) and
#   clipboard.ignoreClasses; schema defaults from paths.schema.
def load_settings(paths: Paths) -> Settings:
    """clipboard.maxItems and clipboard.ignoreClasses from settings.json (schema defaults when
    absent or malformed)."""
    raise NotImplementedError


# TODO(phase): hypr.request_json('activewindow') → 'class'; any HyprError/OSError → ''.
def focused_class(sig: str | None = None) -> str:
    """The active window's class from the Hyprland socket ("" when unknown)."""
    raise NotImplementedError


# TODO(phase): json {v:1, ids:[str]} else Pins().
def load_pins(path: Path) -> Pins:
    """clip-pins.json (empty pins for a missing or malformed file)."""
    raise NotImplementedError


# TODO(phase): atomic.write_json(path, {'v': 1, 'ids': ids}, mode=0o600).
def save_pins(path: Path, pins: Pins) -> None:
    """Write clip-pins.json atomically (0600)."""
    raise NotImplementedError


# TODO(phase): flock(paths.state / 'clip-pins.lock'); load; insert at 0 / remove; save.
def set_pinned(paths: Paths, entry_id: str, pinned: bool) -> None:
    """`aptus-clip-store pin|unpin <id>`: add the id at the front / remove it, under the flock."""
    _check(entry_id.isdigit(), "a pin id is a cliphist number")
    raise NotImplementedError


# TODO(phase): subprocess.run(['cliphist', '-config-path', str(paths.state / 'cliphist.none'),
#   '-db-path', str(paths.clipboard_db), *args], input=data, capture_output=True, timeout=10,
#   check=True): the config path never exists, so a user cliphist config cannot redirect the
#   database (phase 5: cliphist 0.7 reads ~/.config/cliphist/config by default); delete takes the
#   list line on stdin, decode takes the id; a new db is 0644 → store() chmods 0600.
def cliphist(paths: Paths, *args: str, data: bytes | None = None) -> bytes:
    """Run cliphist on the aptus database (-db-path) with args; its stdout. Raises on failure."""
    _check(not paths.test or paths.clipboard_db.is_relative_to(paths.home), "a test reaches a database outside its HOME")
    raise NotImplementedError


# TODO(phase): under the pins flock: pinned texts = {id: decode(id)} for pins not in the newest
#   maxItems ids (list before); cliphist store (data on stdin, -max-items); afterwards each pinned
#   id missing from `list` → store its bytes again and map old → new id (the newest list line with
#   the same preview); save pins; os.chmod(db, 0o600); paths.make_runtime(); touch clip_changed.
def store(offer: Offer, settings: Settings, paths: Paths,
          run: Callable[..., bytes] | None = None) -> None:
    """Store the offer (cliphist store with -max-items), re-store pinned entries that fell out
    (decoded before, stored again after; their pin ids updated), chmod the db 0600, touch
    <runtime>/clip.changed. `run(*args, data=)` runs cliphist (default: cliphist(); tests pass a
    fake)."""
    _check(settings.max_items >= 50, "maxItems below the schema minimum")
    _check(not paths.test or paths.clipboard_db.is_relative_to(paths.home), "a test writes a database outside its HOME")
    raise NotImplementedError


# TODO(phase): setup_tool('clip-store'); argv pin/unpin <id> → set_pinned; else offer =
#   read_offer(os.environ, sys.stdin.buffer, wl-paste --list-types); verdict → log debug and return
#   0 unless STORE; store; errors → log error, return 1.
def main(argv: list[str]) -> int:
    """aptus-clip-store: read the offer, decide, store (0 also when the offer is skipped);
    `pin <id>` / `unpin <id>`: change the pins."""
    raise NotImplementedError


def _check(cond: object, message: str) -> None:
    """Invariants (phase 6): a broken one is a bug, never user input."""
    if not cond:
        raise AssertionError(f"store invariant: {message}")
