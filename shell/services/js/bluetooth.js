.pragma library
// The Bt service's records and the pairing agent (surfaces/deck.md §8, §10, §11).
// Quickshell.Bluetooth registers no BlueZ agent, so a pairing that needs a passkey or a PIN
// runs through one `bluetoothctl` child (stdin open): `agent KeyboardDisplay`, `default-agent`,
// `pair <address>`; its agent prompts are read here and answered from the Deck's row.
// Tested by tests/qml/tst_s5_bluetooth.qml.
//
// A device record (Bt.devices):
//   { address, name, icon (BlueZ's icon name, "audio-headphones"), glyph, paired: bool,
//     trusted: bool, connected: bool, state: "connected" | "connecting" | "disconnecting" |
//     "disconnected", bluezPairing: bool (BlueZ pairs it now: the module's `pairing`; not to be
//     confused with Bt.pairing, the agent's pairing record), battery: 0..100 | -1 (not
//     reported), blocked: bool }
// A module-shaped device (deviceRecord reads; a Quickshell BluetoothDevice or the double's plain
//   object): { address, name, deviceName, icon, paired, bonded, trusted, connected, state
//   (BluetoothDeviceState), pairing, blocked, batteryAvailable, battery 0..1 }, with the enum map
//   { state: { <BluetoothDeviceState name>: value }, adapter: { <BluetoothAdapterState name>: value } }.
// The adapter state (Bt.adapterState): "off" | "on" | "turning-on" | "turning-off" | "blocked".
//
// A pairing (Bt.pairing), or null:
//   { address, phase: "starting" | "pairing" | "confirm" | "pin" | "passkey" | "display" |
//     "authorize" | "done" | "failed", passkey: "" | "123456" (confirm, display), error: "" | why }
//   confirm: the six digits with Confirm / Cancel; pin / passkey: a field; display: type the
//   digits on the device; authorize: "Allow pairing?" with Confirm / Cancel.
// An agent event (parseAgent, from bluetoothctl's output with its colour codes removed):
//   { kind: "attempting" | "confirm" | "pin" | "passkey" | "display" | "authorize" | "success" |
//     "failed" | "unavailable", passkey: "" | digits, error: "" | the BlueZ error }
// The agent reads a buffer (bluetoothctl prompts end without a newline): { events: [agent event],
//   rest: string (the unparsed tail) }.
//
// The test double's file ($APTUS_SYSFS/aptus-test-bluetooth.json, tests/e2e/s5env.py):
//   { adapter: bool (an adapter exists), enabled: bool, blocked: bool (rfkill), discovering:
//     bool, devices: [{ address, name, icon, paired, trusted, connected, battery (-1 none),
//     nearby: bool (shown only while discovering), pair: "none" | "confirm" | "pin" | "display" |
//     "fail" (how the fake bluetoothctl's pairing goes), passkey: "123456", pin: "0000" }] }

// BlueZ icon names → glyphs (the rest: "bluetooth").
var GLYPHS = { "audio-headphones": "headphones", "audio-headset": "headset_mic", "audio-card": "speaker",
               "input-keyboard": "keyboard", "input-mouse": "mouse", "input-gaming": "sports_esports",
               "input-tablet": "stylus", "phone": "smartphone", "computer": "computer",
               "camera-video": "videocam", "printer": "print" }
// BluetoothDeviceState / BluetoothAdapterState names → state.
var STATE_OF = { Connected: "connected", Connecting: "connecting", Disconnecting: "disconnecting",
                 Disconnected: "disconnected" }
var ADAPTER_OF = { Enabled: "on", Disabled: "off", Enabling: "turning-on", Disabling: "turning-off",
                   Blocked: "blocked" }
// The agent's prompts and results (colour codes removed) → event kinds.
var PROMPTS = [
    { kind: "confirm", re: /Confirm passkey (\d{1,6})/ },
    { kind: "authorize", re: /(?:Accept pairing|Authorize service)[^\n]*\(yes\/no\)/ },
    { kind: "pin", re: /Enter PIN code/ },
    { kind: "passkey", re: /Enter passkey/ },
    { kind: "display", re: /(?:Passkey|PIN code): (\d+)/ },
    { kind: "attempting", re: /Attempting to pair with/ },
    { kind: "success", re: /Pairing successful/ },
    { kind: "failed", re: /Failed to pair: ?([^\n]*)/ },
    { kind: "unavailable", re: /Device [0-9A-F:]+ not available/ }
]

// The pairing phases and agent event kinds (step's invariants), and a BlueZ address: an address
// is the only text from outside that goes into bluetoothctl's commands, so it must be exactly six
// hex pairs (no newline can smuggle a second command).
var PHASES = ["starting", "pairing", "confirm", "pin", "passkey", "display", "authorize", "done", "failed"]
var EVENT_KINDS = ["attempting", "confirm", "pin", "passkey", "display", "authorize", "success", "failed", "unavailable"]
var ADDRESS = /^[0-9A-Fa-f]{2}(?::[0-9A-Fa-f]{2}){5}$/

// The device record of a module-shaped device.
function deviceRecord(device, enums) { throw new Error("not implemented") }
// Records of the adapter's devices, sorted by name (blocked ones left out).
function records(devices, enums) { throw new Error("not implemented") }
// The glyph of a BlueZ icon name.
function glyphOf(icon) { throw new Error("not implemented") }
// The adapter state of a BluetoothAdapterState value.
function adapterStateOf(value, enums) { throw new Error("not implemented") }
// bluetoothctl's output without its colour codes and carriage returns.
function clean(text) { throw new Error("not implemented") }
// Agent events in `buffer` (cleaned): { events, rest }.
function parseAgent(buffer) { throw new Error("not implemented") }
// A pairing after an agent event (null event: just started).
function step(pairing, event) {
    invariant(pairing === null || PHASES.indexOf(pairing.phase) >= 0, "unknown pairing phase")
    invariant(event === null || EVENT_KINDS.indexOf(event.kind) >= 0, "unknown agent event")
    throw new Error("not implemented")
}
// The lines that start a pairing, the answers, and the lines after a success.
function startLines(address) {
    invariant(ADDRESS.test(address), "not a BlueZ address: " + address)
    throw new Error("not implemented")
}
function answerLine(yes) {
    invariant(typeof yes === "boolean", "the answer is not a bool")
    throw new Error("not implemented")
}
// The line answering a PIN ("pin": up to 16 letters and digits) or passkey ("passkey": 0..999999)
// prompt: nothing else ever reaches bluetoothctl's stdin from the row's field.
function pinLine(pin, kind) {
    invariant(kind === "pin" || kind === "passkey", "not a PIN prompt: " + kind)
    invariant(kind === "pin" ? /^[0-9A-Za-z]{1,16}$/.test(pin) : /^[0-9]{1,6}$/.test(pin) && Number(pin) <= 999999, "not a valid " + kind)
    throw new Error("not implemented")
}
function afterPairLines(address) {
    invariant(ADDRESS.test(address), "not a BlueZ address: " + address)
    throw new Error("not implemented")
}
// A BlueZ address (six hex pairs).
function validAddress(address) { throw new Error("not implemented") }

// Invariants (phase 6): they throw "bluetooth invariant: …".
function invariant(cond, message) { if (!cond) throw new Error("bluetooth invariant: " + message) }
