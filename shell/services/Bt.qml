pragma Singleton
pragma ComponentBehavior: Bound
// Bt: adapter, devices, pairing.
// Owner: S3 (status), S5 (pages).
import QtQuick
import Quickshell
import Quickshell.Bluetooth
import qs.core
import "js/status.js" as S

Singleton {
    id: root

    // Device records (services/js/bluetooth.js), the adapter's devices plus nearby ones while
    // discovering.
    property var devices: []

    // ── S5: the Deck's Bluetooth page and tile (surfaces/deck.md §3, §8, §11) ──
    // "off" | "on" | "turning-on" | "turning-off" | "blocked" (rfkill)
    readonly property string adapterState: "off"
    readonly property bool blocked: false
    // Discovery runs (only while the page shows, at most deck.bluetoothDiscoveryMaxMs).
    readonly property bool discovering: false
    // The pairing in progress (bluetooth.js pairing), or null.
    property var pairing: null
    // Under APTUS_TEST: the file double (services/doubles/BtDouble.qml) instead of BlueZ.
    readonly property bool testDouble: Paths.test
    // The backend, chosen once: BtBackend (Quickshell.Bluetooth) or the double (BtBackend.qml's
    // interface).
    readonly property var _b: null
    // The real backend's object (null under APTUS_TEST, where it is never loaded).
    readonly property var _realBackend: null
    // Invariant (phase 6): a test shell never writes BlueZ, and never runs a pairing agent against
    // the real adapter: every write path and `pair` start with `if (_refused(what)) return;`.
    function _refused(what: string): bool {
        if (!Paths.test || !_realBackend) return false;
        Log.error("service.bt", what + " refused in a test (BlueZ backend loaded)");
        return true;
    }
    // How many pages ask for discovery now (setDiscovering).
    property int _discoveryUsers: 0
    // bluetoothctl's output not yet parsed (a prompt ends without a newline).
    property string _agentBuffer: ""

    // TODO(phase): available, enabled, connected and devices from the backend (_b: BtBackend, or
    // BtDouble under APTUS_TEST); the Bluetooth singleton and the Instantiator move into BtBackend
    // (its deviceConnected signal feeds _deviceConnected).
    // an adapter exists
    readonly property bool available: !!_adapter
    readonly property bool enabled: available && _adapter.enabled
    // connected devices: [{ name, battery }] (battery 0..100, -1 unknown)
    readonly property var connected: (available ? _adapter.devices.values : [])
        .filter(d => d.connected).map(d => ({ name: d.name, battery: d.batteryAvailable ? Math.round(d.battery * 100) : -1 }))
    // The Bluetooth singleton and its default adapter, untyped (qmllint has no types for them).
    readonly property var _bt: Bluetooth
    readonly property var _adapter: _bt.defaultAdapter
    // Devices already connected at start make no event (they connect while bluez answers).
    property bool _started: false
    Timer { interval: 3000; running: true; onTriggered: root._started = true }
    Instantiator {
        model: root._bt.devices
        delegate: Connections {
            required property var modelData
            target: modelData
            function onConnectedChanged(): void { if (modelData.connected) root._deviceConnected(modelData); }
        }
    }
    // Right click on the bar's Bluetooth item (bar.md §6): refused under Paths.test (the tests
    // never switch the real adapter).
    // TODO(phase): through _b (the double takes it under APTUS_TEST); refused while blocked.
    function setEnabled(on: bool): void {
        if (Paths.test) { Log.info("service.bt", "setEnabled refused under the test"); return; }
        if (_adapter) _adapter.enabled = on;
    }
    // TODO(phase): both through _b.
    function connectDevice(address: string): void { Log.info("service.bt", "connectDevice: not available yet"); }
    function disconnectDevice(address: string): void { Log.info("service.bt", "disconnectDevice: not available yet"); }

    // ── S5 ──
    // A page that shows the list asks for discovery (on: one more asker): it runs while anyone
    // asks, at most deck.bluetoothDiscoveryMaxMs per request.
    function setDiscovering(on: bool): void { throw new Error("not implemented"); }
    function forget(address: string): void { throw new Error("not implemented"); }
    function rename(address: string, name: string): void { throw new Error("not implemented"); }
    function setTrusted(address: string, on: bool): void { throw new Error("not implemented"); }
    // Pair a nearby device through bluetoothctl (the agent); one pairing at a time.
    function pair(address: string): void { throw new Error("not implemented"); }
    // The passkey confirm's or the authorization's answer.
    function confirmPairing(yes: bool): void { throw new Error("not implemented"); }
    // A PIN or passkey typed into the row.
    function enterPin(pin: string): void { throw new Error("not implemented"); }
    function cancelPairing(): void { throw new Error("not implemented"); }
    // bluetoothctl's output (a chunk), its parsed events, a line to its stdin, its end.
    function _agentRead(chunk: string): void { throw new Error("not implemented"); }
    function _agentEvent(event: var): void { throw new Error("not implemented"); }
    function _agentWrite(line: string): void { throw new Error("not implemented"); }
    function _agentExited(code: int): void { throw new Error("not implemented"); }

    // A device connected: the event "<name> connected · 70 %" (notch.md §7, status.js).
    // TODO(phase): the device arrives as a bluetooth.js record (battery already 0..100 or -1).
    function _deviceConnected(device: var): void {
        if (!_started) return;
        SurfaceManager.post("event", S.btConnectedEvent(device.name, device.icon,
                            device.batteryAvailable ? device.battery * 100 : -1));
    }
    // TODO(phase): the backend's LazyLoader (never active under APTUS_TEST) or BtDouble; the
    // discovery time limit (deck.bluetoothDiscoveryMaxMs); the pairing's bluetoothctl Process
    // (Apps._tool, stdin open, output split on nothing: prompts end without a newline) and its
    // time limit (deck.bluetoothPairMaxMs).
}
