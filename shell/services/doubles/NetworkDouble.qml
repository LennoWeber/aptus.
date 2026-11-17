// The Network service's test double (APTUS_TEST only): NetworkBackend's interface over the file
// aptus-test-network.json (services/js/network.js describes it). Connecting takes the file's
// connectMs, then succeeds with the right password (or none for a known or open network) or
// fails with the file's outcome; nothing reaches NetworkManager.
// Owner: S5.
import QtQuick
import qs.core

QtObject {
    id: root

    // ── NetworkBackend's interface ──
    readonly property bool ready: false
    readonly property bool hasWifi: false
    readonly property bool wifiEnabled: false
    readonly property bool wifiHardwareEnabled: true
    readonly property string connectivity: "unknown"
    readonly property bool wiredConnected: false
    readonly property bool scanning: false
    readonly property var networks: []
    signal connectFailed(string ssid, string reason)
    signal connected(string ssid)

    // ── The double ──
    readonly property HardwareFile file: HardwareFile { name: "aptus-test-network.json" }
    // The attempt the timer finishes: { ssid, psk: string | null } or null.
    property var _connecting: null
}
