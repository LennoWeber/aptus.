.pragma library
// The Network service's records and its nmcli side (surfaces/deck.md §8, §10, §11; probe P-13):
// Wi-Fi records from Quickshell.Networking's objects (or the test double's plain ones), security
// classes, connection failures, and the nmcli arguments and parsers for what the module lacks
// (IP address, link rate, the saved password for the QR code, VPNs, hidden networks).
// Tested by tests/qml/tst_s5_network.qml.
//
// A Wi-Fi record (Network.networks), one per SSID (the strongest access point):
//   { ssid, strength 0..100, security: "open" | "owe" | "wep" | "psk" | "sae" | "enterprise" |
//     "unknown", known: bool (a saved connection), connected: bool,
//     state: "connected" | "connecting" | "disconnecting" | "disconnected" }
// Security classes (what a click on an unknown network does): "none" (open, owe: connect),
//   "password" (wep, psk, sae: the password row), "enterprise" (802.1X: network settings),
//   "unknown" (treated as password).
//
// A module-shaped network (what wifiRecord reads; a Quickshell WifiNetwork or the double's plain
//   object): { name, signalStrength 0..1, security (WifiSecurityType), known, connected,
//   state (ConnectionState) }. The enum values come in a map (ENUMS shape):
//   { security: { <WifiSecurityType name>: value }, state: { <ConnectionState name>: value },
//     reason: { <ConnectionFailReason name>: value }, connectivity: { <NetworkConnectivity name>: value } }.
//
// A connection attempt (Network.attempt), or null:
//   { ssid, phase: "connecting" | "failed", error: "" | "Wrong password" | "Timed out" |
//     "Network lost" | "Could not connect", hidden: bool, startedAt: ms, wasKnown: bool }
// Failure reasons (the backend's connectFailed(ssid, reason)): "secrets" | "timeout" | "lost" |
//   "failed" | "unknown".
//
// Details of the current network (Network.details): { ssid, ip: "" | "192.168.1.23/24",
//   rate: "" | "866 Mbit/s", loading: bool }.
// A VPN record (Network.vpns; Spotlight reads `name`): { name, type: "vpn" | "wireguard", active }.
//
// The test double's file ($APTUS_SYSFS/aptus-test-network.json, tests/e2e/s5env.py): the
// "hardware"; the double and the fake nmcli both read and write it.
//   { backend: bool (NetworkManager answers), hasWifi: bool, wifiEnabled: bool,
//     wifiHardwareEnabled: bool (false: rfkill hard block), connectivity: "full" | "limited" |
//     "portal" | "none", wired: bool (a connected wired device), scanner: bool (the double
//     writes whether the page has the scanner on),
//     networks: [{ ssid, strength, security, known, connected, state }],
//     passwords: { ssid: psk } (the right password; known networks connect without one),
//     outcomes: { ssid: "secrets" | "timeout" | "lost" | "failed" } (a forced failure),
//     connectMs: int (how long "Connecting…" lasts),
//     ip: "", rate: "", vpns: [{ name, type, active }], hidden: { ssid: psk } (networks only an
//     explicit hidden connect finds) }

// The security classes and the failure texts (§8: the row says why).
var SECURITY_CLASS = { open: "none", owe: "none", wep: "password", psk: "password", sae: "password",
                       enterprise: "enterprise", unknown: "password" }
var FAILURE_TEXT = { secrets: "Wrong password", timeout: "Timed out", lost: "Network lost",
                     failed: "Could not connect", unknown: "Could not connect" }
// WifiSecurityType names → security (Quickshell.Networking 0.3.2).
var SECURITY_OF = { Open: "open", Owe: "owe", StaticWep: "wep", DynamicWep: "wep", WpaPsk: "psk",
                    Wpa2Psk: "psk", Sae: "sae", WpaEap: "enterprise", Wpa2Eap: "enterprise",
                    Wpa3SuiteB192: "enterprise", Leap: "enterprise", Unknown: "unknown" }
