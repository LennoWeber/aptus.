// The Bt service's backend: Quickshell.Bluetooth (the default adapter), read and driven here.
// Never loaded under APTUS_TEST: BtDouble (services/doubles) has the same interface. Records are
// built by services/js/bluetooth.js. Pairing that needs an agent is the service's (bluetoothctl).
// Owner: S3 (the connect event, moved here), S5.
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Bluetooth
import "../js/bluetooth.js" as B

QtObject {
    id: root

    // ── The interface (BtDouble has the same) ──
    readonly property bool isDouble: false
    // An adapter exists.
    readonly property bool ready: !!_adapter
    readonly property bool enabled: ready && _adapter.enabled
    // bluetooth.js adapter state
    readonly property string adapterState: ready ? B.adapterStateOf(_adapter.state, _enums) : "off"
    readonly property bool discovering: ready && _adapter.discovering
    // Device records of the adapter's devices.
    readonly property var devices: ready ? B.records(_adapter.devices.values, _enums) : []
    // A device connected (its record).
    signal deviceConnected(var device)
    function setEnabled(on: bool): void { if (_adapter) _adapter.enabled = on; }
    function setDiscovering(on: bool): void { if (_adapter) _adapter.discovering = on; }
    function connectDevice(address: string): void { const d = _device(address); if (d) d.connect(); }
    function disconnectDevice(address: string): void { const d = _device(address); if (d) d.disconnect(); }
    function forget(address: string): void { const d = _device(address); if (d) d.forget(); }
    function rename(address: string, name: string): void { const d = _device(address); if (d) d.name = name; }
    function setTrusted(address: string, on: bool): void { const d = _device(address); if (d) d.trusted = on; }

    // ── The module side ──
    // The Bluetooth singleton's default adapter, untyped (qmllint has no types for them).
    readonly property var _bt: Bluetooth
    readonly property var _adapter: _bt.defaultAdapter
    readonly property var _enums: ({
        state: { Disconnected: BluetoothDeviceState.Disconnected, Connected: BluetoothDeviceState.Connected,
                 Disconnecting: BluetoothDeviceState.Disconnecting, Connecting: BluetoothDeviceState.Connecting },
        adapter: { Disabled: BluetoothAdapterState.Disabled, Enabled: BluetoothAdapterState.Enabled,
                   Enabling: BluetoothAdapterState.Enabling, Disabling: BluetoothAdapterState.Disabling,
                   Blocked: BluetoothAdapterState.Blocked }
    })
    function _device(address: string): var {
        return _adapter ? (_adapter.devices.values.find(d => d.address === address) || null) : null;
    }
    readonly property Instantiator _watch: Instantiator {
        model: root._bt.devices
        delegate: Connections {
            required property var modelData
            target: modelData
            function onConnectedChanged(): void { if (modelData.connected) root.deviceConnected(B.deviceRecord(modelData, root._enums)); }
        }
    }
}
