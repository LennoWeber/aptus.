"""S5 acceptance, the Deck's pages (surfaces/deck.md §8, §11) in a nested session of its own with
the S5 doubles and fakes (s5env): Wi-Fi (scan while shown, a wrong then the right password, the
current network's details, share and forget, a hidden network, an enterprise network, VPNs, the
radio), Bluetooth (discovery while shown, a passkey confirm, a PIN, a failure, cancel, connect and
disconnect), Sound (outputs, streams, profiles), Display (DDC, night light through the nested
hyprsunset) and Power (profile, idle steppers, lid). Nothing here reaches the laptop's hardware."""
from __future__ import annotations

import json
import shutil
import time
from collections.abc import Iterator

import pytest

import s5env
from nested import Nested
from s5env import (calls, close_deck, deck, focus_page_row, keys, monitor, open_deck, page, read, s5,  # noqa: F401
                   service, type_text, write)


@pytest.fixture(autouse=True)
def fresh(s5: Nested) -> Iterator[None]:
    close_deck(s5)
    s5env.reset(s5)
    time.sleep(0.4)
    yield
    close_deck(s5)


def rows(p: dict, section: str) -> list[str]:
    return next((s["rows"] for s in p["rows"] if s["id"] == section), [])


def network(n: Nested, ssid: str) -> dict:
    return next(x for x in read(n, "network")["networks"] if x["ssid"] == ssid)


def device(n: Nested, address: str) -> dict:
    return next(x for x in read(n, "bluetooth")["devices"] if x["address"] == address)


# ── Wi-Fi ──────────────────────────────────────────────────────────────────────────────────────

def test_wifi_lists_and_scans_only_while_shown(s5: Nested) -> None:
    open_deck(s5, {"page": "network"}, view="network")
    p = s5.wait_for(lambda: (x := page(s5)) and rows(x, "current") and x, 3)
    assert rows(p, "current") == ["wifi:Home"]
    assert rows(p, "known") == ["wifi:Office"]
    assert rows(p, "other") == ["wifi:Cafe Lumen", "wifi:Library", "wifi:Campus", "wifi:Neighbour 5G"]
    assert rows(p, "more") == ["hidden"] and p["vpns"] == ["vpn:Work VPN", "vpn:wg-home"]
    s5.wait_for(lambda: read(s5, "network")["scanner"] is True, 3)
    keys(s5, "Escape")
    s5.wait_for(lambda: read(s5, "network")["scanner"] is False, 3)


def test_wifi_a_wrong_then_the_right_password(s5: Nested) -> None:
    open_deck(s5, {"page": "network"}, view="network")
    focus_page_row(s5, "wifi:Cafe Lumen")
    keys(s5, "Return")
    s5.wait_for(lambda: page(s5)["expanded"] == "wifi:Cafe Lumen" and page(s5)["mode"] == "password", 3)
    time.sleep(0.2)
    type_text(s5, "wrong-one")
    keys(s5, "Return")
    s5.wait_for(lambda: (a := page(s5)["attempt"]) and a["phase"] == "connecting", 3)
    s5.wait_for(lambda: (a := page(s5)["attempt"]) and a["phase"] == "failed" and a["error"] == "Wrong password", 5)
    assert page(s5)["mode"] == "password", "the field stays after a failure"
    assert not network(s5, "Cafe Lumen")["connected"]
    for _ in range(len("wrong-one")):                         # the field keeps its text and the keyboard
        keys(s5, "BackSpace", pause=0.02)
    type_text(s5, "espresso42")
    keys(s5, "Return")
    s5.wait_for(lambda: network(s5, "Cafe Lumen")["connected"], 5)
    s5.wait_for(lambda: page(s5)["expanded"] == "" and rows(page(s5), "current") == ["wifi:Cafe Lumen"], 3)
    log = (s5.home / "aptus-shell.log").read_text(errors="replace")
    assert "espresso42" not in log and "wrong-one" not in log, "no password in the log"
    assert "espresso42" not in json.dumps(s5.state()), "no password in shell state"


def test_wifi_esc_collapses_the_password_row_before_it_pops(s5: Nested) -> None:
    open_deck(s5, {"page": "network"}, view="network")
    focus_page_row(s5, "wifi:Neighbour 5G")
    keys(s5, "Return")
    s5.wait_for(lambda: page(s5)["mode"] == "password", 3)
    keys(s5, "Escape")
    s5.wait_for(lambda: page(s5)["expanded"] == "", 3)
    assert deck(s5)["view"] == "network"
    keys(s5, "Escape")
    s5.wait_for(lambda: deck(s5)["view"] == "main", 3)


