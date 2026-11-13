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

    // TODO(phase): bound to the field via edit(); args.query applied in Component.onCompleted
    //   and onArgsChanged (setScope(args.scope, args.query)).
    // The query in the field without its scope prefix, and the active scope ("" = everything).
    property string query: ""
    property string scope: ""
    // The parsed query (js/query.js Parsed), recomputed on every edit.
    property var parsed: null
    // TODO(phase): the layout: Column { SearchField; EmptyView (empty) | Row { ResultList
    //   (listWidth or width − 2·padding); Preview (previewWidth, when previewable &&
    //   spotlight.preview) }; Footer }; bulgeWidth = quickLook ? quickLookWidth : (previewable &&
    //   preview setting ? widthWithPreview : width); bulgeHeight = padding·2 + fieldHeight +
    //   content + footerHeight (openStartHeight before the empty view's stagger, M-09).
    // The rows on screen (js/providers.js Row records, ranked, at most maxResults), and the
    // selected one (-1 none; the first selectable row after every query change, §2).
    property var rows: []
    property int selected: -1
    // TODO(phase): false on every edit; true on Up/Down/Ctrl+P/N/PageUp/Down/Home/End/hover?
    //   (hover does not count: only keys and clicks).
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
    // first Enter came (ms). Spotlight decides this before calling Execute (menu rows confirm
    // inside Menu.qml).
    property string confirmId: ""
    property real confirmAt: 0
    // TODO(phase): rows.some(r => r.preview) (§7: the width never changes while moving).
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
    // TODO(phase): SurfaceManager monitor state's previousWindow (recorded when the keyboard was
    //   taken), else Hypr.activeWindow.address at creation.
    // The window that had focus when Spotlight opened (paste-back, emoji typing, "Move here").
    property string previousWindow: ""
    // TODO(phase): true on the first edited() (the placeholder skips its rise).
    // A key was typed since open (the placeholder skips its rise, M-09).
    property bool typed: false

    // TODO(phase): args.t0 || Date.now() in Component.onCompleted; the first frameSwapped of the
    //   layer's window after creation → SpotlightState.openToFrameMs = now − openedAt (Log perf);
    //   field.focusField() first thing; Calc.start(); Clipboard.refresh() in the clipboard scope;
    //   SpotlightState.open = true, monitor; Component.onDestruction → SpotlightState.open =
    //   false.
    // When the open started (ms: args.t0, else the creation time); the 07 §12 timings are written
    // straight into SpotlightState.
    property real openedAt: 0

    takesClock: true
    sizeSpring: "gentle"

    // TODO(phase): quickLook → false; previewFocus → false; confirmId → cancel; query non-empty
    //   → setScope(scope, ''); scope → setScope('', ''); else false.
    // Esc ladder (05 §3): leave Quick Look, cancel a pending destructive row, clear the query,
    // leave the scope; false at the last level (SurfaceManager closes).
    function back(): bool { throw new Error("not implemented"); }
    // TODO(phase): detectScope on the raw text when no scope (setScope with the rest); seq =
    //   SpotlightState.nextSeq(); editedAt = Date.now(); typed = true; selectionMoved = false;
    //   confirmId = ''; previewFocus = false; parsed = Q.parse; _refresh(); ask Calc
    //   (patterns.calc or mode calc, also for long queries) and Files (files scope; everything
    //   scope with ≥ 2 chars? no: §5 Files = recent in everything, search in the files scope and
    //   when the everything scope has < 3 rows? — decide in phase 5) with seq; keyToRowsMs = now −
    //   editedAt after _refresh (SpotlightState).
    // The field's text changed: detect a scope prefix, parse, recompute rows (synchronously),
    // ask the slow providers, select the first row.
    function edit(text: string): void { throw new Error("not implemented"); }
    // TODO(phase): scope = s; field.setText(text); edit(text) without re-detecting; the chip
    //   animates (M-12) in SearchField; Clipboard.refresh() when entering the clipboard scope;
    //   EmojiData.load() when entering emoji.
    // Enter a scope ("" leaves it) with a query (M-12).
    function setScope(scope: string, text: string): void { throw new Error("not implemented"); }
    // TODO(phase): Up/Down/Ctrl+P/Ctrl+N move (in previewFocus: Preview.moveDetail); PageUp/Down
    //   ±visibleRows; Home/End when the field is empty; Enter → pendingEnter when rows are stale
    //   (the last edit's providers not done: calc pending for a calc-shaped query) else
    //   activate(selected, modifiers & (Shift|Ctrl)); Ctrl+1..9 activate(n−1); Ctrl+K openActions;
    //   Tab → previewFocus when the selection has a detail preview / in the empty view to the
    //   recent rows, Shift+Tab back; Space → quickLook when selectionMoved and the selection has a
    //   preview, Space again closes it; Ctrl+C / Ctrl+Delete / Ctrl+S → row.keys; Delete in
    //   clipboard scope → delete; Backspace on empty query with a scope → scopeRemoved;
    //   Ctrl+Backspace clears the field; Esc is MonitorShell's (back ladder).
    // Every key before the field (SearchField.keyPressed): navigation, Enter with modifiers,
    // Ctrl+1…9, Ctrl+K, Tab / Shift+Tab, Space (Quick Look), Ctrl+P / Ctrl+Delete, Backspace on
    // an empty query. Sets event.accepted when it used the key.
    function handleKey(event: var): void { throw new Error("not implemented"); }
    // TODO(phase): clamp to selectable rows (skip selectable false); byHand → selectionMoved;
    //   ResultList.ensureVisible; Preview row; _publish.
    // Select a row (or a tile / recent row in the empty view); byHand marks selectionMoved.
    function select(index: int, byHand: bool): void { throw new Error("not implemented"); }
    // TODO(phase): next selectable index in direction; stop at the ends (no wrap); empty view →
    //   EmptyView.next.
    // Move the selection by delta (wrapping at neither end).
    function move(delta: int): void { throw new Error("not implemented"); }
    // TODO(phase): row = rows[index] (empty view: EmptyView.rowAt); not selectable → nothing;
    //   risk and confirmId !== row.id → confirmId = row.id, confirmAt = now, a
    //   destructiveConfirmMs Timer clears it; else exe.query = query; _apply(exe.run(row,
    //   modifiers)); row.frecency → Frecency.record(row.id, query).
    // Run a row's action for these modifiers (Enter, Shift, Ctrl, Alt), through Execute.
    function activate(index: int, modifiers: int): void { throw new Error("not implemented"); }
    // TODO(phase): menu rows P.menuFor(row, ctx) (files: Files.appsFor first, then open);
    //   anchor: the row's right edge (ResultList.rowRect mapped to the window) or (x, y);
    //   SurfaceManager.openMenu(monitorName, { anchorX, anchorY, model, owner: 'spotlight',
    //   onTriggered: m => _apply(exe.menu(row, m.id)) }).
    // The action menu of a row (Ctrl+K, right click), anchored at the row's right edge or (x, y).
    function openActions(index: int, x: real, y: real): void { throw new Error("not implemented"); }
    // TODO(phase): rows = P.search(parsed, _sources(), _context()) (+ the last calc row when it
    //   answers this seq's query text, so it does not flicker); empty = !query && !scope; selected
    //   = first selectable; previewable; pendingEnter → run it when rows are final; _publish().
    // Recompute the rows of the current query from the in-memory providers.
    function _refresh(): void { throw new Error("not implemented"); }
    // TODO(phase): seq !== this.seq → drop; late = Date.now() − editedAt > slowResultStaleMs;
    //   R.mergeSlow(rows, provider, newRows, selected id, selectionMoved, late, maxResults);
    //   keyToRowsMs not touched (slow budgets are their own: Log perf files/calc ms).
    // A slow provider answered (files, calculator) for keystroke `seq`: merge with the stability
    // rules (§6), or drop when stale.
    function _slow(provider: string, newRows: var, seq: int): void { throw new Error("not implemented"); }
    // TODO(phase): null → nothing; confirm → keep; query/scope → setScope; menu →
    //   SurfaceManager.openMenu; close → closeRequested() (activation closes, 05 §3).
    // Apply an Execute outcome: close, rewrite the query, change the scope, open a menu, confirm.
    function _apply(outcome: var): void { throw new Error("not implemented"); }
    // TODO(phase): { apps: Apps.entries, windows: Hypr.windows, workspaces: Hypr.workspaces,
    //   schema: Config.schema, values (Config.get per key, lazily), binds: Binds.binds, emoji:
    //   EmojiData (scope emoji only), clips: Clipboard.entries, recentFiles: Files.recent,
    //   commands: Frecency.commands(20), recentIds: Frecency.recent(20) } — references only,
    //   nothing copied per keystroke.
    // The providers' sources and context (js/providers.js).
    function _sources(): var { throw new Error("not implemented"); }
    // TODO(phase): { now, home: Paths.home, workspace (the monitor's active workspace id),
    //   focusedClass/Address of previousWindow, focusedApp: Apps.idFor(class), settings
    //   (spotlight.*, files.*, clipboard.*, apps.*, power.allowSuspend), weights:
    //   Tokens.surfaces.spotlight, catalogue (Network.vpns, Audio.sinks/sources, Theme accents,
    //   Settings pages from the schema, Capture.recording), frecency accessors bound to Frecency
    //   }.
    function _context(): var { throw new Error("not implemented"); }
    // TODO(phase): SpotlightState.query/scope/rows ({ id, provider, title }
    //   only)/selected/selectedId/preview/quickLook/confirmId.
    // Mirror the state into SpotlightState.
    function _publish(): void { throw new Error("not implemented"); }
}
