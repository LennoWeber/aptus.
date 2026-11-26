"""S4: aptus-clip-store (lib/aptus/clip/store.py): verdicts, settings, pins, store, main."""
from __future__ import annotations

import io
import json
import stat
from pathlib import Path

import pytest

from aptus import paths as paths_mod
from aptus.clip import store
from aptus.clip.store import Offer, Settings, Verdict

SET = Settings(max_items=500, ignore_classes=("org.keepassxc.KeePassXC",))


def mode(p: Path) -> int:
    return stat.S_IMODE(p.stat().st_mode)


@pytest.mark.parametrize("offer,cls,want", [
    (Offer("data", ("text/plain",), b"hi"), "kitty", Verdict.STORE),
    (Offer("sensitive", ("text/plain",), b"pw"), "kitty", Verdict.SENSITIVE),
    (Offer("data", ("text/plain", store.SENSITIVE_TYPE), b"pw"), "kitty", Verdict.SENSITIVE),
    (Offer("nil", (), b""), "", Verdict.CLEARED),
    (Offer("clear", (), b"x"), "", Verdict.CLEARED),
    (Offer("data", ("text/plain",), b""), "", Verdict.EMPTY),
    (Offer("data", ("text/plain",), b" \n\t "), "", Verdict.EMPTY),
    (Offer("", ("image/png",), b"\x89PNG   "), "", Verdict.STORE),
    (Offer("data", ("text/plain",), b"x"), "ORG.KEEPASSXC.keepassxc", Verdict.IGNORED),
    (Offer("data", ("text/plain",), b"\xff\xfe "), "", Verdict.STORE),
])
def test_verdict(offer, cls, want):
    assert store.verdict(offer, cls, SET) is want


def test_read_offer_asks_types_only_when_needed():
    calls = []

    def lt():
        calls.append(1)
        return ("text/plain",)

    o = store.read_offer({"CLIPBOARD_STATE": "data"}, io.BytesIO(b"abc"), lt)
    assert o == Offer("data", ("text/plain",), b"abc") and calls
    calls.clear()
    assert store.read_offer({"CLIPBOARD_STATE": "sensitive"}, io.BytesIO(b"x"), lt).types == ()
    assert not calls
    assert store.read_offer({}, io.BytesIO(b"x"), lt).types and calls


def test_load_settings_defaults_and_overrides():
    p = paths_mod.get()
    s = store.load_settings(p)
    assert s.max_items == 500 and "Bitwarden" in s.ignore_classes
    p.settings.parent.mkdir(parents=True)
    p.settings.write_text(json.dumps({"clipboard.maxItems": 10, "clipboard.ignoreClasses": ["a"]}))
    assert store.load_settings(p) == Settings(50, ("a",))
    p.settings.write_text(json.dumps({"clipboard.maxItems": 99999}))
    assert store.load_settings(p).max_items == 5000
    p.settings.write_text(json.dumps({"clipboard.maxItems": "x", "clipboard.ignoreClasses": [1]}))
    assert store.load_settings(p) == s
    p.settings.write_text("not json")
    assert store.load_settings(p) == s


def test_focused_class(fake_hypr):
    fake_hypr([json.dumps({"class": "kitty"}).encode()])
    assert store.focused_class("s1") == "kitty"
    assert store.focused_class("nosuchsig") == ""


def test_pins_roundtrip_and_set_pinned():
    p = paths_mod.get()
    path = p.state / "clip-pins.json"
    assert store.load_pins(path).ids == []
    store.set_pinned(p, "5", True)
    store.set_pinned(p, "7", True)
    store.set_pinned(p, "5", True)
    assert store.load_pins(path).ids == ["5", "7"]
    assert json.loads(path.read_text()) == {"ids": ["5", "7"], "v": 1}
    assert mode(path) == 0o600 and (p.state / "clip-pins.lock").exists()
    store.set_pinned(p, "7", False)
    assert store.load_pins(path).ids == ["5"]
    path.write_text("{bad")
    assert store.load_pins(path).ids == []
    path.write_text('{"v": 2, "ids": ["1"]}')
    assert store.load_pins(path).ids == []
    with pytest.raises(AssertionError):
        store.set_pinned(p, "x", True)