def test_wifi_details_share_and_forget(s5: Nested) -> None:
    open_deck(s5, {"page": "network"}, view="network")
    focus_page_row(s5, "wifi:Home")
    keys(s5, "Return")
    s5.wait_for(lambda: page(s5)["mode"] == "details", 3)
    s5.wait_for(lambda: any("device" in c and "show" in c for c in calls(s5, "nmcli")), 3)
    keys(s5, "Right", "Return")                               # Share
    s5.wait_for(lambda: page(s5)["mode"] == "share", 3)
    s5.wait_for(lambda: any(c[1:5] == ["-s", "--escape", "no", "-g"] for c in calls(s5, "nmcli")), 3)
    time.sleep(0.3)
    assert "home:secret" not in (s5.home / "aptus-shell.log").read_text(errors="replace"), "no secret in the log"
    assert "home:secret" not in json.dumps(s5.state()), "no secret in shell state"
    keys(s5, "Return")                                        # Done
    s5.wait_for(lambda: page(s5)["expanded"] == "", 3)
    keys(s5, "Return")
    s5.wait_for(lambda: page(s5)["mode"] == "details", 3)
    keys(s5, "Right", "Right", "Right", "Return")             # Forget asks once …
    time.sleep(0.3)
    assert network(s5, "Home")["known"] is True
    keys(s5, "Return")                                        # … and forgets on the second press
    s5.wait_for(lambda: network(s5, "Home")["known"] is False, 3)


def test_wifi_disconnect_from_the_details(s5: Nested) -> None:
    open_deck(s5, {"page": "network"}, view="network")
    focus_page_row(s5, "wifi:Home")
    keys(s5, "Return")
    s5.wait_for(lambda: page(s5)["mode"] == "details", 3)
    keys(s5, "Right", "Right", "Return")
    s5.wait_for(lambda: not network(s5, "Home")["connected"], 3)


def test_wifi_a_known_network_connects_without_a_password(s5: Nested) -> None:
    open_deck(s5, {"page": "network"}, view="network")
    focus_page_row(s5, "wifi:Office")
    keys(s5, "Return")
    s5.wait_for(lambda: network(s5, "Office")["connected"], 5)
    assert page(s5)["expanded"] == ""


def test_wifi_a_hidden_network(s5: Nested) -> None:
    open_deck(s5, {"page": "network"}, view="network")
    focus_page_row(s5, "hidden")
    keys(s5, "Return")
    s5.wait_for(lambda: page(s5)["mode"] == "hidden", 3)
    time.sleep(0.2)
    type_text(s5, "Attic")
    keys(s5, "Return")                                        # to the password field
    type_text(s5, "attic-pass")
    keys(s5, "Return")
    s5.wait_for(lambda: any(n["ssid"] == "Attic" and n["connected"] for n in read(s5, "network")["networks"]), 6)
    sent = (s5.home / ".aptus-test" / "nmcli-stdin.log").read_text()
    assert "attic-pass" in sent, "the password goes through stdin"
    assert not any("attic-pass" in a for c in calls(s5, "nmcli") for a in c), "never in argv"


def test_wifi_an_enterprise_network_opens_the_network_settings(s5: Nested) -> None:
    open_deck(s5, {"page": "network"}, view="network")
    focus_page_row(s5, "wifi:Campus")
    keys(s5, "Return")
    s5.wait_for(lambda: page(s5)["mode"] == "enterprise", 3)
    keys(s5, "Return")
    s5.wait_for(lambda: calls(s5, "nm-connection-editor"), 3)


def test_wifi_vpn_switches(s5: Nested) -> None:
    open_deck(s5, {"page": "network"}, view="network")
    focus_page_row(s5, "vpn:Work VPN")
    keys(s5, "space")
    s5.wait_for(lambda: read(s5, "network")["vpns"][0]["active"] is True, 3)
    s5.wait_for(lambda: next(v for v in service(s5, "network")["vpns"] if v["name"] == "Work VPN")["active"], 3)
    keys(s5, "space")
    s5.wait_for(lambda: read(s5, "network")["vpns"][0]["active"] is False, 3)


