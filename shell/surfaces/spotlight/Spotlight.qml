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
import "js/query.js" as Q
import "js/rank.js" as R
import "js/providers.js" as P
import "../../services/js/frecency.js" as FJ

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
    // The selection was moved by hand (keys or a click; hover does not count) since the last edit
    // (§6 stability; Space opens Quick Look only then, decision 10).
    property bool selectionMoved: false
    // The keystroke sequence number of the current edit (SpotlightState.nextSeq(): monotonic across
    // opens, because Calc and Files outlive one Spotlight); slow answers (files, calculator) carry
    // the number of the edit they answer and are dropped when stale (§9).
    property int seq: 0
    // When the current edit happened (ms, Date.now()), for the 120 ms slow-result rule (§6).
    property real editedAt: 0
    // Enter arrived before the final query's rows (a calculator answer pending, §10): run the
    // selected row once they exist. Holds the modifiers of that Enter (-1 none pending), and when
    // it came (ms): it gives up after slowResultStaleMs, at once when the helper is not ready.
    property int pendingEnter: -1
    property real pendingEnterAt: 0
    // The id of a destructive row waiting for its second Enter (§5.1), "" none, and when the
    // first Enter came (ms). Spotlight decides this before calling Execute (menu rows confirm
    // inside Menu.qml).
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
    readonly property bool empty: query === "" && scope === ""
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

    readonly property var _t: Tokens.surfaces.spotlight
    // The providers' context for this open (settings and the catalogue are read once per open).
    property var _ctx: null
    // The last calculator row and the query text it answers (kept across keystrokes so it does
    // not flicker while the next answer is on its way).
    property var _calcRow: null
    property string _calcFor: ""
    // The bulge grew past the field (M-09: openStartHeight until the empty view's stagger).
    property bool _grown: false
    // A keystroke's time waiting for the frame that shows its rows, and when the in-memory
    // providers' rows were ready (07 §12: keystroke → rows is the providers' work, before the
    // list builds its delegates; keystroke → frame includes those).
    property real _frameFor: 0
    property real _rowsAt: 0
    readonly property var _selectedRow: empty ? emptyView.rowAt(selected) : (selected >= 0 && selected < rows.length ? rows[selected] : null)
    readonly property bool _previewOn: previewable && Config.get("spotlight.preview") !== false
    readonly property real _contentW: bulgeWidth - _t.padding * 2

    takesClock: true
    sizeSpring: "gentle"
    keys: [{ keys: "↵", does: "Open" }, { keys: "⇧↵ ⌃↵", does: "Alternatives" }, { keys: "⌃K", does: "Actions" },
           { keys: "⌃1…⌃9", does: "Open that row" }, { keys: "Tab", does: "Into the preview" },
           { keys: "Space", does: "Quick Look" }, { keys: "Esc", does: "Clear, leave the scope, close" }]

    bulgeWidth: quickLook ? _t.quickLookWidth : (_previewOn && !empty ? _t.widthWithPreview : _t.width)
    bulgeHeight: {
        if (quickLook) return _t.quickLookHeight;
        if (!_grown && empty && !typed) return _t.openStartHeight;
        const content = empty ? emptyView.implicitHeight : (_previewOn ? _t.maxListHeight : list.listHeight);
        return _t.padding * 2 + _t.fieldHeight + (content > 0 ? _t.padding + content : 0) + _t.footerHeight;
    }

    // Esc ladder (05 §3): leave Quick Look, cancel a pending destructive row, clear the query,
    // leave the scope; false at the last level (SurfaceManager closes).
    function back(): bool {
        if (quickLook) { quickLook = false; _publish(); return true; }
        if (previewFocus) { previewFocus = false; return true; }
        if (confirmId !== "") { confirmId = ""; _publish(); return true; }
        if (query !== "") { setScope(scope, ""); return true; }
        if (scope !== "") { setScope("", ""); return true; }
        return false;
    }
    // The field's text changed: detect a scope prefix, parse, recompute rows (synchronously),
    // ask the slow providers, select the first row.
    function edit(text: string): void {
        const t0 = Date.now();
        if (scope === "") {
            const d = Q.detectScope(text);
            if (d) { setScope(d.scope, d.rest); return; }
        }
        query = text;
        _edited(t0);
    }
    // Enter a scope ("" leaves it) with a query (M-12).
    function setScope(s: string, text: string): void {
        const t0 = Date.now();
        scope = s;
        query = text;
        field.setText(text);
        if (s === "emoji") EmojiData.load();
        Clipboard.watching = s === "clipboard" || s === "";
        if (s === "clipboard" && (Clipboard.stale || !Clipboard.loaded)) Clipboard.refresh();
        _edited(t0);
    }
    // Every key before the field (SearchField.keyPressed): navigation, Enter with modifiers,
    // Ctrl+1…9, Ctrl+K, Tab / Shift+Tab, Space (Quick Look), Ctrl+C / Ctrl+Delete / Ctrl+S,
    // Backspace on an empty query. Sets event.accepted when it used the key.
    function handleKey(event: var): void {
        const k = event.key, mods = event.modifiers;
        const ctrl = (mods & Qt.ControlModifier) !== 0, shift = (mods & Qt.ShiftModifier) !== 0;
        const plain = (mods & (Qt.ControlModifier | Qt.ShiftModifier | Qt.AltModifier | Qt.MetaModifier)) === 0;
        const row = _selectedRow;
        let used = true;
        if ((k === Qt.Key_Up && plain) || (k === Qt.Key_P && ctrl)) {
            if (previewFocus) preview.moveDetail(-1); else move(-1);
        } else if ((k === Qt.Key_Down && plain) || (k === Qt.Key_N && ctrl)) {
            if (previewFocus) preview.moveDetail(1); else move(1);
        } else if (empty && (k === Qt.Key_Left || k === Qt.Key_Right) && plain) {
            const n = emptyView.next(selected, k);
            if (n >= 0) select(n, true);
        } else if (k === Qt.Key_PageUp && plain) {
            move(-_t.visibleRows);
        } else if (k === Qt.Key_PageDown && plain) {
            move(_t.visibleRows);
        } else if ((k === Qt.Key_Home || k === Qt.Key_End) && plain && query === "" && !empty) {
            select(k === Qt.Key_Home ? _firstSelectable(rows) : _lastSelectable(rows), true);
        } else if (k === Qt.Key_Return || k === Qt.Key_Enter) {
            const m = mods & (Qt.ShiftModifier | Qt.ControlModifier | Qt.AltModifier);
            if (previewFocus) preview.copyDetail();
            else if (_waitForCalc()) { pendingEnter = m; pendingEnterAt = Date.now(); pendingTimer.restart(); }
            else activate(selected, m);
        } else if (ctrl && !shift && k >= Qt.Key_1 && k <= Qt.Key_9) {
            const n = k - Qt.Key_1;
            if (empty) activate(pinned.length + n, 0); else activate(n, 0);
        } else if (ctrl && k === Qt.Key_K) {
            openActions(selected, -1, -1);
        } else if (k === Qt.Key_Tab && !ctrl) {
            if (empty) { if (recent.length > 0) select(pinned.length, true); }
            else if (row && row.preview && (row.preview.kind === "colour" || row.preview.kind === "calc") && _previewOn) previewFocus = true;
        } else if (k === Qt.Key_Backtab) {
            if (previewFocus) previewFocus = false;
            else if (empty && pinned.length > 0) select(0, true);
        } else if (k === Qt.Key_Space && plain && (quickLook || (selectionMoved && row && row.preview && !empty))) {
            quickLook = !quickLook;
            _publish();
        } else if (ctrl && k === Qt.Key_C && row && row.keys && row.keys["ctrl+c"] && field.selectedText === "") {
            _perform(row.keys["ctrl+c"], row);
        } else if (ctrl && k === Qt.Key_Delete && row && row.keys && row.keys["ctrl+delete"]) {
            _perform(row.keys["ctrl+delete"], row);
        } else if (ctrl && k === Qt.Key_S && row && row.keys && row.keys["ctrl+s"]) {
            _perform(row.keys["ctrl+s"], row);
        } else if (k === Qt.Key_Delete && plain && scope === "clipboard" && row && row.keys && row.keys["ctrl+delete"]
                   && field.cursorAtEnd) {
            _perform(row.keys["ctrl+delete"], row);
        } else if (k === Qt.Key_Backspace && plain && query === "" && scope !== "") {
            setScope("", "");
        } else {
            used = false;
        }
        // anything else cancels a pending destructive row (§5.1)
        // (Esc cancels it in back(), the first rung of the ladder that applies)
        if (confirmId !== "" && k !== Qt.Key_Return && k !== Qt.Key_Enter && k !== Qt.Key_Escape) { confirmId = ""; _publish(); }
        if (used) event.accepted = true;
    }
    // Select a row (or a tile / recent row in the empty view); byHand marks selectionMoved.
    function select(index: int, byHand: bool): void {
        const n = empty ? emptyView.count : rows.length;
        if (n === 0) { selected = -1; _publish(); return; }
        const i = Math.max(0, Math.min(n - 1, index));
        if (!empty && rows[i].selectable === false) return;
        if (i !== selected && confirmId !== "") confirmId = "";
        selected = i;
        if (byHand) selectionMoved = true;
        if (!empty) list.ensureVisible(i);
        _publish();
    }
    // Move the selection by delta (wrapping at neither end).
    function move(delta: int): void {
        if (empty) {
            const n = emptyView.next(selected, delta < 0 ? Qt.Key_Up : Qt.Key_Down);
            if (n >= 0) select(n, true);
            return;
        }
        if (rows.length === 0) return;
        let i = selected < 0 ? 0 : selected + delta;
        i = Math.max(0, Math.min(rows.length - 1, i));
        // step over rows that cannot be selected, in the direction of travel (then back)
        const dir = delta < 0 ? -1 : 1;
        let j = i;
        while (j >= 0 && j < rows.length && rows[j].selectable === false) j += dir;
        if (j < 0 || j >= rows.length) { j = i; while (j >= 0 && j < rows.length && rows[j].selectable === false) j -= dir; }
        if (j >= 0 && j < rows.length) select(j, true);
    }
    // Run a row's action for these modifiers (Enter, Shift, Ctrl, Alt), through Execute.
    function activate(index: int, modifiers: int): void {
        const row = empty ? emptyView.rowAt(index) : (index >= 0 && index < rows.length ? rows[index] : null);
        if (!row || row.selectable === false || !row.enter) return;
        if (index !== selected) selected = index;
        // Shift/Ctrl skip the confirm only for the row's other action; without one they are Enter
        const alt = ((modifiers & Qt.ControlModifier) !== 0 && !!row.ctrl) || ((modifiers & Qt.ShiftModifier) !== 0 && !!row.shift);
        if (row.risk && !alt && (confirmId !== row.id || Date.now() - confirmAt > _t.destructiveConfirmMs)) {
            confirmId = row.id;
            confirmAt = Date.now();
            confirmTimer.restart();
            _publish();
            return;
        }
        confirmId = "";
        exe.query = query;
        const outcome = exe.run(row, modifiers);
        if (row.frecency && outcome && !outcome.menu) Frecency.record(row.id, query);
        _apply(outcome, index);
    }
    // The action menu of a row (Ctrl+K, right click), anchored at the row's right edge or (x, y)
    // (window coordinates; -1 for the row's edge).
    function openActions(index: int, x: real, y: real): void {
        const row = empty ? emptyView.rowAt(index) : (index >= 0 && index < rows.length ? rows[index] : null);
        if (!row || row.selectable === false || row.provider === "none") return;
        const show = () => {
            const model = P.menuFor(row, _ctx);
            if (model.length === 0) return;
            let ax = x, ay = y;
            if (x < 0) {
                const r = empty ? emptyView.itemRect(index) : list.rowRect(index);
                ax = r.x + r.width;
                ay = r.y;
            }
            SurfaceManager.openMenu(monitorName, { anchorX: ax, anchorY: ay, owner: "spotlight", model: model,
                                                   onTriggered: m => root._menuTriggered(row, index, m) });
        };
        if (row.provider === "files" && row.data && !row.data.isDir) {
            const s0 = SpotlightState.lastSeq;
            Files.appsFor(row.data.path, ids => {
                // a late answer: only while this open still shows the row, nothing typed since
                if (!SpotlightState.open || SpotlightState.lastSeq !== s0 || !SpotlightState.rows.some(r => r.id === row.id)) return;
                root._ctx.openWith = ids.map(id => Apps.byId[id]).filter(a => !!a);
                show();
            });
        } else {
            _ctx.openWith = [];
            show();
        }
    }

    // Parse and refresh after the query or scope changed; ask the slow providers.
    function _edited(t0: real): void {
        seq = SpotlightState.nextSeq();
        editedAt = t0;
        pendingEnter = -1;                      // anything typed cancels an Enter waiting for the calculator
        pendingTimer.stop();
        if (query !== "") typed = true;
        selectionMoved = false;
        confirmId = "";
        previewFocus = false;
        quickLook = false;
        parsed = Q.parse(query, scope, { longChars: _t.longQueryChars, home: Paths.home,
                                         webShortcuts: Config.get("spotlight.webShortcuts") || {} });
        _refresh();
        const p = parsed;
        const text = p.text.trim();
        if (scope === "" && p.patterns.calc && P.enabled("calculator", _ctx)) Calc.ask(text, seq);
        const files = P.enabled("files", _ctx) && ((scope === "files" && text !== "")
                      || (scope === "" && p.mode === "" && !p.long && p.folded.length >= 3));
        Files.search(files ? text : "", seq);
        const ms = _rowsAt - t0;
        SpotlightState.keyToRowsMs = ms;
        if (ms > SpotlightState.keyToRowsMaxMs) SpotlightState.keyToRowsMaxMs = ms;
        Log.debug("perf", "spotlight: rows " + ms + " ms, list and slow providers asked " + (Date.now() - t0) + " ms");
        _frameFor = t0;
    }
    // Recompute the rows of the current query from the in-memory providers.
    function _refresh(): void {
        if (!parsed) return;
        _ctx.now = Date.now();
        _ctx.scope = scope;
        _ctx.frecency.store = Frecency.store;
        _ctx.frecency.now = _ctx.now;
        const src = _sources();
        if (empty) {
            const v = P.emptyView(src, _ctx);
            _rowsAt = Date.now();
            pinned = v.pinned;
            recent = v.recent;
            rows = [];
            previewable = false;
            selected = emptyView.count > 0 ? (recent.length > 0 ? pinned.length : 0) : -1;
            _publish();
            return;
        }
        let list = P.search(parsed, src, _ctx);
        const text = parsed.text.trim();
        if (_calcRow && scope === "" && parsed.patterns.calc && _calcFor === text) {
            list = R.sortRows(list.filter(r => r.provider !== "none").concat([_calcRow]), _t.maxResults);
        } else if (!parsed.patterns.calc) {
            _calcRow = null;
            _calcFor = "";
        }
        _rowsAt = Date.now();
        rows = list;
        previewable = list.some(r => !!r.preview);
        selected = _firstSelectable(list);
        _publish();
    }
    // Keep the selection's row while the rows change from outside (a pin, a delete). The slow
    // providers' rows stay (they are not asked again), except `drop` (a row just trashed).
    function _refreshKeep(drop: string): void {
        const id = _selectedRow ? _selectedRow.id : "";
        const moved = selectionMoved;
        const slow = empty ? [] : rows.filter(r => r.slow && r.id !== drop);
        _refresh();
        if (!empty) {
            const shown = {}, byProvider = {};
            for (const r of rows) shown[r.id] = true;
            for (const r of slow) if (!shown[r.id]) (byProvider[r.provider] = byProvider[r.provider] || []).push(r);
            const providers = Object.keys(byProvider);
            if (providers.length > 0) {
                let list = rows;
                for (const p of providers) list = R.mergeSlow(list, p, byProvider[p], "", false, false, _t.maxResults).rows;
                rows = list.filter(r => r.provider !== "none");
                previewable = rows.some(r => !!r.preview);
            }
            const i = id !== "" ? rows.findIndex(r => r.id === id) : -1;
            selected = i >= 0 ? i : _firstSelectable(rows);
        }
        selectionMoved = moved;
        _publish();
    }
    // A slow provider answered (files, calculator) for keystroke `seq`: merge with the stability
    // rules (§6), or drop when stale.
    function _slow(provider: string, newRows: var, s: int): void {
        if (s !== seq || empty) return;
        // an Enter waiting for the calculator takes its row first, however late it came
        // a result the in-memory providers already show (a recent file) keeps its row and place
        const shown = {};
        for (const r of rows) if (!r.slow) shown[r.id] = true;
        newRows = newRows.filter(r => !shown[r.id]);
        // "No results" rows (§10) give way to any slow provider's rows, which then sort as on time
        const cleared = newRows.length > 0 && rows.some(r => r.provider === "none");
        const late = !cleared && Date.now() - editedAt > _t.slowResultStaleMs && !(pendingEnter >= 0 && provider === "calculator");
        const selId = _selectedRow && !cleared ? _selectedRow.id : "";
        const m = R.mergeSlow(cleared ? rows.filter(r => r.provider !== "none") : rows, provider, newRows, selId,
                              selectionMoved && !cleared, late, _t.maxResults);
        const list = m.rows;
        rows = list;
        previewable = list.some(r => !!r.preview);
        const keep = m.selected >= 0 ? list.findIndex(r => r.id === selId) : -1;
        selected = keep >= 0 ? keep : _firstSelectable(list);
        _publish();
        if (pendingEnter >= 0 && provider === "calculator") _runPending(false);
    }
    // Apply an Execute outcome: close, rewrite the query, change the scope, open a menu, confirm.
    function _apply(outcome: var, index: int): void {
        if (!outcome) return;
        if (outcome.menu === true) { openActions(index, -1, -1); return; }
        if (outcome.scope !== undefined) { setScope(outcome.scope, outcome.query || ""); return; }
        if (outcome.query !== undefined) {
            field.setText(outcome.query);
            edit(outcome.query);
            return;
        }
        if (outcome.close) { closeRequested(); return; }
        if (outcome.keep) _refreshKeep(outcome.drop || "");
    }
    // A menu row was chosen (the menu closed itself).
    function _menuTriggered(row: var, index: int, m: var): void {
        if (!m || !m.id) return;
        exe.query = query;
        const outcome = exe.menu(row, m.id);
        if (row.frecency && outcome && outcome.close && m.id !== "hide") Frecency.record(row.id, query);
        _apply(outcome, index);
    }
    // One of a row's extra keys (Ctrl+C, Ctrl+Delete, Ctrl+S).
    function _perform(action: var, row: var): void {
        exe.query = query;
        _apply(exe.perform(action, row), selected);
    }
    // Enter must wait for the calculator: a calc-shaped query whose answer is still on its way.
    function _waitForCalc(): bool {
        return parsed !== null && scope === "" && parsed.patterns.calc && Calc.pending
               && !(_calcRow && _calcFor === parsed.text.trim());
    }
    // The calculator answered, or `timedOut`: then a calc-shaped query runs only a real result,
    // never "Search files" or the web row in place of the answer (§10).
    function _runPending(timedOut: bool): void {
        if (pendingEnter < 0) return;
        const m = pendingEnter;
        pendingEnter = -1;
        pendingTimer.stop();
        const row = _selectedRow;
        if (timedOut && (!row || row.provider === "none" || row.provider === "web")) return;
        activate(selected, m);
    }
    function _firstSelectable(list: var): int {
        for (let i = 0; i < list.length; i++) if (list[i].selectable !== false) return i;
        return -1;
    }
    function _lastSelectable(list: var): int {
        for (let i = list.length - 1; i >= 0; i--) if (list[i].selectable !== false) return i;
        return -1;
    }
    // The providers' sources and context (js/providers.js): references only, nothing copied per
    // keystroke.
    function _sources(): var {
        return {
            apps: Apps.entries, windows: Hypr.windows, workspaces: Hypr.workspaces, schema: Config.schema,
            value: key => Config.get(key), binds: Binds.binds,
            emoji: scope === "emoji" ? EmojiData.search(parsed.folded, _t.maxResults, _t) : [],
            clips: Clipboard.entries, recentFiles: Files.recent, commands: scope === "run" ? Frecency.commands(20) : [],
            recentIds: empty ? Frecency.recent(_t.recentRows * 3) : []
        };
    }
    function _context(): var {
        const settings = {};
        const keys = Config.schema && Config.schema.keys ? Object.keys(Config.schema.keys) : [];
        for (const k of keys) if (k.indexOf("spotlight.") === 0 || k === "power.allowSuspend") settings[k] = Config.get(k);
        const win = Hypr.windows.find(w => w.address === previousWindow) || null;
        const cls = win ? String(win["class"] || "") : "";
        const mon = Hypr.monitor(monitorName);
        const pages = (Config.schema && Config.schema.pages) || [];
        const label = x => typeof x === "string" ? x : String(x.label || x.description || x.name || x.id);
        return {
            now: Date.now(), home: Paths.home, workspace: mon ? mon.activeWorkspace : -1,
            focusedClass: cls, focusedAddress: previousWindow, focusedApp: cls ? Apps.idFor(cls).replace(/\.desktop$/, "") : "",
            settings: settings, weights: _t, scope: scope, jotAvailable: Jot.available,
            pinned: (Config.get("spotlight.pinned") || []).map(x => String(x).replace(/\.desktop$/, "")), openWith: [],
            iconFor: c => Apps.iconFor(c), appNameFor: c => Apps.nameFor(c),
            catalogue: {
                allowSuspend: Config.get("power.allowSuspend") === true, vpns: (Network.vpns || []).map(label),
                vpnActive: Network.vpnActive, recording: Capture.recording, focusRunning: Focus.running,
                accents: Tokens.accents.map(a => a.name), pages: pages.map(p => ({ id: p.id, label: p.label })),
                sinks: (Audio.sinks || []).map(s => ({ id: s.id, label: label(s) })),
                sources: (Audio.sources || []).map(s => ({ id: s.id, label: label(s) })),
                windows: Hypr.windows, weights: _t
            },
            frecency: _frecencyAccess(_t)
        };
    }
    // The providers' frecency accessors: plain JS over Frecency's store (a QML method call per
    // matched row would cost more than the ranking itself, 07 §12). _refresh points `store` at
    // the current store and `now` at the keystroke.
    function _frecencyAccess(w: var): var {
        const f = { store: Frecency.store, now: Date.now() };
        f.boost = (id, q) => FJ.boost(f.store, id, q, f.now, w);
        f.global = id => FJ.globalBoost(f.store, id, f.now, w);
        f.hidden = id => FJ.isHidden(f.store, id);
        f.topApps = n => Frecency.topApps(n);
        return f;
    }
    // Mirror the state into SpotlightState.
    function _publish(): void {
        SpotlightState.monitor = monitorName;
        SpotlightState.query = query;
        SpotlightState.scope = scope;
        const shown = empty ? pinned.concat(recent) : rows;
        SpotlightState.rows = shown.map(r => ({ id: r.id, provider: r.provider, title: r.title }));
        SpotlightState.selected = selected;
        SpotlightState.selectedId = _selectedRow ? _selectedRow.id : "";
        SpotlightState.preview = _previewOn && !empty;
        SpotlightState.quickLook = quickLook;
        SpotlightState.confirmId = confirmId;
    }

    Execute {
        id: exe
        monitorName: root.monitorName
        previousWindow: root.previousWindow
    }
    Timer {
        id: confirmTimer
        interval: root._t.destructiveConfirmMs
        onTriggered: { root.confirmId = ""; root._publish(); }
    }
    Timer {
        id: pendingTimer
        interval: root._t.slowResultStaleMs
        onTriggered: root._runPending(true)
    }
    Timer {
        // M-09: the bulge grows past the field when the empty view staggers in
        interval: Motion.reduced ? 0 : root._t.emptyStaggerStartMs
        running: true
        onTriggered: root._grown = true
    }
    Connections {
        target: Calc
        function onAnswered(answer: var): void {
            if (answer.seq !== root.seq || !root.parsed) return;
            const row = P.calcRow(answer, root._ctx);
            root._calcRow = row;
            root._calcFor = row ? root.parsed.text.trim() : "";
            root._slow("calculator", row ? [row] : [], answer.seq);
        }
    }
    Connections {
        target: Files
        function onSearched(s: int, files: var): void {
            if (s !== root.seq || !root.parsed) return;
            root._slow("files", P.fileRows(files, root.parsed.folded, root._ctx, s), s);
        }
        // a file trashed, opened or changed outside: the empty view's recent files follow
        function onRecentChanged(): void { if (root.empty) root._refreshKeep(""); }
    }
    Connections {
        target: Clipboard
        function onEntriesChanged(): void { if (root.scope === "clipboard" || (root.query !== "" && root.scope === "")) root._refreshKeep(""); }
    }
    Connections {
        target: Frecency
        function onRevisionChanged(): void { if (root.empty) root._refreshKeep(""); }
    }
    Connections {
        target: Apps
        function onRevisionChanged(): void { root._refreshKeep(""); }
    }
    Connections {
        target: Config
        function onRevisionChanged(): void {
            root._ctx = root._context();
            root._refreshKeep("");
        }
    }

    // The 07 §12 open → first frame measurement: the first frame swapped after the open.
    FirstFrameLog {
        id: firstFrame
        window: root.Window.window
        onSwapped: ms => {
            SpotlightState.openToFrameMs = ms;
            Log.info("spotlight", "open to first frame " + ms + " ms");
        }
    }
    // Keystroke → the frame that shows its rows (connected while a keystroke waits for it).
    Connections {
        target: root.Window.window
        enabled: root._frameFor > 0
        function onFrameSwapped(): void {
            SpotlightState.keyToFrameMs = Date.now() - root._frameFor;
            if (SpotlightState.keyToFrameMs > SpotlightState.keyToFrameMaxMs) SpotlightState.keyToFrameMaxMs = SpotlightState.keyToFrameMs;
            root._frameFor = 0;
        }
    }

    Item {
        id: content
        x: root._t.padding
        y: root._t.padding
        width: root._contentW
        height: root.bulgeHeight - root._t.padding * 2

        SearchField {
            id: field
            width: parent.width
            scope: root.scope
            typed: root.typed
            chipLabel: root.scope !== "" ? Q.scopeById(root.scope).label : ""
            chipGlyph: root.scope !== "" ? Q.scopeById(root.scope).glyph : ""
            placeholder: root.scope !== "" ? Q.scopeById(root.scope).placeholder : Q.PLACEHOLDER
            onEdited: text => root.edit(text)
            onKeyPressed: event => root.handleKey(event)
        }
        EmptyView {
            id: emptyView
            anchors.top: field.bottom
            anchors.topMargin: root._t.padding
            width: parent.width
            visible: root.empty && root._grown && !root.quickLook
            populated: root._grown
            pinned: root.pinned
            recent: root.recent
            selected: root.empty ? root.selected : -1
            onActivated: (index, modifiers) => root.activate(index, modifiers)
            onMenuRequested: (index, x, y) => root.openActions(index, x, y)
            onHovered: index => root.select(index, false)
        }
        ResultList {
            id: list
            anchors.top: field.bottom
            anchors.topMargin: root._t.padding
            width: parent.width - (root._previewOn ? root._t.previewWidth : 0)
            height: listHeight
            visible: !root.empty && !root.quickLook
            rows: root.rows
            selected: root.selected
            confirmId: root.confirmId
            onActivated: (index, modifiers) => { root.selectionMoved = true; root.activate(index, modifiers); }
            onMenuRequested: (index, x, y) => root.openActions(index, x, y)
            onHovered: index => root.select(index, false)
            onToggled: index => {
                const r = root.rows[index];
                if (r && r.shift) root._apply(exe.perform(r.shift, r), index);
            }
        }
        Preview {
            id: preview
            anchors.top: field.bottom
            anchors.topMargin: root._t.padding
            anchors.right: parent.right
            width: root.quickLook ? parent.width : root._t.previewWidth - root._t.padding
            height: root.quickLook ? parent.height - field.height - root._t.padding * 2 - footer.height : root._t.maxListHeight
            visible: !root.empty && (root._previewOn || root.quickLook)
            row: visible && root._selectedRow && root._selectedRow.preview ? root._selectedRow : null
            quickLook: root.quickLook
            detailFocus: root.previewFocus
            onCopyRequested: text => {
                Clipboard.copyText(text, null);
                root.closeRequested();
            }
        }
        Footer {
            id: footer
            anchors.bottom: parent.bottom
            width: parent.width
            visible: root.bulgeHeight > root._t.openStartHeight
            hints: root.empty
            countText: root.empty ? "" : P.countText(root.rows)
            actions: root.empty || !root._selectedRow ? [] : P.footerActions(root._selectedRow)
        }
    }

    onArgsChanged: if (_ctx && args) setScope(String(args.scope || ""), String(args.query || ""))
    Component.onCompleted: {
        openedAt = args && args.t0 ? Number(args.t0) : Date.now();
        SpotlightState.collectCancel();
        SpotlightState.openToFrameMs = -1;
        firstFrame.start(openedAt);
        SpotlightState.keyToRowsMaxMs = -1;
        SpotlightState.keyToFrameMaxMs = -1;
        SpotlightState.pointerX = -1;
        field.focusField();
        previousWindow = SurfaceManager.previousWindow !== "" ? SurfaceManager.previousWindow
                         : (Hypr.activeWindow ? Hypr.activeWindow.address : "");
        _ctx = _context();
        Calc.start();
        if (Clipboard.stale || !Clipboard.loaded) Clipboard.refresh();
        SpotlightState.open = true;
        SpotlightState.monitor = monitorName;
        setScope(String(args && args.scope ? args.scope : ""), String(args && args.query ? args.query : ""));
    }
    Component.onDestruction: {
        if (SpotlightState.monitor === monitorName) {
            SpotlightState.open = false;
            SpotlightState.query = "";
            SpotlightState.scope = "";
            SpotlightState.rows = [];
            SpotlightState.selected = -1;
            SpotlightState.selectedId = "";
            SpotlightState.preview = false;
            SpotlightState.quickLook = false;
            SpotlightState.confirmId = "";
        }
        Clipboard.watching = false;
        Files.search("", SpotlightState.nextSeq());     // a new seq: the stopped runs' answers drop
        Calc.stopSoon();
        SpotlightState.collectSoon();
    }
}
