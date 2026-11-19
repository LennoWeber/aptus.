.pragma library
// The Network service's records and its nmcli side (surfaces/deck.md §8, §10, §11; probe P-13):
// Wi-Fi records from Quickshell.Networking's objects (or the test double's plain ones), security
// classes, connection failures, and the nmcli arguments and parsers for what the module lacks
// (IP address, link rate, the saved password for the QR code, VPNs, hidden networks).
// Tested by tests/qml/tst_s5_network.qml.
//
// A Wi-Fi record (Network.networks), one per SSID (the strongest access point):
//   { ssid, strength 0..100, security: "open" | "owe" | "wep" | "psk" | "sae" | "enterprise" |
//     "unknown", known: bool (a saved connection), connected: bool,
//     state: "connected" | "connecting" | "disconnecting" | "disconnected" }
// Security classes (what a click on an unknown network does): "none" (open, owe: connect),
//   "password" (wep, psk, sae: the password row), "enterprise" (802.1X: network settings),
//   "unknown" (treated as password).
//
// A module-shaped network (what wifiRecord reads; a Quickshell WifiNetwork or the double's plain
//   object): { name, signalStrength 0..1, security (WifiSecurityType), known, connected,
//   state (ConnectionState) }. The enum values come in a map (ENUMS shape):
//   { security: { <WifiSecurityType name>: value }, state: { <ConnectionState name>: value },
//     reason: { <ConnectionFailReason name>: value }, connectivity: { <NetworkConnectivity name>: value } }.
//
// A connection attempt (Network.attempt), or null:
//   { ssid, phase: "connecting" | "failed", error: "" | "Wrong password" | "Timed out" |
//     "Network lost" | "Could not connect", hidden: bool, startedAt: ms, wasKnown: bool }
// Failure reasons (the backend's connectFailed(ssid, reason)): "secrets" | "timeout" | "lost" |
//   "failed" | "unknown".
//
// Details of the current network (Network.details): { ssid, ip: "" | "192.168.1.23/24",
//   rate: "" | "866 Mbit/s", loading: bool }.
// A VPN record (Network.vpns; Spotlight reads `name`): { name, type: "vpn" | "wireguard", active }.
//
// The test double's file ($APTUS_SYSFS/aptus-test-network.json, tests/e2e/s5env.py): the
// "hardware"; the double and the fake nmcli both read and write it.
//   { backend: bool (NetworkManager answers), hasWifi: bool, wifiEnabled: bool,
//     wifiHardwareEnabled: bool (false: rfkill hard block), connectivity: "full" | "limited" |
//     "portal" | "none", wired: bool (a connected wired device), scanner: bool (the double
//     writes whether the page has the scanner on),
//     networks: [{ ssid, strength, security, known, connected, state }],
//     passwords: { ssid: psk } (the right password; known networks connect without one),
//     outcomes: { ssid: "secrets" | "timeout" | "lost" | "failed" } (a forced failure),
//     connectMs: int (how long "Connecting…" lasts),
//     ip: "", rate: "", vpns: [{ name, type, active }], hidden: { ssid: psk } (networks only an
//     explicit hidden connect finds) }

// The security classes and the failure texts (§8: the row says why).
var SECURITY_CLASS = { open: "none", owe: "none", wep: "password", psk: "password", sae: "password",
                       enterprise: "enterprise", unknown: "password" }
var FAILURE_TEXT = { secrets: "Wrong password", timeout: "Timed out", lost: "Network lost",
                     failed: "Could not connect", unknown: "Could not connect" }
// WifiSecurityType names → security (Quickshell.Networking 0.3.2).
var SECURITY_OF = { Open: "open", Owe: "owe", StaticWep: "wep", DynamicWep: "enterprise", WpaPsk: "psk",
                    Wpa2Psk: "psk", Sae: "sae", WpaEap: "enterprise", Wpa2Eap: "enterprise",
                    Wpa3SuiteB192: "enterprise", Leap: "enterprise", Unknown: "unknown" }
// ConnectionFailReason names → failure reasons.
var REASON_OF = { NoSecrets: "secrets", WifiAuthTimeout: "timeout", WifiNetworkLost: "lost",
                  WifiClientDisconnected: "secrets", WifiClientFailed: "failed", Unknown: "unknown" }
// ConnectionState names → state.
var STATE_OF = { Connected: "connected", Connecting: "connecting", Disconnecting: "disconnecting",
                 Disconnected: "disconnected", Unknown: "disconnected" }

