"""The S5 e2e environment (surfaces/deck.md; .claude briefs s5.md: nothing reaches the laptop's
NetworkManager, BlueZ, PipeWire, UPower, tuned-ppd, backlight or DDC, and night light only through
the nested session's own hyprsunset).

Under APTUS_TEST the Network, Bt, Audio and Power services use file doubles: their "hardware" is a
JSON file under $APTUS_SYSFS that the test writes (the defaults below), the double changes, and the
test bin's fake tools change too. External programs come from $HOME/.aptus-test/bin (Apps._tool):
  - fakes that record their argv to $HOME/.aptus-test/calls.jsonl and answer from the same files:
    nmcli (device show, wifi list, the saved password, VPNs up/down, hidden connect, monitor),
    bluetoothctl (the agent dialogue of a pairing, services/js/bluetooth.js), pw-dump and wpctl
    (device profiles), ddcutil (one external display, aptus-test-ddc.json), busctl (whether the
    profiles daemon runs: the power file's `daemon`),
    nm-connection-editor, nmtui;
  - a recording wrapper around the real hyprctl that refuses any signature but the nested one.
Each S5 test module runs its own nested session with this bin in place before the shell starts.
"""
from __future__ import annotations

from collections.abc import Iterator
from pathlib import Path

import pytest

from nested import Nested

# The double files under $APTUS_SYSFS (FakeHardware's sysfs dir), by double.
FILES = {"network": "aptus-test-network.json", "bluetooth": "aptus-test-bluetooth.json",
         "audio": "aptus-test-audio.json", "battery": "aptus-test-battery.json",
         "power": "aptus-test-power.json", "ddc": "aptus-test-ddc.json"}
# The fake programs of the test bin (their bodies: FAKES) and the wrapped real one.
FAKE_NAMES = ("nmcli", "bluetoothctl", "pw-dump", "wpctl", "ddcutil", "busctl", "nm-connection-editor", "nmtui")
WRAPPED = ("hyprctl",)

# The files' default documents (services/js/{network,bluetooth,sound,power}.js describe them).
NETWORK = {
    "backend": True, "hasWifi": True, "wifiEnabled": True, "wifiHardwareEnabled": True,
    "connectivity": "full", "wired": False, "scanner": False,
    "networks": [
        {"ssid": "Home", "strength": 82, "security": "psk", "known": True, "connected": True, "state": "connected"},
        {"ssid": "Office", "strength": 61, "security": "sae", "known": True, "connected": False, "state": "disconnected"},
        {"ssid": "Cafe Lumen", "strength": 54, "security": "psk", "known": False, "connected": False, "state": "disconnected"},
        {"ssid": "Library", "strength": 40, "security": "open", "known": False, "connected": False, "state": "disconnected"},
        {"ssid": "Campus", "strength": 35, "security": "enterprise", "known": False, "connected": False, "state": "disconnected"},
        {"ssid": "Neighbour 5G", "strength": 18, "security": "psk", "known": False, "connected": False, "state": "disconnected"},
    ],
    "passwords": {"Cafe Lumen": "espresso42", "Home": "home-secret"},
    "outcomes": {},
    "connectMs": 600,
    "ip": "192.168.178.23/24", "rate": "866 Mbit/s",
    "vpns": [{"name": "Work VPN", "type": "vpn", "active": False},
             {"name": "wg-home", "type": "wireguard", "active": False}],
    "hidden": {"Attic": "attic-pass"},
}

BLUETOOTH = {
    "adapter": True, "enabled": True, "blocked": False, "discovering": False,
    "devices": [
        {"address": "AA:BB:CC:00:00:01", "name": "WH-1000XM4", "icon": "audio-headphones", "paired": True,
         "trusted": True, "connected": True, "battery": 70, "nearby": False, "pair": "none"},
        {"address": "AA:BB:CC:00:00:02", "name": "MX Keys", "icon": "input-keyboard", "paired": True,
         "trusted": True, "connected": False, "battery": -1, "nearby": False, "pair": "none"},
        {"address": "AA:BB:CC:00:00:03", "name": "Pixel 8", "icon": "phone", "paired": False,
         "trusted": False, "connected": False, "battery": -1, "nearby": True, "pair": "confirm", "passkey": "482913"},
        {"address": "AA:BB:CC:00:00:04", "name": "Old Speaker", "icon": "audio-card", "paired": False,
         "trusted": False, "connected": False, "battery": -1, "nearby": True, "pair": "pin", "pin": "0000"},
        {"address": "AA:BB:CC:00:00:05", "name": "Broken Mouse", "icon": "input-mouse", "paired": False,
         "trusted": False, "connected": False, "battery": -1, "nearby": True, "pair": "fail"},
    ],
}

