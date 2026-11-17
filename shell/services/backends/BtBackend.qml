// The Bt service's backend: Quickshell.Bluetooth's default adapter, read and driven here. Never
// loaded under APTUS_TEST: BtDouble (services/doubles) has the same interface. Pairing is not
// here (the module has no agent): the service runs bluetoothctl (services/js/bluetooth.js).
// Owner: S5.
import QtQuick
import Quickshell.Bluetooth

QtObject {
    id: root

    // ── The interface (BtDouble has the same) ──
    // An adapter exists (as Networking, the adapters arrive ~30 ms after the first access, probe
    // P-13; without one the tile goes, deck.md §11).
    readonly property bool ready: false
    readonly property bool enabled: false
    // bluetooth.js adapter state
    readonly property string adapterState: "off"
    readonly property bool discovering: false
    // Device records (bluetooth.js).
    readonly property var devices: []
    // A device connected (its record): the service's event (notch.md §7).
    signal deviceConnected(var device)
    function setEnabled(on: bool): void { throw new Error("not implemented"); }
    function setDiscovering(on: bool): void { throw new Error("not implemented"); }
    function connectDevice(address: string): void { throw new Error("not implemented"); }
    function disconnectDevice(address: string): void { throw new Error("not implemented"); }
    function forget(address: string): void { throw new Error("not implemented"); }
    function rename(address: string, name: string): void { throw new Error("not implemented"); }
    function setTrusted(address: string, on: bool): void { throw new Error("not implemented"); }

    // ── The module side ──
    readonly property var _adapter: null
    // The enum map bluetooth.js reads.
    readonly property var _enums: ({})
    // The module's device object of an address, or null.
    function _device(address: string): var { throw new Error("not implemented"); }
}
