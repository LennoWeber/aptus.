.pragma library
.import "../../../core/js/format.js" as F
.import "../../../services/js/levels.js" as L
.import "../../../services/js/network.js" as N
.import "../../../services/js/bluetooth.js" as B
// The Deck's pages (surfaces/deck.md §8): the page records, the Wi-Fi and Bluetooth lists, the
// sound sections, the battery details, the display and night-light texts, a page's keyboard rows.
// Pure functions of plain data, tested by tests/qml/tst_deck_pages.qml.
//
// Page ids: "network" (Wi-Fi) | "bluetooth" | "sound" | "display" | "power": the status sections
//   that have a page (bar.js) plus "display" (the brightness chevron, the Night light chevron).
// A page record: { id, title, switchName: "" | the header switch's accessible name }.
//
// ── Wi-Fi ──────────────────────────────────────────────────────────────────────────────────────
// Input: Network.networks (Wi-Fi records, services/js/network.js), Network.attempt, the page's
//   expanded row.
// The list: [{ id: "current" | "known" | "other" | "more", title: "" | "Known networks" |
//   "Other networks", rows: [Wi-Fi row] }] (sections without rows are left out; "more" holds the
//   one "Other…" row for a hidden network).
// A Wi-Fi row: { id: "wifi:<ssid>" | "hidden" (the "Other…" row: no "wifi:" prefix, so no SSID
//   can collide with it), ssid, glyph (strength), secure: bool, subtitle ("Connected",
//   "Connecting…", "Wrong password", "Saved", ""), current: bool, kind: "network" | "hidden",
//   enterprise: bool }
// An expansion (WifiPage.expanded): { id: row id, mode: "details" (the current network: IP,
//   speed, Forget, Share, Disconnect) | "password" (a secured unknown network) | "share" (the QR
//   code) | "hidden" (Other…: name and password) | "enterprise" (Open in network settings) }, or null.
// A VPN row: { id: "vpn:<name>", name, active: bool, glyph }.
//
// ── Bluetooth ──────────────────────────────────────────────────────────────────────────────────
// Input: Bt.devices (device records, services/js/bluetooth.js), Bt.discovering, Bt.pairing.
// The list: [{ id: "connected" | "paired" | "nearby", title: "" | "Paired devices" | "Nearby",
//   rows: [device row] }]
// A device row: { id: "bt:<address>", address, name, glyph, subtitle ("Connected · 70 %",
//   "Connecting…", "Paired", "Pairing…", ""), connected: bool, paired: bool, busy: bool }
// The pairing view of a row (Bt.pairing of that device), one per bluetooth.js phase:
//   { phase: "pairing" (starting and pairing: "Pairing…") | "confirm" (the six digits, Confirm /
//   Cancel) | "authorize" ("Allow pairing?", Confirm / Cancel) | "pin" (a text field, up to 16
//   characters) | "passkey" (a field for six digits) | "display" (type these digits on the
//   device) | "failed" (the error, Try again), passkey: "" | "123456", error: "" }; "done" shows
//   no view (the row is a paired device again). DeviceRow's `pinEntered` carries the PIN or the
//   passkey (Bt.enterPin takes both).
// A device menu row: Menu rows "bt:disconnect" | "bt:connect" | "bt:forget" (risk, confirm) |
//   "bt:rename" | "bt:trust" | "bt:untrust".
//
// ── Sound ──────────────────────────────────────────────────────────────────────────────────────
// Input: Audio.sinks, Audio.sources, Audio.streams (records of services/js/sound.js).
// The page: { outputs: [device row], inputs: [device row], apps: [stream row] }
// A device row: { id: "sink:<id>" | "source:<id>", nodeId, title, glyph, current: bool (the
//   default device), hasProfiles: bool, volume 0..1.5, muted }
// A stream row: { id: "stream:<id>", nodeId, app, icon, volume, muted, input: bool }
// A profile menu row: { id: "profile:<index>", label, checked }
//
// ── Display ────────────────────────────────────────────────────────────────────────────────────
// The night-light texts: { state ("Off", "4000 K", "Auto · from 17:06"), schedule: "off" |
//   "sunset" | "custom", sun: "" | "Sunset 16:22 · sunrise 07:48" }
// An external monitor row: { id: "ddc:<bus>", name (the connector, "DP-1"), value 0..100 }
//
// ── Power ──────────────────────────────────────────────────────────────────────────────────────
// Battery details: [{ label, value }] in this order, each only when known: "Charge" ("64 %"),
//   "State" ("Charging", "Discharging", "Fully charged", "Not charging"), "Time left" / "Time to
//   full", "Energy rate" ("8.4 W"), "Health" ("93 %"), "Cycles" ("112").
// An idle stepper: { key: "idle.lockAfter" | "idle.screenOffAfter", label, minutes (0 = never),
//   text ("5 min", "Never"), steps: [minutes] }. The settings are seconds (10-settings: 0 or
//   60–7200); the page shows minutes and writes minutes × 60. `steps` are the IDLE_STEPS values
//   Config accepts given the other idle settings (idle.dimAfter < idle.lockAfter ≤
//   idle.screenOffAfter, each when non-zero), so a step never makes a value Config refuses; a
//   current value that is not a whole minute or not in IDLE_STEPS is shown as it is and the
//   first step moves to its neighbour.
// The profile segments: [{ value: "power-saver" | "balanced" | "performance", label }]
//   (Performance only when offered; [] while the daemon is missing).
//
// ── Keyboard ───────────────────────────────────────────────────────────────────────────────────
// A page's focusable rows, top to bottom: [{ id, kind: "switch" | "row" | "slider" | "segmented"
//   | "field" | "button" | "stepper" }]; the page focus is a row id ("" none). ↑ ↓ move,
//   Enter activates, Space toggles the header switch or a row's switch, Shift+Enter opens a row's
//   menu, ← → move a slider, a segmented control or a stepper.

