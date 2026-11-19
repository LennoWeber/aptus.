.pragma library
.import "../../../core/js/format.js" as F
.import "../../../services/js/levels.js" as L
.import "../../../services/js/power.js" as P
// The Deck's main view (surfaces/deck.md §2–§7, §9, §11): the tile records, the sliders, the power
// row, where a status item opens, the main view's rows and keyboard focus, the tile and footer
// menus, the drawer's geometry and height. Pure functions of plain data (S1 decision 1), tested by
// tests/qml/tst_deck_logic.qml.
//
// Tile ids (deck.tiles, 10-settings): "wifi" | "bluetooth" | "dark" | "dnd" | "nightlight" |
//   "awake" | "focus" | "power".
//
// The tile input (Deck reads the services; the services' own names):
//   { wifi: { available, hasWifi, enabled, hardwareEnabled, connected: bool, ssid, strength },
//     bluetooth: { available, enabled, blocked, connected: [{ name, battery }] },
//     dark: { mode: "dark" | "light" | "auto", resolved: "dark" | "light" },
//     dnd: { available, on, until: "" | "HH:mm" },
//     nightlight: { available, active, temperature, schedule: "off" | "sunset" | "custom",
//                   from: "" | "HH:mm" (the next scheduled start while off) },
//     awake: { on } (Idle.keepAwake; the tile calls Idle.setKeepAwake(!on), S6's service: the idle
//            timers stop and logind gets an idle inhibitor there; the Deck has no inhibitor of its own),
//     focus: { available, running, paused, minutesLeft },
//     power: { available (the profiles daemon runs), profile: "power-saver" | "balanced" | "performance" } }
//
// A tile record (Tile's inputs plus what its chevron does):
//   { id, glyph, label (the short form of §3), name (the accessible name), stateText, on: bool,
//     hasPage: bool (a chevron),
//     page: "" | the page id the chevron opens, menu: "" | "dnd" | "focus" (the chevron opens a
//     menu instead), settings: "" | the settings page the chevron opens ("appearance"),
//     disabledReason: "" | why (03 §8: faint, the tooltip says it) }
// A tile that is gone (Bluetooth without an adapter, §11) has no record; the others close up.
//
// The slider input: { volume: { ready, value 0..1.5, muted, max 1 | 1.5, step (audio.step) },
//   mic: { ready, value 0..1, muted }, brightness: { available, value 0..1, step (brightness.step) } }
// A slider record:
//   { id: "volume" | "mic" | "brightness", name, value (percent), from, to, step (percent),
//     glyph, valueText ("45", "—" while the device is away,
//     §11), enabled: bool, page: "sound" | "display", pageArgs: {} | { startAt: "inputs" } }
//   (`startAt` is a page's own scroll target; `section` in the Deck's args is only ever a status
//   item's main-view section.)
//
// The power-row input: { hasBattery, percentage, charging, pluggedIn, timeToEmpty, timeToFull (s),
//   profilesAvailable, profile }
// The power row: { hasBattery, glyph, ink: "main" | "warn" | "crit", text ("64 % · 3 h 10 min
//   left", "64 % · 1 h 5 min to full", "64 % · Charging", "64 % · Plugged in", "Fully charged",
//   "64 %"), profile: "" | "Balanced" (the profiles daemon runs) }
//
// The main view's rows, top to bottom (the keyboard model; a row exists only while it is shown):
//   [{ id: "tiles0" | "tiles1" | "volume" | "mic" | "brightness" | "media" | "power" | "footer",
//      kind: "tiles" | "slider" | "media" | "power" | "footer",
//      section: "tiles" | "sliders" | "media" | "power" | "footer" (Tab moves between these),
//      items: [item id] (tiles: tile ids; footer: FOOTER ids; the others: [the row id]) }]
// The focus: { row: row id, item: item id }, both "" when nothing is focused (the ring shows only
//   after keyboard navigation, Deck.keyboardNav).
//
// Where a status item opens (§2, §9): a section target { row: row id, item: item id } of the main
//   view: the row is scrolled into view and the item pulsed (`hover` wash, deck.sectionPulseMs).
//   The pulse is the whole target, never an item id alone: "power" is both the Power tile and
//   the power row's item, and the status section "power" means the row.
//   Status sections (bar.js): "power" | "sound" | "bluetooth" | "network" | "dnd" | "privacy".
//
// A menu row (Menu.model via SurfaceManager.openMenu): { id, label, glyph?, checked?, enabled? }.
//   Menu action ids: "dnd:1h" | "dnd:tomorrow" | "dnd:on" | "dnd:off" | "focus:<minutes>" |
//   "focus:stop" | "capture:region" | "capture:window" | "capture:screen" | "capture:record".
//
// Footer button ids: "settings" | "capture" | "lock" | "session".
//
// Geometry (monitor-local logical px): { x (the body's left edge), y (the bar's bottom edge),
//   width, maxHeight (monitor − bar − edge − deck.maxHeightReserve) }.

