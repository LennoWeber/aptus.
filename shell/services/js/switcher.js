.pragma library
.import "hypr.js" as H
// The Alt+Tab switcher of surfaces/overview.md §1 as pure functions: the window list in MRU order,
// the selection, app cycling, the strip's rows and geometry, and the state machine of the 150 ms
// quick switch. Switcher.qml feeds it Hypr's window records and Hypr's MRU (`focusOrder`, from
// `activewindowv2`) and runs the effects; SwitcherStrip draws what comes out.
//
// An item (one card; from a Hypr.windows record):
//   { address: "0x…", class, title, workspace: int (the workspace id; the badge shows it),
//     monitor: string, scratch: bool (in special:scratch: a `terminal` badge instead),
//     hidden: bool (Hyprland's hidden flag: the window is not on screen, the app icon shows
//     instead of a capture) }
//
// The state (Switcher.qml keeps its fields as properties):
//   { phase: "idle" | "armed" | "shown", items: [item] (the snapshot of the first Alt+Tab; [] when
//     idle), index: int (the selected item, -1 when idle), monitor: string (where it opened, "" when
//     idle) }
//   idle: nothing is shown and Alt+Tab has not been pressed; armed: Alt+Tab is down for less than
//   surfaces.switcher.altThresholdMs, no UI; shown: the strip is open in the notch.
//
// An event (what happened; Switcher.qml translates shortcuts, keys, timers and Hyprland into it
// without looking at the state):
//   { kind: "next" | "prev"      Alt+Tab / Alt+Shift+Tab (a shortcut, or Tab/arrows while shown);
//                                they always carry `items` and `monitor` (the snapshot a first
//                                press would take); step() uses them only when idle,
//             "threshold"        the armed timer ran out,
//             "commit"           Alt released (the release bind), Enter,
//             "cancel"           Esc,
//             "opened"           the switcher surface opened on `monitor` (SurfaceManager), also
//                                one that was queued behind a polkit prompt and opens late,
//             "closed"           the switcher surface closed on `monitor` (our own close, or from
//                                outside: another surface, the monitor left),
//             "refused"          opening the surface was refused or queued (locked, polkit),
//             "pick"             a card was clicked: index (select it and commit),
//             "cycleApp"         Alt+` / Alt+^: the next card of the selected card's app,
//             "close"            Q (no index: the selected card) or a middle click on card
//                                `index`: close that window (the card stays until "gone"),
//             "gone"             a window of the list closed: address,
//     items?: [item], monitor?: string, index?: int, address?: string }
// A next/prev while idle with no items, or with monitor "" (Hypr's focused monitor is "" for a
// moment after a workspace or fullscreen change), stays idle: nothing to switch, nowhere to open.
// While idle, every event but next/prev changes nothing: the release bind's "commit" fires on
// every Alt release, a "threshold" can be stale after a "disarm", "closed"/"gone" may arrive late.
// An "opened" while not shown (a late queued open, an IPC open) closes the surface again.
//
// A step's result: { state, effects: [effect] }, an effect being
//   { kind: "arm" }                      start the threshold timer,
//   { kind: "disarm" }                   stop it,
//   { kind: "open" }                     open the switcher surface on state.monitor,
//   { kind: "close", monitor }           close it there (state.monitor, or where a stray "opened"
//                                        happened; before a focus: the shell gives the keyboard
//                                        back first, as the away catcher does),
//   { kind: "focus", address }           focus that window (Hyprland switches workspace and monitor),
//   { kind: "closeWindow", address }     ask Hyprland to close that window
// Switcher.qml writes the new state before it runs the effects, so an event an effect causes
// synchronously (a "close" makes SurfaceManager report "closed") meets the new state.
//
// The strip's rows (SwitcherStrip's model, synced by address): the items in order, plus the
// cards still leaving after their window closed, at the place they had:
//   [{ address, item, leaving: bool }]
//
// The strip's geometry (tokens surfaces.switcher): { width, height, contentWidth, scroll } in px.
// The content starts padding / 2 inside the strip; item i's card sits at cardX(i) in it, and a
// leaving card keeps the x it had while the others move into its gap.

// The phases and the event kinds step() takes.
var PHASES = ["idle", "armed", "shown"]
var EVENTS = ["next", "prev", "threshold", "commit", "cancel", "opened", "closed", "refused", "pick", "cycleApp", "close",
              "gone"]
// switcher.scope (10-settings): the current monitor's workspaces, or every monitor's.
var SCOPES = ["monitor", "all"]

// The state before the first Alt+Tab and after every commit or cancel.
function idle() {
    return checkState({ phase: "idle", items: [], index: -1, monitor: "" })
}

