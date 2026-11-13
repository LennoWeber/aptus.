pragma ComponentBehavior: Bound
// Spotlight, the notch mode that reaches everything (surfaces/spotlight.md): the field, the empty
// view (pinned tiles, recent rows) or the results with their preview, the footer, the action menu
// and Quick Look. The Notch creates it on open and destroys it on close (04 §8), so everything
// that must outlive one open lives in the services, EmojiData and SpotlightState.
//
// args (from SurfaceManager.open): { query: string, scope: "" | "files" | "clipboard" | "emoji" |
// "run" | "jot" | "keys" }. A new args object while open (the same notch mode opened again with
// other args) replaces the query and scope.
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
    // The keystroke sequence number: every edit increments it; slow answers (files, calculator)
    // carry the number of the edit they answer and are dropped when stale (§9).
    property int seq: 0
    // When the current edit happened (ms, Date.now()), for the 120 ms slow-result rule (§6).
    property real editedAt: 0
    // Enter arrived before the final query's rows (typed fast, §10): run the first row once
    // they exist. Holds the modifiers of that Enter (-1 none pending).
    property int pendingEnter: -1
    // The id of a destructive row waiting for its second Enter (§5.1), "" none, and when the
    // first Enter came (ms).
    property string confirmId: ""
    property real confirmAt: 0
    // The result set contains a previewable row (the bulge is 920 wide, M-11; §7).
    property bool previewable: false
    // Quick Look: the preview enlarged into the 900 × 600 bulge (§7).
    property bool quickLook: false
    // The empty view (no query in the everything scope): pinned tiles and recent rows.
    readonly property bool empty: false
    // The empty view's records: pinned apps (Row records of type "app") and recent rows.
    property var pinned: []
    property var recent: []
    // The window that had focus when Spotlight opened (paste-back, emoji typing, "Move here").
    property string previousWindow: ""
    // A key was typed since open (the placeholder skips its rise, M-09).
    property bool typed: false

    // Timings of 07 §12 (ms): open → first frame, the last keystroke → rows, the slowest of this
    // open. Mirrored into SpotlightState.
    property real openedAt: 0
    property real openToFrameMs: -1
    property real keyToRowsMs: -1
    property real keyToRowsMaxMs: -1

    takesClock: true
    sizeSpring: "gentle"
}