// The default tile order (deck.tiles' default), their short labels (§3) and accessible names.
var TILES = ["wifi", "bluetooth", "dark", "dnd", "nightlight", "awake", "focus", "power"]
var LABELS = { wifi: "Wi-Fi", bluetooth: "BT", dark: "Dark", dnd: "DND", nightlight: "Night",
               awake: "Awake", focus: "Focus", power: "Power" }
var NAMES = { wifi: "Wi-Fi", bluetooth: "Bluetooth", dark: "Dark mode", dnd: "Do not disturb",
              nightlight: "Night light", awake: "Keep awake", focus: "Focus", power: "Power profile" }
// The footer's buttons (§7).
var FOOTER = [{ id: "settings", glyph: "settings", tooltip: "Settings · Super+S" },
              { id: "capture", glyph: "screenshot_region", tooltip: "Capture" },
              { id: "lock", glyph: "lock", tooltip: "Lock · Super+L" },
              { id: "session", glyph: "power_settings_new", tooltip: "Session · Super+X" }]
// Status section → the item it pulses (§9): a tile id or a slider id, found in the rows; "power"
// is the power row (row "power", item "power"), not the Power tile.
var SECTION_ITEMS = { network: "wifi", bluetooth: "bluetooth", dnd: "dnd", sound: "volume",
                      privacy: "mic", power: "power" }
// The focus when nothing is focused.
var NO_FOCUS = { row: "", item: "" }