// The items of a switcher opened on `monitor` (switcher.js item): Hypr's window records on that
// monitor's normal workspaces (scope "monitor") or on every monitor's (scope "all"), plus the
// scratch workspace's windows wherever it is, most recently focused first: `focusOrder` (Hypr's
// MRU addresses from `activewindowv2`), then the windows it does not know yet by Hyprland's
// focusHistoryId. Windows on other special workspaces are left out.
function itemsFor(windows, workspaces, focusOrder, monitor, scope) {
    invariant(Array.isArray(windows) && Array.isArray(workspaces) && Array.isArray(focusOrder), "itemsFor without window, workspace or focus lists")
    invariant(typeof monitor === "string", "itemsFor without a monitor name")
    invariant(SCOPES.indexOf(scope) >= 0, "unknown scope " + scope)
    var byId = {}
    for (var i = 0; i < workspaces.length; i++) byId[workspaces[i].id] = workspaces[i]
    var out = [], seen = {}
    for (var j = 0; j < windows.length; j++) {
        var w = windows[j]
        if (!H.isAddress(w.address) || seen[w.address]) continue
        // -1 is "no workspace", unless a record has that id: Quickshell gives a special
        // workspace the id -1
        var ws = byId[w.workspace] || null
        if (w.workspace === -1 && !ws) continue
        var special = ws ? !!ws.special : w.workspace < 0
        var scratch = special && !!ws && ws.name === H.SCRATCH
        if (special && !scratch) continue
        var on = ws ? ws.monitor : (w.monitor || "")
        if (!scratch && scope !== "all" && on !== monitor) continue
        seen[w.address] = true
        out.push({ address: w.address, "class": w["class"] || "", title: w.title || "", workspace: w.workspace,
                   monitor: on, scratch: scratch, hidden: !!w.hidden, _rank: rank(w, focusOrder) })
    }
    out.sort(function (a, b) { return a._rank - b._rank || (a.address < b.address ? -1 : 1) })
    for (var k = 0; k < out.length; k++) delete out[k]._rank
    checkItems(out)
    return out
}

// A window's MRU rank (phase 5): its index in `focusOrder`, else 100000 + its focusHistoryId
// (windows Hypr has not seen focused yet come after, in Hyprland's order).
function rank(window, focusOrder) {
    invariant(window && typeof window === "object" && Array.isArray(focusOrder), "rank without a window or focus order")
    var i = focusOrder.indexOf(window.address)
    return i >= 0 ? i : 100000 + (isInt(window.focusHistoryId) && window.focusHistoryId >= 0 ? window.focusHistoryId : 99999)
}

// Whether the cards carry a workspace badge: the items lie on more than one workspace (the
// scratch workspace counts as one).
function spansWorkspaces(items) {
    checkItems(items)
    var seen = {}, n = 0
    for (var i = 0; i < items.length; i++) {
        var key = items[i].scratch ? "scratch" : String(items[i].workspace)
        if (!seen[key]) { seen[key] = true; n++ }
    }
    return n > 1
}

// One transition of the quick-switch state machine (see the header): the new state and what
// Switcher.qml must do, in order.
function step(state, event) {
    checkState(state)
    checkEvent(event)
    var s = { phase: state.phase, items: state.items, index: state.index, monitor: state.monitor }
    var fx = []
    var k = event.kind
    // what is open ends: the timer while armed, the surface while shown
    var stop = function () { return s.phase === "armed" ? { kind: "disarm" } : { kind: "close", monitor: s.monitor } }
    if (k === "next" || k === "prev") {
        var d = k === "next" ? 1 : -1
        if (s.phase === "idle") {
            if (event.items.length === 0 || event.monitor === "") return done(s, fx)
            var n = event.items.length
            s = { phase: "armed", items: event.items, index: n === 1 ? 0 : (d > 0 ? 1 : n - 1), monitor: event.monitor }
            fx.push({ kind: "arm" })
        } else {
            s.index = wrap(s.index, d, s.items.length)
        }
    } else if (k === "threshold") {
        if (s.phase === "armed") { s.phase = "shown"; fx.push({ kind: "open" }) }
    } else if (k === "commit" || (k === "pick" && s.phase === "shown")) {
        if (s.phase === "idle") return done(s, fx)
        if (k === "pick") {
            if (event.index < 0 || event.index >= s.items.length) return done(s, fx)
            s.index = event.index
        }
        fx.push(stop())
        fx.push({ kind: "focus", address: s.items[s.index].address })
        s = idle()
    } else if (k === "cancel") {
        if (s.phase !== "idle") fx.push(stop())
        s = idle()
    } else if (k === "opened") {
        if (s.phase !== "shown") fx.push({ kind: "close", monitor: event.monitor })
    } else if (k === "closed") {
        if (s.phase === "shown" && event.monitor === s.monitor) s = idle()
    } else if (k === "refused") {
        if (s.phase === "shown") s = idle()
    } else if (k === "cycleApp") {
        if (s.phase !== "idle") s.index = nextOfApp(s.items, s.index)
    } else if (k === "close") {
        var i = event.index === undefined ? s.index : event.index
        if (s.phase !== "idle" && i >= 0 && i < s.items.length) fx.push({ kind: "closeWindow", address: s.items[i].address })
    } else if (k === "gone") {
        if (s.phase !== "idle") {
            var r = without(s.items, s.index, event.address)
            if (r.index < 0) {
                fx.push(stop())
                s = idle()
            } else {
                s.items = r.items
                s.index = r.index
            }
        }
    }
    return done(s, fx)
}

