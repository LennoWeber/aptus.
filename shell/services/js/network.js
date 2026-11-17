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
// A module-shaped network (what wifiRecord reads; a Quickshell WifiNetwork or the double's
//   plain object): { name, signalStrength 0..1, security (WifiSecurityType), known, connected,
//   state (ConnectionState) }. The enum values come in a map (ENUMS shape):
//   { security: { <WifiSecurityType name>: value }, state: { <ConnectionState name>: value },
//     reason: { <ConnectionFailReason name>: value } }.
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
//     "portal" | "none", wired: bool (a connected wired device), scanning: bool,
//     networks: [{ ssid, strength, security, known, connected, state }],
//     passwords: { ssid: psk } (the right password; known networks connect without one),
//     outcomes: { ssid: "secrets" | "timeout" | "lost" | "failed" } (a forced failure),
//     connectMs: int (how long "Connecting…" lasts),
//     ip: "", rate: "", vpns: [{ name, type, active }], hidden: { ssid: psk } (networks only an
//     explicit hidden connect finds) }
