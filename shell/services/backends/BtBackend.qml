// The Bt service's backend: Quickshell.Bluetooth's default adapter, read and driven here. Never
// loaded under APTUS_TEST: BtDouble (services/doubles) has the same interface. Pairing is not
// here (the module has no agent): the service runs bluetoothctl (services/js/bluetooth.js).
// Owner: S5.
import QtQuick
import Quickshell.Bluetooth

QtObject {
    id: root

    // ── The interface (BtDouble has the same) ──
    // An adapter exists.
    readonly property bool ready: false
    readonly property bool enabled: false
    // bluetooth.js adapter state
    readonly property string adapterState: "off"
    readonly property bool discovering: false
    // Device records (bluetooth.js).
    readonly property var devices: []
    // A device connected (its record): the service's event (notch.md §7).
    signal deviceConnected(var device)

    // ── The module side ──
    readonly property var _adapter: null
    // The enum map bluetooth.js reads.
    readonly property var _enums: ({})
}