// step()'s postcondition: a valid state and only known effects with their fields.
var EFFECTS = ["arm", "disarm", "open", "close", "focus", "closeWindow"]
function done(state, effects) {
    checkState(state)
    for (var i = 0; i < effects.length; i++) {
        var e = effects[i]
        invariant(e && EFFECTS.indexOf(e.kind) >= 0, "unknown effect " + (e && e.kind))
        if (e.kind === "close") invariant(typeof e.monitor === "string", "close without a monitor")
        if (e.kind === "focus" || e.kind === "closeWindow")
            invariant(typeof e.address === "string" && e.address !== "", e.kind + " without an address")
    }
    return { state: state, effects: effects }
}

// index + delta, wrapping around count items (count ≥ 1).
function wrap(index, delta, count) {
    invariant(isInt(index) && isInt(delta) && isInt(count) && count >= 1, "wrap(" + index + ", " + delta + ", " + count + ")")
    return ((index + delta) % count + count) % count
}

// Alt+`: the index of the next item after `index` with the same class, wrapping; `index` when
// the app has no other window.
function nextOfApp(items, index) {
    checkItems(items)
    invariant(isInt(index) && index >= 0 && index < items.length, "nextOfApp index " + index + " of " + items.length)
    var cls = items[index]["class"]
    for (var d = 1; d < items.length; d++) {
        var i = (index + d) % items.length
        if (items[i]["class"] === cls) return i
    }
    return index
}

// The list after the window `address` closed: its card leaves. The selection stays on its window
// when another card left (index − 1 when that card was left of it); when the selected card left,
// the selection moves to the card that was right of it (the same index), the last card when it
// was the last. { items, index }; index −1 when no item is left.
function without(items, index, address) {
    checkItems(items)
    invariant(isInt(index) && index >= -1 && index < items.length, "without index " + index + " of " + items.length)
    invariant(typeof address === "string", "without an address")
    var at = -1
    for (var i = 0; i < items.length; i++) if (items[i].address === address) at = i
    if (at < 0) return { items: items, index: index }
    var out = items.slice(0, at).concat(items.slice(at + 1))
    var idx = out.length === 0 ? -1 : Math.min(index > at ? index - 1 : index, out.length - 1)
    invariant(idx === -1 ? out.length === 0 : idx >= 0 && idx < out.length, "without left index " + idx + " of " + out.length)
    return { items: out, index: idx }
}

// The strip's rows after the items changed: every item in order; a row whose address is no
// longer an item stays where it was, `leaving`, until dropRow() (its exit has ended).
function rowsFor(rows, items) {
    checkRows(rows)
    checkItems(items)
    var out = items.map(function (it) { return { address: it.address, item: it, leaving: false } })
    var where = function (a) { for (var i = 0; i < out.length; i++) if (out[i].address === a) return i; return -1 }
    for (var i = 0; i < rows.length; i++) {
        if (where(rows[i].address) >= 0) continue
        // a row that left stays right of the nearest earlier row that is still there
        var at = 0
        for (var k = i - 1; k >= 0; k--) {
            var p = where(rows[k].address)
            if (p >= 0) { at = p + 1; break }
        }
        out.splice(at, 0, { address: rows[i].address, item: rows[i].item, leaving: true })
    }
    checkRows(out)
    return out
}

// The rows without the leaving row of `address`.
function dropRow(rows, address) {
    checkRows(rows)
    invariant(typeof address === "string", "dropRow without an address")
    return rows.filter(function (r) { return !(r.leaving && r.address === address) })
}

