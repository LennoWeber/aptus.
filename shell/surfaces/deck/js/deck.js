.pragma library
.import "../../../core/js/format.js" as F
.import "../../../services/js/levels.js" as L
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
//   { id, glyph, label (the short form of §3), stateText, on: bool, hasPage: bool (a chevron),
//     page: "" | the page id the chevron opens, menu: "" | "dnd" | "focus" (the chevron opens a
//     menu instead), settings: "" | the settings page the chevron opens ("appearance"),
//     disabledReason: "" | why (03 §8: faint, the tooltip says it) }
// A tile that is gone (Bluetooth without an adapter, §11) has no record; the others close up.
//
// The slider input: { volume: { ready, value 0..1.5, muted, max 1 | 1.5, step (audio.step) },
//   mic: { ready, value 0..1, muted }, brightness: { available, value 0..1, step (brightness.step) } }
// A slider record:
//   { id: "volume" | "mic" | "brightness", value (percent), from, to, step (percent),
//     glyph, levelGlyphs: [] | the volume glyphs, valueText ("45", "—" while the device is away,
//     §11), enabled: bool, page: "sound" | "display", pageArgs: {} | { startAt: "inputs" } }
//   (`startAt` is a page's own scroll target; `section` in the Deck's args is only ever a status
//   item's main-view section.)
//
// The power-row input: { hasBattery, percentage, charging, pluggedIn, timeToEmpty, timeToFull (s),
//   profilesAvailable, profile }
// The power row: { hasBattery, glyph, ink: "main" | "warn" | "crit", text ("64 % · 3 h 10 min
//   left", "64 % · 1 h 5 min to full", "Plugged in", "Fully charged"), profile: "" | "Balanced" }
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
//   Menu action ids: "dnd:hour" | "dnd:tomorrow" | "dnd:on" | "dnd:off" | "focus:<minutes>" |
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
// The profile glyphs and labels (the Power tile, the power row).
var PROFILE_GLYPHS = { "power-saver": "energy_savings_leaf", "balanced": "balance", "performance": "speed" }
var PROFILE_LABELS = { "power-saver": "Power saver", "balanced": "Balanced", "performance": "Performance" }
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
    throw new Error("not implemented")
}
// One tile record, or null when the tile is gone.
function tile(id, input) {
    invariant(TILES.indexOf(id) >= 0, "unknown tile " + id)
    throw new Error("not implemented")
}
// The slider records (brightness only with a backlight).
function sliders(input) { throw new Error("not implemented") }
// The power row (§6); thresholds: { warn, crit } percent (bar tokens).
function powerRow(input, thresholds) {
    invariant(thresholds && thresholds.crit < thresholds.warn, "battery thresholds out of order")
    throw new Error("not implemented")
}
// The main view's rows for the tiles shown (`columns` per row), the sliders, whether a player exists.
function rows(tileRecords, sliderRecords, hasMedia, columns) {
    invariant(columns > 0, "no tile columns")
    throw new Error("not implemented")
}
// The first focusable item (↓ or Tab from nothing).
function firstFocus(rowList) { throw new Error("not implemented") }
// A focus moved by a key: "up" | "down" | "left" | "right" | "next" (Tab) | "previous"
// (Shift+Tab); ← → only between items of a tile or footer row (sliders change instead).
function move(rowList, focus, key) {
    checkFocus(rowList, focus)
    invariant(["up", "down", "left", "right", "next", "previous"].indexOf(key) >= 0, "unknown move " + key)
    throw new Error("not implemented")
}
// The focus kept valid after the rows changed (a row gone: the nearest row, same column).
function reconcile(rowList, focus, previousRows) {
    checkRows(rowList)
    throw new Error("not implemented")
}
// The row a tile or slider is in, or "" (the first row holding it; not for "power", which a
// tile row and the power row both hold: sectionTarget names that row itself).
function rowOf(rowList, item) { throw new Error("not implemented") }
// Where a status section opens (§2, §9): { row, item }, or null (unknown or not shown).
function sectionTarget(section, rowList) {
    invariant(typeof section === "string" && section !== "", "no section")
    throw new Error("not implemented")
}
// The DND tile's menu (§3): 1 h, until tomorrow 08:00, until off; "Turn off" while on.
function dndMenu(dnd) { throw new Error("not implemented") }
// The Focus tile's menu: one row per focus.durations entry, "Stop" while running.
function focusMenu(focus, durations) {
    invariant(Array.isArray(durations) && durations.length > 0, "no focus durations")
    throw new Error("not implemented")
}
// The footer's capture choice (§7): region, window, screen, record.
function captureMenu(available) { throw new Error("not implemented") }
// The drawer's geometry on a monitor of `width` × `height` (deck tokens `t`).
function geometry(width, height, barHeight, edge, t) {
    invariant(width > 0 && height > 0 && barHeight >= 0 && edge >= 0, "impossible monitor geometry")
    invariant(t && t.width > 0 && t.width <= width, "the Deck is wider than the monitor")
    throw new Error("not implemented")
}
// The body's height for a view of `content` height: content + 2 × padding, at most maxHeight.
function bodyHeight(content, padding, geom) {
    invariant(content >= 0 && padding >= 0 && geom.maxHeight >= 0, "negative height")
    throw new Error("not implemented")
}

// Invariants (phase 6): they throw "deck invariant: …".
function invariant(cond, message) { if (!cond) throw new Error("deck invariant: " + message) }
var ROW_KINDS = ["tiles", "slider", "media", "power", "footer"]
var SECTION_ORDER = ["tiles", "sliders", "media", "power", "footer"]
// The main view's rows: unique ids, known kinds, items in every row, sections top to bottom in
// SECTION_ORDER, a tile or slider in one row only.
function checkRows(rowList) {
    invariant(Array.isArray(rowList), "rows is not a list")
    var ids = {}, items = {}, last = -1
    for (var i = 0; i < rowList.length; i++) {
        var r = rowList[i]
        invariant(typeof r.id === "string" && r.id !== "" && !(r.id in ids), "row id missing or twice: " + r.id)
        ids[r.id] = true
        invariant(ROW_KINDS.indexOf(r.kind) >= 0, "unknown row kind " + r.kind)
        var s = SECTION_ORDER.indexOf(r.section)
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