AUDIO = {
    "ready": True, "defaultSink": 41, "defaultSource": 51,
    "sinks": [
        {"id": 41, "name": "alsa_output.pci-0000_00_1f.3.analog-stereo", "description": "Speakers",
         "properties": {"media.class": "Audio/Sink", "device.id": "31", "device.bus": "pci",
                        "device.form-factor": "internal"}, "volume": 0.45, "muted": False},
        {"id": 42, "name": "alsa_output.pci-0000_00_1f.3.hdmi-stereo", "description": "HDMI / DisplayPort",
         "properties": {"media.class": "Audio/Sink", "device.id": "31", "device.bus": "pci"}, "volume": 1.0, "muted": False},
        {"id": 43, "name": "bluez_output.AA_BB_CC_00_00_01.1", "description": "WH-1000XM4",
         "properties": {"media.class": "Audio/Sink", "device.id": "33", "device.bus": "bluetooth",
                        "device.form-factor": "headphone"}, "volume": 0.6, "muted": False},
    ],
    "sources": [
        {"id": 51, "name": "alsa_input.pci-0000_00_1f.3.analog-stereo", "description": "Internal microphone",
         "properties": {"media.class": "Audio/Source", "device.id": "31", "device.bus": "pci"}, "volume": 0.7, "muted": False},
    ],
    "streams": [
        {"id": 61, "app": "Firefox", "icon": "firefox", "volume": 0.8, "muted": False, "input": False, "playing": True},
        {"id": 62, "app": "Spotify", "icon": "spotify", "volume": 0.5, "muted": False, "input": False, "playing": True},
        {"id": 63, "app": "Paused player", "icon": "", "volume": 1.0, "muted": False, "input": False, "playing": False},
    ],
    "profiles": {"33": [{"index": 1, "name": "a2dp-sink", "description": "High fidelity playback (A2DP)", "available": True},
                        {"index": 2, "name": "headset-head-unit", "description": "Headset (HSP/HFP)", "available": True}]},
    "profile": {"33": 1},
}

BATTERY = {"present": True, "percentage": 64, "charging": False, "onBattery": True,
           "timeToEmpty": 11400, "timeToFull": 0, "energyRate": 8.4, "health": 93, "cycleCount": 112,
           "state": "discharging"}

POWER = {"daemon": True, "profile": "balanced", "performance": True}

DDC = {"displays": [{"bus": 7, "connector": "DP-1", "model": "DEL:DELL U2723QE", "brightness": 60, "max": 100}]}
DEFAULTS = {"network": NETWORK, "bluetooth": BLUETOOTH, "audio": AUDIO, "battery": BATTERY, "power": POWER,
            "ddc": DDC}


def build(home: Path, sysfs: Path) -> Path:
    """The test bin of `home` (fakes and the hyprctl wrapper) and the default double files in
    `sysfs`; call before Nested.start. Returns the bin directory."""
    raise NotImplementedError


def write(n: Nested, name: str, doc: dict) -> None:
    """Replace a double's file (FILES key) with `doc` (atomically: the shell watches it)."""
    raise NotImplementedError


def read(n: Nested, name: str) -> dict:
    """A double's file now (the shell writes its changes back)."""
    raise NotImplementedError


def reset(n: Nested) -> None:
    """Every double file back to its default document, the call log emptied."""
    raise NotImplementedError


def calls(n: Nested, name: str | None = None) -> list[list[str]]:
    """The recorded calls of the test bin (argv, the program's name first), oldest first."""
    raise NotImplementedError


def deck(n: Nested, monitor: str | None = None) -> dict | None:
    """The DeckState entry of a monitor (the active one when None), or None."""
    raise NotImplementedError


def service(n: Nested, name: str) -> dict:
    """A service summary of `shell state` (network, bt, audio, power, nightlight, ddc)."""
    raise NotImplementedError


@pytest.fixture(scope="module")
def s5(tmp_path_factory: pytest.TempPathFactory) -> Iterator[Nested]:
    """A nested session of its own with the S5 test bin and double files in place before the
    shell starts, and hyprsunset running inside it (night light acts on the nested output only)."""
    raise NotImplementedError
