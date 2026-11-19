"""S5 screenshots (grim, a headless 1920 × 1080 output, dark and light) into tests/e2e/shots: the
Deck's main view with a media card, each page, the Wi-Fi password row and a Bluetooth passkey
confirm. Compared by eye with surfaces/deck.md §2 and §8."""
from __future__ import annotations

import subprocess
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


def _ppm(n: Nested) -> tuple[int, int, bytes]:
    """One grim frame of the headless output as raw RGB (ppm: fast to take and to read)."""
    data = subprocess.run(["grim", "-t", "ppm", "-o", OUT, "-"], env=s7win.nested_env(n), check=True,
                          capture_output=True, timeout=10).stdout
    head, rest = data.split(b"\n", 3)[:3], data.split(b"\n", 3)[3]
    w, h = map(int, head[1].split())
    return w, h, rest


def _bulge_bottom(frame: tuple[int, int, bytes], x: int, colour: bytes) -> int:
    """How far down from the bar the frame's colour runs at column x (the bulge's height there)."""
    w, h, px = frame
    y = Tokens_BAR
    while y < h and px[(y * w + x) * 3:(y * w + x) * 3 + 3] == colour:
        y += 1
    return y - Tokens_BAR


Tokens_BAR = 40                                               # below the bar (32) and the frame edge (6)


def test_the_bulge_grows_and_shrinks_with_the_frame(s5: Nested) -> None:
    """M-16: the Deck's body is the frame's bulge (drawn by the frame, not a window of its own): it
    grows down from the bar while the Deck opens and is gone after it closes."""
    with s7win.headless(s5, OUT):
        s5.hyprctl("dismissnotify")
        s7win.settle(0.8)
        x = 1920 - 14                                         # inside the padding, right of the tiles
        open_deck(s5)
        s7win.settle(0.5)
        full = _ppm(s5)
        colour = full[2][(Tokens_BAR * full[0] + x) * 3:(Tokens_BAR * full[0] + x) * 3 + 3]
        final = _bulge_bottom(full, x, colour)
        assert final >= deck(s5)["targetHeight"] - 40, (final, deck(s5)["targetHeight"])
        close_deck(s5)
        s7win.settle(0.5)
        assert _bulge_bottom(_ppm(s5), x, colour) < 20, "no bulge after the exit"
        assert s5.msg("surface", "open", "deck", "{}") == "ok"
        heights = []
        for _ in range(8):
            heights.append(_bulge_bottom(_ppm(s5), x, colour))
            if heights[-1] >= final - 2:
                break
        print("S5 bulge while opening:", heights, "final", final)
        assert any(0 < v < final - 20 for v in heights), heights       # seen part-grown
        assert heights == sorted(heights), heights                     # never shrinking on the way
        close_deck(s5)


def test_zz_shell_log_is_clean(s5: Nested) -> None:
    s5env.assert_clean_log(s5)
