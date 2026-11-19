// services/js/network.js: Wi-Fi records from module-shaped networks, security classes, attempts,
// and the nmcli arguments and parsers (surfaces/deck.md §8, §10; probe P-13).
import QtQuick
import QtTest
import "../../shell/services/js/network.js" as N

TestCase {
    name: "s5network"

    // The enum maps the service builds from Quickshell.Networking (values made up here).
    readonly property var enums: ({
        security: { Open: 10, Owe: 9, StaticWep: 6, DynamicWep: 5, WpaPsk: 4, Wpa2Psk: 3, Sae: 1, Wpa2Eap: 2,
                    WpaEap: 7, Wpa3SuiteB192: 0, Leap: 8, Unknown: 11 },
        state: { Unknown: 0, Connecting: 1, Connected: 2, Disconnecting: 3, Disconnected: 4 },
        reason: { Unknown: 0, NoSecrets: 1, WifiClientDisconnected: 2, WifiClientFailed: 3, WifiAuthTimeout: 4,
                  WifiNetworkLost: 5 },
        connectivity: { Unknown: 0, None: 1, Portal: 2, Limited: 3, Full: 4 }
    })
    function net(name, strength, security, extra) {
        return Object.assign({ name: name, signalStrength: strength, security: enums.security[security], known: false,
                               connected: false, state: enums.state.Disconnected }, extra || {})
    }

    function test_records_one_per_ssid_sorted_by_strength() {
        const r = N.records([net("Cafe", 0.42, "Open"), net("", 0.9, "Wpa2Psk"),
                             net("Home", 0.6, "Wpa2Psk", { known: true }),
                             net("Home", 0.81, "Wpa2Psk", { connected: true, state: enums.state.Connected }),
                             net("Lab", 0.7, "Wpa2Eap")], enums)
        compare(r.map(x => x.ssid), ["Home", "Lab", "Cafe"])
        compare(r[0].strength, 81)
        verify(r[0].connected && r[0].known, "the connected AP wins and keeps known")
        compare(r[0].state, "connected")
        compare(r[1].security, "enterprise")
        compare(r[2].security, "open")
    }
    function test_security_classes() {
        compare(N.securityOf(enums.security.DynamicWep, enums), "enterprise")
        compare(N.securityOf(enums.security.StaticWep, enums), "wep")
        compare(N.securityOf(enums.security.Sae, enums), "sae")
        compare(N.securityOf(99, enums), "unknown")
        compare(N.securityClass("owe"), "none")
        compare(N.securityClass("sae"), "password")
        compare(N.securityClass("unknown"), "password")
        compare(N.securityClass("enterprise"), "enterprise")
    }
    function test_reasons_and_connectivity() {
        compare(N.reasonOf(enums.reason.NoSecrets, enums), "secrets")
        compare(N.reasonOf(enums.reason.WifiClientDisconnected, enums), "secrets")
        compare(N.reasonOf(enums.reason.WifiAuthTimeout, enums), "timeout")
        compare(N.reasonOf(42, enums), "unknown")
        compare(N.failureText("lost"), "Network lost")
        compare(N.connectivityOf(enums.connectivity.Portal, enums), "portal")
        compare(N.connectivityOf(7, enums), "unknown")
    }
    function test_attempt_and_failure() {
        const a = N.attempt("Neighbour", false, false, 1000)
        compare(a.phase, "connecting")
        const f = N.failed(a, "secrets")
        compare(f.phase, "failed")
        compare(f.error, "Wrong password")
        compare(f.ssid, "Neighbour")
        compare(f.startedAt, 1000)
        compare(a.phase, "connecting", "failed() copies")
        compare(N.utf8Length("Café"), 5)
    }
    function test_terse_split_unescapes() {
        compare(N.splitTerse("*:My\\:Net:1170 Mbit/s"), ["*", "My:Net", "1170 Mbit/s"])
        compare(N.splitTerse("a\\\\:b"), ["a\\", "b"])
    }
    function test_details_rate_and_active() {
        const show = "GENERAL.TYPE:ethernet\nGENERAL.CONNECTION:\n\nGENERAL.TYPE:wifi\nGENERAL.CONNECTION:Home\n"
                   + "IP4.ADDRESS[1]:192.168.178.46/24\nIP4.ADDRESS[2]:10.0.0.2/8\n\nGENERAL.TYPE:loopback\nGENERAL.CONNECTION:lo\n"
        compare(N.parseDetails(show), { connection: "Home", ip: "192.168.178.46/24" })
        compare(N.parseDetails("GENERAL.TYPE:wifi\nGENERAL.CONNECTION:\n"), { connection: "", ip: "" })
        compare(N.parseRate(" :Cafe:54 Mbit/s\n*:Home:1170 Mbit/s\n*:Home:866 Mbit/s\n"), "1170 Mbit/s")
        compare(N.parseRate(""), "")
        compare(N.parseActiveWifi("Wired:802-3-ethernet\nHome\\:5G:802-11-wireless\n"), "Home:5G")
        compare(N.rateArgs(), ["-t", "-f", "IN-USE,SSID,RATE", "device", "wifi", "list", "--rescan", "no"])
    }
    function test_share_reads_the_saved_secret() {
        compare(N.shareArgs("Home").slice(0, 5), ["-s", "--escape", "no", "-g", N.shareArgs("Home")[4]])
        compare(N.parseShare("Home\nno\nwpa-psk\npa:ss\\w\n\n").password, "pa:ss\\w", "unescaped (--escape no)")
        compare(N.parseShare("Home\nno\nwpa-psk\nsecret pass\n\n"),
                { ssid: "Home", hidden: false, security: "WPA", password: "secret pass" })
        compare(N.parseShare("Attic\nyes\nsae\nx\n\n").hidden, true)
        compare(N.parseShare("Cafe\nno\n\n\n\n").security, "nopass")
        compare(N.parseShare("Old\nno\nnone\n\nabcde\n").security, "WEP")
        compare(N.parseShare("Lab\nno\nwpa-eap\n\n\n"), null)
        compare(N.parseShare("Home\nno\nwpa-psk\n\n\n"), null, "a PSK network without a saved secret")
    }
    function test_vpns() {
        const v = N.parseVpns("Home:802-11-wireless:yes\nwork:vpn:no\nwg0:wireguard:yes\nTun\\:x:vpn:no\n")
        compare(v.map(x => x.name), ["Tun:x", "wg0", "work"])
        compare(v[1].active, true)
        compare(N.vpnUpArgs("work"), ["connection", "up", "id", "work"])
        compare(N.vpnDownArgs("work"), ["connection", "down", "id", "work"])
    }
    function test_hidden_network_secret_goes_through_stdin() {
        const add = N.hiddenAddArgs("Attic", true)
        verify(add.indexOf("802-11-wireless.hidden") > 0)
        verify(add.join(" ").indexOf("psk ") < 0, "no secret on the command line")
        compare(N.hiddenAddArgs("Attic", false).indexOf("wifi-sec.key-mgmt"), -1)
        const uuid = "0f3b1c9e-6e2a-4c55-9a43-1d2e3f4a5b6c"
        compare(N.parseAdded("Connection 'Attic' (" + uuid + ") successfully added.\n"), uuid)
        compare(N.parseAdded("Error: failed"), "")
        compare(N.upArgs(uuid, true).slice(-2), ["passwd-file", "/dev/stdin"])
        compare(N.upArgs(uuid, false).indexOf("passwd-file"), -1)
        compare(N.secretLine("p:w"), "802-11-wireless-security.psk:p:w\n")
        compare(N.deleteArgs(uuid), ["connection", "delete", "uuid", uuid])
    }
    function test_nmcli_reasons() {
        compare(N.nmcliReason("Error: Connection activation failed: Secrets were required, but not provided."), "secrets")
        compare(N.nmcliReason("Error: Timeout expired (40 seconds)"), "timeout")
        compare(N.nmcliReason("Error: No network with SSID 'x' found."), "lost")
        compare(N.nmcliReason("Error: something else"), "failed")
    }
}
