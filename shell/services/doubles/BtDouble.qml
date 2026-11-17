// The Bt service's test double (APTUS_TEST only): BtBackend's interface over the file
// aptus-test-bluetooth.json (services/js/bluetooth.js describes it); the fake bluetoothctl of
// tests/e2e/s5env.py pairs against the same file. Nothing reaches BlueZ.
// Owner: S5.
import QtQuick
import "../js/bluetooth.js" as B

QtObject {
    id: root

    // ── BtBackend's interface ──
    readonly property bool isDouble: true
    readonly property var _d: file.data
    readonly property bool ready: file.present && _d.adapter !== false
    readonly property bool enabled: ready && _d.enabled === true && _d.blocked !== true
    readonly property string adapterState: !ready ? "off" : _d.blocked === true ? "blocked" : enabled ? "on" : "off"
    readonly property bool discovering: enabled && _d.discovering === true
    readonly property var devices: enabled ? B.records((_d.devices || [])
        .filter(d => d.nearby !== true || d.paired === true || root.discovering)
        .map(d => ({ address: d.address, name: d.name, icon: d.icon || "", paired: d.paired === true, trusted: d.trusted === true,
                     connected: d.connected === true, state: d.state || (d.connected ? "connected" : "disconnected"),
                     batteryAvailable: Number(d.battery) >= 0 && d.battery !== undefined, battery: Number(d.battery) / 100 })),
        _enums) : []
    signal deviceConnected(var device)
    function setEnabled(on: bool): void {
        file.update(d => {
            d.enabled = on;
            if (!on) { d.discovering = false; (d.devices || []).forEach(x => { x.connected = false; x.state = "disconnected"; }); }
        });
    }
    function setDiscovering(on: bool): void { file.update(d => { d.discovering = on; }); }
    function connectDevice(address: string): void {
        _setDevice(address, { state: "connecting" });
        const c = Object.assign({}, _connecting);
        c[address] = true;
        _connecting = c;
        timer.restart();
    }
    function disconnectDevice(address: string): void { _setDevice(address, { connected: false, state: "disconnected" }); }
    function forget(address: string): void {
        file.update(d => { d.devices = (d.devices || []).filter(x => x.address !== address); });
    }
    function rename(address: string, name: string): void { _setDevice(address, { name: name }); }
    function setTrusted(address: string, on: bool): void { _setDevice(address, { trusted: on }); }

    // ── The double ──
    readonly property HardwareFile file: HardwareFile { name: "aptus-test-bluetooth.json" }
    readonly property var _enums: ({ state: { Connected: "connected", Connecting: "connecting", Disconnecting: "disconnecting",
                                              Disconnected: "disconnected" }, adapter: {} })
    // Addresses being connected (the timer finishes them).
    property var _connecting: ({})
    function _setDevice(address: string, fields: var): void {
        file.update(d => { for (const x of d.devices || []) if (x.address === address) Object.assign(x, fields); });
    }
    function _finishConnecting(): void {
        const done = Object.keys(_connecting);
        _connecting = {};
        for (const a of done) {
            _setDevice(a, { connected: true, state: "connected" });
            const r = devices.find(x => x.address === a);
            if (r) deviceConnected(r);
        }
    }
    readonly property Timer timer: Timer { interval: 200; onTriggered: root._finishConnecting() }
}
