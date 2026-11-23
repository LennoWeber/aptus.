pragma Singleton
pragma ComponentBehavior: Bound
// Bt: adapter, devices, pairing.
// Owner: S3 (status), S5 (pages).
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core
import "backends"
import "doubles"
import "js/bluetooth.js" as B
import "js/status.js" as S

Singleton {
    id: root

    // Device records (services/js/bluetooth.js), the adapter's devices (nearby ones while
    // discovering).
    readonly property var devices: _b ? _b.devices : []

    // ── S5: the Deck's Bluetooth page and tile (surfaces/deck.md §3, §8, §11) ──
    // "off" | "on" | "turning-on" | "turning-off" | "blocked" (rfkill)
    readonly property string adapterState: _b ? _b.adapterState : "off"
    readonly property bool blocked: adapterState === "blocked"
    // Discovery runs (only while a page shows, at most deck.bluetoothDiscoveryMaxMs).
    readonly property bool discovering: !!_b && _b.discovering
    // The pairing in progress or failed last (bluetooth.js pairing), or null.
    property var pairing: null
    // Under APTUS_TEST: the file double (services/doubles/BtDouble.qml) instead of BlueZ.
    readonly property bool testDouble: Paths.test
    // The backend, chosen once: BtBackend (Quickshell.Bluetooth) or the double (BtBackend.qml's
    // interface).
    readonly property var _b: testDouble ? double.item : backend.item
    // Invariant (phase 6, review: an allowlist): under APTUS_TEST a write and the pairing agent go
    // only to the double and the test bin's fake bluetoothctl; otherwise refused and logged.
    function _refused(what: string): bool {
        if (!Paths.test) return false;
        if (_b && _b.isDouble === true && !backend.item) return false;
        Log.error("service.bt", what + " refused in a test (no double, or the BlueZ backend loaded)");
        return true;
    }
    // The monitors whose pages ask for discovery now (setDiscovering).
    property var _discoveryOwners: ({})
    // bluetoothctl's output not yet parsed (a prompt ends without a newline).
    property string _agentBuffer: ""
    // The question answered last ("kind:passkey"): bluetoothctl prints it again after async lines.
    property string _answered: ""

    // an adapter exists
    readonly property bool available: !!_b && _b.ready
    readonly property bool enabled: available && _b.enabled
    // connected devices: [{ name, battery }] (battery 0..100, -1 unknown)
    readonly property var connected: devices.filter(d => d.connected).map(d => ({ name: d.name, battery: d.battery }))
    // Devices already connected at start make no event (they connect while bluez answers).
    property bool _started: false
    Timer { interval: 3000; running: true; onTriggered: root._started = true }
    // Right click on the bar's Bluetooth item (bar.md §6), the tile and the page's switch.
    function setEnabled(on: bool): void {
        if (_refused("setEnabled") || !_b) return;
        if (blocked) { Log.info("service.bt", "setEnabled: blocked by rfkill"); return; }
        _b.setEnabled(on);
    }
    function connectDevice(address: string): void { if (!_refused("connectDevice") && _b) _b.connectDevice(address); }
    function disconnectDevice(address: string): void { if (!_refused("disconnectDevice") && _b) _b.disconnectDevice(address); }

    // ── S5 ──
    // A page that shows the list asks for discovery (owner: its monitor). It runs while any owner
    // asks, at most deck.bluetoothDiscoveryMaxMs from the last ask. Idempotent per owner.
    function setDiscovering(owner: string, on: bool): void {
        const o = Object.assign({}, _discoveryOwners);
        if (on) o[owner] = true; else delete o[owner];
        _discoveryOwners = o;
        const any = Object.keys(o).length > 0;
        if (!_b || !enabled || _refused("setDiscovering")) return;
        if (any && on) { discoveryTimer.restart(); if (!discovering) _b.setDiscovering(true); }
        if (!any) { discoveryTimer.stop(); if (discovering) _b.setDiscovering(false); }
    }
    function forget(address: string): void { if (!_refused("forget") && _b) _b.forget(address); }
    function rename(address: string, name: string): void {
        const n = name.trim();
        if (n !== "" && !_refused("rename") && _b) _b.rename(address, n);
    }
    function setTrusted(address: string, on: bool): void { if (!_refused("setTrusted") && _b) _b.setTrusted(address, on); }
    // Pair a nearby device through bluetoothctl (the agent); one pairing at a time.
    function pair(address: string): void {
        if (!B.validAddress(address)) { Log.warn("service.bt", "pair: not a BlueZ address"); return; }
        if (pairing && pairing.phase !== "done" && pairing.phase !== "failed") { Log.info("service.bt", "pair: one pairing at a time"); return; }
        if (_refused("pair")) return;
        pairing = { address: address, phase: "starting", passkey: "", error: "" };
        _answered = "";
        _trusted = false;
        pairTimer.restart();
        // the last agent may still be ending (a "quit" after a failure, Try again at once): it
        // goes first, and its exit starts the new one (review: its exit would fail this pairing)
        if (agent.running) {
            _startPending = true;
            _agentWrite("quit");
            return;
        }
        _startAgent();
    }
    function _startAgent(): void {
        _agentBuffer = "";
        agent.command = Apps.toolCommand("bluetoothctl", []);
        agent.running = true;
    }
    // A pairing waits for the previous agent's exit (pair()).
    property bool _startPending: false
    // The passkey confirm's or the authorization's answer.
    function confirmPairing(yes: bool): void {
        if (!pairing || (pairing.phase !== "confirm" && pairing.phase !== "authorize")) return;
        _answered = pairing.phase + ":" + pairing.passkey;
        _agentWrite(B.answerLine(yes));
        pairing = Object.assign({}, pairing, { phase: "pairing" });
    }
    // A PIN or passkey typed into the row (the row's field validates it first).
    function enterPin(pin: string): void {
        if (!pairing || (pairing.phase !== "pin" && pairing.phase !== "passkey")) return;
        let line = "";
        try { line = B.pinLine(pin, pairing.phase); } catch (e) { Log.info("service.bt", "enterPin: " + e.message); return; }
        _answered = pairing.phase + ":";
        _agentWrite(line);
        pairing = Object.assign({}, pairing, { phase: "pairing" });
    }
    function cancelPairing(): void {
        if (!pairing) return;
        const was = pairing;
        pairing = null;
        pairTimer.stop();
        if (agent.running) {
            if (was.phase !== "done" && was.phase !== "failed") _agentWrite("cancel-pairing " + was.address);
            _agentWrite("quit");
        }
    }
    // A failed pairing's row goes back to the device (Try again starts a new one).
    function clearPairing(): void { if (pairing && pairing.phase === "failed") pairing = null; }
    // bluetoothctl's output (a chunk), its parsed events, a line to its stdin, its end.
    function _agentRead(chunk: string): void {
        const r = B.parseAgent(_agentBuffer + chunk);
        _agentBuffer = r.rest.length > 4096 ? r.rest.slice(-4096) : r.rest;
        for (const e of r.events) _agentEvent(e);
    }
    function _agentEvent(event: var): void {
        if (!pairing) return;
        if (event.kind === "ready") {
            if (pairing.phase === "starting") _agentWrite(B.pairLine(pairing.address));
            return;
        }
        if (event.kind + ":" + event.passkey === _answered) return;
        const next = B.step(pairing, event);
        if (JSON.stringify(next) === JSON.stringify(pairing)) return;
        pairing = next;
        if (next.phase === "done") {
            _finishPairing();
        } else if (next.phase === "failed") {
            pairTimer.stop();
            _agentWrite("quit");
        }
    }
    // "Pairing successful" is text on bluetoothctl's output, where a nearby device's name could
    // fake it (security review): trust and connect only once BlueZ itself reports the device as
    // paired; until then the pair timeout still runs and fails the pairing.
    property bool _trusted: false
    onDevicesChanged: _finishPairing()
    function _finishPairing(): void {
        if (!pairing || pairing.phase !== "done" || _trusted) return;
        const d = devices.find(x => x.address === pairing.address);
        if (!d || !d.paired) return;
        _trusted = true;
        pairTimer.stop();
        for (const line of B.afterPairLines(pairing.address)) _agentWrite(line);
        connectDevice(pairing.address);
    }
    function _agentWrite(line: string): void {
        if (_refused("the pairing agent") || !agent.running) return;
        agent.write(line + "\n");
    }
    function _agentExited(code: int): void {
        _agentBuffer = "";
        if (_startPending) {
            _startPending = false;
            if (pairing && pairing.phase === "starting") _startAgent();
            return;
        }
        if (!pairing) return;
        if (pairing.phase === "done") { pairing = null; return; }
        if (pairing.phase !== "failed")
            pairing = Object.assign({}, pairing, { phase: "failed", error: code === 127 ? "bluetoothctl is not installed" : "Pairing failed" });
    }

    // A device connected: the event "<name> connected · 70 %" (notch.md §7, status.js).
    function _deviceConnected(device: var): void {
        if (!_started) return;
        SurfaceManager.post("event", S.btConnectedEvent(device.name, device.icon, device.battery));
    }

    LazyLoader {
        id: backend
        active: !root.testDouble
        component: BtBackend {}
    }
    LazyLoader {
        id: double
        active: root.testDouble
        component: BtDouble {}
    }
    Connections {
        target: root._b
        ignoreUnknownSignals: true
        function onDeviceConnected(device: var): void { root._deviceConnected(device); }
    }
    Connections {
        target: backend
        function onItemChanged(): void { if (Paths.test && backend.item) Log.error("service.bt", "BlueZ backend loaded in a test"); }
    }
    Timer {
        id: discoveryTimer
        interval: Tokens.surfaces.deck.bluetoothDiscoveryMaxMs
        onTriggered: if (root._b && root.discovering && !root._refused("setDiscovering")) root._b.setDiscovering(false)
    }
    Timer {
        id: pairTimer
        interval: Tokens.surfaces.deck.bluetoothPairMaxMs
        onTriggered: {
            if (!root.pairing || root.pairing.phase === "failed" || root._trusted) return;
            // done but never paired in BlueZ: the success line was not BlueZ's
            const error = root.pairing.phase === "done" ? "Pairing failed" : "Timed out";
            root.pairing = Object.assign({}, root.pairing, { phase: "failed", error: error });
            root._agentWrite("quit");
        }
    }
    // The pairing agent: bluetoothctl with stdin open; its output read as it comes (a question
    // ends without a newline, so the parser splits on nothing).
    Process {
        id: agent
        stdinEnabled: true
        onStarted: {
            for (const line of B.startLines()) root._agentWrite(line);
        }
        stdout: SplitParser {
            splitMarker: ""
            onRead: chunk => root._agentRead(chunk)
        }
    }
    Connections {
        target: agent
        function onExited(exitCode: int): void { root._agentExited(exitCode); }
    }
}
