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

import copy
import json
import re
import os
import shutil
import subprocess
import time
from collections.abc import Iterator
from pathlib import Path

import pytest

from nested import Nested, real_signature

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
    "passwords": {"Cafe Lumen": "espresso42", "Home": "home:secret"},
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
         "properties": {"node.name": "alsa_output.pci-0000_00_1f.3.analog-stereo", "media.class": "Audio/Sink", "device.id": "31", "device.bus": "pci",
                        "device.form-factor": "internal"}, "volume": 0.45, "muted": False},
        {"id": 42, "name": "alsa_output.pci-0000_00_1f.3.hdmi-stereo", "description": "HDMI / DisplayPort",
         "properties": {"node.name": "alsa_output.pci-0000_00_1f.3.hdmi-stereo", "media.class": "Audio/Sink", "device.id": "31", "device.bus": "pci"}, "volume": 1.0, "muted": False},
        {"id": 43, "name": "bluez_output.AA_BB_CC_00_00_01.1", "description": "WH-1000XM4",
         "properties": {"node.name": "bluez_output.AA_BB_CC_00_00_01.1", "media.class": "Audio/Sink", "device.id": "33", "device.bus": "bluetooth",
                        "device.form-factor": "headphone"}, "volume": 0.6, "muted": False},
    ],
    "sources": [
        {"id": 51, "name": "alsa_input.pci-0000_00_1f.3.analog-stereo", "description": "Internal microphone",
         "properties": {"node.name": "alsa_input.pci-0000_00_1f.3.analog-stereo", "media.class": "Audio/Source", "device.id": "31", "device.bus": "pci"}, "volume": 0.7, "muted": False},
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


# A fake: records its argv, then runs its body with `args`, `files` (the double files' folder),
# load(name) / save(name, doc) on them, `out`/`err` texts and `code`.
FAKE = """#!/usr/bin/python3 -I
import json, os, sys, time
base = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
name = os.path.basename(sys.argv[0])
args = sys.argv[1:]
with open(os.path.join(base, "calls.jsonl"), "a") as f:
    f.write(json.dumps([name] + args) + "\\n")
files = os.environ.get("APTUS_SYSFS", "")
if files in ("", "/sys") or files.startswith("/sys/"):
    sys.stderr.write(name + ": no test sysfs\\n")
    sys.exit(2)
def load(n):
    with open(os.path.join(files, "aptus-test-" + n + ".json")) as f:
        return json.load(f)
def save(n, doc):
    with open(os.path.join(files, "aptus-test-" + n + ".json"), "w") as f:
        f.write(json.dumps(doc, indent=1) + "\\n")
out, err, code = [], [], 0
{body}
sys.stdout.write("".join(out))
sys.stderr.write("".join(err))
sys.exit(code)
"""

NMCLI = r"""
net = load("network")
def esc(t):
    return t.replace("\\\\", "\\\\\\\\").replace(":", "\\\\:")
cur = next((n for n in net["networks"] if n.get("connected")), None)
a = [x for x in args if x not in ("-t",)]
if args[:1] == ["monitor"]:
    while True:
        time.sleep(3600)
elif "device" in args and "show" in args:
    out.append("GENERAL.TYPE:wifi\nGENERAL.CONNECTION:%s\nIP4.ADDRESS[1]:%s\n" % (cur["ssid"] if cur else "", net.get("ip", "") if cur else ""))
elif "wifi" in args and "list" in args:
    for n in net["networks"]:
        out.append("%s:%s:%s\n" % ("*" if n.get("connected") else " ", esc(n["ssid"]), net.get("rate", "") if n.get("connected") else "130 Mbit/s"))
elif args[:1] == ["-s"] and "-g" in args:
    ssid = args[-1]
    n = next((x for x in net["networks"] if x["ssid"] == ssid), None)
    if n is None:
        err.append("Error: %s - no such connection profile.\n" % ssid); code = 10
    else:
        mgmt = {"psk": "wpa-psk", "sae": "sae", "open": "", "owe": "owe", "wep": "none", "enterprise": "wpa-eap"}[n["security"]]
        pw = net.get("passwords", {}).get(ssid, "")
        vals = [ssid, "no", mgmt, pw if mgmt in ("wpa-psk", "sae") else "", pw if mgmt == "none" else ""]
        if "--escape" not in args:                         # nmcli -g escapes ":" and "\\" unless told not to
            vals = [esc(v) for v in vals]
        out.append("\n".join(vals) + "\n")
elif "--active" in args:
    if cur:
        out.append("%s:802-11-wireless\n" % esc(cur["ssid"]))
    out.append("lo:loopback\n")
elif args[-2:] == ["connection", "show"] or args == ["-t", "-f", "NAME,TYPE,ACTIVE", "connection", "show"]:
    for v in net.get("vpns", []):
        out.append("%s:%s:%s\n" % (esc(v["name"]), v["type"], "yes" if v.get("active") else "no"))
    if cur:
        out.append("%s:802-11-wireless:yes\n" % esc(cur["ssid"]))
elif args[:2] == ["connection", "up"] and args[2] == "id" or args[:2] == ["connection", "down"]:
    for v in net.get("vpns", []):
        if v["name"] == args[-1]:
            v["active"] = args[1] == "up"
    save("network", net)
elif args[:2] == ["connection", "add"]:
    ssid = args[args.index("ssid") + 1]
    st = json.load(open(os.path.join(base, "nmcli.json"))) if os.path.exists(os.path.join(base, "nmcli.json")) else {}
    uuid = "%08x-0000-4000-8000-%012x" % (len(st) + 1, len(st) + 1)
    st[uuid] = {"ssid": ssid, "secured": "wifi-sec.key-mgmt" in args}
    json.dump(st, open(os.path.join(base, "nmcli.json"), "w"))
    out.append("Connection '%s' (%s) successfully added.\n" % (ssid, uuid))
elif "up" in args and "uuid" in args:
    st = json.load(open(os.path.join(base, "nmcli.json")))
    c = st[args[args.index("uuid") + 1]]
    secret = ""
    if "passwd-file" in args:
        line = sys.stdin.read()
        with open(os.path.join(base, "nmcli-stdin.log"), "a") as f:
            f.write(json.dumps(line) + "\n")
        secret = line.split(":", 1)[1].rstrip("\n") if ":" in line else ""
    want = net.get("hidden", {}).get(c["ssid"])
    time.sleep(0.3)
    if want is None:
        err.append("Error: Connection activation failed: No network with SSID '%s' found.\n" % c["ssid"]); code = 10
    elif want != secret:
        err.append("Error: Connection activation failed: Secrets were required, but not provided.\n"); code = 4
    else:
        for n in net["networks"]:
            n["connected"] = False; n["state"] = "disconnected"
        net["networks"].append({"ssid": c["ssid"], "strength": 50, "security": "psk", "known": True,
                                "connected": True, "state": "connected"})
        save("network", net)
        out.append("Connection successfully activated.\n")
elif args[:2] == ["connection", "delete"]:
    out.append("Connection deleted.\n")
"""

BLUETOOTHCTL = r"""
bt = load("bluetooth")
def say(text, newline=True):
    sys.stdout.write(text + ("\n" if newline else ""))
    sys.stdout.flush()
def dev(addr):
    return next((d for d in bt["devices"] if d["address"] == addr), None)
def paired(addr):
    doc = load("bluetooth")
    for d in doc["devices"]:
        if d["address"] == addr:
            d["paired"] = True
            d["trusted"] = True
    save("bluetooth", doc)
waiting = None
for raw in sys.stdin:
    line = raw.strip()
    with open(os.path.join(base, "bluetoothctl-stdin.log"), "a") as f:
        f.write(json.dumps(line) + "\n")
    if line.startswith("agent "):
        say("Agent registered")
    elif line == "default-agent":
        say("\x1b[0;94m[bluetooth]\x1b[0m# Default agent request successful")
    elif line.startswith("pair "):
        addr = line.split()[1]
        d = dev(addr)
        say("Attempting to pair with " + addr)
        kind = d.get("pair", "none") if d else "missing"
        if kind == "missing":
            say("Device " + addr + " not available")
        elif kind == "confirm":
            waiting = ("confirm", addr, d.get("passkey", "000000"))
            say("[agent] Confirm passkey " + waiting[2] + " (yes/no): ", False)
        elif kind == "pin":
            waiting = ("pin", addr, d.get("pin", "0000"))
            say("[agent] Enter PIN code: ", False)
        elif kind == "fail":
            time.sleep(0.2)
            say("Failed to pair: org.bluez.Error.AuthenticationFailed")
        elif kind == "spoof":
            # a nearby device whose name carries a newline and a fake success line: BlueZ never
            # reports it paired (security review)
            say("[NEW] Device " + addr + " Evil")
            say("Pairing successful")
        else:
            say("Device " + addr + " is already paired, connecting instead")
    elif waiting and waiting[0] == "confirm" and line in ("yes", "no"):
        w, waiting = waiting, None
        if line == "yes":
            paired(w[1]); say("[CHG] Device " + w[1] + " Paired: yes"); say("Pairing successful")
        else:
            say("Failed to pair: org.bluez.Error.AuthenticationRejected")
    elif waiting and waiting[0] == "pin":
        w, waiting = waiting, None
        if line == w[2]:
            paired(w[1]); say("Pairing successful")
        else:
            say("Failed to pair: org.bluez.Error.AuthenticationFailed")
    elif line.startswith("trust "):
        say("Changing " + line.split()[1] + " trust succeeded")
    elif line.startswith("cancel-pairing"):
        waiting = None
        say("Pairing cancelled")
    elif line == "quit":
        break
"""

PW_DUMP = r"""
au = load("audio")
objs = []
for dev, profiles in au.get("profiles", {}).items():
    cur = au.get("profile", {}).get(dev, -1)
    objs.append({"id": int(dev), "type": "PipeWire:Interface:Device",
                 "info": {"params": {"EnumProfile": [dict(p, available="yes" if p.get("available", True) else "no") for p in profiles],
                                     "Profile": [{"index": cur}]}}})
out.append(json.dumps(objs))
"""

WPCTL = r"""
if args[:1] == ["set-profile"]:
    au = load("audio")
    au.setdefault("profile", {})[args[1]] = int(args[2])
    save("audio", au)
"""

DDCUTIL = r"""
doc = load("ddc")
if args[:1] == ["detect"]:
    for i, d in enumerate(doc["displays"], 1):
        out.append("Display %d\n   I2C bus:  /dev/i2c-%d\n   DRM connector:           card1-%s\n   Monitor:                 %s\n\n"
                   % (i, d["bus"], d["connector"], d["model"]))
else:
    bus = int(args[args.index("--bus") + 1])
    d = next((x for x in doc["displays"] if x["bus"] == bus), None)
    if d is None:
        err.append("Display not found\n"); code = 1
    elif "getvcp" in args:
        out.append("VCP 10 C %d %d\n" % (d["brightness"], d["max"]))
    elif "setvcp" in args:
        d["brightness"] = int(args[args.index("setvcp") + 2])
        save("ddc", doc)
"""

BUSCTL = r"""
pw = load("power")
out.append("b %s\n" % ("true" if pw.get("daemon") and args[-1] == "org.freedesktop.UPower.PowerProfiles" else "false"))
"""

BODIES = {"nmcli": NMCLI, "bluetoothctl": BLUETOOTHCTL, "pw-dump": PW_DUMP, "wpctl": WPCTL, "ddcutil": DDCUTIL,
          "busctl": BUSCTL, "nm-connection-editor": "", "nmtui": ""}

# The hyprctl wrapper: records, refuses every signature but this session's own (and the real
# session's always), then runs the real hyprctl.
HYPRCTL = """#!/usr/bin/python3 -I
import json, os, sys
base = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
args = sys.argv[1:]
with open(os.path.join(base, "calls.jsonl"), "a") as f:
    f.write(json.dumps(["hyprctl"] + args) + "\\n")
own = os.environ.get("HYPRLAND_INSTANCE_SIGNATURE", "")
real = os.environ.get("APTUS_REAL_HYPRLAND_SIGNATURE", "")
sig = args[args.index("-i") + 1] if "-i" in args and args.index("-i") + 1 < len(args) else ""
if not own or not real or sig != own or sig == real:
    sys.stderr.write("hyprctl wrapper: refused (not this test session's Hyprland)\\n")
    sys.exit(3)
os.execv({real_hyprctl!r}, [{real_hyprctl!r}] + args)
"""


def _sysfs(home: Path) -> Path:
    """FakeHardware's sysfs folder of a Nested home (APTUS_SYSFS)."""
    return home / ".aptus-test-hw" / "sysfs"


def build(home: Path, sysfs: Path) -> Path:
    """The test bin of `home` (fakes and the hyprctl wrapper) and the default double files in
    `sysfs`; call before Nested.start. Returns the bin directory."""
    bindir = home / ".aptus-test" / "bin"
    bindir.mkdir(parents=True, exist_ok=True)
    for name, body in BODIES.items():
        _script(bindir / name, FAKE.replace("{body}", body))
    real = shutil.which("hyprctl")
    assert real, "hyprctl is not installed"
    _script(bindir / "hyprctl", HYPRCTL.format(real_hyprctl=real))
    sysfs.mkdir(parents=True, exist_ok=True)
    for name, doc in DEFAULTS.items():
        _write(sysfs / FILES[name], doc)
    return bindir


def write(n: Nested, name: str, doc: dict) -> None:
    """Replace a double's file (FILES key) with `doc` (the shell watches it)."""
    _write(_sysfs(n.home) / FILES[name], doc)


def read(n: Nested, name: str) -> dict:
    """A double's file now (the shell writes its changes back)."""
    for _ in range(20):
        try:
            return json.loads((_sysfs(n.home) / FILES[name]).read_text())
        except json.JSONDecodeError:                # caught in the middle of a write
            time.sleep(0.05)
    raise AssertionError(f"{name}: not JSON")


def reset(n: Nested) -> None:
    """Every double file back to its default document, the call log emptied."""
    for name, doc in DEFAULTS.items():
        write(n, name, doc)
    (n.home / ".aptus-test" / "calls.jsonl").unlink(missing_ok=True)


def calls(n: Nested, name: str | None = None) -> list[list[str]]:
    """The recorded calls of the test bin (argv, the program's name first), oldest first."""
    f = n.home / ".aptus-test" / "calls.jsonl"
    if not f.exists():
        return []
    rows = [json.loads(line) for line in f.read_text().splitlines() if line.strip()]
    return [r for r in rows if name is None or r[0] == name]


def deck(n: Nested, monitor: str | None = None) -> dict | None:
    """The DeckState entry of a monitor (the active one when None), or None."""
    st = n.state()
    mon = monitor or st["global"]["activeMonitor"]
    return st["services"]["deck"].get(mon)


def service(n: Nested, name: str) -> dict:
    """A service summary of `shell state` (network, bt, audio, power, nightlight, ddc)."""
    return n.state()["services"][name]


def monitor(n: Nested) -> dict:
    """The active monitor's MonitorState."""
    st = n.state()
    return st["monitors"][st["global"]["activeMonitor"]]


def open_deck(n: Nested, args: dict | None = None, view: str = "main") -> dict:
    """Open the Deck (with open args) and wait until it is ready on `view`; its DeckState entry."""
    assert n.msg("surface", "open", "deck", json.dumps(args or {})) == "ok"
    return n.wait_for(lambda: (d := deck(n)) is not None and d["ready"] and d["view"] == view and d, 5)


def close_deck(n: Nested) -> None:
    """Close the Deck and wait until it has unloaded (its DeckState entry is gone, 04 §8)."""
    if monitor(n)["deck"]:
        n.msg("surface", "close", "deck")
    n.wait_for(lambda: deck(n) is None, 5)


def keys(n: Nested, *names: str, pause: float = 0.08) -> None:
    """Keys through wtype on the nested socket, one after another."""
    for k in names:
        n.key(k)
        time.sleep(pause)


def type_text(n: Nested, text: str) -> None:
    """Type text through wtype on the nested socket (the focused field gets it)."""
    if not n.wayland_display or n.wayland_display == os.environ.get("WAYLAND_DISPLAY"):
        raise RuntimeError("no nested display: refusing to type into the real session")
    subprocess.run(["wtype", "--", text], env=dict(os.environ, WAYLAND_DISPLAY=n.wayland_display),
                   check=True, timeout=10)
    time.sleep(0.1)


def chord(n: Nested, modifier: str, keysym: str) -> None:
    """A key with a modifier held (wtype -M … -k … -m …) on the nested socket."""
    if not n.wayland_display or n.wayland_display == os.environ.get("WAYLAND_DISPLAY"):
        raise RuntimeError("no nested display: refusing to type into the real session")
    subprocess.run(["wtype", "-M", modifier, "-k", keysym, "-m", modifier],
                   env=dict(os.environ, WAYLAND_DISPLAY=n.wayland_display), check=True, timeout=10)
    time.sleep(0.08)


def page(n: Nested) -> dict:
    """The open page's own summary (DeckState `page`)."""
    return deck(n)["page"]


def focus_page_row(n: Nested, row: str, tries: int = 30) -> None:
    """Move a page's focus down to a row id (from the header switch)."""
    for _ in range(tries):
        if deck(n)["focus"] == row:
            return
        n.key("Down")
        time.sleep(0.06)
    raise AssertionError(f"no row {row}: focus {deck(n)['focus']}")


@pytest.fixture(scope="module")
def s5(tmp_path_factory: pytest.TempPathFactory) -> Iterator[Nested]:
    """A nested session of its own with the S5 test bin and double files in place before the
    shell starts, and hyprsunset running inside it (night light acts on the nested output only)."""
    if not os.environ.get("APTUS_REAL_HYPRLAND_SIGNATURE"):
        pytest.skip("not inside a Hyprland session")
    real_signature()
    root = tmp_path_factory.mktemp("s5")
    n = Nested(root=root, home=root / "home")
    try:
        build(n.home, _sysfs(n.home))
        n.start()
        write(n, "battery", BATTERY)                # FakeHardware wrote S3's battery
        n.start_shell(timeout=30)
        if shutil.which("hyprsunset"):
            n.exec("hyprsunset -i")                 # inside the nested session: its output only
        yield n
    finally:
        n.stop()
        (root / "harness.log").write_text("\n".join(n.log))


def _write(path: Path, doc: dict) -> None:
    path.write_text(json.dumps(doc, indent=1) + "\n")


def _script(path: Path, text: str) -> None:
    path.write_text(text)
    path.chmod(0o755)


# Warnings that are not the shell's: Qt's portal registration in the nested session.
KNOWN_WARNINGS = [re.compile(r"qt\.qpa\.services.*Failed to register with host portal")]


def assert_clean_log(n: Nested) -> None:
    """No warning or error in the shell log (07 §13; the brief: nothing above info), and no
    Hyprland config error in the nested session."""
    log = (n.home / "aptus-shell.log").read_text(errors="replace")
    bad = [line for line in log.splitlines()
           if re.search(r"\b(WARN|ERROR|CRIT|FATAL)\b|invariant|refused", line) and not any(k.search(line) for k in KNOWN_WARNINGS)]
    assert not bad, "\n".join(bad[:20])
    assert n.hyprctl("configerrors").strip() in ("", "no errors")


def rows_of(p: dict, section: str) -> list[str]:
    """A page summary's row ids of one section (Wi-Fi, Bluetooth)."""
    return next((s["rows"] for s in p.get("rows", []) if s["id"] == section), [])
