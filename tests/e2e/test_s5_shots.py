"""S5 screenshots (grim, a headless 1920 × 1080 output, dark and light) into tests/e2e/shots: the
Deck's main view with a media card, each page, the Wi-Fi password row and a Bluetooth passkey
confirm. Compared by eye with surfaces/deck.md §2 and §8."""
from __future__ import annotations

import time
from pathlib import Path

import s5env
import s7win
from nested import Nested
from s3bus import FakePlayer
from s5env import close_deck, deck, focus_page_row, keys, open_deck, page, s5, type_text  # noqa: F401

OUT = "S5SHOT"
SHOTS = Path(__file__).resolve().parent / "shots"


def test_screenshots_dark_and_light(s5: Nested) -> None:
    made: list[Path] = []
    player = FakePlayer(s5, "s5shot", playing=True)
    try:
        with s7win.headless(s5, OUT):
            s5.hyprctl("dismissnotify")                       # Hyprland's own start notice
            s5.wait_for(lambda: s5.state()["services"]["media"]["players"] >= 1, 5)
            for mode in ("dark", "light"):
                assert s5.msg("theme", "mode", mode) == "ok"
                s7win.settle(1.2)

                def shot(tag: str) -> None:
                    s7win.settle(0.6)
                    made.append(s7win.shot(s5, OUT, SHOTS / f"s5-{tag}-{mode}.png"))
                d = open_deck(s5)
                assert d["media"] >= 1
                shot("main")
                close_deck(s5)
                for pid in ("network", "bluetooth", "sound", "display", "power"):
                    open_deck(s5, {"page": pid}, view=pid)
                    if pid == "bluetooth":
                        s5.wait_for(lambda: s5env.rows_of(page(s5), "nearby"), 3)
                    if pid == "display":
                        s5.wait_for(lambda: page(s5)["externals"], 5)
                    shot(pid)
                    if pid == "network":                     # the password row, a few characters typed
                        focus_page_row(s5, "wifi:Cafe Lumen")
                        keys(s5, "Return")
                        s5.wait_for(lambda: page(s5)["mode"] == "password", 3)
                        time.sleep(0.2)
                        type_text(s5, "espr")
                        shot("network-password")
                        keys(s5, "Escape")
                    if pid == "bluetooth":                   # a passkey to confirm
                        focus_page_row(s5, "bt:AA:BB:CC:00:00:03")
                        keys(s5, "Return")
                        s5.wait_for(lambda: (p := page(s5)["pairing"]) and p["phase"] == "confirm", 5)
                        shot("bluetooth-passkey")
                        keys(s5, "Escape")
                    close_deck(s5)
                    s5env.reset(s5)
                    time.sleep(0.3)
    finally:
        player.stop()
        s5.msg("theme", "mode", "dark")
    assert len(made) == 16
    print("S5 shots:", *(str(p) for p in made))


def test_zz_shell_log_is_clean(s5: Nested) -> None:
    s5env.assert_clean_log(s5)
