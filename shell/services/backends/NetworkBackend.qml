// The Network service's backend: Quickshell.Networking (probe P-13), read and driven here. Never
// loaded under APTUS_TEST: NetworkDouble (services/doubles) has the same interface. Records are
// built by services/js/network.js from the module's objects.
// Owner: S5.
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Networking
import "../js/network.js" as N

QtObject {
    id: root

    // ── The interface (NetworkDouble has the same) ──
    readonly property bool isDouble: false
    // NetworkManager answers and the module has filled in: on first access the singleton says
    // Wi-Fi off, hardware off, no devices, and the real state follows ~30 ms later (probe P-13).
    // Ready once a device is there (a machine without any stays not ready: no Wi-Fi tile state).
    readonly property bool ready: Networking.backend !== NetworkBackendType.None && _devices.length > 0
    readonly property bool hasWifi: !!_wifi
    readonly property bool wifiEnabled: Networking.wifiEnabled
    // False while an rfkill hard block holds the radio.
    readonly property bool wifiHardwareEnabled: !ready || Networking.wifiHardwareEnabled
    // "full" | "limited" | "portal" | "none" | "unknown"
    readonly property string connectivity: N.connectivityOf(Networking.connectivity, _enums)
    // A wired device is connected.
    readonly property bool wiredConnected: _devices.some(d => d.type === DeviceType.Wired && d.connected)
    // Wi-Fi records (network.js), one per SSID.
    readonly property var networks: _wifi ? N.records(_wifi.networks.values, _enums) : []
    // A connection attempt ended: failed with a reason (network.js failure reasons) or connected.
    signal connectFailed(string ssid, string reason)
    signal connected(string ssid)
    function setWifiEnabled(on: bool): void { Networking.wifiEnabled = on; }
    function setScanning(on: bool): void { if (_wifi) _wifi.scannerEnabled = on; }
    // A known or open network; a secured one with its password (the module's connectWithPsk).
    function connect(ssid: string): void { const n = _network(ssid); if (n) n.connect(); else connectFailed(ssid, "lost"); }
    function connectWithPsk(ssid: string, psk: string): void {
        const n = _network(ssid);
        if (n) n.connectWithPsk(psk); else connectFailed(ssid, "lost");
    }
    function disconnect(ssid: string): void { const n = _network(ssid); if (n) n.disconnect(); }
    function forget(ssid: string): void { const n = _network(ssid); if (n) n.forget(); }

    // ── The module side ──
    readonly property var _devices: Networking.devices.values
    // The Wi-Fi device (WifiDevice), or null.
    readonly property var _wifi: _devices.find(d => d.type === DeviceType.Wifi) || null
    // The enum map network.js reads (ENUMS shape).
    readonly property var _enums: ({
        security: { Wpa3SuiteB192: WifiSecurityType.Wpa3SuiteB192, Sae: WifiSecurityType.Sae, Wpa2Eap: WifiSecurityType.Wpa2Eap,
                    Wpa2Psk: WifiSecurityType.Wpa2Psk, WpaEap: WifiSecurityType.WpaEap, WpaPsk: WifiSecurityType.WpaPsk,
                    StaticWep: WifiSecurityType.StaticWep, DynamicWep: WifiSecurityType.DynamicWep, Leap: WifiSecurityType.Leap,
                    Owe: WifiSecurityType.Owe, Open: WifiSecurityType.Open, Unknown: WifiSecurityType.Unknown },
        state: { Unknown: ConnectionState.Unknown, Connecting: ConnectionState.Connecting, Connected: ConnectionState.Connected,
                 Disconnecting: ConnectionState.Disconnecting, Disconnected: ConnectionState.Disconnected },
        reason: { Unknown: ConnectionFailReason.Unknown, NoSecrets: ConnectionFailReason.NoSecrets,
                  WifiClientDisconnected: ConnectionFailReason.WifiClientDisconnected,
                  WifiClientFailed: ConnectionFailReason.WifiClientFailed, WifiAuthTimeout: ConnectionFailReason.WifiAuthTimeout,
                  WifiNetworkLost: ConnectionFailReason.WifiNetworkLost },
        connectivity: { Unknown: NetworkConnectivity.Unknown, None: NetworkConnectivity.None, Portal: NetworkConnectivity.Portal,
                        Limited: NetworkConnectivity.Limited, Full: NetworkConnectivity.Full }
    })
    // The module's network object of an SSID (the connected one, else the strongest), or null.
    function _network(ssid: string): var {
        if (!_wifi) return null;
        let best = null;
        for (const n of _wifi.networks.values) {
            if (n.name !== ssid) continue;
            if (!best || n.connected || (!best.connected && n.signalStrength > best.signalStrength)) best = n;
        }
        return best;
    }
    // Every network's results: a failure with its reason; `connected` turning true.
    readonly property Instantiator _watch: Instantiator {
        model: root._wifi ? root._wifi.networks : null
        delegate: Connections {
            required property var modelData
            target: modelData
            function onConnectionFailed(reason: var): void { root.connectFailed(modelData.name, N.reasonOf(reason, root._enums)); }
            function onConnectedChanged(): void { if (modelData.connected) root.connected(modelData.name); }
        }
    }
}