class FakeCliphist:
    """cliphist in memory: ids grow, duplicates move to the top, -max-items trims the oldest."""

    def __init__(self, db: Path):
        self.db, self.entries, self.next, self.calls = db, [], 1, []

    def __call__(self, *args, data=None):
        self.calls.append(args)
        args = list(args)
        limit = None
        if args[0] == "-max-items":
            limit = int(args[1])
            args = args[2:]
        if args[0] == "store":
            self.db.parent.mkdir(parents=True, exist_ok=True)
            self.db.touch(mode=0o644)
            self.entries = [e for e in self.entries if e[1] != data]
            self.entries.append((str(self.next), data))
            self.next += 1
            if limit:
                self.entries = self.entries[-limit:]
            return b""
        if args[0] == "list":
            return "".join(f"{i}\t{d.decode('latin1')}\n" for i, d in reversed(self.entries)).encode()
        if args[0] == "decode":
            return dict(self.entries)[args[1]]
        raise AssertionError(args)


def offer(text: str) -> Offer:
    return Offer("data", ("text/plain",), text.encode())


def test_store_order_chmod_and_signal():
    p = paths_mod.get()
    fake = FakeCliphist(p.clipboard_db)
    store.store(offer("a"), SET, p, run=fake)
    store.store(offer("b"), SET, p, run=fake)
    assert [d for _, d in fake.entries] == [b"a", b"b"]
    assert mode(p.clipboard_db) == 0o600
    assert p.clip_changed.exists()
    assert list(fake.calls[0][:3]) == ["-max-items", "500", "store"]


def test_store_trims_and_restores_pinned():
    p = paths_mod.get()
    s = Settings(50, ())
    fake = FakeCliphist(p.clipboard_db)
    store.store(offer("pinned"), s, p, run=fake)
    store.set_pinned(p, "1", True)
    for i in range(48):
        store.store(offer(f"x{i}"), s, p, run=fake)
    assert len(fake.entries) == 49 and fake.entries[0][1] == b"pinned"
    store.store(offer("fill"), s, p, run=fake)
    assert len(fake.entries) == 50 and fake.entries[0][1] == b"pinned"
    store.store(offer("overflow"), s, p, run=fake)
    texts = [d for _, d in fake.entries]
    assert len(texts) == 50 and b"pinned" in texts and b"x0" not in texts
    new_id = next(i for i, d in fake.entries if d == b"pinned")
    assert new_id != "1"
    assert store.load_pins(p.state / "clip-pins.json").ids == [new_id]


def test_store_with_a_safe_pin_lists_once_after_the_store():
    """Wave-3 simplify: `cliphist list` runs before the store and once after it, not twice in a
    row (nothing was re-stored in between)."""
    p = paths_mod.get()
    fake = FakeCliphist(p.clipboard_db)
    store.store(offer("pinned"), SET, p, run=fake)
    store.set_pinned(p, "1", True)
    fake.calls.clear()
    store.store(offer("next"), SET, p, run=fake)
    assert [c[0] if c[0] != "-max-items" else c[2] for c in fake.calls] == ["list", "store", "list"]


def test_store_restores_adjacent_pins_at_the_tail():
    """Re-storing one pin trims the next oldest entry: a second pin right behind it survives too
    (review of phase 7, #4)."""
    p = paths_mod.get()
    s = Settings(50, ())
    fake = FakeCliphist(p.clipboard_db)
    store.store(offer("pin-a"), s, p, run=fake)
    store.store(offer("pin-b"), s, p, run=fake)
    store.set_pinned(p, "1", True)
    store.set_pinned(p, "2", True)
    for i in range(48):
        store.store(offer(f"x{i}"), s, p, run=fake)
    assert len(fake.entries) == 50 and [d for _, d in fake.entries[:2]] == [b"pin-a", b"pin-b"]
    store.store(offer("overflow"), s, p, run=fake)
    texts = [d for _, d in fake.entries]
    assert len(texts) == 50 and b"pin-a" in texts and b"pin-b" in texts
    ids = dict((d, i) for i, d in fake.entries)
    assert sorted(store.load_pins(p.state / "clip-pins.json").ids) == sorted([ids[b"pin-a"], ids[b"pin-b"]])