// The pages (§8) by id.
var PAGES = {
    network: { id: "network", title: "Wi-Fi", switchName: "Wi-Fi" },
    bluetooth: { id: "bluetooth", title: "Bluetooth", switchName: "Bluetooth" },
    sound: { id: "sound", title: "Sound", switchName: "" },
    display: { id: "display", title: "Display", switchName: "" },
    power: { id: "power", title: "Power", switchName: "" }
}
// The sections' titles.
var WIFI_TITLES = { current: "", known: "Known networks", other: "Other networks", more: "" }
var BT_TITLES = { connected: "", paired: "Paired devices", nearby: "Nearby" }
// The idle steppers' minutes (0 = never, shown last).
var IDLE_STEPS = [1, 2, 3, 5, 10, 15, 20, 30, 45, 60, 90, 120, 0]
// The night-light schedule's segments (Segmented options).
var SCHEDULES = [{ value: "sunset", label: "Sunset to sunrise" }, { value: "custom", label: "Custom" },
                 { value: "off", label: "Off" }]
// The lid action's segments (power.lidAction).
var LID_ACTIONS = [{ value: "lock", label: "Lock" }, { value: "suspend", label: "Suspend" }]

// The page record of an id, or null (not a page).
function page(id) {
    invariant(typeof id === "string", "page id is not a string")
    throw new Error("not implemented")
}
// The Wi-Fi list (§8): current, known in range, others by strength, "Other…".
function wifiSections(networks, attempt) {
    invariant(Array.isArray(networks), "networks is not a list")
    throw new Error("not implemented")
}
// One Wi-Fi row.
function wifiRow(network, attempt) { throw new Error("not implemented") }
// What a click on a Wi-Fi row does: "details" (the current one), "password" (secured, unknown),
// "enterprise", "hidden" (Other…), "connect" (known or open: at once), "collapse" (expanded).
function wifiClick(row, expanded) {
    invariant(row && typeof row.id === "string", "no Wi-Fi row")
    throw new Error("not implemented")
}
// The VPN rows.
function vpnRows(vpns) { throw new Error("not implemented") }
// The Bluetooth list (§8): connected, paired, nearby (while discovering).
function btSections(devices, discovering, pairing) {
    invariant(Array.isArray(devices), "devices is not a list")
    throw new Error("not implemented")
}
// One device row.
function btRow(device, pairing) { throw new Error("not implemented") }
// A device's menu (§8: Disconnect, Forget (risk), Rename, trust).
function btMenu(device) { throw new Error("not implemented") }
// The Sound page's sections.
function sound(sinks, sources, streams) { throw new Error("not implemented") }
// A device's profile menu rows.
function profileMenu(profiles) { throw new Error("not implemented") }
// The night-light texts from NightLight's state ({ active, temperature, plan }), the settings and
// the sun ({ sunrise, sunset } or null).
function nightLight(state, settings, sun) { throw new Error("not implemented") }
// The external monitors' rows.
function ddcRows(displays) { throw new Error("not implemented") }
// The battery details (§8 Power).
function batteryRows(battery, details) { throw new Error("not implemented") }
// An idle stepper from a setting in seconds and the idle settings ({ dimAfter, lockAfter,
// screenOffAfter } in seconds), its steps limited to what Config accepts.
function idleStepper(key, label, seconds, idle) {
    invariant(key === "idle.lockAfter" || key === "idle.screenOffAfter", "not an idle stepper: " + key)
    invariant(seconds >= 0 && Math.floor(seconds) === seconds, "idle seconds not a whole number: " + seconds)
    throw new Error("not implemented")
}
// The next value of `steps` from `minutes` in `direction` (±1), clamped to the ends.
function stepIdle(steps, minutes, direction) {
    invariant(Array.isArray(steps) && steps.length > 0, "no idle steps")
    invariant(direction === 1 || direction === -1, "a step is ±1")
    throw new Error("not implemented")
}
// The profile segments (Power.profiles, Power.profilesAvailable).
function profileOptions(profiles, available) { throw new Error("not implemented") }
// "5 min", "1 h", "1 h 30 min", "Never".
function minutesText(minutes) {
    invariant(minutes >= 0, "negative minutes")
    throw new Error("not implemented")
}
// A page's focus moved by ↑ ↓ (direction ±1) over its rows; "" from nothing goes to the first.
function moveFocus(rows, id, direction) {
    invariant(direction === 1 || direction === -1, "a step is ±1")
    throw new Error("not implemented")
}
// The focus kept valid after the rows changed.
function reconcileFocus(rows, id) { throw new Error("not implemented") }

// Invariants (phase 6): they throw "pages invariant: …".
function invariant(cond, message) { if (!cond) throw new Error("pages invariant: " + message) }
// A list of sections (Wi-Fi, Bluetooth): known section ids in their order, no empty section,
// every row id once; at most one current Wi-Fi network; the hidden row only in "more".
function checkSections(sections, order) {
    invariant(Array.isArray(sections), "sections is not a list")
    var ids = {}, last = -1, current = 0
    for (var i = 0; i < sections.length; i++) {
        var s = sections[i], at = order.indexOf(s.id)
        invariant(at > last, "section unknown or out of order: " + s.id)
        last = at
        invariant(Array.isArray(s.rows) && s.rows.length > 0, "an empty section: " + s.id)
        for (var j = 0; j < s.rows.length; j++) {
            var r = s.rows[j]
            invariant(typeof r.id === "string" && !(r.id in ids), "row id missing or twice: " + r.id)
            ids[r.id] = true
            if (r.current) current++
            invariant(r.id !== "hidden" || s.id === "more", "the hidden row outside \"more\"")
        }
    }
    invariant(current <= 1, "two current networks")
}