def test_wifi_the_radio_switch(s5: Nested) -> None:
    open_deck(s5, {"page": "network"}, view="network")
    focus_page_row(s5, "switch")
    keys(s5, "space")
    s5.wait_for(lambda: read(s5, "network")["wifiEnabled"] is False, 3)
    s5.wait_for(lambda: page(s5)["rows"] == [], 3)
    keys(s5, "space")
    s5.wait_for(lambda: read(s5, "network")["wifiEnabled"] is True, 3)


def test_wifi_rfkill_disables_the_page_switch(s5: Nested) -> None:
    doc = s5env.copy.deepcopy(s5env.NETWORK)
    doc.update(wifiHardwareEnabled=False, wifiEnabled=False)
    write(s5, "network", doc)
    open_deck(s5, {"page": "network"}, view="network")
    focus_page_row(s5, "switch")
    keys(s5, "space")
    time.sleep(0.4)
    assert read(s5, "network")["wifiEnabled"] is False


# ── Bluetooth ──────────────────────────────────────────────────────────────────────────────────

def test_bluetooth_discovers_only_while_shown(s5: Nested) -> None:
    open_deck(s5, {"page": "bluetooth"}, view="bluetooth")
    s5.wait_for(lambda: read(s5, "bluetooth")["discovering"] is True, 3)
    p = s5.wait_for(lambda: (x := page(s5)) and rows(x, "nearby") and x, 3)
    assert rows(p, "connected") == ["bt:AA:BB:CC:00:00:01"]
    assert rows(p, "paired") == ["bt:AA:BB:CC:00:00:02"]
    assert rows(p, "nearby") == ["bt:AA:BB:CC:00:00:05", "bt:AA:BB:CC:00:00:04", "bt:AA:BB:CC:00:00:03"], "by name"
    keys(s5, "Escape")
    s5.wait_for(lambda: read(s5, "bluetooth")["discovering"] is False, 3)


def test_bluetooth_a_passkey_confirm(s5: Nested) -> None:
    open_deck(s5, {"page": "bluetooth"}, view="bluetooth")
    s5.wait_for(lambda: rows(page(s5), "nearby"), 3)
    focus_page_row(s5, "bt:AA:BB:CC:00:00:03")
    keys(s5, "Return")
    s5.wait_for(lambda: (p := page(s5)["pairing"]) and p["phase"] == "confirm" and p["passkey"] == "482913", 5)
    keys(s5, "Return")                                        # Confirm
    s5.wait_for(lambda: device(s5, "AA:BB:CC:00:00:03")["paired"], 5)
    sent = (s5.home / ".aptus-test" / "bluetoothctl-stdin.log").read_text().splitlines()
    assert json.dumps("yes") in sent


def test_bluetooth_a_pin(s5: Nested) -> None:
    open_deck(s5, {"page": "bluetooth"}, view="bluetooth")
    s5.wait_for(lambda: rows(page(s5), "nearby"), 3)
    focus_page_row(s5, "bt:AA:BB:CC:00:00:04")
    keys(s5, "Return")
    s5.wait_for(lambda: (p := page(s5)["pairing"]) and p["phase"] == "pin", 5)
    time.sleep(0.2)
    type_text(s5, "0000")
    keys(s5, "Return")
    s5.wait_for(lambda: device(s5, "AA:BB:CC:00:00:04")["paired"], 5)


def test_bluetooth_a_failure_says_why_and_esc_clears_it(s5: Nested) -> None:
    open_deck(s5, {"page": "bluetooth"}, view="bluetooth")
    s5.wait_for(lambda: rows(page(s5), "nearby"), 3)
    focus_page_row(s5, "bt:AA:BB:CC:00:00:05")
    keys(s5, "Return")
    s5.wait_for(lambda: (p := page(s5)["pairing"]) and p["phase"] == "failed" and p["error"] == "Pairing failed", 5)
    keys(s5, "Escape")
    s5.wait_for(lambda: page(s5)["pairing"] is None, 3)
    assert deck(s5)["view"] == "bluetooth"


