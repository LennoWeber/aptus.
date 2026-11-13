pragma ComponentBehavior: Bound
// Spotlight, the notch mode that reaches everything (surfaces/spotlight.md): the field, the empty
// view (pinned tiles, recent rows) or the results with their preview, the footer, the action menu
// and Quick Look. The Notch creates it on open and destroys it on close (04 §8), so everything
// that must outlive one open lives in the services, EmojiData and SpotlightState.
//
// args (from SurfaceManager.open): { query: string, scope: "" | "files" | "clipboard" | "emoji" |
// "run" | "jot" | "keys", t0: ms (Date.now() when the shortcut or IPC call fired; the start of the
// 07 §12 "key to first frame" measurement, else the creation time) }. A new args object while
// open (the same notch mode opened again with other args) replaces the query and scope.
import QtQuick
import qs.core
import qs.services
import qs.components

NotchMode {
    id: root

    // The query in the field without its scope prefix, and the active scope ("" = everything).
    property string query: ""
    property string scope: ""
    // The parsed query (js/query.js Parsed), recomputed on every edit.
    property var parsed: null
    // The rows on screen (js/providers.js Row records, ranked, at most maxResults), and the
    // selected one (-1 none; the first selectable row after every query change, §2).
    property var rows: []
    property int selected: -1
    // The selection was moved by hand since the last edit (§6 stability; Space opens Quick Look
    // only then, decision 10).
    property bool selectionMoved: false
    // The keystroke sequence number of the current edit (SpotlightState.nextSeq(): monotonic across
    // opens, because Calc and Files outlive one Spotlight); slow answers (files, calculator) carry
    // the number of the edit they answer and are dropped when stale (§9).
    property int seq: 0
    // When the current edit happened (ms, Date.now()), for the 120 ms slow-result rule (§6).
    property real editedAt: 0
    // Enter arrived before the final query's rows (typed fast, §10): run the first row once
    // they exist. Holds the modifiers of that Enter (-1 none pending), and when it came (ms): it
    // gives up after enterEarlyBudgetMs for in-memory rows, and for a pending calculator answer
    // when the helper is not ready or does not answer within slowResultStaleMs.
    property int pendingEnter: -1
    property real pendingEnterAt: 0
    // The id of a destructive row waiting for its second Enter (§5.1), "" none, and when the
    // first Enter came (ms).
    property string confirmId: ""
    property real confirmAt: 0
    // The result set contains a previewable row (the bulge is 920 wide, M-11; §7).
    property bool previewable: false
    // Quick Look: the preview enlarged into the 900 × 600 bulge (§7).
    property bool quickLook: false
    // Tab moved the keys into the preview (05 §5 "next section or column": colour and calculator
    // detail rows, where Enter copies the row); Shift+Tab or any edit returns them to the list.
    property bool previewFocus: false
    // The empty view (no query in the everything scope): pinned tiles and recent rows.
    readonly property bool empty: false
    // The empty view's records: pinned apps (Rows of provider "apps") and recent rows.
    property var pinned: []
    property var recent: []
    // The window that had focus when Spotlight opened (paste-back, emoji typing, "Move here").
    property string previousWindow: ""
    // A key was typed since open (the placeholder skips its rise, M-09).
    property bool typed: false

    // When the open started (ms: args.t0, else the creation time); the 07 §12 timings are written
    // straight into SpotlightState.
    property real openedAt: 0

    takesClock: true
    sizeSpring: "gentle"

    // Esc ladder (05 §3): leave Quick Look, cancel a pending destructive row, clear the query,
    // leave the scope; false at the last level (SurfaceManager closes).
    function back(): bool { throw new Error("not implemented"); }
    // The field's text changed: detect a scope prefix, parse, recompute rows (synchronously),
    // ask the slow providers, select the first row.
    function edit(text: string): void { throw new Error("not implemented"); }
    // Enter a scope ("" leaves it) with a query (M-12).
    function setScope(scope: string, text: string): void { throw new Error("not implemented"); }
    // Every key before the field (SearchField.keyPressed): navigation, Enter with modifiers,
    // Ctrl+1…9, Ctrl+K, Tab / Shift+Tab, Space (Quick Look), Ctrl+P / Ctrl+Delete, Backspace on
    // an empty query. Sets event.accepted when it used the key.
    function handleKey(event: var): void { throw new Error("not implemented"); }
    // Select a row (or a tile / recent row in the empty view); byHand marks selectionMoved.
    function select(index: int, byHand: bool): void { throw new Error("not implemented"); }
    // Move the selection by delta (wrapping at neither end).
    function move(delta: int): void { throw new Error("not implemented"); }
    // Run a row's action for these modifiers (Enter, Shift, Ctrl, Alt), through Execute.
    function activate(index: int, modifiers: int): void { throw new Error("not implemented"); }
    // The action menu of a row (Ctrl+K, right click), anchored at the row's right edge or (x, y).
    function openActions(index: int, x: real, y: real): void { throw new Error("not implemented"); }
    // Recompute the rows of the current query from the in-memory providers.
    function _refresh(): void { throw new Error("not implemented"); }
    // A slow provider answered (files, calculator) for keystroke `seq`: merge with the stability
    // rules (§6), or drop when stale.
    function _slow(provider: string, newRows: var, seq: int): void { throw new Error("not implemented"); }
    // Apply an Execute outcome: close, rewrite the query, change the scope, open a menu, confirm.
    function _apply(outcome: var): void { throw new Error("not implemented"); }
    // The providers' sources and context (js/providers.js).
    function _sources(): var { throw new Error("not implemented"); }
    function _context(): var { throw new Error("not implemented"); }
    // Mirror the state into SpotlightState.
    function _publish(): void { throw new Error("not implemented"); }
}
