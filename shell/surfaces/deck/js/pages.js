.pragma library
.import "../../../core/js/util.js" as U
.import "../../../core/js/format.js" as F
.import "../../../services/js/levels.js" as L
.import "../../../services/js/network.js" as N
.import "../../../services/js/bluetooth.js" as B
.import "../../../services/js/power.js" as P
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
//   can collide with it), ssid, label (the SSID; "Other…"), glyph (strength), secure: bool, known:
//   bool (a saved connection: a click connects at once), subtitle ("Connected",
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
// The pairing view of a row (pairingView: Bt.pairing of that device), one per bluetooth.js phase:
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
// A page's focusable rows, top to bottom (pageRows): [{ id, kind: "switch" | "row" | "slider" | "segmented"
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

// The page record of an id, or null (not a page id: the id comes from the open args).
function page(id) {
    if (typeof id !== "string") return null
    return PAGES.hasOwnProperty(id) ? PAGES[id] : null
}
// The Wi-Fi list (§8): current, known in range, others by strength, "Other…".
function wifiSections(networks, attempt) {
    invariant(Array.isArray(networks), "networks is not a list")
    var parts = { current: [], known: [], other: [] }, current = false
    for (var i = 0; i < networks.length; i++) {
        var n = networks[i], row = wifiRow(n, attempt)
        if (n.connected && !current) { current = true; parts.current.push(row) }
        else parts[n.known ? "known" : "other"].push(row)
    }
    var failedHidden = attempt && attempt.hidden ? attempt : null
    var more = { id: "hidden", kind: "hidden", ssid: "", label: "Other…", glyph: "wifi_find", secure: false,
                 known: false, enterprise: false, current: false,
                 subtitle: !failedHidden ? "" : failedHidden.phase === "connecting" ? "Connecting…" : failedHidden.error }
    var out = []
    ;["current", "known", "other"].forEach(function (id) {
        if (parts[id].length > 0) out.push({ id: id, title: WIFI_TITLES[id], rows: parts[id] })
    })
    out.push({ id: "more", title: WIFI_TITLES.more, rows: [more] })
    return out
}
// One Wi-Fi row.
function wifiRow(network, attempt) {
    var cls = N.securityClass(network.security)
    var mine = attempt && !attempt.hidden && attempt.ssid === network.ssid ? attempt : null
    var subtitle = mine && mine.phase === "connecting" ? "Connecting…" : mine && mine.phase === "failed" ? mine.error
                 : network.connected ? "Connected" : network.state === "connecting" ? "Connecting…"
                 : network.known ? "Saved" : ""
    return { id: "wifi:" + network.ssid, kind: "network", ssid: network.ssid, label: network.ssid,
             glyph: L.networkGlyph("wifi", true, network.strength).glyph, secure: cls !== "none", known: network.known === true,
             enterprise: cls === "enterprise", current: network.connected === true, subtitle: subtitle }
}
// What a click on a Wi-Fi row does: "details" (the current one), "password" (secured, unknown),
// "enterprise", "hidden" (Other…), "connect" (known or open: at once), "collapse" (expanded).
function wifiClick(row, expanded) {
    invariant(row && typeof row.id === "string", "no Wi-Fi row")
    if (expanded && expanded.id === row.id) return "collapse"
    if (row.kind === "hidden") return "hidden"
    if (row.current) return "details"
    if (row.known || !row.secure) return "connect"
    return row.enterprise ? "enterprise" : "password"
}
// The VPN rows.
function vpnRows(vpns) {
    return vpns.map(function (v) { return { id: "vpn:" + v.name, name: v.name, active: v.active === true, glyph: L.GLYPHS.vpn } })
}
// The Bluetooth list (§8): connected, paired, nearby (while discovering, or while one pairs).
function btSections(devices, discovering, pairing) {
    invariant(Array.isArray(devices), "devices is not a list")
    var parts = { connected: [], paired: [], nearby: [] }
    for (var i = 0; i < devices.length; i++) {
        var d = devices[i], mine = pairing && pairing.address === d.address
        if (d.connected) parts.connected.push(btRow(d, pairing))
        else if (d.paired) parts.paired.push(btRow(d, pairing))
        else if (discovering || mine) parts.nearby.push(btRow(d, pairing))
    }
    var out = []
    ;["connected", "paired", "nearby"].forEach(function (id) {
        if (parts[id].length > 0) out.push({ id: id, title: BT_TITLES[id], rows: parts[id] })
    })
    return out
}
// One device row.
function btRow(device, pairing) {
    var view = pairingView(pairing, device.address)
    var subtitle = view && view.phase === "pairing" ? "Pairing…"
                 : device.connected ? "Connected" + (device.battery >= 0 ? " · " + device.battery + " %" : "")
                 : device.state === "connecting" ? "Connecting…" : device.state === "disconnecting" ? "Disconnecting…"
                 : device.paired ? "Paired" : ""
    return { id: "bt:" + device.address, address: device.address, name: device.name, glyph: device.glyph,
             subtitle: subtitle, connected: device.connected, paired: device.paired,
             busy: view !== null || device.state === "connecting" || device.state === "disconnecting" }
}
// The pairing view of a device's row (the header's views), or null.
function pairingView(pairing, address) {
    if (!pairing || pairing.address !== address || pairing.phase === "done") return null
    var phase = pairing.phase === "starting" ? "pairing" : pairing.phase
    return { phase: phase, passkey: pairing.passkey || "", error: pairing.error || "" }
}
// A device's menu (§8: Disconnect, Forget (risk), Rename, trust).
function btMenu(device) {
    return [device.connected ? { id: "bt:disconnect", label: "Disconnect", glyph: "link_off" }
                             : { id: "bt:connect", label: "Connect", glyph: "link" },
            { id: "bt:rename", label: "Rename…", glyph: "edit" },
            device.trusted ? { id: "bt:untrust", label: "Don't connect automatically", glyph: "block" }
                           : { id: "bt:trust", label: "Connect automatically", glyph: "verified" },
            { separator: true },
            { id: "bt:forget", label: "Forget", glyph: "delete", risk: true, confirm: "Press again to forget" }]
}
// The Sound page's sections.
function sound(sinks, sources, streams) {
    var dev = function (prefix) {
        return function (d) {
            return { id: prefix + d.id, nodeId: d.id, title: d.description, glyph: d.glyph, current: d.isDefault === true,
                     hasProfiles: d.deviceId >= 0, volume: d.volume, muted: d.muted === true }
        }
    }
    return { outputs: sinks.map(dev("sink:")), inputs: sources.map(dev("source:")),
             apps: streams.map(function (s) {
                 return { id: "stream:" + s.id, nodeId: s.id, app: s.app, icon: s.icon, volume: s.volume,
                          muted: s.muted === true, input: s.input === true }
             }) }
}
// A device's profile menu rows.
function profileMenu(profiles) {
    return profiles.map(function (p) { return { id: "profile:" + p.index, label: p.description, checked: p.current === true } })
}
// The night-light texts from NightLight's state ({ active, temperature, plan }), the settings and
// the sun ({ sunrise, sunset } or null).
function nightLight(state, settings, sun) {
    var start = state.plan && state.plan.nextStart ? state.plan.nextStart : null
    var text = state.active ? state.temperature + " K"
             : settings.schedule !== "off" && start ? "Auto · from " + F.time(start) : "Off"
    return { state: text, schedule: settings.schedule,
             sun: sun ? "Sunset " + F.time(sun.sunset) + " · sunrise " + F.time(sun.sunrise) : "" }
}
// The external monitors' rows (displays whose brightness has been read).
function ddcRows(displays) {
    return displays.filter(function (d) { return d.brightness >= 0 }).map(function (d) {
        return { id: "ddc:" + d.bus, bus: d.bus, name: d.connector || d.model, value: d.brightness }
    })
}
// The battery details (§8 Power).
var STATE_TEXT = { charging: "Charging", discharging: "Discharging", full: "Fully charged", pending: "Not charging",
                   empty: "Empty" }