def test_store_duplicate_of_pinned_remaps():
    p = paths_mod.get()
    fake = FakeCliphist(p.clipboard_db)
    store.store(offer("same"), SET, p, run=fake)
    store.set_pinned(p, "1", True)
    store.store(offer("same"), SET, p, run=fake)
    assert store.load_pins(p.state / "clip-pins.json").ids == ["2"]


def test_main_pin_unpin():
    p = paths_mod.get()
    assert store.main(["pin", "12"]) == 0
    assert store.load_pins(p.state / "clip-pins.json").ids == ["12"]
    assert store.main(["unpin", "12"]) == 0
    assert store.load_pins(p.state / "clip-pins.json").ids == []
    assert store.main(["pin", "x"]) == 2


class _Stdin:
    def __init__(self, data: bytes):
        self.buffer = io.BytesIO(data)


def test_main_sensitive_stores_nothing(monkeypatch):
    p = paths_mod.get()
    monkeypatch.setenv("CLIPBOARD_STATE", "sensitive")
    monkeypatch.setattr("sys.stdin", _Stdin(b"secret"))
    monkeypatch.setattr(store, "_wl_list_types", lambda paths: ())
    monkeypatch.setattr(store, "focused_class", lambda sig=None: "")
    monkeypatch.setattr(store, "store", lambda *a, **k: pytest.fail("stored"))
    assert store.main([]) == 0
    assert not p.clipboard_db.exists()


def test_main_stores_and_reports_errors(monkeypatch):
    seen = []
    monkeypatch.setenv("CLIPBOARD_STATE", "data")
    monkeypatch.setattr("sys.stdin", _Stdin(b"hello"))
    monkeypatch.setattr(store, "_wl_list_types", lambda paths: ("text/plain",))
    monkeypatch.setattr(store, "focused_class", lambda sig=None: "kitty")
    monkeypatch.setattr(store, "store", lambda o, s, p, run=None: seen.append(o.data))
    assert store.main([]) == 0 and seen == [b"hello"]

    def boom(*a, **k):
        raise OSError("nope")
    monkeypatch.setattr("sys.stdin", _Stdin(b"hello"))
    monkeypatch.setattr(store, "store", boom)
    assert store.main([]) == 1


def test_cliphist_refuses_db_outside_home():
    p = paths_mod.get()
    outside = type(p)(**{**p.__dict__, "clipboard_db": Path("/tmp/elsewhere.db")})
    with pytest.raises(AssertionError):
        store.cliphist(outside, "list")


def test_cliphist_only_from_the_test_bin(monkeypatch):
    """Under APTUS_TEST cliphist comes only from $HOME/.aptus-test/bin (never PATH)."""
    p = paths_mod.get()
    with pytest.raises(FileNotFoundError):
        store.cliphist(p, "list")
    p.test_bin.mkdir(parents=True, exist_ok=True)
    fake = p.test_bin / "cliphist"
    fake.write_text("#!/bin/sh\nprintf '%s\\n' \"$@\"\n")
    fake.chmod(0o755)
    out = store.cliphist(p, "list").decode().split()
    assert out[:4] == ["-config-path", str(p.state / "cliphist.none"), "-db-path", str(p.clipboard_db)]
    assert out[-1] == "list"


def test_pin_ids_are_ascii_digits():
    p = paths_mod.get()
    with pytest.raises(AssertionError):
        store.set_pinned(p, "²", True)
    assert store.main(["pin", "١٢"]) == 2


def test_watch_execs_wl_paste_from_the_test_bin_only():
    """`aptus-clip-store watch` (the aptus-clipd unit) becomes `wl-paste --watch
    aptus-clip-store`; under APTUS_TEST only with the test bin's wl-paste, and never without a
    display."""
    p = paths_mod.get()
    seen = []
    execv = lambda exe, argv: seen.append(argv)        # noqa: E731
    assert store.watch(p, {"WAYLAND_DISPLAY": "wayland-9"}, execv) == 1 and seen == []
    p.test_bin.mkdir(parents=True, exist_ok=True)
    fake = p.test_bin / "wl-paste"
    fake.write_text("#!/bin/sh\nexit 0\n")
    fake.chmod(0o755)
    assert store.watch(p, {}, execv) == 1 and seen == []
    assert store.watch(p, {"WAYLAND_DISPLAY": "wayland-9"}, execv) == 0
    assert seen == [[str(fake), "--watch", str(p.bin / "aptus-clip-store")]]
