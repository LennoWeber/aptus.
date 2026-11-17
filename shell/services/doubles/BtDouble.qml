// The Bt service's test double (APTUS_TEST only): BtBackend's interface over the file
// aptus-test-bluetooth.json (services/js/bluetooth.js describes it). Nearby devices show only
// while discovering; connecting takes a moment; nothing reaches BlueZ. Pairing goes through the
// test bin's fake bluetoothctl, which writes the paired device into the same file.
// Owner: S5.
import QtQuick
import qs.core

QtObject {
    id: root

    // ── BtBackend's interface ──
    readonly property bool ready: false
    readonly property bool enabled: false
    readonly property string adapterState: "off"
    readonly property bool discovering: false
    readonly property var devices: []
    signal deviceConnected(var device)

    // ── The double ──
    readonly property HardwareFile file: HardwareFile { name: "aptus-test-bluetooth.json" }
    // Devices connecting now (address → true), finished by the timer.
    property var _connecting: ({})
}