// The tiles in `order` (deck.tiles; unknown ids dropped, duplicates once), built from `input`;
// a tile without a record (Bluetooth without an adapter) is left out.
function tiles(input, order) {
    invariant(input !== null && typeof input === "object", "no tile input")
    invariant(Array.isArray(order) && order.every(function (id) { return typeof id === "string" }), "the tile order is not a list of ids")
    var out = [], seen = {}
    for (var i = 0; i < order.length; i++) {
        var id = order[i]
        if (TILES.indexOf(id) < 0 || seen[id]) continue
        seen[id] = true
        var t = tile(id, input)
        if (t) out.push(t)
    }
    return out
}
function record(id, glyph, stateText, on, page, menu, settings, disabledReason) {
    return { id: id, glyph: glyph, label: LABELS[id], name: NAMES[id], stateText: stateText, on: on,
             hasPage: page !== "" || menu !== "" || settings !== "", page: page, menu: menu, settings: settings,
             disabledReason: disabledReason }
}
// One tile record, or null when the tile is gone.
function tile(id, input) {
    invariant(TILES.indexOf(id) >= 0, "unknown tile " + id)
    var x = input[id] || {}
    switch (id) {
    case "wifi": {
        var why = !x.available ? "NetworkManager is not running" : !x.hasWifi ? "No Wi-Fi adapter"
                : !x.hardwareEnabled ? "Blocked by hardware switch" : ""
        var on = x.available && x.hasWifi && x.hardwareEnabled && x.enabled
        var glyph = !on ? "wifi_off" : x.connected ? L.networkGlyph("wifi", true, x.strength).glyph : "wifi"
        var text = why !== "" && x.available && x.hasWifi ? "Blocked" : !on ? "Off" : x.connected ? x.ssid : "Not connected"
        return record(id, glyph, text, on, "network", "", "", why)
    }
    case "bluetooth": {
        if (!x.available) return null
        var names = (x.connected || []).map(function (d) { return d.name })
        var bon = x.enabled && !x.blocked
        var btext = x.blocked ? "Blocked" : !x.enabled ? "Off" : names.length === 0 ? "On"
                  : names.length === 1 ? names[0] : names[0] + " +" + (names.length - 1)
        return record(id, !bon ? "bluetooth_disabled" : names.length > 0 ? "bluetooth_connected" : "bluetooth",
                      btext, bon, "bluetooth", "", "", x.blocked ? "Blocked by hardware switch" : "")
    }
    case "dark": {
        var dark = x.resolved === "dark"
        return record(id, "dark_mode", x.mode === "auto" ? "Auto · " + (dark ? "on" : "off") : dark ? "On" : "Off",
                      dark, "", "", "appearance", "")
    }
    case "dnd":
        return record(id, "do_not_disturb_on", x.on ? (x.until ? "Until " + x.until : "On") : "Off", x.on === true,
                      "", "dnd", "", x.available ? "" : "Not available yet")
    case "nightlight": {
        var ntext = x.active ? x.temperature + " K" : x.schedule !== "off" && x.from ? "Auto · from " + x.from : "Off"
        return record(id, "nightlight", ntext, x.active === true, "display", "", "",
                      x.available ? "" : "hyprsunset is not running")
    }
    case "awake":
        return record(id, "coffee", x.on ? "On" : "Off", x.on === true, "", "", "", "")
    case "focus": {
        var ftext = !x.running ? "Off" : x.paused ? "Paused" : x.minutesLeft + " min left"
        return record(id, "center_focus_strong", ftext, x.running === true, "", "focus", "",
                      x.available ? "" : "Not available yet")
    }
    default: {                                                    // power
        if (!x.available)
            return record(id, P.entry("balanced").glyph, "Unavailable", false, "power", "", "", "Power profiles daemon is not running")
        var p = P.entry(x.profile)
        return record(id, p.glyph, p.label, x.profile !== "balanced", "power", "", "", "")
    }
    }
}
// The slider records (brightness only with a backlight).
function sliders(input) {
    var v = input.volume, m = input.mic, b = input.brightness, out = []
    var vol = v.ready ? Math.round(v.value * 100) : 0
    out.push({ id: "volume", name: "Volume", value: vol, from: 0, to: Math.round(v.max * 100), step: v.step,
               glyph: L.volumeGlyph(v.value, v.muted).glyph, valueText: v.ready ? String(vol) : "—",
               enabled: v.ready === true, page: "sound", pageArgs: {} })
    var mic = m.ready ? Math.round(m.value * 100) : 0
    out.push({ id: "mic", name: "Microphone", value: mic, from: 0, to: 100, step: v.step,
               glyph: m.muted ? L.GLYPHS.micOff : L.GLYPHS.mic, valueText: m.ready ? String(mic) : "—",
               enabled: m.ready === true, page: "sound", pageArgs: { startAt: "inputs" } })
    if (b.available) {
        var br = Math.max(1, Math.round(b.value * 100))
        out.push({ id: "brightness", name: "Brightness", value: br, from: 1, to: 100, step: b.step,
                   glyph: L.brightnessGlyph(b.value).glyph, valueText: String(br), enabled: true, page: "display",
                   pageArgs: {} })
    }
    return out
}
// The power row (§6); thresholds: { warn, crit } percent (bar tokens).
function powerRow(input, thresholds) {
    invariant(thresholds && thresholds.crit < thresholds.warn, "battery thresholds out of order")
    var profile = input.profilesAvailable ? P.entry(input.profile).label : ""
    if (!input.hasBattery) return { hasBattery: false, glyph: "", ink: "main", text: "", profile: profile }
    var g = L.batteryGlyph(input.percentage, input.charging, thresholds.warn, thresholds.crit)
    var pct = Math.round(input.percentage) + " %", text
    if (input.charging) text = input.timeToFull > 0 ? pct + " · " + F.duration(input.timeToFull) + " to full" : pct + " · Charging"
    else if (input.pluggedIn) text = input.percentage >= 98 ? "Fully charged" : pct + " · Plugged in"
    else text = input.timeToEmpty > 0 ? pct + " · " + F.duration(input.timeToEmpty) + " left" : pct
    return { hasBattery: true, glyph: g.glyph, ink: g.ink, text: text, profile: profile }
}
// The main view's rows for the tiles shown (`columns` per row), the sliders, whether a player exists.
function rows(tileRecords, sliderRecords, hasMedia, columns) {
    invariant(columns > 0 && Math.floor(columns) === columns, "no tile columns")
    var out = [], i
    for (i = 0; i < tileRecords.length; i += columns)
        out.push({ id: "tiles" + (i / columns), kind: "tiles", section: "tiles",
                   items: tileRecords.slice(i, i + columns).map(function (t) { return t.id }) })
    for (i = 0; i < sliderRecords.length; i++)
        out.push({ id: sliderRecords[i].id, kind: "slider", section: "sliders", items: [sliderRecords[i].id] })
    if (hasMedia) out.push({ id: "media", kind: "media", section: "media", items: ["media"] })
    out.push({ id: "power", kind: "power", section: "power", items: ["power"] })
    out.push({ id: "footer", kind: "footer", section: "footer", items: FOOTER.map(function (f) { return f.id }) })
    return out
}
// The first focusable item (↓ or Tab from nothing).
function firstFocus(rowList) {
    return rowList.length > 0 ? { row: rowList[0].id, item: rowList[0].items[0] } : NO_FOCUS
}
function indexOfRow(rowList, id) {
    for (var i = 0; i < rowList.length; i++) if (rowList[i].id === id) return i
    return -1
}
// A focus moved by a key: "up" | "down" | "left" | "right" | "next" (Tab) | "previous"
// (Shift+Tab); ← → only between items of a tile or footer row (sliders change instead). ↑ ↓ keep
// the column between tile and footer rows; Tab goes to the next section's first item (wrapping).
function move(rowList, focus, key) {
    checkFocus(rowList, focus)
    invariant(["up", "down", "left", "right", "next", "previous"].indexOf(key) >= 0, "unknown move " + key)
    if (rowList.length === 0) return NO_FOCUS
    if (focus.row === "") return key === "previous" || key === "up"
        ? { row: rowList[rowList.length - 1].id, item: rowList[rowList.length - 1].items[0] } : firstFocus(rowList)
    var ri = indexOfRow(rowList, focus.row), row = rowList[ri], ii = row.items.indexOf(focus.item)
    var multi = function (r) { return r.kind === "tiles" || r.kind === "footer" }
    if (key === "left" || key === "right") {
        if (!multi(row)) return focus
        var ni = Math.max(0, Math.min(row.items.length - 1, ii + (key === "right" ? 1 : -1)))
        return { row: row.id, item: row.items[ni] }
    }
    if (key === "up" || key === "down") {
        var ti = Math.max(0, Math.min(rowList.length - 1, ri + (key === "down" ? 1 : -1)))
        var target = rowList[ti]
        var col = multi(row) && multi(target) ? Math.min(ii, target.items.length - 1) : 0
        return { row: target.id, item: target.items[col] }
    }
    var step = key === "next" ? 1 : -1, j = ri
    for (var n = 0; n < rowList.length; n++) {
        j = (j + step + rowList.length) % rowList.length
        if (rowList[j].section !== row.section) break
    }
    if (step < 0)                                                  // the section's first row
        while (j > 0 && rowList[j - 1].section === rowList[j].section) j--
    return { row: rowList[j].id, item: rowList[j].items[0] }
}
// The focus kept valid after the rows changed (a row gone: the nearest row, same column).
function reconcile(rowList, focus, previousRows) {
    checkRows(rowList)
    checkFocus(previousRows, focus)
    if (focus.row === "" || rowList.length === 0) return NO_FOCUS
    var ri = indexOfRow(rowList, focus.row)
    var pi = indexOfRow(previousRows, focus.row)
    var col = pi >= 0 ? Math.max(0, previousRows[pi].items.indexOf(focus.item)) : 0
    if (ri >= 0) {
        var row = rowList[ri]
        return row.items.indexOf(focus.item) >= 0 ? focus : { row: row.id, item: row.items[Math.min(col, row.items.length - 1)] }
    }
    var near = rowList[Math.max(0, Math.min(rowList.length - 1, pi))]
    return { row: near.id, item: near.items[Math.min(col, near.items.length - 1)] }
}
// The row a tile or slider is in, or "" (the first row holding it; not for "power", which a
// tile row and the power row both hold: sectionTarget names that row itself).
function rowOf(rowList, item) {
    for (var i = 0; i < rowList.length; i++)
        if ((rowList[i].kind === "tiles" || rowList[i].kind === "slider") && rowList[i].items.indexOf(item) >= 0) return rowList[i].id
    return ""
}
// Where a status section opens (§2, §9): { row, item }, or null (unknown, not a section id from
// the args, or not shown).
function sectionTarget(section, rowList) {
    var item = typeof section === "string" && Object.prototype.hasOwnProperty.call(SECTION_ITEMS, section)
        ? SECTION_ITEMS[section] : ""
    if (!item) return null
    if (section === "power") return indexOfRow(rowList, "power") >= 0 ? { row: "power", item: "power" } : null
    var row = rowOf(rowList, item)
    return row === "" ? null : { row: row, item: item }
}
// The DND tile's menu (§3): 1 h, until tomorrow 08:00, until off; "Turn off" while on (the ids
// and labels of the notch's menu, RestGroup.qml).
function dndMenu(dnd) {
    var out = [{ id: "dnd:1h", label: "For 1 hour" }, { id: "dnd:tomorrow", label: "Until tomorrow 08:00" },
               { id: "dnd:on", label: "Until I turn it off" }]
    if (dnd.on) out.push({ separator: true }, { id: "dnd:off", label: "Turn off" })
    return out
}
// The Focus tile's menu: one row per focus.durations entry, "Stop" while running.
function focusMenu(focus, durations) {
    invariant(Array.isArray(durations) && durations.length > 0, "no focus durations")
    var out = durations.map(function (n) { return { id: "focus:" + n, label: n + " min", enabled: !focus.running } })
    if (focus.running) out.push({ separator: true }, { id: "focus:stop", label: "Stop focus" })
    return out
}
// The footer's capture choice (§7): region, window, screen, record.
function captureMenu(available) {
    return [{ id: "capture:region", label: "Region", glyph: "screenshot_region", enabled: available },
            { id: "capture:window", label: "Window", glyph: "select_window", enabled: available },
            { id: "capture:screen", label: "Screen", glyph: "fullscreen", enabled: available },
            { id: "capture:record", label: "Record", glyph: "videocam", enabled: available }]
}
// The drawer's geometry on a monitor of `width` × `height` (deck tokens `t`).
function geometry(width, height, barHeight, edge, t) {
    invariant(width > 0 && height > 0 && barHeight >= 0 && edge >= 0, "impossible monitor geometry")
    invariant(t && t.width > 0 && t.width <= width, "the Deck is wider than the monitor")
    return { x: width - edge - t.width, y: barHeight, width: t.width,
             maxHeight: Math.max(0, height - barHeight - edge - t.maxHeightReserve) }
}
// The body's height for a view of `content` height: content + 2 × padding, at most maxHeight.
function bodyHeight(content, padding, geom) {
    invariant(content >= 0 && padding >= 0 && geom.maxHeight >= 0, "negative height")
    return Math.min(content + 2 * padding, geom.maxHeight)
}
// Invariants (phase 6): they throw "deck invariant: …".
function invariant(cond, message) { if (!cond) throw new Error("deck invariant: " + message) }
var ROW_KINDS = ["tiles", "slider", "media", "power", "footer"]
var SECTION_ORDER = ["tiles", "sliders", "media", "power", "footer"]
var SECTION_OF_KIND = { tiles: "tiles", slider: "sliders", media: "media", power: "power", footer: "footer" }
// The main view's rows: unique ids, known kinds, items in every row, sections top to bottom in
// SECTION_ORDER, a tile or slider in one row only.
function checkRows(rowList) {
    invariant(Array.isArray(rowList), "rows is not a list")
    var ids = Object.create(null), items = Object.create(null), last = -1
    for (var i = 0; i < rowList.length; i++) {
        var r = rowList[i]
        invariant(typeof r.id === "string" && r.id !== "" && !(r.id in ids), "row id missing or twice: " + r.id)
        ids[r.id] = true
        invariant(ROW_KINDS.indexOf(r.kind) >= 0, "unknown row kind " + r.kind)
        var s = SECTION_ORDER.indexOf(r.section)
        invariant(s >= 0, "unknown section " + r.section)
        invariant(SECTION_OF_KIND[r.kind] === r.section, "a " + r.kind + " row in section " + r.section)
        invariant(s >= last, "sections out of order at " + r.id)
        last = s
        invariant(Array.isArray(r.items) && r.items.length > 0, "a row without items: " + r.id)
        if (r.kind === "tiles" || r.kind === "slider") {
            for (var j = 0; j < r.items.length; j++) {
                invariant(!(r.items[j] in items), "item in two rows: " + r.items[j])
                items[r.items[j]] = true
            }
        }
    }
}
// A focus is NO_FOCUS or an item of an existing row.
function checkFocus(rowList, focus) {
    invariant(focus && typeof focus.row === "string" && typeof focus.item === "string", "not a focus")
    if (focus.row === "" && focus.item === "") return
    var row = null
    for (var i = 0; i < rowList.length; i++) if (rowList[i].id === focus.row) row = rowList[i]
    invariant(row !== null && row.items.indexOf(focus.item) >= 0, "focus on nothing: " + focus.row + "/" + focus.item)
}
