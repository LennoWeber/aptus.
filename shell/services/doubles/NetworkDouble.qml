// The Network service's test double (APTUS_TEST only): NetworkBackend's interface over the file
// aptus-test-network.json (services/js/network.js describes it). Connecting takes the file's
// connectMs, then succeeds with the right password (or none for a known or open network) or
// fails with the file's outcome; nothing reaches NetworkManager.
// Owner: S5.
import QtQuick
import "../js/network.js" as N

QtObject {
    id: root

    // ── NetworkBackend's interface ──
    readonly property bool isDouble: true
    readonly property var _d: file.data
    readonly property bool ready: file.present && _d.backend !== false
    readonly property bool hasWifi: ready && _d.hasWifi !== false
    readonly property bool wifiEnabled: hasWifi && _d.wifiEnabled !== false && wifiHardwareEnabled
    readonly property bool wifiHardwareEnabled: _d.wifiHardwareEnabled !== false
    readonly property string connectivity: ready ? String(_d.connectivity || "none") : "unknown"
    readonly property bool wiredConnected: ready && _d.wired === true
    readonly property var networks: wifiEnabled ? N.records((_d.networks || []).map(n => ({
        name: n.ssid, signalStrength: (Number(n.strength) || 0) / 100, security: n.security || "unknown", known: n.known === true,
        connected: n.connected === true, state: n.state || (n.connected ? "connected" : "disconnected") })), _enums) : []
    signal connectFailed(string ssid, string reason)
    signal connected(string ssid)
    function setWifiEnabled(on: bool): void {
        file.update(d => {
            d.wifiEnabled = on;
            if (!on) (d.networks || []).forEach(n => { n.connected = false; n.state = "disconnected"; });
        });
    }
    function setScanning(on: bool): void { file.update(d => { d.scanner = on; }); }
    function connect(ssid: string): void { _begin(ssid, null); }
    function connectWithPsk(ssid: string, psk: string): void { _begin(ssid, psk); }
    function disconnect(ssid: string): void { _setNetwork(ssid, { connected: false, state: "disconnected" }); }
    function forget(ssid: string): void { _setNetwork(ssid, { known: false, connected: false, state: "disconnected" }); }

    // ── The double ──
    readonly property HardwareFile file: HardwareFile { name: "aptus-test-network.json" }
    // The file's security and state strings are their own enum values here (network.js maps the
    // names back): the double's networks go through the same records() as the module's.
    readonly property var _enums: ({
        security: { Open: "open", Owe: "owe", StaticWep: "wep", Wpa2Psk: "psk", Sae: "sae", Wpa2Eap: "enterprise", Unknown: "unknown" },
        state: { Connected: "connected", Connecting: "connecting", Disconnecting: "disconnecting", Disconnected: "disconnected" },
        reason: {}, connectivity: {}
    })
    // The attempt the timer finishes: { ssid, psk: string | null } or null.
    property var _connecting: null
    // Start an attempt (psk null: without a password); the timer ends it as the file says.
    function _begin(ssid: string, psk: var): void {
        _connecting = { ssid: ssid, psk: psk };
        _setNetwork(ssid, { state: "connecting" });
        timer.interval = Math.max(10, Number(_d.connectMs) || 300);
        timer.restart();
    }
    function _finish(): void {
        const a = _connecting;
        _connecting = null;
        if (!a) return;
        const net = (_d.networks || []).find(n => n.ssid === a.ssid);
        if (!net) { connectFailed(a.ssid, "lost"); return; }
        const outcome = (_d.outcomes || {})[a.ssid];
        const right = (_d.passwords || {})[a.ssid];
        const open = net.security === "open" || net.security === "owe";
        const reason = outcome ? outcome
            : a.psk === null ? (net.known || open ? "" : "secrets")
            : a.psk === right ? "" : "secrets";
        if (reason !== "") {
            // NetworkManager keeps the profile of a failed new network (P-13): known now
            _setNetwork(a.ssid, { state: "disconnected", connected: false, known: net.known || a.psk !== null });
            connectFailed(a.ssid, reason);
            return;
        }
        file.update(d => {
            for (const n of d.networks || []) {
                const me = n.ssid === a.ssid;
                n.connected = me;
                n.state = me ? "connected" : "disconnected";
                if (me) n.known = true;
            }
            d.connectivity = "full";
        });
        connected(a.ssid);
    }
    // A network of the file changed (ssid → fields to merge), written back.
    function _setNetwork(ssid: string, fields: var): void {
        file.update(d => { for (const n of d.networks || []) if (n.ssid === ssid) Object.assign(n, fields); });
    }
    readonly property Timer timer: Timer { onTriggered: root._finish() }
}
