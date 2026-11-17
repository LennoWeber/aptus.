// The Network service's backend: Quickshell.Networking (probe P-13), read and driven here. Never
// loaded under APTUS_TEST: NetworkDouble (services/doubles) has the same interface. Records are
// built by services/js/network.js from the module's objects.
// Owner: S5.
import QtQuick
import Quickshell.Networking

QtObject {
    id: root

    // ── The interface (NetworkDouble has the same) ──
    // NetworkManager answers and the module has filled in: on first access the singleton says
    // Wi-Fi off, hardware off, no devices, and the real state follows ~30 ms later (probe P-13).
    // Ready once a device is there (a machine without any stays not ready: no Wi-Fi tile state).
    // The bar starts the service at shell start, so the Deck never shows the empty first state;
    // S3's `_started` grace keeps the events quiet.
    readonly property bool ready: false
    readonly property bool hasWifi: false
    readonly property bool wifiEnabled: false
    // False while an rfkill hard block holds the radio.
    readonly property bool wifiHardwareEnabled: true
    // "full" | "limited" | "portal" | "none" | "unknown"
    readonly property string connectivity: "unknown"
    // A wired device is connected.
    readonly property bool wiredConnected: false
    // Wi-Fi records (network.js), one per SSID.
    readonly property var networks: []
    // A connection attempt ended: failed with a reason (network.js failure reasons) or connected.
    signal connectFailed(string ssid, string reason)
    signal connected(string ssid)
    function setWifiEnabled(on: bool): void { throw new Error("not implemented"); }
    function setScanning(on: bool): void { throw new Error("not implemented"); }
    // A known or open network; a secured one with its password (the module's connectWithPsk).
    function connect(ssid: string): void { throw new Error("not implemented"); }
    function connectWithPsk(ssid: string, psk: string): void { throw new Error("not implemented"); }
    function disconnect(ssid: string): void { throw new Error("not implemented"); }
    function forget(ssid: string): void { throw new Error("not implemented"); }

    // ── The module side ──
    // The Wi-Fi device (WifiDevice), or null.
    readonly property var _wifi: null
    // The enum map network.js reads (ENUMS shape).
    readonly property var _enums: ({})
    // The module's network object of an SSID (the strongest), or null.
    function _network(ssid: string): var { throw new Error("not implemented"); }
}
