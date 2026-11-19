pragma Singleton
pragma ComponentBehavior: Bound
// Network: devices, Wi-Fi list, connect, VPN.
// Owner: S3 (status), S5 (Wi-Fi pages, VPN).
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core
import "backends"
import "doubles"
import "js/network.js" as N
import "js/status.js" as S

Singleton {
    id: root

    // the Wi-Fi list (S5): Wi-Fi records (services/js/network.js), one per SSID
    readonly property var networks: _b ? _b.networks : []
    // NetworkManager's VPN and WireGuard connections: [{ name, type: "vpn" | "wireguard", active }]
    property var vpns: []
    // Airplane mode: Wi-Fi off and Bluetooth off (or none).
    readonly property bool airplane: available && !wifiEnabled && (!Bt.available || !Bt.enabled)

    // ── S5: the Deck's Wi-Fi page and tile (surfaces/deck.md §3, §8, §11) ──
    // A Wi-Fi device exists.
    readonly property bool hasWifi: _b ? _b.hasWifi : false
    // False while the radio is blocked by the hardware switch (an rfkill hard block, §11).
    readonly property bool wifiHardwareEnabled: _b ? _b.wifiHardwareEnabled : true
    // A scan was asked for: the page's quiet "Scanning" in its header, until the set of SSIDs
    // changes (the scan's results; a strength update is no change) or deck.scanNoteMaxMs pass.
    property bool scanning: false
    // The connection attempt in progress or failed last (network.js attempt), or null.
    property var attempt: null
    // The current network's details, read when its row expands (network.js details).
    property var details: ({ ssid: "", ip: "", rate: "", loading: false })
    // Under APTUS_TEST: the file double (services/doubles/NetworkDouble.qml) instead of
    // NetworkManager, which a test never touches.
    readonly property bool testDouble: Paths.test
    // The backend, chosen once: NetworkBackend (Quickshell.Networking) or the double; both have
    // the interface of NetworkBackend.qml.
    readonly property var _b: testDouble ? double.item : backend.item
    // Invariant (phase 6, review: an allowlist): under APTUS_TEST a write goes only to the double;
    // with no double or the real backend loaded it is refused and logged.
    function _refused(what: string): bool {
        if (!Paths.test) return false;
        if (_b && _b.isDouble === true && !backend.item) return false;
        Log.error("service.network", what + " refused in a test (no double, or the NetworkManager backend loaded)");
        return true;
    }
    // The monitors whose pages ask for scans now (setScanning): the scanner runs while any does.
    property var _scanOwners: ({})

    // ── S3's status, from the backend ──
    readonly property var _current: networks.find(n => n.connected) || null
    readonly property bool online: !!_b && ["full", "limited", "portal"].indexOf(_b.connectivity) >= 0
    readonly property bool wifiEnabled: _b ? _b.wifiEnabled : false
    // "wifi" | "ethernet" | "none"
    readonly property string kind: _b && _b.wiredConnected ? "ethernet" : (_current ? "wifi" : "none")
    readonly property string ssid: _current ? _current.ssid : ""
    // 0..100
    readonly property int strength: _current ? _current.strength : 0
    // From `nmcli connection show` (refreshVpns, at start and after `nmcli monitor` prints).
    readonly property bool vpnActive: vpnName !== ""
    readonly property string vpnName: (vpns.find(v => v.active) || { name: "" }).name
    // The service works once NetworkManager answers.
    readonly property bool available: _b ? _b.ready : false
    // The connection at start makes no event: the first state after start is taken as it is.
    property bool _started: false
    onWifiEnabledChanged: _wifiChanged()
    // Right click on the bar's network item (bar.md §6), the Deck's tile and header switch.
    function setWifiEnabled(on: bool): void {
        if (_refused("setWifiEnabled") || !_b) return;
        if (!wifiHardwareEnabled) { Log.info("service.network", "setWifiEnabled: blocked by the hardware switch"); return; }
        _b.setWifiEnabled(on);
    }
    // Airplane mode (Spotlight): Wi-Fi and Bluetooth off, or both on again.
    function setAirplane(on: bool): void {
        setWifiEnabled(!on);
        if (Bt.available) Bt.setEnabled(!on);
    }
    function connectVpn(name: string): void {
        if (_refused("connectVpn")) return;
        _nmcli(N.vpnUpArgs(name), (out, err, code) => {
            if (code !== 0) Log.info("service.network", "VPN " + name + " did not come up: " + err.trim());
            refreshVpns();
        });
    }
    // Take a VPN down: `name`, or (omitted, Spotlight) the active one.
    function disconnectVpn(name: var): void {
        const n = typeof name === "string" && name !== "" ? name : vpnName;
        if (n === "" || _refused("disconnectVpn")) return;
        _nmcli(N.vpnDownArgs(n), () => refreshVpns());
    }
    // Connect to a network; password "" for known or open ones.
    function connect(ssid: string, password: string): void {
        if (_refused("connect") || !_b) return;
        const n = networks.find(x => x.ssid === ssid);
        attempt = N.attempt(ssid, false, !!n && n.known, Date.now());
        attemptTimer.restart();
        if (password !== "") _b.connectWithPsk(ssid, password);
        else _b.connect(ssid);
    }

    // ── S5 ──
    // A page that shows the list asks for scans (owner: its monitor): a scan at once, then every
    // deck.wifiScanIntervalMs while any owner asks. Idempotent per owner.
    function setScanning(owner: string, on: bool): void {
        const o = Object.assign({}, _scanOwners);
        if (on) o[owner] = true; else delete o[owner];
        _scanOwners = o;
        const any = Object.keys(o).length > 0;
        if (any && !scanTimer.running) { scanTimer.start(); scan(); }
        if (!any && scanTimer.running) {
            scanTimer.stop();
            scanning = false;
            if (_b && !_refused("setScanning")) _b.setScanning(false);
        }
    }
    // One scan now (the scanner on while the pages ask).
    function scan(): void {
        if (!_b || !wifiEnabled || _refused("scan")) return;
        _ssidKey = _ssids();
        scanning = true;
        scanNote.restart();
        _b.setScanning(true);
    }
    // Connect to a hidden network by name (nmcli: the module cannot); password "" for an open one.
    // The profile is added without its secret; the secret goes to nmcli's stdin (network.js).
    function connectHidden(ssid: string, password: string): void {
        if (_refused("connectHidden")) return;
        attempt = N.attempt(ssid, true, false, Date.now());
        attemptTimer.restart();
        _nmcli(N.hiddenAddArgs(ssid, password !== ""), (out, err, code) => {
            const uuid = N.parseAdded(out);
            if (code !== 0 || uuid === "") { _connectFailed(ssid, code === 127 ? "failed" : N.nmcliReason(err)); return; }
            hiddenUp.begin(ssid, uuid, password);
        });
    }
    function disconnect(ssid: string): void { if (!_refused("disconnect") && _b) _b.disconnect(ssid); }
    // Forget a saved network (the Forget button of the current one, a failed new one).
    function forget(ssid: string): void { if (!_refused("forget") && _b) _b.forget(ssid); }
    // Read the current network's IP and rate into `details` (its row expands).
    function refreshDetails(): void {
        const s = ssid;
        details = { ssid: s, ip: "", rate: "", loading: true };
        _nmcli(N.detailsArgs(), (out, err, code) => {
            const ip = code === 0 ? N.parseDetails(out).ip : "";
            _nmcli(N.rateArgs(), (out2, err2, code2) => {
                if (details.ssid === s) details = { ssid: s, ip: ip, rate: code2 === 0 ? N.parseRate(out2) : "", loading: false };
            });
        });
    }
    // What the current network's QR code needs (network.js parseShare: { ssid, hidden, security,
    // password }) to `done(share)`, null when it cannot be shared or the secret cannot be read.
    // Never stored: the page builds the code and drops it when the view closes.
    function shareInfo(done: var): void {
        _nmcli(N.activeArgs(), (out, err, code) => {
            const name = code === 0 ? N.parseActiveWifi(out) : "";
            if (name === "") { done(null); return; }
            _nmcli(N.shareArgs(name), (out2, err2, code2) => done(code2 === 0 ? N.parseShare(out2) : null));
        });
    }
    // The VPN list from nmcli.
    function refreshVpns(): void {
        _nmcli(N.vpnListArgs(), (out, err, code) => { if (code === 0) vpns = N.parseVpns(out); });
    }
    // Enterprise networks and everything else: nm-connection-editor, else nmtui in a terminal.
    function openSettings(): void {
        Apps.spawn(["sh", "-c", 'command -v "$0" >/dev/null 2>&1', Apps._tool("nm-connection-editor")], (out, err, code) => {
            if (code === 0) Apps.exec(Apps._tool("nm-connection-editor"));
            else Apps.runInTerminal(Apps._tool("nmtui"));
        });
    }
    // Clear a failed attempt (the row collapsed).
    function clearAttempt(): void { if (attempt && attempt.phase === "failed") attempt = null; }
    // The backend's attempt results; a result for another SSID than the attempt's is ignored.
    function _connectFailed(ssid: string, reason: string): void {
        if (!attempt || attempt.ssid !== ssid || attempt.phase !== "connecting") return;
        attemptTimer.stop();
        attempt = N.failed(attempt, reason);
        // a new network's profile is not kept after a failure (P-13: no leftover profile)
        const n = networks.find(x => x.ssid === ssid);
        if (!attempt.hidden && !attempt.wasKnown && n && n.known) forget(ssid);
    }
    function _connected(ssid: string): void {
        if (!attempt || attempt.ssid !== ssid) return;
        attemptTimer.stop();
        attempt = null;
    }
    // An nmcli run (Apps.tool: the fake nmcli under APTUS_TEST) with its finish callback.
    function _nmcli(args: var, done: var): void {
        Apps.tool("nmcli", args, (out, err, code) => {
            if (code === 127) Log.info("service.network", "nmcli is not installed");
            if (done) done(out, err, code);
        });
    }
    // The SSIDs listed now, as one key.
    property string _ssidKey: ""
    function _ssids(): string { return networks.map(n => n.ssid).sort().join("\n"); }
    onNetworksChanged: if (scanning && _ssids() !== _ssidKey) scanning = false

    // Wi-Fi was switched off: the event "Wi-Fi off" (notch.md §7).
    function _wifiChanged(): void {
        if (_started && !wifiEnabled) SurfaceManager.post("event", S.wifiOffEvent());
    }

    LazyLoader {
        id: backend
        active: !root.testDouble
        component: NetworkBackend {}
    }
    LazyLoader {
        id: double
        active: root.testDouble
        component: NetworkDouble {}
    }
    Connections {
        target: root._b
        ignoreUnknownSignals: true
        function onConnectFailed(ssid: string, reason: string): void { root._connectFailed(ssid, reason); }
        function onConnected(ssid: string): void { root._connected(ssid); }
    }
    Connections {
        target: backend
        function onItemChanged(): void { if (Paths.test && backend.item) Log.error("service.network", "NetworkManager backend loaded in a test"); }
    }
    Timer {
        id: attemptTimer
        interval: Tokens.surfaces.deck.wifiConnectMaxMs
        onTriggered: if (root.attempt) root._connectFailed(root.attempt.ssid, "timeout")
    }
    Timer { id: scanTimer; interval: Tokens.surfaces.deck.wifiScanIntervalMs; repeat: true; onTriggered: root.scan() }
    Timer { id: scanNote; interval: Tokens.surfaces.deck.scanNoteMaxMs; onTriggered: root.scanning = false }
    // A hidden network's `connection up`, its secret written to stdin and stdin closed.
    Process {
        id: hiddenUp
        property string ssid: ""
        property string uuid: ""
        property string secret: ""
        function begin(s: string, u: string, p: string): void {
            ssid = s; uuid = u; secret = p;
            command = Apps.toolCommand("nmcli", N.upArgs(u, p !== ""));
            stdinEnabled = p !== "";
            running = true;
        }
        onStarted: {
            if (secret === "") return;
            try {
                write(N.secretLine(secret));
            } catch (e) {
                Log.info("service.network", "hidden network: " + e.message);    // names no secret
            } finally {
                secret = "";            // never kept, and stdin closes (nmcli ends instead of waiting)
                stdinEnabled = false;
            }
        }
        stderr: StdioCollector { id: hiddenErr }
    }
    Connections {
        target: hiddenUp
        function onExited(exitCode: int): void {
            if (exitCode === 0) { root._connected(hiddenUp.ssid); return; }
            root._connectFailed(hiddenUp.ssid, N.nmcliReason(hiddenErr.text));
            root._nmcli(N.deleteArgs(hiddenUp.uuid), null);
        }
    }
    Process {
        id: nmMonitor
        command: Apps.toolCommand("nmcli", ["monitor"])
        stdout: SplitParser { onRead: _ => vpnDebounce.restart() }
    }
    Timer { id: vpnDebounce; interval: 500; onTriggered: root.refreshVpns() }
    Timer { interval: 2000; running: true; onTriggered: root._started = true }
    Component.onCompleted: {
        refreshVpns();
        nmMonitor.running = true;
    }
}