def test_bluetooth_a_faked_success_line_trusts_nothing(s5: Nested) -> None:
    """Security review: "Pairing successful" printed while BlueZ never reports the device paired
    (a device name with a newline) neither trusts nor connects it."""
    doc = read(s5, "bluetooth")
    next(d for d in doc["devices"] if d["address"] == "AA:BB:CC:00:00:05")["pair"] = "spoof"
    s5env.write(s5, "bluetooth", doc)
    log = s5.home / ".aptus-test" / "bluetoothctl-stdin.log"
    before = len(log.read_text().splitlines()) if log.exists() else 0
    open_deck(s5, {"page": "bluetooth"}, view="bluetooth")
    s5.wait_for(lambda: rows(page(s5), "nearby"), 3)
    focus_page_row(s5, "bt:AA:BB:CC:00:00:05")
    keys(s5, "Return")
    s5.wait_for(lambda: (p := page(s5)["pairing"]) and p["phase"] == "done", 5)
    time.sleep(1.5)
    sent = [json.loads(x) for x in log.read_text().splitlines()[before:]]
    assert not any(x.startswith("trust ") for x in sent), sent
    assert not device(s5, "AA:BB:CC:00:00:05")["connected"]
    assert not [c for c in calls(s5, "bluetoothctl") if "connect" in c]


def test_bluetooth_esc_cancels_a_pairing_before_it_pops(s5: Nested) -> None:
    open_deck(s5, {"page": "bluetooth"}, view="bluetooth")
    s5.wait_for(lambda: rows(page(s5), "nearby"), 3)
    focus_page_row(s5, "bt:AA:BB:CC:00:00:03")
    keys(s5, "Return")
    s5.wait_for(lambda: (p := page(s5)["pairing"]) and p["phase"] == "confirm", 5)
    keys(s5, "Escape")
    s5.wait_for(lambda: (p := page(s5)["pairing"]) is None or p["phase"] == "failed", 3)
    assert deck(s5)["view"] == "bluetooth" and not device(s5, "AA:BB:CC:00:00:03")["paired"]


def test_bluetooth_connect_and_disconnect(s5: Nested) -> None:
    open_deck(s5, {"page": "bluetooth"}, view="bluetooth")
    focus_page_row(s5, "bt:AA:BB:CC:00:00:02")
    keys(s5, "Return")
    s5.wait_for(lambda: device(s5, "AA:BB:CC:00:00:02")["connected"], 3)
    focus_page_row(s5, "bt:AA:BB:CC:00:00:01")
    keys(s5, "Return")
    s5.wait_for(lambda: not device(s5, "AA:BB:CC:00:00:01")["connected"], 3)


def test_bluetooth_the_adapter_switch_and_no_adapter(s5: Nested) -> None:
    open_deck(s5, {"page": "bluetooth"}, view="bluetooth")
    focus_page_row(s5, "switch")
    keys(s5, "space")
    s5.wait_for(lambda: read(s5, "bluetooth")["enabled"] is False, 3)
    keys(s5, "space")
    s5.wait_for(lambda: read(s5, "bluetooth")["enabled"] is True, 3)
    close_deck(s5)
    doc = s5env.copy.deepcopy(s5env.BLUETOOTH)
    doc["adapter"] = False
    write(s5, "bluetooth", doc)
    s5.wait_for(lambda: service(s5, "bt")["available"] is False, 3)
    d = open_deck(s5, {"page": "bluetooth"})                  # no adapter: no page, the main view
    assert d["view"] == "main"


# ── Sound ──────────────────────────────────────────────────────────────────────────────────────

def test_sound_outputs_streams_and_a_device_choice(s5: Nested) -> None:
    open_deck(s5, {"page": "sound"}, view="sound")
    p = page(s5)
    assert p["outputs"] == ["sink:41", "sink:42", "sink:43"] and p["inputs"] == ["source:51"]
    assert p["apps"] == ["stream:61", "stream:62"], "only playing streams"
    focus_page_row(s5, "sink:43")
    keys(s5, "Return")
    s5.wait_for(lambda: read(s5, "audio")["defaultSink"] == 43, 3)
    focus_page_row(s5, "stream:62")
    keys(s5, "Left")
    s5.wait_for(lambda: abs(next(x for x in read(s5, "audio")["streams"] if x["id"] == 62)["volume"] - 0.45) < 0.01, 3)
    keys(s5, "space")
    s5.wait_for(lambda: next(x for x in read(s5, "audio")["streams"] if x["id"] == 62)["muted"] is True, 3)


def test_sound_a_section_scrolls_to_the_inputs(s5: Nested) -> None:
    open_deck(s5, {"page": "sound", "startAt": "inputs"}, view="sound")
    assert page(s5)["startAt"] == "inputs"


# ── Display ────────────────────────────────────────────────────────────────────────────────────