function batteryRows(battery, details) {
    if (!battery || !battery.present) return []
    var out = [{ label: "Charge", value: Math.round(battery.percentage) + " %" }]
    if (STATE_TEXT[details.state]) out.push({ label: "State", value: STATE_TEXT[details.state] })
    if (battery.charging && battery.timeToFull > 0) out.push({ label: "Time to full", value: F.duration(battery.timeToFull) })
    else if (!battery.charging && battery.timeToEmpty > 0) out.push({ label: "Time left", value: F.duration(battery.timeToEmpty) })
    if (details.energyRate > 0) out.push({ label: "Energy rate", value: details.energyRate.toFixed(1) + " W" })
    if (details.health >= 0) out.push({ label: "Health", value: details.health + " %" })
    if (details.cycleCount >= 0) out.push({ label: "Cycles", value: String(details.cycleCount) })
    return out
}
// An idle stepper from a setting in seconds and the idle settings ({ dimAfter, lockAfter,
// screenOffAfter } in seconds), its steps limited to what Config accepts.
function idleStepper(key, label, seconds, idle) {
    invariant(key === "idle.lockAfter" || key === "idle.screenOffAfter", "not an idle stepper: " + key)
    invariant(seconds >= 0 && Math.floor(seconds) === seconds, "idle seconds not a whole number: " + seconds)
    var steps = IDLE_STEPS.filter(function (m) {
        if (m === 0) return true
        var s = m * 60
        if (idle.dimAfter > 0 && s <= idle.dimAfter) return false
        if (key === "idle.lockAfter") return !(idle.screenOffAfter > 0 && s > idle.screenOffAfter)
        return !(idle.lockAfter > 0 && s < idle.lockAfter)
    })
    var minutes = seconds / 60
    return { key: key, label: label, minutes: minutes, text: minutesText(minutes), steps: steps }
}
// The next value of `steps` from `minutes` in `direction` (±1), clamped to the ends. "Never" (0)
// counts as the largest.
function stepIdle(steps, minutes, direction) {
    invariant(Array.isArray(steps) && steps.length > 0, "no idle steps")
    invariant(direction === 1 || direction === -1, "a step is ±1")
    var rank = function (m) { return m === 0 ? Infinity : m }
    var at = steps.indexOf(minutes)
    if (at >= 0) return steps[Math.max(0, Math.min(steps.length - 1, at + direction))]
    if (direction > 0) {
        for (var i = 0; i < steps.length; i++) if (rank(steps[i]) > rank(minutes)) return steps[i]
        return steps[steps.length - 1]
    }
    for (var j = steps.length - 1; j >= 0; j--) if (rank(steps[j]) < rank(minutes)) return steps[j]
    return steps[0]
}
// The profile segments (Power.profiles, Power.profilesAvailable).
function profileOptions(profiles, available) {
    return available ? profiles.map(function (id) { return { value: id, label: P.entry(id).label } }) : []
}
// "5 min", "1 h", "1 h 30 min", "Never".
function minutesText(minutes) {
    invariant(minutes >= 0, "negative minutes")
    return minutes === 0 ? "Never" : F.duration(minutes * 60)
}
// A page's focusable rows: the header switch (when the page has one), the list rows of `sections`
// (kind "row"), then `tail` ([{ id, kind }], the page's own controls).
function pageRows(hasSwitch, sections, tail) {
    var out = hasSwitch ? [{ id: "switch", kind: "switch" }] : []
    for (var i = 0; i < sections.length; i++)
        for (var j = 0; j < sections[i].rows.length; j++) out.push({ id: sections[i].rows[j].id, kind: "row" })
    return out.concat(tail)
}
// The row of a section list with this id (null none).
function rowIn(sections, id) {
    for (var i = 0; i < sections.length; i++)
        for (var j = 0; j < sections[i].rows.length; j++) if (sections[i].rows[j].id === id) return sections[i].rows[j]
    return null
}
// A section list's delegate ids in order: "title:<section id>" before a titled section, then the
// ids of its rows.
function sectionIds(sections) {
    var ids = []
    for (var i = 0; i < sections.length; i++) {
        if (sections[i].title !== "") ids.push("title:" + sections[i].id)
        for (var j = 0; j < sections[i].rows.length; j++) ids.push(sections[i].rows[j].id)
    }
    return ids
}
// A page's focus moved by ↑ ↓ (direction ±1) over its rows; "" from nothing goes to the first.
function moveFocus(rows, id, direction) {
    invariant(direction === 1 || direction === -1, "a step is ±1")
    if (rows.length === 0) return ""
    var at = U.indexOfRow(rows, id)
    if (at < 0) return rows[0].id
    return rows[Math.max(0, Math.min(rows.length - 1, at + direction))].id
}
// The focus kept valid after the rows changed: the same row, else the row now at its old place.
function reconcileFocus(rows, id, previousRows) {
    if (id === "" || rows.length === 0) return ""
    if (U.indexOfRow(rows, id) >= 0) return id
    var was = U.indexOfRow(previousRows || [], id)
    return was < 0 ? "" : rows[Math.min(was, rows.length - 1)].id
}
// Invariants (phase 6): they throw "pages invariant: …".
function invariant(cond, message) { if (!cond) throw new Error("pages invariant: " + message) }
// A list of sections (Wi-Fi, Bluetooth): known section ids in their order, no empty section,
// every row id once; at most one current Wi-Fi network; the hidden row only in "more".
function checkSections(sections, order) {
    invariant(Array.isArray(sections), "sections is not a list")
    var ids = Object.create(null), last = -1, current = 0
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
