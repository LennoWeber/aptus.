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
function deviceRecord(device, enums) {
    var connected = device.connected === true
    var state = STATE_OF[enumName(enums.state, device.state)] || (connected ? "connected" : "disconnected")
    var icon = String(device.icon || "")
    return {
        address: String(device.address || ""),
        name: String(device.name || device.deviceName || device.address || ""),
        icon: icon,
        glyph: glyphOf(icon),
        paired: device.paired === true || device.bonded === true,
        trusted: device.trusted === true,
        connected: connected,
        state: state,
        bluezPairing: device.pairing === true,
        battery: device.batteryAvailable ? Math.round(Number(device.battery) * 100) : -1,
        blocked: device.blocked === true
    }
}
// Records of the adapter's devices, sorted by name (blocked ones left out).
function records(devices, enums) {
    var out = []
    for (var i = 0; i < devices.length; i++) {
        var r = deviceRecord(devices[i], enums)
        if (!r.blocked && validAddress(r.address)) out.push(r)
    }
    out.sort(function (a, b) {
        var x = a.name.toLowerCase(), y = b.name.toLowerCase()
        return x < y ? -1 : x > y ? 1 : (a.address < b.address ? -1 : 1)
    })
    return out
}
// The name of a value in an enum map ("" when not found).
function enumName(map, value) {
    if (!map) return ""
    for (var k in map) if (map[k] === value) return k
    return ""
}
// The glyph of a BlueZ icon name.
function glyphOf(icon) { return GLYPHS[icon] || "bluetooth" }
// The adapter state of a BluetoothAdapterState value.
function adapterStateOf(value, enums) { return ADAPTER_OF[enumName(enums.adapter, value)] || "off" }
// bluetoothctl's output without its colour codes, readline markers and carriage returns.
function clean(text) {
    return String(text).replace(/\x1b\[[0-9;?]*[A-Za-z]/g, "").replace(/[\x01\x02\r]/g, "")
}
// The prompts that end without a newline (a question waiting for its answer).
var OPEN_PROMPTS = ["confirm", "authorize", "pin", "passkey"]
// The first event of one line, or null.
function lineEvent(line) {
    for (var i = 0; i < PROMPTS.length; i++) {
        var m = PROMPTS[i].re.exec(line)
        if (!m) continue
        var kind = PROMPTS[i].kind
        return { kind: kind, passkey: (kind === "confirm" || kind === "display") ? pad6(m[1]) : "",
                 error: kind === "failed" ? String(m[1] || "").trim() : "" }
    }
    return null
}
function pad6(digits) { var s = String(digits); while (s.length < 6) s = "0" + s; return s }
// Agent events in `buffer` (cleaned): { events, rest }. Complete lines are read; the unfinished
// last line is kept as `rest` unless it is a question (a prompt without a newline).
function parseAgent(buffer) {
    var text = clean(buffer), events = [], lines = text.split("\n"), rest = lines.pop()
    for (var i = 0; i < lines.length; i++) {
        var e = lineEvent(lines[i])
        if (e) events.push(e)
    }
    var open = lineEvent(rest)
    if (open && OPEN_PROMPTS.indexOf(open.kind) >= 0 && /[:)]\s*$/.test(rest)) {
        events.push(open)
        rest = ""
    }
    return { events: events, rest: rest }
}
// BlueZ errors → the row's text.
function errorText(error) {
    if (/AuthenticationCanceled|AuthenticationRejected/.test(error)) return "Pairing cancelled"
    if (/ConnectionAttemptFailed|Page Timeout|NotReady|InProgress/.test(error)) return "Device not reachable"
    return "Pairing failed"
}
// A pairing after an agent event (null event: just started).
function step(pairing, event) {
    invariant(pairing === null || PHASES.indexOf(pairing.phase) >= 0, "unknown pairing phase")
    invariant(event === null || EVENT_KINDS.indexOf(event.kind) >= 0, "unknown agent event")
    if (pairing === null || event === null) return pairing
    var p = { address: pairing.address, phase: pairing.phase, passkey: pairing.passkey, error: pairing.error }
    switch (event.kind) {
    case "attempting": if (p.phase === "starting") p.phase = "pairing"; break
    case "confirm": p.phase = "confirm"; p.passkey = event.passkey; break
    case "display": p.phase = "display"; p.passkey = event.passkey; break
    case "authorize": case "pin": case "passkey": p.phase = event.kind; break
    case "success": p.phase = "done"; p.error = ""; break
    case "failed": p.phase = "failed"; p.error = errorText(event.error); break
    case "unavailable": p.phase = "failed"; p.error = "Device not available"; break
    }
    return p
}
// The lines that start a pairing, the answers, and the lines after a success (the connect goes
// through the module afterwards: bluetoothctl quits at once).
function startLines(address) {
    invariant(ADDRESS.test(address), "not a BlueZ address: " + address)
    return ["default-agent", "pair " + address]
}
function answerLine(yes) {
    invariant(typeof yes === "boolean", "the answer is not a bool")
    return yes ? "yes" : "no"
}
// The line answering a PIN ("pin": up to 16 letters and digits) or passkey ("passkey": 0..999999)
// prompt: nothing else ever reaches bluetoothctl's stdin from the row's field.
function pinLine(pin, kind) {
    invariant(kind === "pin" || kind === "passkey", "not a PIN prompt: " + kind)
    invariant(kind === "pin" ? /^[0-9A-Za-z]{1,16}$/.test(pin) : /^[0-9]{1,6}$/.test(pin) && Number(pin) <= 999999, "not a valid " + kind)
    return pin
}
function afterPairLines(address) {
    invariant(ADDRESS.test(address), "not a BlueZ address: " + address)
    return ["trust " + address, "quit"]
}
// A BlueZ address (six hex pairs).
function validAddress(address) { return typeof address === "string" && ADDRESS.test(address) }

// Invariants (phase 6): they throw "bluetooth invariant: …".
function invariant(cond, message) { if (!cond) throw new Error("bluetooth invariant: " + message) }
