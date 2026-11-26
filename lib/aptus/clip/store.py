"""aptus-clip-store: store one clipboard offer in the history (surfaces/spotlight.md §9).

`wl-paste --watch aptus-clip-store` runs it once per selection change with the offer's data on
stdin and CLIPBOARD_STATE in the environment (wl-clipboard ≥ 2.2: "data", "nil", "clear",
"sensitive"). It skips sensitive offers (x-kde-passwordManagerHint), empty or whitespace-only text,
and copies made while a window of `clipboard.ignoreClasses` is focused; otherwise it runs
`cliphist -db-path <state>/clipboard.db -max-items <clipboard.maxItems> store`, re-stores pinned
entries the store trimmed, keeps the database 0600 and touches <runtime>/clip.changed.

It is also the only writer of clip-pins.json: `aptus-clip-store pin <id>` / `unpin <id>` (run by
the shell) and the re-store both change it under an flock on the pins file.

`aptus-clip-store watch` is the aptus-clipd unit's command (aptus-session step 6, 02 §7): it
becomes `wl-paste --watch aptus-clip-store` on the unit's WAYLAND_DISPLAY.
"""
from __future__ import annotations

import contextlib
import fcntl
import json
import os
import subprocess
import sys
from collections.abc import Callable, Iterator, Mapping
from dataclasses import dataclass, field
from enum import Enum
from pathlib import Path
from typing import BinaryIO

from .. import atomic, hypr, log
from ..lease import system
from ..paths import Paths, require_safe_home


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
    state = env.get("CLIPBOARD_STATE", "")
    data = stdin.read()
    types = list_types() if state in ("", "data") else ()
    return Offer(state=state, types=types, data=data)


def _is_blank(offer: Offer) -> bool:
    """No data, or text (no image type, valid UTF-8) that is only whitespace."""
    if not offer.data:
        return True
    if any(t.startswith("image/") for t in offer.types):
        return False
    try:
        return not offer.data.decode("utf-8").strip()
    except UnicodeDecodeError:
        return False


def verdict(offer: Offer, focused_class: str, settings: Settings) -> Verdict:
    """What happens to the offer (§9): sensitive, cleared, empty, ignored, else store."""
    _check(isinstance(offer.data, bytes), "offer data is not bytes")
    if offer.state == "sensitive" or SENSITIVE_TYPE in offer.types:
        return Verdict.SENSITIVE
    if offer.state in ("nil", "clear"):
        return Verdict.CLEARED
    if _is_blank(offer):
        return Verdict.EMPTY
    if focused_class and focused_class.lower() in {c.lower() for c in settings.ignore_classes}:
        return Verdict.IGNORED
    return Verdict.STORE


def _schema_default(paths: Paths, key: str, fallback: object) -> object:
    try:
        return json.loads(paths.schema.read_text(encoding="utf-8"))["keys"][key]["default"]
    except (OSError, ValueError, KeyError, TypeError):
        return fallback


