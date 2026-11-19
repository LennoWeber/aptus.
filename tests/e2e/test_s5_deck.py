"""S5 acceptance, the Deck's main view (surfaces/deck.md §2–§7, §9, §11) in a nested session of
its own with the S5 doubles and fakes (s5env): the ways in (Super+C, a status item's section, a
page id) and out (Esc, a click outside, Super+C again, an activation), the keyboard, the tiles and
sliders acting on the doubles, the edge cases, and that the Deck unloads after its exit."""
from __future__ import annotations

import time
from collections.abc import Iterator

import pytest

import s5env
from nested import Nested
from s5env import close_deck, deck, keys, monitor, open_deck, read, s5, service, write  # noqa: F401


@pytest.fixture(autouse=True)
def fresh(s5: Nested) -> Iterator[None]:
    close_deck(s5)
    yield
    close_deck(s5)
    s5env.reset(s5)
    time.sleep(0.4)


def tile(d: dict, id_: str) -> dict | None:
    return next((t for t in d["tiles"] if t["id"] == id_), None)


def slider(d: dict, id_: str) -> dict | None:
    return next((x for x in d["sliders"] if x["id"] == id_), None)


def test_super_c_opens_and_closes_and_the_deck_unloads(s5: Nested) -> None:
    s5.shortcut("deck")
    d = s5.wait_for(lambda: (e := deck(s5)) is not None and e["ready"] and e, 5)
    assert d["view"] == "main" and d["height"] == d["targetHeight"] > 0
    m = monitor(s5)
    assert m["deck"] and m["keyboard"] and m["top"] == "deck"
    assert [t["id"] for t in d["tiles"]] == ["wifi", "bluetooth", "dark", "dnd", "nightlight", "awake", "focus", "power"]
    assert tile(d, "wifi")["stateText"] == "Home" and tile(d, "bluetooth")["stateText"] == "WH-1000XM4"
    assert slider(d, "volume")["value"] == 45 and slider(d, "mic")["value"] == 70
    assert d["power"] == "64 % · 3 h 10 min left" and d["profile"] == "Balanced"
    s5.shortcut("deck")
    s5.wait_for(lambda: not monitor(s5)["deck"], 3)
    s5.wait_for(lambda: deck(s5) is None, 3)                  # unloaded after the exit (M-16)
    assert "perf: first frame" in (s5.home / "aptus-shell.log").read_text(errors="replace")


def test_a_status_section_pulses_its_item(s5: Nested) -> None:
    assert s5.msg("surface", "open", "deck", '{"section":"sound"}') == "ok"
    s5.wait_for(lambda: (d := deck(s5)) is not None and d["pulse"] == {"row": "volume", "item": "volume"}, 3)
    s5.wait_for(lambda: deck(s5)["pulse"] == {"row": "", "item": ""}, 3)
    assert s5.msg("surface", "open", "deck", '{"section":"power"}') == "ok"
    s5.wait_for(lambda: deck(s5)["pulse"] == {"row": "power", "item": "power"}, 3)


def test_a_page_id_opens_the_page_and_esc_steps_back_then_closes(s5: Nested) -> None:
    open_deck(s5, {"page": "network"}, view="network")
    assert monitor(s5)["deckPages"] == ["main", "network"]
    s5.key("Escape")
    s5.wait_for(lambda: (d := deck(s5)) is not None and d["view"] == "main" and d["ready"], 3)
    s5.key("Escape")
    s5.wait_for(lambda: not monitor(s5)["deck"], 3)


def test_an_unknown_page_shows_the_main_view(s5: Nested) -> None:
    d = open_deck(s5, {"page": "bogus"})
    assert d["view"] == "main"
    s5.key("Escape")                                                  # closes, not a pop of the hidden page
    s5.wait_for(lambda: not monitor(s5)["deck"], 3)
    assert 'unknown page "bogus"' in (s5.home / "aptus-shell.log").read_text(errors="replace")
    # the warning is expected here: drop it from the log the clean-log tests read
    log = s5.home / "aptus-shell.log"
    log.write_text("\n".join(l for l in log.read_text(errors="replace").splitlines() if 'unknown page "bogus"' not in l) + "\n")


