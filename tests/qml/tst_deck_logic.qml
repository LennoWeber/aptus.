// surfaces/deck/js/deck.js: tiles (§3, §11), sliders (§4), the power row (§6), the main view's
// rows and keyboard focus, where a status item opens (§2, §9), the menus and the geometry.
import QtQuick
import QtTest
import "../../shell/surfaces/deck/js/deck.js" as D

TestCase {
    name: "decklogic"

    function input(patch) {
        const base = {
            wifi: { available: true, hasWifi: true, enabled: true, hardwareEnabled: true, connected: true, ssid: "Home", strength: 80 },
            bluetooth: { available: true, enabled: true, blocked: false, connected: [] },
            dark: { mode: "dark", resolved: "dark" },
            dnd: { available: true, on: false, until: "" },
            nightlight: { available: true, active: false, temperature: 4000, schedule: "off", from: "" },
            awake: { on: false },
            focus: { available: true, running: false, paused: false, minutesLeft: 0 },
            power: { available: true, profile: "balanced" }
        }
        for (const k in patch) base[k] = Object.assign({}, base[k], patch[k])
        return base
    }
    function byId(list, id) { return list.filter(t => t.id === id)[0] }
    function sliderInput() {
        return { volume: { ready: true, value: 0.45, muted: false, max: 1, step: 5 }, mic: { ready: true, value: 0.7, muted: false },
                 brightness: { available: true, value: 0.38, step: 5 } }
    }

    function test_tiles_order_and_states() {
        const t = D.tiles(input({}), ["power", "wifi", "bogus", "wifi", "awake"])
        compare(t.map(x => x.id), ["power", "wifi", "awake"])
        compare(byId(t, "wifi").stateText, "Home")
        compare(byId(t, "wifi").page, "network")
        compare(byId(t, "power").stateText, "Balanced")
        compare(byId(t, "awake").hasPage, false)
        compare(D.tiles(input({}), D.TILES).length, 8)
    }
    function test_edge_cases_of_section_11() {
        const blocked = byId(D.tiles(input({ wifi: { hardwareEnabled: false } }), D.TILES), "wifi")
        compare(blocked.disabledReason, "Blocked by hardware switch")
        compare(blocked.stateText, "Blocked")
        verify(!blocked.on)
        compare(D.tiles(input({ bluetooth: { available: false } }), D.TILES).map(x => x.id).indexOf("bluetooth"), -1)
        const power = byId(D.tiles(input({ power: { available: false } }), D.TILES), "power")
        compare(power.stateText, "Unavailable")
        verify(power.disabledReason !== "")
        compare(byId(D.tiles(input({ wifi: { enabled: false } }), D.TILES), "wifi").stateText, "Off")
        compare(byId(D.tiles(input({ wifi: { connected: false } }), D.TILES), "wifi").stateText, "Not connected")
    }
    function test_tile_texts() {
        const t = D.tiles(input({ bluetooth: { connected: [{ name: "WH-1000", battery: 70 }, { name: "Mouse" }] },
                                  dark: { mode: "auto", resolved: "light" }, dnd: { on: true, until: "18:00" },
                                  nightlight: { schedule: "sunset", from: "17:06" },
                                  focus: { running: true, minutesLeft: 18 } }), D.TILES)
        compare(byId(t, "bluetooth").stateText, "WH-1000 +1")
        compare(byId(t, "dark").stateText, "Auto · off")
        compare(byId(t, "dnd").stateText, "Until 18:00")
        compare(byId(t, "nightlight").stateText, "Auto · from 17:06")
        compare(byId(t, "focus").stateText, "18 min left")
        compare(byId(D.tiles(input({ nightlight: { active: true } }), D.TILES), "nightlight").stateText, "4000 K")
    }
    function test_sliders() {
        let s = D.sliders(sliderInput())
        compare(s.map(x => x.id), ["volume", "mic", "brightness"])
        compare(s[0].valueText, "45")
        compare(s[1].pageArgs, { startAt: "inputs" })
        const away = sliderInput()
        away.volume.ready = false
        away.brightness.available = false
        s = D.sliders(away)
        compare(s[0].valueText, "—")
        verify(!s[0].enabled)
        compare(s.length, 2)
        const boost = sliderInput()
        boost.volume.max = 1.5
        compare(D.sliders(boost)[0].to, 150)
    }
    function test_power_row() {
        const th = { warn: 15, crit: 7 }
        const b = { hasBattery: true, percentage: 64, charging: false, pluggedIn: false, timeToEmpty: 11400, timeToFull: 0,
                    profilesAvailable: true, profile: "balanced" }
        compare(D.powerRow(b, th).text, "64 % · 3 h 10 min left")
        compare(D.powerRow(Object.assign({}, b, { charging: true, pluggedIn: true, timeToFull: 3900 }), th).text, "64 % · 1 h 5 min to full")
        compare(D.powerRow(Object.assign({}, b, { pluggedIn: true, percentage: 100 }), th).text, "Fully charged")
        compare(D.powerRow(Object.assign({}, b, { pluggedIn: true, percentage: 80 }), th).text, "80 % · Plugged in")
        compare(D.powerRow(Object.assign({}, b, { percentage: 5 }), th).ink, "crit")
        compare(D.powerRow(Object.assign({}, b, { hasBattery: false }), th), { hasBattery: false, glyph: "", ink: "main", text: "", profile: "Balanced" })
        compare(D.powerRow(Object.assign({}, b, { profilesAvailable: false }), th).profile, "")
    }
    function test_rows_and_focus_moves() {
        const t = D.tiles(input({}), D.TILES), s = D.sliders(sliderInput())
        const rows = D.rows(t, s, true, 4)
        compare(rows.map(r => r.id), ["tiles0", "tiles1", "volume", "mic", "brightness", "media", "power", "footer"])
        compare(D.move(rows, D.NO_FOCUS, "down"), { row: "tiles0", item: "wifi" })
        compare(D.move(rows, D.NO_FOCUS, "up"), { row: "footer", item: "settings" })
        compare(D.move(rows, { row: "tiles0", item: "dnd" }, "down"), { row: "tiles1", item: "power" })
        compare(D.move(rows, { row: "tiles0", item: "dnd" }, "right"), { row: "tiles0", item: "dnd" })
        compare(D.move(rows, { row: "tiles0", item: "wifi" }, "left"), { row: "tiles0", item: "wifi" })
        compare(D.move(rows, { row: "volume", item: "volume" }, "left"), { row: "volume", item: "volume" }, "sliders take ← →")
        compare(D.move(rows, { row: "tiles0", item: "wifi" }, "next"), { row: "volume", item: "volume" })
        compare(D.move(rows, { row: "mic", item: "mic" }, "previous"), { row: "tiles0", item: "wifi" })
        compare(D.move(rows, { row: "footer", item: "lock" }, "next"), { row: "tiles0", item: "wifi" }, "Tab wraps")
        compare(D.move(rows, { row: "tiles0", item: "wifi" }, "previous"), { row: "footer", item: "settings" })
        compare(D.move(rows, { row: "tiles1", item: "power" }, "up"), { row: "tiles0", item: "dnd" })
    }
    function test_reconcile_after_rows_change() {
        const t = D.tiles(input({}), D.TILES), s = D.sliders(sliderInput())
        const before = D.rows(t, s, true, 4), after = D.rows(t, s, false, 4)
        compare(D.reconcile(after, { row: "media", item: "media" }, before), { row: "power", item: "power" })
        const fewer = D.rows(t.slice(0, 6), s, true, 4)
        compare(D.reconcile(fewer, { row: "tiles1", item: "focus" }, before), { row: "tiles1", item: "awake" })
        compare(D.reconcile(after, D.NO_FOCUS, before), D.NO_FOCUS)
    }
    function test_section_targets() {
        const t = D.tiles(input({}), D.TILES), s = D.sliders(sliderInput())
        const rows = D.rows(t, s, false, 4)
        compare(D.sectionTarget("power", rows), { row: "power", item: "power" })
        compare(D.sectionTarget("sound", rows), { row: "volume", item: "volume" })
        compare(D.sectionTarget("network", rows), { row: "tiles0", item: "wifi" })
        compare(D.sectionTarget("privacy", rows), { row: "mic", item: "mic" })
        compare(D.sectionTarget("dnd", rows), { row: "tiles0", item: "dnd" })
        compare(D.sectionTarget("nope", rows), null)
        const noBt = D.rows(D.tiles(input({ bluetooth: { available: false } }), D.TILES), s, false, 4)
        compare(D.sectionTarget("bluetooth", noBt), null)
    }
    function test_menus() {
        compare(D.dndMenu({ on: false }).map(r => r.id), ["dnd:1h", "dnd:tomorrow", "dnd:on"])
        compare(D.dndMenu({ on: true }).slice(-1)[0].id, "dnd:off")
        const f = D.focusMenu({ running: true }, [25, 50, 90])
        compare(f.map(r => r.id || "-"), ["focus:25", "focus:50", "focus:90", "-", "focus:stop"])
        verify(!f[0].enabled)
        compare(D.captureMenu(false).every(r => r.enabled === false), true)
    }
    function test_geometry_and_height() {
        const g = D.geometry(1920, 1080, 32, 6, { width: 400, maxHeightReserve: 48 })
        compare(g, { x: 1514, y: 32, width: 400, maxHeight: 994 })
        compare(D.bodyHeight(500, 16, g), 532)
        compare(D.bodyHeight(2000, 16, g), 994)
    }
}
