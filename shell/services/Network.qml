pragma Singleton
// Network: devices, Wi-Fi list, connect, VPN.
// Owner: S3 (status), S5 (Wi-Fi pages, VPN).
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Networking
import qs.core
import "js/status.js" as S

Singleton {
    id: root

    // the Wi-Fi list (S5): Wi-Fi records (services/js/network.js), one per SSID
    property var networks: []
    // NetworkManager's VPN and WireGuard connections: [{ name, type: "vpn" | "wireguard", active }]
    property var vpns: []
    property bool airplane: false

    // ── S5: the Deck's Wi-Fi page and tile (surfaces/deck.md §3, §8, §11) ──
    // A Wi-Fi device exists.
    readonly property bool hasWifi: false
    // False while the radio is blocked by the hardware switch (an rfkill hard block, §11).
    readonly property bool wifiHardwareEnabled: true
    // A scan is running (the page's quiet "Scanning" in its header). The module only says whether
    // the scanner is enabled (WifiDevice.scannerEnabled, on as long as the page asks), not whether
    // a scan runs: the service sets this from a scan request until the list next changes (the
    // scan's results) or deck.scanNoteMaxMs pass.
    property bool scanning: false
    // The connection attempt in progress or failed last (network.js attempt), or null.
    property var attempt: null
    // The current network's details, read when its row expands (network.js details).
    property var details: ({ ssid: "", ip: "", rate: "", loading: false })
    // Under APTUS_TEST: the file double (services/doubles/NetworkDouble.qml) instead of
    // NetworkManager, which a test never touches (S3 read the real one; S5 drives it).
    readonly property bool testDouble: Paths.test
    // The backend, chosen once: NetworkBackend (Quickshell.Networking) or the double; both have
    // the interface of NetworkBackend.qml.
    readonly property var _b: null
    // The real backend's object (the LazyLoader's item; null under APTUS_TEST, where it is never
    // loaded).
    readonly property var _realBackend: null
    // Invariant (phase 6): a test shell never writes NetworkManager. Every write path starts with
    // `if (_refused(what)) return;`: under APTUS_TEST with the real backend loaded it is refused
    // and logged (as Audio's).
    function _refused(what: string): bool {
        if (!Paths.test || !_realBackend) return false;
        Log.error("service.network", what + " refused in a test (NetworkManager backend loaded)");
        return true;
    }
    // How many pages ask for scans now (setScanning): the scanner runs while it is above 0.
    property int _scanUsers: 0

    // TODO(phase): the status below reads the backend (_b: NetworkBackend, or the double under
    // APTUS_TEST) instead of the Networking singleton; the device lookups move into NetworkBackend.
    // Found by the probe (phase 5):
    // NetworkManager's devices, the Wi-Fi device, a connected wired device and the connected
    // Wi-Fi network (null when none).
    readonly property var _devices: Networking.devices.values
    readonly property var _wifiDevice: _devices.find(d => d.type === DeviceType.Wifi) || null
    readonly property var _wired: _devices.find(d => d.type === DeviceType.Wired && d.connected) || null
    readonly property var _wifiNet: _wifiDevice ? (_wifiDevice.networks.values.find(n => n.connected) || null) : null
    readonly property bool online: Networking.connectivity === NetworkConnectivity.Full
        || Networking.connectivity === NetworkConnectivity.Limited || Networking.connectivity === NetworkConnectivity.Portal
    readonly property bool wifiEnabled: Networking.wifiEnabled
    // "wifi" | "ethernet" | "none"
    readonly property string kind: _wired ? "ethernet" : (_wifiNet ? "wifi" : "none")
    readonly property string ssid: _wifiNet ? _wifiNet.name : ""
    // 0..100
    readonly property int strength: _wifiNet ? Math.round(_wifiNet.signalStrength * 100) : 0
    // From a read-only `nmcli -t -f NAME,TYPE connection show --active`, at start and after a
    // long-running `nmcli monitor` prints (debounced; no nmcli: no VPN).
    property bool vpnActive: false
    property string vpnName: ""
    // The service works (S3: status) once Networking has a backend.
    readonly property bool available: Networking.backend !== NetworkBackendType.None
    // The connection at start makes no event: the first state after start is taken as it is.
    property bool _started: false
    onWifiEnabledChanged: _wifiChanged()
    // Right click on the bar's network item (bar.md §6); refused under Paths.test.
    // TODO(phase): through _b (the double under APTUS_TEST takes it; the real module is never
    // loaded there, so the refusal becomes the invariant's); refused while hard-blocked.
    function setWifiEnabled(on: bool): void {
        if (Paths.test) { Log.info("service.network", "setWifiEnabled refused under the test"); return; }
        Networking.wifiEnabled = on;
    }
    // TODO(phase): airplane = Wi-Fi and Bluetooth off together (Spotlight's "Airplane mode").
    function setAirplane(on: bool): void { Log.info("service.network", "setAirplane: not available yet"); }
    // TODO(phase): nmcli connection up / down (network.js), then refreshVpns.
    function connectVpn(name: string): void { Log.info("service.network", "connectVpn: not available yet"); }
    // Take a VPN down: `name`, or (omitted, Spotlight) the active one.
    function disconnectVpn(name: var): void { Log.info("service.network", "disconnectVpn: not available yet"); }
    // Connect to a network; password "" for known or open ones.
    // TODO(phase): start `attempt`, then _b.connect / connectWithPsk; ends in _connected / _connectFailed.
    function connect(ssid: string, password: string): void { Log.info("service.network", "connect: not available yet"); }

    // ── S5 ──
    // A page that shows the list asks for scans (on: one more asker; off: one less): a scan at
    // once, then every deck.wifiScanIntervalMs while anyone asks.
    function setScanning(on: bool): void { throw new Error("not implemented"); }
    // One scan now (the scanner on until the next tick).
    function scan(): void { throw new Error("not implemented"); }
    // Connect to a hidden network by name (nmcli: the module cannot); password "" for an open one.
    function connectHidden(ssid: string, password: string): void { throw new Error("not implemented"); }
    function disconnect(ssid: string): void { throw new Error("not implemented"); }
    // Forget a saved network (the Forget button of the current one, a failed new one).
    function forget(ssid: string): void { throw new Error("not implemented"); }
    // Read the current network's IP and rate into `details` (its row expands).
    function refreshDetails(): void { throw new Error("not implemented"); }
    // The current network's QR payload (qr.js wifiPayload) to `done(payload)`, "" when the
    // password cannot be read.
    function sharePayload(done: var): void { throw new Error("not implemented"); }
    // The VPN list from nmcli.
    function refreshVpns(): void { throw new Error("not implemented"); }
    // Enterprise networks and everything else: nm-connection-editor, else nmtui in a terminal.
    function openSettings(): void { throw new Error("not implemented"); }
    // Clear a failed attempt (the row collapsed).
    function clearAttempt(): void { throw new Error("not implemented"); }
    // The backend's attempt results.
    function _connectFailed(ssid: string, reason: string): void { throw new Error("not implemented"); }
    function _connected(ssid: string): void { throw new Error("not implemented"); }
    // An nmcli run (Apps._tool) with its finish callback (out, err, code).
    function _nmcli(args: var, done: var): void { throw new Error("not implemented"); }

    // The output of `nmcli -t -f NAME,TYPE connection show --active` (status.js vpnFrom; Networking
    // has no VPN device type): vpnActive, vpnName.
    function _readVpn(text: string): void {
        vpnName = S.vpnFrom(text);
        vpnActive = vpnName !== "";
    }
    // Wi-Fi was switched off: the event "Wi-Fi off" (notch.md §7).
    function _wifiChanged(): void {
        if (_started && !wifiEnabled) SurfaceManager.post("event", S.wifiOffEvent());
    }

    // TODO(phase): both through Apps._tool("nmcli") (the fake nmcli under APTUS_TEST); the
    // monitor's events also refresh the VPN list (refreshVpns).
    Run {
        id: vpnRead
        command: ["nmcli", "-t", "-f", "NAME,TYPE", "connection", "show", "--active"]
        onFinished: (stdout, stderr, code) => { if (code >= 0) root._readVpn(stdout); }
    }
    Process {
        id: nmMonitor
        command: ["nmcli", "monitor"]
        stdout: SplitParser { onRead: _ => vpnDebounce.restart() }
    }
    Timer { id: vpnDebounce; interval: 500; onTriggered: vpnRead.start() }
    Timer { interval: 2000; running: true; onTriggered: root._started = true }
    // TODO(phase): the backend (LazyLoader of NetworkBackend, never active under APTUS_TEST) or
    // NetworkDouble; their connect results to _connected / _connectFailed; the scan timer
    // (deck.wifiScanIntervalMs while _scanUsers > 0); the attempt's time limit
    // (deck.wifiConnectMaxMs); networks bound to _b.networks.
    Component.onCompleted: {
        vpnRead.start();
        nmMonitor.running = true;
    }
}