def test_a_click_outside_closes(s5: Nested) -> None:
    open_deck(s5)
    mon = next(m for m in s5.hyprctl("monitors", as_json=True) if m["focused"])
    s5.click(mon["x"] + 60, mon["y"] + mon["height"] // 2)
    s5.wait_for(lambda: not monitor(s5)["deck"], 3)


def test_keys_toggle_tiles_and_move_sliders(s5: Nested) -> None:
    open_deck(s5)
    keys(s5, "Down")                                          # the first tile
    s5.wait_for(lambda: deck(s5)["focus"] == {"row": "tiles0", "item": "wifi"} and deck(s5)["keyboard"], 2)
    keys(s5, "space")
    s5.wait_for(lambda: read(s5, "network")["wifiEnabled"] is False, 3)
    s5.wait_for(lambda: tile(deck(s5), "wifi")["stateText"] == "Off", 3)
    keys(s5, "space")
    s5.wait_for(lambda: read(s5, "network")["wifiEnabled"] is True, 3)
    keys(s5, "Right", "Right", "Right")                       # DND, then down to Power
    assert deck(s5)["focus"] == {"row": "tiles0", "item": "dnd"}
    keys(s5, "Down")
    assert deck(s5)["focus"] == {"row": "tiles1", "item": "power"}
    keys(s5, "Return")
    s5.wait_for(lambda: read(s5, "power")["profile"] == "performance", 3)
    keys(s5, "Down")                                          # the volume slider
    assert deck(s5)["focus"]["row"] == "volume"
    keys(s5, "Right")
    s5.wait_for(lambda: slider(deck(s5), "volume")["value"] == 50, 3)
    keys(s5, "m")
    s5.wait_for(lambda: service(s5, "audio")["muted"] is True, 3)
    keys(s5, "m", "Tab")                                      # Tab: the next section (power row)
    assert deck(s5)["focus"]["row"] == "power"
    keys(s5, "Return")                                        # the power row opens the Power page
    s5.wait_for(lambda: deck(s5)["view"] == "power", 3)


def test_an_activation_closes(s5: Nested) -> None:
    open_deck(s5)
    keys(s5, "Down")
    for _ in range(8):
        if deck(s5)["focus"]["row"] == "footer":
            break
        keys(s5, "Tab")
    keys(s5, "Right", "Right", "Right")                       # Session: morphs into the sheet
    assert deck(s5)["focus"] == {"row": "footer", "item": "session"}
    keys(s5, "Return")
    s5.wait_for(lambda: not monitor(s5)["deck"], 3)
    s5.msg("surface", "close", "session")


def test_rfkill_hard_block_disables_the_wifi_tile(s5: Nested) -> None:
    doc = s5env.copy.deepcopy(s5env.NETWORK)
    doc["wifiHardwareEnabled"] = False
    doc["wifiEnabled"] = False
    write(s5, "network", doc)
    open_deck(s5)
    s5.wait_for(lambda: tile(deck(s5), "wifi")["disabled"] and tile(deck(s5), "wifi")["stateText"] == "Blocked", 3)
    keys(s5, "Down", "space")                                 # a disabled tile does nothing
    time.sleep(0.4)
    assert read(s5, "network")["wifiEnabled"] is False and deck(s5)["view"] == "main"
    # the tile itself stops it: the service (which refuses too, with an info line) is never asked
    assert "setWifiEnabled: blocked" not in (s5.home / "aptus-shell.log").read_text(errors="replace")


def test_no_bluetooth_adapter_drops_the_tile(s5: Nested) -> None:
    doc = s5env.copy.deepcopy(s5env.BLUETOOTH)
    doc["adapter"] = False
    write(s5, "bluetooth", doc)
    s5.wait_for(lambda: service(s5, "bt")["available"] is False, 3)
    d = open_deck(s5)
    assert tile(d, "bluetooth") is None and len(d["tiles"]) == 7


def test_pipewire_restart_shows_a_dash_until_the_nodes_return(s5: Nested) -> None:
    open_deck(s5)
    doc = s5env.copy.deepcopy(s5env.AUDIO)
    doc["ready"] = False
    write(s5, "audio", doc)
    s5.wait_for(lambda: slider(deck(s5), "volume")["text"] == "—" and not slider(deck(s5), "volume")["enabled"], 3)
    assert slider(deck(s5), "mic")["text"] == "—"
    write(s5, "audio", s5env.AUDIO)
    s5.wait_for(lambda: slider(deck(s5), "volume")["text"] == "45", 3)
    assert monitor(s5)["passiveTop"]["kind"] != "toast", "no error toast (§11)"


def test_no_profiles_daemon_makes_the_power_tile_unavailable(s5: Nested) -> None:
    doc = dict(s5env.POWER, daemon=False)
    write(s5, "power", doc)
    open_deck(s5)                                             # the open asks busctl again
    s5.wait_for(lambda: tile(deck(s5), "power")["stateText"] == "Unavailable" and tile(deck(s5), "power")["disabled"], 3)
    assert deck(s5)["profile"] == ""


# The status cluster's items from the right edge of the bar (bar.md §6: battery, sound, Bluetooth,
# Wi-Fi; 24 px apart), and the section each opens.
STATUS = [(38, "power", {"row": "power", "item": "power"}), (62, "sound", {"row": "volume", "item": "volume"}),
          (86, "bluetooth", {"row": "tiles0", "item": "bluetooth"}), (110, "network", {"row": "tiles0", "item": "wifi"})]


@pytest.mark.parametrize("offset,section,pulse", STATUS, ids=[s[1] for s in STATUS])
def test_a_status_item_click_opens_its_section(s5: Nested, offset: int, section: str, pulse: dict) -> None:
    mons = s5.hyprctl("monitors", as_json=True)
    mon = next(m for m in mons if m["focused"])
    extent = (max(m["x"] + m["width"] for m in mons), max(m["y"] + m["height"] for m in mons))
    s5.vpointer("click", mon["x"] + mon["width"] - offset, mon["y"] + 15, *extent)
    s5.wait_for(lambda: (d := deck(s5)) is not None and d["pulse"] == pulse, 3)
    assert deck(s5)["view"] == "main"
    s5.vpointer("move", mon["x"] + mon["width"] // 3, mon["y"] + mon["height"] // 2, *extent)


def test_the_deck_opening_closes_spotlight(s5: Nested) -> None:
    s5.shortcut("spotlight")
    s5.wait_for(lambda: monitor(s5)["notch"] == "spotlight", 3)
    s5.shortcut("deck")
    s5.wait_for(lambda: monitor(s5)["deck"] and monitor(s5)["notch"] != "spotlight", 3)
    assert monitor(s5)["top"] == "deck" and monitor(s5)["keyboard"]


def test_super_c_closes_from_a_page(s5: Nested) -> None:
    open_deck(s5, {"page": "power"}, view="power")
    s5.shortcut("deck")
    s5.wait_for(lambda: not monitor(s5)["deck"], 3)
    s5.wait_for(lambda: deck(s5) is None, 3)
    assert monitor(s5)["deckPages"] == ["main"]


def test_shift_enter_opens_a_tiles_page(s5: Nested) -> None:
    open_deck(s5)
    keys(s5, "Down")
    s5env.chord(s5, "shift", "Return")
    s5.wait_for(lambda: deck(s5)["view"] == "network", 3)
    keys(s5, "Escape")
    s5.wait_for(lambda: deck(s5)["view"] == "main" and deck(s5)["ready"], 3)


def test_zz_shell_log_is_clean(s5: Nested) -> None:
    s5env.assert_clean_log(s5)
