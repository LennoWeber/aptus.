// The Network service's backend: Quickshell.Networking (probe P-13), read and driven here. Never
// loaded under APTUS_TEST: NetworkDouble (services/doubles) has the same interface. Records are
// built by services/js/network.js from the module's objects.
// Owner: S5.
import QtQuick
import Quickshell.Networking

QtObject {
    id: root

    // ── The interface (NetworkDouble has the same) ──
    // NetworkManager answers.
    readonly property bool ready: false
    readonly property bool hasWifi: false
    readonly property bool wifiEnabled: false
    // False while an rfkill hard block holds the radio.
    readonly property bool wifiHardwareEnabled: true
    // "full" | "limited" | "portal" | "none" | "unknown"
    readonly property string connectivity: "unknown"
    // A wired device is connected.
    readonly property bool wiredConnected: false
    // The Wi-Fi device's scanner runs.
    readonly property bool scanning: false
    // Wi-Fi records (network.js), one per SSID.
    readonly property var networks: []
    // A connection attempt ended: failed with a reason (network.js failure reasons) or connected.
    signal connectFailed(string ssid, string reason)
    signal connected(string ssid)

    // ── The module side ──
    // The Wi-Fi device (WifiDevice), or null.
    readonly property var _wifi: null
    // The enum map network.js reads (ENUMS shape).
    readonly property var _enums: ({})
}
