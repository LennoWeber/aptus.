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
function idle() { throw new Error("not implemented") }

// The items of a switcher opened on `monitor` (switcher.js item): Hypr's window records on that
// monitor's normal workspaces (scope "monitor") or on every monitor's (scope "all"), plus the
// scratch workspace's windows wherever it is, most recently focused first: `focusOrder` (Hypr's
// MRU addresses from `activewindowv2`), then the windows it does not know yet by Hyprland's
// focusHistoryId. Windows on other special workspaces are left out.
function itemsFor(windows, workspaces, focusOrder, monitor, scope) { throw new Error("not implemented") }

// A window's MRU rank (phase 5): its index in `focusOrder`, else 100000 + its focusHistoryId
// (windows Hypr has not seen focused yet come after, in Hyprland's order).
function rank(window, focusOrder) { throw new Error("not implemented") }

// Whether the cards carry a workspace badge: the items lie on more than one workspace (the
// scratch workspace counts as one).
function spansWorkspaces(items) { throw new Error("not implemented") }

// One transition of the quick-switch state machine (see the header): the new state and what
// Switcher.qml must do, in order.
function step(state, event) { throw new Error("not implemented") }

// index + delta, wrapping around count items (count ≥ 1).
function wrap(index, delta, count) { throw new Error("not implemented") }

// Alt+`: the index of the next item after `index` with the same class, wrapping; `index` when
// the app has no other window.
function nextOfApp(items, index) { throw new Error("not implemented") }

// The list after the window `address` closed: its card leaves. The selection stays on its window
// when another card left (index − 1 when that card was left of it); when the selected card left,
// the selection moves to the card that was right of it (the same index), the last card when it
// was the last. { items, index }; index −1 when no item is left.
function without(items, index, address) { throw new Error("not implemented") }

// The strip's rows after the items changed: every item in order; a row whose address is no
// longer an item stays where it was, `leaving`, until dropRow() (its exit has ended).
function rowsFor(rows, items) { throw new Error("not implemented") }

// The rows without the leaving row of `address`.
function dropRow(rows, address) { throw new Error("not implemented") }

// The strip's geometry for `count` cards with `index` selected (tokens: Tokens.surfaces.switcher):
// width = count × cardPitch + padding, at most maxWidth; beyond that the content scrolls so the
// selected card is centred (clamped to the content's ends). Phase 5: on a monitor narrower than
// maxWidth the caller passes tokens with maxWidth lowered to the room inside the frame.
function geometry(count, index, tokens) { throw new Error("not implemented") }

// Item i's card x within the strip's content (tokens: Tokens.surfaces.switcher).
function cardX(i, tokens) { throw new Error("not implemented") }