// ConnectionFailReason names → failure reasons.
var REASON_OF = { NoSecrets: "secrets", WifiAuthTimeout: "timeout", WifiNetworkLost: "lost",
                  WifiClientDisconnected: "secrets", WifiClientFailed: "failed", Unknown: "unknown" }
// ConnectionState names → state.
var STATE_OF = { Connected: "connected", Connecting: "connecting", Disconnecting: "disconnecting",
                 Disconnected: "disconnected", Unknown: "disconnected" }

// The Wi-Fi record of a module-shaped network.
function wifiRecord(network, enums) { throw new Error("not implemented") }
// The records of a device's networks: one per SSID (connected, else strongest), hidden SSIDs ("")
// left out, sorted by strength.
function records(networks, enums) { throw new Error("not implemented") }
// The name in an enum map of a value ("" when not found).
function enumName(map, value) { throw new Error("not implemented") }
// Security of a WifiSecurityType value; its class.
function securityOf(value, enums) { throw new Error("not implemented") }
function securityClass(security) {
    invariant(security in SECURITY_CLASS, "unknown security " + security)
    throw new Error("not implemented")
}
// The failure reason of a ConnectionFailReason value; its text.
function reasonOf(value, enums) { throw new Error("not implemented") }
function failureText(reason) {
    invariant(reason in FAILURE_TEXT, "unknown failure reason " + reason)
    throw new Error("not implemented")
}
// "full" | "limited" | "portal" | "none" | "unknown" of a NetworkConnectivity value.
function connectivityOf(value, enums) { throw new Error("not implemented") }
// An attempt starting now; the same attempt failed with a reason.
function attempt(ssid, hidden, wasKnown, now) {
    invariant(typeof ssid === "string" && ssid !== "" && ssid.length <= 32, "not an SSID: " + ssid)
    invariant(now > 0, "no time")
    throw new Error("not implemented")
}
function failed(current, reason) {
    invariant(current !== null && typeof current === "object", "no attempt to fail")
    invariant(reason in FAILURE_TEXT, "unknown failure reason " + reason)
    throw new Error("not implemented")
}
// One nmcli terse line split at unescaped ":" (nmcli -t escapes ":" and "\").
function splitTerse(line) { throw new Error("not implemented") }
// The Wi-Fi device's IPv4 address: arguments and the parser of their output.
function detailsArgs() { throw new Error("not implemented") }
function parseDetails(text) { throw new Error("not implemented") }
// The connected access point's rate (no new scan).
function rateArgs() { throw new Error("not implemented") }
function parseRate(text) { throw new Error("not implemented") }
// The active Wi-Fi connection's name, then its saved password (-s shows secrets).
function activeArgs() { throw new Error("not implemented") }
function parseActiveWifi(text) { throw new Error("not implemented") }
function pskArgs(connection) {
    invariant(typeof connection === "string" && connection !== "", "no connection name")
    throw new Error("not implemented")
}
// VPN and WireGuard connections: list, up, down.
function vpnListArgs() { throw new Error("not implemented") }
function parseVpns(text) { throw new Error("not implemented") }
function vpnUpArgs(name) {
    invariant(typeof name === "string" && name !== "", "no VPN name")
    throw new Error("not implemented")
}
function vpnDownArgs(name) {
    invariant(typeof name === "string" && name !== "", "no VPN name")
    throw new Error("not implemented")
}
// A hidden network's connect (password "" for an open one).
function hiddenArgs(ssid, password) {
    invariant(typeof ssid === "string" && ssid !== "" && ssid.length <= 32, "not an SSID: " + ssid)
    invariant(typeof password === "string" && password.indexOf("\n") < 0, "a password with a newline")
    throw new Error("not implemented")
}
// The failure reason in an nmcli error text.
function nmcliReason(stderr) { throw new Error("not implemented") }

// Invariants (phase 6): they throw "network invariant: …".
function invariant(cond, message) { if (!cond) throw new Error("network invariant: " + message) }