// The strip's geometry for `count` cards with `index` selected (tokens: Tokens.surfaces.switcher):
// width = count × cardPitch + padding, at most maxWidth; beyond that the content scrolls so the
// selected card is centred (clamped to the content's ends). Phase 5: on a monitor narrower than
// maxWidth the caller passes tokens with maxWidth lowered to the room inside the frame.
function geometry(count, index, tokens) {
    checkTokens(tokens)
    // index may run ahead of count: the rows follow the items a moment later (SwitcherStrip).
    invariant(isInt(count) && count >= 0 && isInt(index) && index >= -1, "geometry(" + count + ", " + index + ")")
    var T = tokens
    var at = Math.min(index, count - 1)
    var content = count * T.cardPitch
    var width = Math.min(content + T.padding, T.maxWidth)
    var view = width - T.padding
    var scroll = 0
    if (content > view && at >= 0) scroll = Math.max(0, Math.min(at * T.cardPitch + T.cardPitch / 2 - view / 2, content - view))
    invariant(width <= T.maxWidth && scroll >= 0 && scroll <= Math.max(0, content - view), "geometry scroll " + scroll)
    return { width: width, height: T.cardHeight + T.padding, contentWidth: content, scroll: scroll }
}

// Item i's card x within the strip's content (tokens: Tokens.surfaces.switcher).
function cardX(i, tokens) {
    checkTokens(tokens)
    invariant(isInt(i) && i >= 0, "cardX of " + i)
    return i * tokens.cardPitch + (tokens.cardPitch - tokens.cardWidth) / 2
}

// Invariants (phase 6): they throw "switcher invariant: …". The callers' arguments, the state
// and the tokens are checked; Hyprland's records are taken as they come (a missing field reads as
// empty, never refused).
function invariant(cond, message) { if (!cond) throw new Error("switcher invariant: " + message) }
function isInt(n) { return typeof n === "number" && isFinite(n) && Math.floor(n) === n }

// A list of items: objects with a string address, the addresses unique.
function checkItems(items) {
    invariant(Array.isArray(items), "items is not a list")
    var seen = {}
    for (var i = 0; i < items.length; i++) {
        var it = items[i]
        invariant(it && typeof it === "object" && typeof it.address === "string" && it.address !== "", "item " + i + " without an address")
        invariant(!seen[it.address], "item " + it.address + " twice")
        seen[it.address] = true
    }
}

// A state (see the header): a known phase; idle holds nothing; armed and shown hold a non-empty
// snapshot, a selection inside it and the monitor they opened on.
function checkState(state) {
    invariant(state && typeof state === "object", "no state")
    invariant(PHASES.indexOf(state.phase) >= 0, "unknown phase " + state.phase)
    checkItems(state.items)
    invariant(isInt(state.index) && typeof state.monitor === "string", "state without index or monitor")
    if (state.phase === "idle")
        invariant(state.items.length === 0 && state.index === -1 && state.monitor === "", "idle with a snapshot, a selection or a monitor")
    else
        invariant(state.items.length > 0 && state.index >= 0 && state.index < state.items.length && state.monitor !== "",
                  state.phase + " with index " + state.index + " of " + state.items.length + " on '" + state.monitor + "'")
    return state
}

// An event (see the header): a known kind with the fields it needs.
function checkEvent(event) {
    invariant(event && typeof event === "object" && EVENTS.indexOf(event.kind) >= 0, "unknown event " + (event && event.kind))
    var k = event.kind
    if (k === "next" || k === "prev") {
        checkItems(event.items)
        invariant(typeof event.monitor === "string", k + " without a monitor")
    }
    if (k === "opened" || k === "closed") invariant(typeof event.monitor === "string", k + " without a monitor")
    if (k === "pick") invariant(isInt(event.index), "pick without an index")
    if (k === "close") invariant(event.index === undefined || isInt(event.index), "close with index " + event.index)
    if (k === "gone") invariant(typeof event.address === "string" && event.address !== "", "gone without an address")
}

// The strip's rows: { address, item, leaving } with unique addresses.
function checkRows(rows) {
    invariant(Array.isArray(rows), "rows is not a list")
    var seen = {}
    for (var i = 0; i < rows.length; i++) {
        var r = rows[i]
        invariant(r && typeof r.address === "string" && r.address !== "" && typeof r.leaving === "boolean" && r.item
                  && r.item.address === r.address, "row " + i + " malformed")
        invariant(!seen[r.address], "row " + r.address + " twice")
        seen[r.address] = true
    }
}

// Tokens.surfaces.switcher as the geometry reads it.
function checkTokens(t) {
    invariant(t && t.cardWidth > 0 && t.cardHeight > 0 && t.cardPitch >= t.cardWidth && t.padding >= 0 && t.maxWidth > 0,
              "surfaces.switcher tokens incomplete")
}
