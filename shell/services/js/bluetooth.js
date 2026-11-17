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
//     "disconnected", pairing: bool, battery: 0..100 | -1 (not reported), blocked: bool }
// A module-shaped device (deviceRecord reads; a Quickshell BluetoothDevice or the double's plain
//   object): { address, name, deviceName, icon, paired, bonded, trusted, connected, state
//   (BluetoothDeviceState), pairing, blocked, batteryAvailable, battery 0..1 }, with the enum map
//   { state: { <BluetoothDeviceState name>: value } }.
// The adapter state (Bt.adapterState): "off" | "on" | "turning-on" | "turning-off" | "blocked".
//
// A pairing (Bt.pairing), or null:
//   { address, phase: "starting" | "pairing" | "confirm" | "pin" | "passkey" | "display" |
//     "authorize" | "done" | "failed", passkey: "" | "123456" (confirm, display), error: "" | why }
//   confirm: the six digits with Confirm / Cancel; pin / passkey: a field; display: type the
//   digits on the device; authorize: "Allow <name> to pair?" with Confirm / Cancel.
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