// The Wi-Fi record of a module-shaped network.
function wifiRecord(network, enums) {
    return {
        ssid: String(network.name || ""),
        strength: Math.max(0, Math.min(100, Math.round((Number(network.signalStrength) || 0) * 100))),
        security: securityOf(network.security, enums),
        known: network.known === true,
        connected: network.connected === true,
        state: STATE_OF[enumName(enums.state, network.state)] || "disconnected"
    }
}
// The records of a device's networks: one per SSID (connected, else strongest), hidden SSIDs ("")
// left out, sorted by strength.
function records(networks, enums) {
    var bySsid = {}, out = []
    for (var i = 0; i < networks.length; i++) {
        var r = wifiRecord(networks[i], enums)
        if (r.ssid === "") continue
        var had = bySsid[r.ssid]
        if (had === undefined) { bySsid[r.ssid] = out.length; out.push(r); continue }
        var o = out[had]
        if ((r.connected && !o.connected) || (r.connected === o.connected && r.strength > o.strength)) {
            r.known = r.known || o.known
            out[had] = r
        } else {
            o.known = o.known || r.known
        }
    }
    out.sort(function (a, b) { return b.strength - a.strength || (a.ssid < b.ssid ? -1 : a.ssid > b.ssid ? 1 : 0) })
    return out
}
// The name in an enum map of a value ("" when not found).
function enumName(map, value) {
    if (!map) return ""
    for (var k in map) if (map[k] === value) return k
    return ""
}
// Security of a WifiSecurityType value; its class.
function securityOf(value, enums) { return SECURITY_OF[enumName(enums.security, value)] || "unknown" }
function securityClass(security) {
    invariant(own(SECURITY_CLASS, security), "unknown security " + security)
    return SECURITY_CLASS[security]
}
// The failure reason of a ConnectionFailReason value; its text.
function reasonOf(value, enums) { return REASON_OF[enumName(enums.reason, value)] || "unknown" }
function failureText(reason) {
    invariant(own(FAILURE_TEXT, reason), "unknown failure reason " + reason)
    return FAILURE_TEXT[reason]
}
// "full" | "limited" | "portal" | "none" | "unknown" of a NetworkConnectivity value.
function connectivityOf(value, enums) {
    var name = enumName(enums.connectivity, value)
    return name === "" ? "unknown" : name.toLowerCase()
}
// The UTF-8 length of a text (an SSID is at most 32 bytes).
function utf8Length(text) {
    var n = 0
    for (var i = 0; i < text.length; i++) {
        var c = text.charCodeAt(i)
        if (c < 0x80) n += 1
        else if (c < 0x800) n += 2
        else if (c >= 0xd800 && c <= 0xdbff) { n += 4; i++ }
        else n += 3
    }
    return n
}
// An attempt starting now; the same attempt failed with a reason.
function attempt(ssid, hidden, wasKnown, now) {
    invariant(typeof ssid === "string" && ssid !== "" && utf8Length(ssid) <= 32, "not an SSID: " + ssid)
    invariant(now > 0, "no time")
    return { ssid: ssid, phase: "connecting", error: "", reason: "", hidden: hidden === true, startedAt: now,
             wasKnown: wasKnown === true }
}
function failed(current, reason) {
    invariant(current !== null && typeof current === "object", "no attempt to fail")
    invariant(own(FAILURE_TEXT, reason), "unknown failure reason " + reason)
    return { ssid: current.ssid, phase: "failed", error: FAILURE_TEXT[reason], reason: reason, hidden: current.hidden,
             startedAt: current.startedAt, wasKnown: current.wasKnown }
}
// One nmcli terse line split at unescaped ":" (nmcli -t escapes ":" and "\").
function splitTerse(line) {
    var out = [], cur = ""
    for (var i = 0; i < line.length; i++) {
        var ch = line[i]
        if (ch === "\\" && i + 1 < line.length) { cur += line[++i]; continue }
        if (ch === ":") { out.push(cur); cur = ""; continue }
        cur += ch
    }
    out.push(cur)
    return out
}
// The Wi-Fi device's IPv4 address: arguments and the parser of their output.
function detailsArgs() { return ["-t", "-f", "GENERAL.TYPE,GENERAL.CONNECTION,IP4.ADDRESS", "device", "show"] }
// { connection, ip } of the first Wi-Fi device with a connection ({ "", "" } when none).
function parseDetails(text) {
    var blocks = String(text).split(/\n\s*\n/)
    for (var i = 0; i < blocks.length; i++) {
        var f = {}, lines = blocks[i].split("\n")
        for (var j = 0; j < lines.length; j++) {
            var at = lines[j].indexOf(":")
            if (at < 0) continue
            var key = lines[j].slice(0, at)
            if (!(key in f)) f[key] = lines[j].slice(at + 1)
        }
        if (f["GENERAL.TYPE"] === "wifi" && (f["GENERAL.CONNECTION"] || "") !== "")
            return { connection: f["GENERAL.CONNECTION"], ip: f["IP4.ADDRESS[1]"] || "" }
    }
    return { connection: "", ip: "" }
}
// The connected access point's rate (no new scan).
function rateArgs() { return ["-t", "-f", "IN-USE,SSID,RATE", "device", "wifi", "list", "--rescan", "no"] }
function parseRate(text) {
    var lines = String(text).split("\n")
    for (var i = 0; i < lines.length; i++) {
        var f = splitTerse(lines[i])
        if (f.length >= 3 && f[0] === "*") return f[f.length - 1]
    }
    return ""
}
// The active Wi-Fi connection's name, then its saved password (-s shows secrets).
function activeArgs() { return ["-t", "-f", "NAME,TYPE", "connection", "show", "--active"] }
function parseActiveWifi(text) {
    var lines = String(text).split("\n")
    for (var i = 0; i < lines.length; i++) {
        var f = splitTerse(lines[i])
        if (f.length >= 2 && f[f.length - 1] === "802-11-wireless") return f.slice(0, -1).join(":")
    }
    return ""
}
// What the QR code needs of a saved connection, one value per line (-s shows secrets).
function shareArgs(connection) {
    invariant(typeof connection === "string" && connection !== "", "no connection name")
    // --escape no: -g escapes ":" and "\\" otherwise, and a password "pa:ss" would reach the QR
    // code as "pa\\:ss" (phase-7 review); one value per line, so nothing needs escaping
    return ["-s", "--escape", "no", "-g", "802-11-wireless.ssid,802-11-wireless.hidden,802-11-wireless-security.key-mgmt,"
            + "802-11-wireless-security.psk,802-11-wireless-security.wep-key0", "connection", "show", "id", connection]
}
// { ssid, hidden, security: "WPA" | "WEP" | "nopass", password } for qr.js, or null when the
// network cannot be shared (802.1X, or a secured one without a saved secret).
function parseShare(text) {
    var v = String(text).split("\n")
    var ssid = v[0] || "", hidden = v[1] === "yes", mgmt = v[2] || "", psk = v[3] || "", wep = v[4] || ""
    if (ssid === "") return null
    if (mgmt === "" || mgmt === "owe") return { ssid: ssid, hidden: hidden, security: "nopass", password: "" }
    if (mgmt === "none") return wep !== "" ? { ssid: ssid, hidden: hidden, security: "WEP", password: wep } : null
    if ((mgmt === "wpa-psk" || mgmt === "sae") && psk !== "") return { ssid: ssid, hidden: hidden, security: "WPA", password: psk }
    return null
}
// VPN and WireGuard connections: list, up, down.
function vpnListArgs() { return ["-t", "-f", "NAME,TYPE,ACTIVE", "connection", "show"] }
function parseVpns(text) {
    var out = [], lines = String(text).split("\n")
    for (var i = 0; i < lines.length; i++) {
        var f = splitTerse(lines[i])
        if (f.length < 3) continue
        var type = f[f.length - 2]
        if (type !== "vpn" && type !== "wireguard") continue
        out.push({ name: f.slice(0, -2).join(":"), type: type, active: f[f.length - 1] === "yes" })
    }
    out.sort(function (a, b) { return a.name < b.name ? -1 : a.name > b.name ? 1 : 0 })
    return out
}
function vpnUpArgs(name) {
    invariant(typeof name === "string" && name !== "", "no VPN name")
    return ["connection", "up", "id", name]
}
function vpnDownArgs(name) {
    invariant(typeof name === "string" && name !== "", "no VPN name")
    return ["connection", "down", "id", name]
}
// A hidden network: a profile added without its secret, then brought up with the password on
// nmcli's stdin (`passwd-file /dev/stdin`: never on a command line, which every process can read);
// a failed new profile is deleted again by its uuid.
function hiddenAddArgs(ssid, secured) {
    invariant(typeof ssid === "string" && ssid !== "" && utf8Length(ssid) <= 32, "not an SSID: " + ssid)
    var args = ["connection", "add", "type", "wifi", "ifname", "*", "con-name", ssid, "ssid", ssid,
                "802-11-wireless.hidden", "yes"]
    if (secured) args.push("wifi-sec.key-mgmt", "wpa-psk")
    return args
}
// The uuid in `connection add`'s answer ("Connection 'x' (<uuid>) successfully added."), or "".
function parseAdded(text) {
    var m = /\(([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})\) successfully added/.exec(String(text))
    return m ? m[1] : ""
}
function upArgs(uuid, withSecret) {
    invariant(/^[0-9a-f-]{36}$/.test(uuid), "not a connection uuid: " + uuid)
    var args = ["--wait", "40", "connection", "up", "uuid", uuid]
    if (withSecret) args.push("passwd-file", "/dev/stdin")
    return args
}
function deleteArgs(uuid) {
    invariant(/^[0-9a-f-]{36}$/.test(uuid), "not a connection uuid: " + uuid)
    return ["connection", "delete", "uuid", uuid]
}
// The passwd-file line nmcli reads from its stdin.
function secretLine(password) {
    invariant(typeof password === "string" && password !== "" && password.indexOf("\n") < 0, "a password with a newline")
    return "802-11-wireless-security.psk:" + password + "\n"
}
// The failure reason in an nmcli error text.
function nmcliReason(stderr) {
    var t = String(stderr)
    if (/[Ss]ecrets were required|802-1x|psk: property is invalid|[Pp]assword/.test(t)) return "secrets"
    if (/[Tt]imeout|timed out/.test(t)) return "timeout"
    if (/No network with SSID|not found/.test(t)) return "lost"
    return "failed"
}

// Invariants (phase 6): they throw "network invariant: …".
function invariant(cond, message) { if (!cond) throw new Error("network invariant: " + message) }
// A key of the map itself (not of Object.prototype: "toString" is no security).
function own(map, key) { return Object.prototype.hasOwnProperty.call(map, key) }
