// surfaces/deck/js/pages.js: the Wi-Fi and Bluetooth lists and clicks, pairing views, the sound
// sections, night-light texts, battery details, idle steppers, a page's keyboard rows.
import QtQuick
import QtTest
import "../../shell/surfaces/deck/js/pages.js" as P

TestCase {
    name: "deckpages"

    readonly property var wifiOrder: ["current", "known", "other", "more"]
    function net(ssid, strength, security, extra) {
        return Object.assign({ ssid: ssid, strength: strength, security: security, known: false, connected: false,
                               state: "disconnected" }, extra || {})
    }
    function dev(address, extra) {
        return Object.assign({ address: address, name: "Dev " + address.slice(-2), glyph: "bluetooth", paired: false,
                               trusted: false, connected: false, state: "disconnected", battery: -1 }, extra || {})
    }

    function test_page_records() {
        compare(P.page("network").title, "Wi-Fi")
        compare(P.page("display").switchName, "")
        compare(P.page("wifi"), null)
        compare(P.page("toString"), null)
    }
    function test_wifi_sections_and_clicks() {
        const nets = [net("Home", 80, "psk", { known: true, connected: true, state: "connected" }), net("Cafe", 60, "open"),
                      net("Office", 40, "psk", { known: true }), net("Lab", 35, "enterprise"), net("Neighbour", 30, "sae")]
        const s = P.wifiSections(nets, null)
        P.checkSections(s, wifiOrder)
        compare(s.map(x => x.id), ["current", "known", "other", "more"])
        compare(s[1].title, "Known networks")
        const rows = {}
        s.forEach(x => x.rows.forEach(r => rows[r.label] = r))
        compare(P.wifiClick(rows.Home, null), "details")
        compare(P.wifiClick(rows.Office, null), "connect")
        compare(P.wifiClick(rows.Cafe, null), "connect")
        compare(P.wifiClick(rows.Lab, null), "enterprise")
        compare(P.wifiClick(rows.Neighbour, null), "password")
        compare(P.wifiClick(rows["Other…"], null), "hidden")
        compare(P.wifiClick(rows.Neighbour, { id: "wifi:Neighbour", mode: "password" }), "collapse")
        compare(rows.Office.subtitle, "Saved")
        verify(rows.Office.known && !rows.Neighbour.known)
    }
    function test_wifi_attempt_subtitles() {
        let s = P.wifiSections([net("Neighbour", 30, "sae")], { ssid: "Neighbour", phase: "connecting", hidden: false, error: "" })
        compare(s[0].rows[0].subtitle, "Connecting…")
        s = P.wifiSections([net("Neighbour", 30, "sae")], { ssid: "Neighbour", phase: "failed", hidden: false, error: "Wrong password" })
        compare(s[0].rows[0].subtitle, "Wrong password")
        s = P.wifiSections([], { ssid: "Attic", phase: "failed", hidden: true, error: "Network lost" })
        compare(s.map(x => x.id), ["more"])
        compare(s[0].rows[0].subtitle, "Network lost")
    }
    function test_vpn_rows() {
        compare(P.vpnRows([{ name: "work", type: "vpn", active: true }]), [{ id: "vpn:work", name: "work", active: true, glyph: "vpn_key" }])
    }
    function test_bluetooth_sections_and_pairing_views() {
        const devs = [dev("AA:BB:CC:DD:EE:01", { paired: true, connected: true, state: "connected", battery: 70 }),
                      dev("AA:BB:CC:DD:EE:02", { paired: true }), dev("AA:BB:CC:DD:EE:03"), dev("AA:BB:CC:DD:EE:04")]
        let s = P.btSections(devs, false, null)
        compare(s.map(x => x.id), ["connected", "paired"])
        compare(s[0].rows[0].subtitle, "Connected · 70 %")
        s = P.btSections(devs, true, null)
        compare(s[2].title, "Nearby")
        compare(s[2].rows.length, 2)
        // the delegates' ids and a row by id (wave-3 simplify: rowIn, sectionIds)
        compare(P.sectionIds(s), ["bt:AA:BB:CC:DD:EE:01", "title:paired", "bt:AA:BB:CC:DD:EE:02", "title:nearby",
                                  "bt:AA:BB:CC:DD:EE:03", "bt:AA:BB:CC:DD:EE:04"])
        compare(P.rowIn(s, "bt:AA:BB:CC:DD:EE:03").address, "AA:BB:CC:DD:EE:03")
        compare(P.rowIn(s, "bt:nothing"), null)
        compare(P.sectionIds([]), [])
        const pairing = { address: "AA:BB:CC:DD:EE:03", phase: "starting", passkey: "", error: "" }
        s = P.btSections(devs, false, pairing)
        compare(s[2].rows.map(r => r.address), ["AA:BB:CC:DD:EE:03"], "the device being paired stays listed")
        compare(s[2].rows[0].subtitle, "Pairing…")
        verify(s[2].rows[0].busy)
        compare(P.pairingView(pairing, "AA:BB:CC:DD:EE:03").phase, "pairing")
        compare(P.pairingView(Object.assign({}, pairing, { phase: "confirm", passkey: "048213" }), "AA:BB:CC:DD:EE:03"),
                { phase: "confirm", passkey: "048213", error: "" })
        compare(P.pairingView(Object.assign({}, pairing, { phase: "done" }), "AA:BB:CC:DD:EE:03"), null)
        compare(P.pairingView(pairing, "AA:BB:CC:DD:EE:04"), null)
    }
    function test_bluetooth_menu() {
        const m = P.btMenu({ connected: true, trusted: false })
        compare(m.map(r => r.id || "-"), ["bt:disconnect", "bt:rename", "bt:trust", "-", "bt:forget"])
        verify(m[4].risk && m[4].confirm !== "")
        compare(P.btMenu({ connected: false, trusted: true })[0].id, "bt:connect")
    }
    function test_sound_sections_and_profiles() {
        const s = P.sound([{ id: 51, description: "Speakers", glyph: "speaker", isDefault: true, deviceId: 44, volume: 0.5, muted: false }],
                          [{ id: 52, description: "Mic", glyph: "mic", isDefault: false, deviceId: -1, volume: 0.7, muted: true }],
                          [{ id: 70, app: "Firefox", icon: "firefox", volume: 1, muted: false, input: false }])
        compare(s.outputs[0].id, "sink:51")
        verify(s.outputs[0].current && s.outputs[0].hasProfiles)
        verify(!s.inputs[0].hasProfiles && s.inputs[0].muted)
        compare(s.apps[0].id, "stream:70")
        compare(P.profileMenu([{ index: 1, description: "Analog", current: true }]), [{ id: "profile:1", label: "Analog", checked: true }])
    }
    function test_night_light_texts() {
        const start = new Date(2026, 10, 17, 17, 6)
        const sun = { sunrise: new Date(2026, 10, 17, 7, 48), sunset: new Date(2026, 10, 17, 16, 22) }
        compare(P.nightLight({ active: true, temperature: 4000, plan: null }, { schedule: "off" }, null).state, "4000 K")
        const t = P.nightLight({ active: false, temperature: 0, plan: { nextStart: start } }, { schedule: "sunset" }, sun)
        compare(t.state, "Auto · from 17:06")
        compare(t.sun, "Sunset 16:22 · sunrise 07:48")
        compare(P.nightLight({ active: false, plan: { nextStart: start } }, { schedule: "off" }, null).state, "Off")
    }
    function test_ddc_rows_and_battery_rows() {
        compare(P.ddcRows([{ bus: 7, connector: "DP-1", model: "x", brightness: 40 }, { bus: 8, connector: "", model: "M", brightness: -1 }]),
                [{ id: "ddc:7", bus: 7, name: "DP-1", value: 40 }])
        const rows = P.batteryRows({ present: true, percentage: 64.4, charging: false, timeToEmpty: 11400 },
                                   { energyRate: 8.4, health: 93, cycleCount: 112, state: "discharging" })
        compare(rows.map(r => r.label), ["Charge", "State", "Time left", "Energy rate", "Health", "Cycles"])
        compare(rows.map(r => r.value), ["64 %", "Discharging", "3 h 10 min", "8.4 W", "93 %", "112"])
        compare(P.batteryRows({ present: false }, {}), [])
        compare(P.batteryRows({ present: true, percentage: 50, charging: false, timeToEmpty: 0 },
                              { energyRate: 0, health: -1, cycleCount: -1, state: "unknown" }).length, 1)
    }
    function test_idle_steppers() {
        const idle = { dimAfter: 120, lockAfter: 300, screenOffAfter: 600 }
        const lock = P.idleStepper("idle.lockAfter", "Lock after", 300, idle)
        compare(lock.steps, [3, 5, 10, 0])
        compare(lock.text, "5 min")
        const off = P.idleStepper("idle.screenOffAfter", "Screen off after", 600, idle)
        compare(off.steps[0], 5)
        compare(P.stepIdle(lock.steps, 5, 1), 10)
        compare(P.stepIdle(lock.steps, 10, 1), 0)
        compare(P.stepIdle(lock.steps, 0, 1), 0)
        compare(P.stepIdle(lock.steps, 3, -1), 3)
        compare(P.stepIdle(lock.steps, 7, 1), 10, "an odd value moves to its neighbour")
        compare(P.stepIdle(lock.steps, 7, -1), 5)
        compare(P.idleStepper("idle.lockAfter", "Lock after", 90, idle).text, "2 min")
        compare(P.minutesText(0), "Never")
        compare(P.minutesText(60), "1 h")
        compare(P.profileOptions(["power-saver", "balanced"], true), [{ value: "power-saver", label: "Power saver" },
                                                                       { value: "balanced", label: "Balanced" }])
        compare(P.profileOptions(["balanced"], false), [])
    }
    function test_keyboard_rows() {
        const sections = [{ id: "current", rows: [{ id: "wifi:Home" }] }, { id: "more", rows: [{ id: "hidden" }] }]
        const rows = P.pageRows(true, sections, [{ id: "settings", kind: "button" }])
        compare(rows.map(r => r.id), ["switch", "wifi:Home", "hidden", "settings"])
        compare(P.moveFocus(rows, "", 1), "switch")
        compare(P.moveFocus(rows, "switch", -1), "switch")
        compare(P.moveFocus(rows, "hidden", 1), "settings")
        compare(P.moveFocus([], "", 1), "")
        const fewer = rows.filter(r => r.id !== "wifi:Home")
        compare(P.reconcileFocus(fewer, "wifi:Home", rows), "hidden")
        compare(P.reconcileFocus(fewer, "settings", rows), "settings")
        compare(P.reconcileFocus(fewer, "gone", rows), "")
    }
}