def load_settings(paths: Paths) -> Settings:
    """clipboard.maxItems and clipboard.ignoreClasses from settings.json (schema defaults when
    absent or malformed)."""
    try:
        raw = json.loads(paths.settings.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        raw = {}
    if not isinstance(raw, dict):
        raw = {}
    max_items = raw.get("clipboard.maxItems")
    if isinstance(max_items, bool) or not isinstance(max_items, int):
        max_items = _schema_default(paths, "clipboard.maxItems", 500)
    classes = raw.get("clipboard.ignoreClasses")
    if not isinstance(classes, list) or not all(isinstance(c, str) for c in classes):
        classes = _schema_default(paths, "clipboard.ignoreClasses", [])
    if isinstance(max_items, bool) or not isinstance(max_items, int):
        max_items = 500
    if not isinstance(classes, list):
        classes = []
    return Settings(max_items=max(50, min(5000, max_items)),
                    ignore_classes=tuple(c for c in classes if isinstance(c, str)))


def focused_class(sig: str | None = None) -> str:
    """The active window's class from the Hyprland socket ("" when unknown)."""
    try:
        win = hypr.request_json("activewindow", sig=sig)
        cls = win.get("class", "") if isinstance(win, dict) else ""
        return cls if isinstance(cls, str) else ""
    except (hypr.HyprError, OSError):
        return ""


def load_pins(path: Path) -> Pins:
    """clip-pins.json (empty pins for a missing or malformed file)."""
    try:
        raw = json.loads(path.read_text(encoding="utf-8"))
        ids = raw["ids"]
        if raw.get("v") == 1 and isinstance(ids, list) and all(isinstance(i, str) for i in ids):
            return Pins(ids=list(ids))
    except (OSError, ValueError, KeyError, TypeError, AttributeError):
        pass
    return Pins()


def save_pins(path: Path, pins: Pins) -> None:
    """Write clip-pins.json atomically (0600)."""
    path.parent.mkdir(parents=True, exist_ok=True)
    atomic.write_json(path, {"v": 1, "ids": list(pins.ids)}, mode=0o600)


@contextlib.contextmanager
def _pins_lock(paths: Paths) -> Iterator[None]:
    paths.state.mkdir(parents=True, exist_ok=True)
    fd = os.open(paths.state / "clip-pins.lock", os.O_RDWR | os.O_CREAT, 0o600)
    try:
        fcntl.flock(fd, fcntl.LOCK_EX)
        yield
    finally:
        os.close(fd)


def _pins_path(paths: Paths) -> Path:
    return paths.state / "clip-pins.json"


def set_pinned(paths: Paths, entry_id: str, pinned: bool) -> None:
    """`aptus-clip-store pin|unpin <id>`: add the id at the front / remove it, under the flock."""
    _check(entry_id.isascii() and entry_id.isdigit(), "a pin id is a cliphist number")
    require_safe_home(paths)
    with _pins_lock(paths):
        pins = load_pins(_pins_path(paths))
        pins.ids = [i for i in pins.ids if i != entry_id]
        if pinned:
            pins.ids.insert(0, entry_id)
        save_pins(_pins_path(paths), pins)


def cliphist(paths: Paths, *args: str, data: bytes | None = None) -> bytes:
    """Run cliphist on the aptus database (-db-path) with args; its stdout. Raises on failure."""
    require_safe_home(paths)            # under APTUS_TEST: HOME is a real temporary directory
    _check(not paths.test or paths.clipboard_db.is_relative_to(paths.home), "a test reaches a database outside its HOME")
    exe = system.tool(paths, "cliphist")
    if exe is None:
        raise FileNotFoundError("cliphist (under APTUS_TEST only from $HOME/.aptus-test/bin)")
    # the config path never exists: a user cliphist config cannot redirect the database; a new
    # database is created under umask 077 (0600)
    cmd = [exe, "-config-path", str(paths.state / "cliphist.none"),
           "-db-path", str(paths.clipboard_db), *args]
    old = os.umask(0o077)
    try:
        return subprocess.run(cmd, input=data, capture_output=True, timeout=10, check=True).stdout
    finally:
        os.umask(old)


def _list_ids(run: Callable[..., bytes]) -> list[str]:
    """The ids of `cliphist list`, newest first."""
    lines = run("list").decode("utf-8", "replace").splitlines()
    return [line.split("\t", 1)[0] for line in lines if line.strip()]


def store(offer: Offer, settings: Settings, paths: Paths,
          run: Callable[..., bytes] | None = None) -> None:
    """Store the offer (cliphist store with -max-items), re-store pinned entries that fell out
    (decoded before, stored again after; their pin ids updated), chmod the db 0600, touch
    <runtime>/clip.changed. `run(*args, data=)` runs cliphist (default: cliphist(); tests pass a
    fake)."""
    _check(settings.max_items >= 50, "maxItems below the schema minimum")
    require_safe_home(paths)
    if run is None:
        def run(*a: str, data: bytes | None = None) -> bytes:
            return cliphist(paths, *a, data=data)
    paths.state.mkdir(parents=True, exist_ok=True)
    with _pins_lock(paths):
        pins = load_pins(_pins_path(paths))
        before = _list_ids(run) if pins.ids else []
        # at risk: the new entry and each pin stored again push one entry out of the tail
        keep = set(before[:max(settings.max_items - 1 - len(pins.ids), 0)])
        saved: dict[str, bytes] = {}
        for pin in pins.ids:
            if pin in before and pin not in keep:
                with contextlib.suppress(subprocess.SubprocessError, OSError):
                    saved[pin] = run("decode", pin)
        run("-max-items", str(settings.max_items), "store", data=offer.data)
        if pins.ids:
            ids = _list_ids(run)                # the list now: listed again after each store only
            newest = ids[0]
            remap: dict[str, str] = {}
            done: set[str] = set()
            first = True
            while True:                         # again after each round: a re-store trims too
                after = set(ids)
                gone = [p for p in pins.ids if p not in done and remap.get(p, p) not in after]
                if not gone:
                    break
                for pin in reversed(gone):      # oldest pin first, so the newest pin ends newest
                    done.add(pin)
                    if pin in saved:
                        run("-max-items", str(settings.max_items), "store", data=saved[pin])
                        ids = _list_ids(run)
                        remap[pin] = ids[0]
                    elif first and pin in before:
                        # not at risk, so cliphist removed it as a duplicate of the new entry
                        remap[pin] = newest
                first = False
            if remap:
                pins.ids = [remap.get(p, p) for p in pins.ids]
                save_pins(_pins_path(paths), pins)
    with contextlib.suppress(FileNotFoundError):
        os.chmod(paths.clipboard_db, 0o600)
    paths.make_runtime()
    paths.clip_changed.touch()


def _wl_list_types(paths: Paths) -> tuple[str, ...]:
    """`wl-paste --list-types` (() on any error; under APTUS_TEST only the test bin's wl-paste)."""
    exe = system.tool(paths, "wl-paste")
    if exe is None:
        return ()
    try:
        out = subprocess.run([exe, "--list-types"], capture_output=True, timeout=2,
                             check=True).stdout
    except (subprocess.SubprocessError, OSError):
        return ()
    return tuple(line.strip() for line in out.decode("utf-8", "replace").splitlines() if line.strip())


def main(argv: list[str]) -> int:
    """aptus-clip-store: read the offer, decide, store (0 also when the offer is skipped);
    `pin <id>` / `unpin <id>`: change the pins; `watch`: become the watcher."""
    setup = log.setup_tool("clip-store")
    if setup is None:
        return 3
    paths, logger = setup
    if argv == ["watch"]:
        return watch(paths, os.environ, os.execv)
    try:
        if argv[:1] in (["pin"], ["unpin"]):
            if len(argv) != 2 or not (argv[1].isascii() and argv[1].isdigit()):
                print(f"usage: aptus-clip-store {argv[0]} <id>", file=sys.stderr)
                return 2
            set_pinned(paths, argv[1], argv[0] == "pin")
            return 0
        offer = read_offer(os.environ, sys.stdin.buffer, lambda: _wl_list_types(paths))
        settings = load_settings(paths)
        what = verdict(offer, focused_class(), settings)
        if what is not Verdict.STORE:
            logger.debug("skipped: %s", what.value)
            return 0
        store(offer, settings, paths)
        return 0
    except Exception as e:          # a failed store must not take wl-paste --watch down
        logger.error("%s: %s", type(e).__name__, e)
        return 1


def watch(paths: Paths, env: Mapping[str, str], execv: Callable[[str, list[str]], object]) -> int:
    """`aptus-clip-store watch`: exec `wl-paste --watch <bin>/aptus-clip-store` (text and images:
    wl-paste offers each selection change). Under APTUS_TEST only the test bin's wl-paste. 1 when
    there is no wl-paste or no WAYLAND_DISPLAY (the unit then fails and the history stays as it
    is); execv returns only in tests."""
    exe = system.tool(paths, "wl-paste")
    if exe is None or not env.get("WAYLAND_DISPLAY"):
        print("aptus-clip-store watch: " + ("no wl-paste" if exe is None else "no WAYLAND_DISPLAY"),
              file=sys.stderr)
        return 1
    execv(exe, [exe, "--watch", str(paths.bin / "aptus-clip-store")])
    return 0


def _check(cond: object, message: str) -> None:
    """Invariants (phase 6): a broken one is a bug, never user input."""
    if not cond:
        raise AssertionError(f"store invariant: {message}")