def test_display_ddc_and_night_light(s5: Nested) -> None:
    open_deck(s5, {"page": "display"}, view="display")
    s5.wait_for(lambda: page(s5)["externals"] == ["ddc:7"], 5)
    focus_page_row(s5, "ddc:7")
    keys(s5, "Right")
    s5.wait_for(lambda: read(s5, "ddc")["displays"][0]["brightness"] == 65, 3)
    if shutil.which("hyprsunset") is None:
        pytest.skip("hyprsunset is not installed")
    s5.wait_for(lambda: service(s5, "nightlight")["available"], 5)   # a regression fails, never skips
    focus_page_row(s5, "nightlight")
    keys(s5, "space")
    s5.wait_for(lambda: service(s5, "nightlight")["active"], 3)
    sent = [c for c in calls(s5, "hyprctl") if "hyprsunset" in c]
    assert any(c[-2] == "temperature" for c in sent)
    assert all(c[c.index("-i") + 1] == s5.signature for c in sent), "only the nested instance"
    keys(s5, "space")
    s5.wait_for(lambda: not service(s5, "nightlight")["active"], 3)
    s5.wait_for(lambda: [c for c in calls(s5, "hyprctl") if "hyprsunset" in c][-1][-1] == "identity", 3)
    focus_page_row(s5, "schedule")
    keys(s5, "Left")                                          # Off → Custom: the time fields
    s5.wait_for(lambda: service(s5, "nightlight")["schedule"] == "custom" and page(s5)["nightLight"]["schedule"] == "custom", 3)
    focus_page_row(s5, "from")
    keys(s5, "Return")                                        # into the field
    for _ in range(6):
        keys(s5, "BackSpace", pause=0.02)
    type_text(s5, "21:30")
    keys(s5, "Return")
    s5.wait_for(lambda: s5.paths.settings.exists() and json.loads(s5.paths.settings.read_text()).get("nightLight.from") == "21:30", 3)
    keys(s5, "Escape")                                        # the field: back to the page …
    keys(s5, "Escape")                                        # … which pops
    s5.wait_for(lambda: deck(s5)["view"] == "main", 3)


def test_display_with_no_ddc_display_shows_no_externals(s5: Nested) -> None:
    write(s5, "ddc", {"displays": []})
    open_deck(s5, {"page": "display"}, view="display")
    s5.wait_for(lambda: not page(s5)["detecting"], 5)
    assert page(s5)["externals"] == []


def test_display_without_ddcutil_shows_no_externals(s5: Nested) -> None:
    fake = s5.home / ".aptus-test" / "bin" / "ddcutil"
    fake.rename(fake.with_name("ddcutil.away"))
    try:
        open_deck(s5, {"page": "display"}, view="display")
        s5.wait_for(lambda: not page(s5)["detecting"], 5)
        assert page(s5)["externals"] == []
        s5.wait_for(lambda: "ddcutil is not installed" in (s5.home / "aptus-shell.log").read_text(errors="replace"), 3)
    finally:
        fake.with_name("ddcutil.away").rename(fake)


# ── Power ──────────────────────────────────────────────────────────────────────────────────────

def test_power_profile_steppers_and_lid(s5: Nested) -> None:
    open_deck(s5, {"page": "power"}, view="power")
    p = page(s5)
    assert p["profiles"] == ["power-saver", "balanced", "performance"] and p["profile"] == "balanced"
    assert any("Cycle" in json.dumps(r) or "112" in json.dumps(r) for r in p["battery"]), p["battery"]
    focus_page_row(s5, "profile")
    keys(s5, "Left")
    s5.wait_for(lambda: read(s5, "power")["profile"] == "power-saver", 3)
    before = next(x for x in page(s5)["steppers"] if x["key"] == "idle.lockAfter")["minutes"]
    focus_page_row(s5, "idle.lockAfter")
    keys(s5, "Right")
    s5.wait_for(lambda: next(x for x in page(s5)["steppers"] if x["key"] == "idle.lockAfter")["minutes"] > before, 3)
    focus_page_row(s5, "lid")
    lid = page(s5)["lid"]
    keys(s5, "Right")
    s5.wait_for(lambda: page(s5)["lid"] != lid, 3)


def test_power_without_the_daemon_has_no_profile_choice(s5: Nested) -> None:
    write(s5, "power", dict(s5env.POWER, daemon=False))
    open_deck(s5, {"page": "power"}, view="power")
    s5.wait_for(lambda: page(s5)["profiles"] == [], 3)


def test_zz_shell_log_is_clean(s5: Nested) -> None:
    s5env.assert_clean_log(s5)
