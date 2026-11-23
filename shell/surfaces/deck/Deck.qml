pragma ComponentBehavior: Bound
// The Deck (surfaces/deck.md): everything about the machine in one drawer docked into the
// top-right corner. Its bulge (dock `topRight`) grows down from the bar with the frame (M-16);
// the main view (tiles, sliders, media, power row, footer) and one page at a time (M-17) show
// inside it. Pages come from MonitorState.deckPages (SurfaceManager pushes and pops them); an
// expanded row inside a page takes Esc first. Loaded only while open or closing (DrawerSlot).
// Its own choreography replaces Choreographed's (the content rises deck.contentRise, 12 px).
// Owner: S5.
import QtQuick
import qs.core
import qs.components
import qs.services
import "js/deck.js" as D
import "js/pages.js" as P
import "../../core/js/format.js" as F
import "../../core/js/util.js" as U

Drawer {
    id: root

    choreographed: false
    opacity: 1
    transform: []

    // This monitor's state (deckPages) and the view on top: "main" or a page id (pages.js); a
    // page id the Deck does not know, or the Bluetooth page without an adapter (deck.md §11),
    // shows the main view (logged).
    readonly property MonitorState monitorState: SurfaceManager.monitors[monitorName] || null
    readonly property var pages: monitorState ? monitorState.deckPages : ["main"]
    readonly property string view: {
        const p = pages[pages.length - 1];
        return p === "main" || _pageShown(p) ? p : "main";
    }
    function _pageShown(id: string): bool { return P.page(id) !== null && (id !== "bluetooth" || Bt.available); }
    // Geometry (deck.js geometry) and the height the shown view asks for (clamped).
    readonly property var geometry: width > 0 && height > 0 ? D.geometry(width, height, Tokens.barHeight, Tokens.frameEdge, _t)
                                                            : ({ x: 0, y: 0, width: 0, maxHeight: 0 })
    readonly property real targetHeight: D.bodyHeight(_viewHeight, Tokens.padDrawer, geometry)
    // The main view's data (deck.js): tiles, sliders, the power row, the rows of the keyboard model.
    readonly property var tiles: D.tiles(_tileInput(), _tileOrder)
    readonly property var sliders: D.sliders(_sliderInput())
    readonly property var powerRow: D.powerRow(_powerInput(), { warn: Tokens.surfaces.bar.batteryWarnPercent, crit: Tokens.surfaces.bar.batteryCritPercent })
    readonly property var rows: D.rows(tiles, sliders, players.length > 0, _t.tileColumns)
    readonly property var players: Media.players || []
    // The main view's keyboard focus (deck.js focus) and whether its ring shows (after a key).
    property var focusAt: D.NO_FOCUS
    property bool keyboardNav: false
    // The item pulsing after an open from a status item (a deck.js section target { row, item };
    // both "" none, §9).
    property var pulse: D.NO_FOCUS
    // The media card's player index (several players: the pager, [ ]).
    property int mediaIndex: 0

    // M-16: 0 → 1 while opening (the height grows with it, the coves too), 1 → 0 while closing.
    property real _progress: 0
    // The content's fade and rise (from deck.contentDelayMs; out first on close).
    property real _contentOpacity: 0
    property real _contentRise: 0
    // The height the body follows (spring.gentle towards targetHeight once open).
    property real _shownHeight: 0
    // M-17: the page leaving ("" none), the push direction (+1 push, -1 pop), progress 0 → 1.
    property string _leavingView: ""
    property int _direction: 1
    property real _pageProgress: 1
    // The view shown before the last change (M-17 starts from it).
    property string _lastView: "main"
    // The section target waiting for the content to settle (deck.js section target), or null.
    property var _pendingSection: null
    // This close is not the hero's (another surface took over, or MonitorState.instant): the
    // content goes at once and only the geometry runs its exit (04 §3 rule 8). Set in _end.
    property bool _plainExit: false
    // The perf log (07 §12): when the Deck opened and was created, whether the first frame is logged.
    property real _openedAt: 0
    readonly property real _createdAt: Date.now()
    property bool _frameLogged: true
    // The monitor the DeckState entry was published under.
    property string _publishedAs: ""
    readonly property var _t: Tokens.surfaces.deck
    // The rows the focus was last reconciled against; the clock of the minute texts (Focus).
    property var _previousRows: []
    property real _now: Date.now()
    readonly property var _tileOrder: Config.loaded && Array.isArray(Config.get("deck.tiles")) ? Config.get("deck.tiles") : D.TILES
    // The page on top (its slot's item), or null on the main view.
    readonly property DeckPage _pageItem: view === "main" ? null : slotA.pageId === view ? slotA.item as DeckPage
                                         : slotB.pageId === view ? slotB.item as DeckPage : null
    readonly property real _viewHeight: view === "main" ? main.naturalHeight : _pageItem ? _pageItem.naturalHeight : 0
    readonly property real _contentMax: Math.max(0, geometry.maxHeight - 2 * Tokens.padDrawer)
    readonly property real _slide: Motion.reduced ? 0 : Motion.catalogueValue("page.slide")
    // Grown, the content shown, no page moving, the height settled: what a test waits for.
    readonly property bool _ready: open && _progress >= 1 && _contentOpacity >= 1 && _leavingView === ""
                                   && Math.abs(_shownHeight - targetHeight) < 1
    readonly property var _entry: ({
        open: open, view: view, ready: _ready, targetHeight: Math.round(targetHeight),
        focus: view === "main" ? focusAt : (_pageItem ? _pageItem.focusId : ""), keyboard: keyboardNav, pulse: pulse,
        tiles: tiles.map(t => ({ id: t.id, on: t.on, stateText: t.stateText, disabled: t.disabledReason !== "" })),
        sliders: sliders.map(x => ({ id: x.id, value: x.value, text: x.valueText, enabled: x.enabled })),
        media: players.length, power: powerRow.text, profile: powerRow.profile,
        page: view !== "main" && _pageItem ? _pageItem.summary : ({})
    })

    bulge.dock: "topRight"
    bulge.shown: _progress > 0
    bulge.height: _progress * _shownHeight
    bulge.width: _t.width
    bulge.cove: Tokens.cove * _progress
    bulge.radius: Tokens.surfaceRadius
    busy: _progress > 0

    keys: [{ keys: "↑ ↓", does: "Move between rows" }, { keys: "← →", does: "Tiles, or change a slider" },
           { keys: "Home / End", does: "Slider to its minimum / maximum" },
           { keys: "Space / Enter", does: "Toggle or activate" }, { keys: "Shift+Enter", does: "Open its page or menu" },
           { keys: "M", does: "Mute the focused slider" }, { keys: "[ ]", does: "Previous / next player" },
           { keys: "Tab / Shift+Tab", does: "Next / previous section" }, { keys: "Esc", does: "Back, then close" }]

    focus: true
    Keys.onPressed: event => { if (root._onKey(event)) event.accepted = true; }
    // A focused field that hides or is disabled (a row collapsed, a connect began) leaves the
    // keyboard with a focus scope above the Deck: the Deck takes it back (a menu keeps its own).
    readonly property Item _focusItem: Window.activeFocusItem
    on_FocusItemChanged: if (open && _focusLost()) Qt.callLater(_reclaimFocus)
    function _reclaimFocus(): void { if (open && _focusLost()) root.forceActiveFocus(); }
    // The keyboard sits with nothing, or with a focus scope above the Deck (DrawerSlot's Loader,
    // the window's root).
    function _focusLost(): bool {
        if (_focusItem === null) return true;
        for (let p = root.parent; p; p = p.parent) if (p === _focusItem) return true;
        return false;
    }

    onOpenChanged: {
        // the args arrive after `open` (DrawerSlot): the rest a turn later
        if (open) {
            _openedAt = Date.now();
            Qt.callLater(_begin);
        } else {
            _end();
        }
    }
    onArgsChanged: if (open && _progress > 0 && args && args.section) {
        _pendingSection = D.sectionTarget(args.section, rows);
        Qt.callLater(_applySection);
    }
    onViewChanged: _pagesChanged(_lastView)
    onPagesChanged: {
        const p = pages[pages.length - 1];
        if (p !== "main" && !P.page(p)) Log.warn("surface.deck", "unknown page \"" + p + "\": showing the main view");
        else if (p !== "main" && !_pageShown(p)) Log.info("surface.deck", "no Bluetooth adapter: showing the main view");
    }
    // (while open, also before the open animation's first frame: a page's rows that arrive then,
    // such as Bluetooth's Nearby once discovery starts, would be lost otherwise)
    onTargetHeightChanged: if (open) _shownHeight = targetHeight
    onRowsChanged: {
        try {
            focusAt = D.reconcile(rows, focusAt, _previousRows);
        } catch (e) {
            Log.info("surface.deck", "focus reset: " + e.message);
            focusAt = D.NO_FOCUS;
        }
        _previousRows = rows;
    }
    onPlayersChanged: if (mediaIndex >= players.length) mediaIndex = Math.max(0, players.length - 1)
    on_EntryChanged: _publish()
    Component.onDestruction: DeckState.set(_publishedAs, null)

    // The keys (the Deck holds the keyboard while open): the page on top first (an expanded
    // row's Esc), then the main view's model. True when taken; an Esc not taken reaches the
    // shell's ladder (SurfaceManager.back: pop the page, then close).
    function _onKey(event: var): bool {
        if (!open) return false;
        if (view !== "main") {
            if (!_pageItem || !_pageItem.handleKey(event)) return false;
            if (event.key !== Qt.Key_Escape) keyboardNav = true;
            return true;
        }
        const k = event.key, shift = (event.modifiers & Qt.ShiftModifier) !== 0;
        // the main view over a page that does not show (an unknown id, no adapter): Esc closes, as
        // it does on the main view, instead of popping the invisible page
        if (k === Qt.Key_Escape && pages.length > 1) { SurfaceManager.close("deck", monitorName); return true; }
        const at = U.indexOfRow(rows, focusAt.row), row = at >= 0 ? rows[at] : null;
        const nav = k === Qt.Key_Up ? "up" : k === Qt.Key_Down ? "down" : k === Qt.Key_Tab ? "next" : k === Qt.Key_Backtab ? "previous" : "";
        if (nav !== "") { _focus(D.move(rows, focusAt, nav)); return true; }
        if (row && row.kind === "slider" && (k === Qt.Key_Left || k === Qt.Key_Right || k === Qt.Key_Home || k === Qt.Key_End)) {
            const s = sliders.find(x => x.id === row.id);
            if (s && s.enabled) {
                const step = shift ? _t.sliderKeyStepFine : s.step;
                const v = k === Qt.Key_Home ? s.from : k === Qt.Key_End ? s.to : s.value + (k === Qt.Key_Right ? step : -step);
                _sliderMoved(s.id, Math.max(s.from, Math.min(s.to, v)));
            }
            keyboardNav = true;
            return true;
        }
        if (k === Qt.Key_Left || k === Qt.Key_Right) { _focus(D.move(rows, focusAt, k === Qt.Key_Left ? "left" : "right")); return true; }
        if (k === Qt.Key_Space || k === Qt.Key_Return || k === Qt.Key_Enter) {
            if (focusAt.row === "") return false;
            _activateFocused(shift && k !== Qt.Key_Space);
            keyboardNav = true;
            return true;
        }
        if (k === Qt.Key_M && row && (row.id === "volume" || row.id === "mic")) { _sliderGlyph(row.id); return true; }
        if ((k === Qt.Key_BracketLeft || k === Qt.Key_BracketRight) && players.length > 1) {
            mediaIndex = (mediaIndex + (k === Qt.Key_BracketRight ? 1 : players.length - 1)) % players.length;
            Media.choose(players[mediaIndex]);
            return true;
        }
        return false;
    }
    function _focus(f: var): void {
        focusAt = f;
        keyboardNav = true;
        if (f.row !== "") main.ensureVisible(f.row);
    }
    // The main view's actions: a tile's toggle and its alternative (page, menu, settings).
    function _toggleTile(id: string): void {
        const t = tiles.find(x => x.id === id);
        if (!t || t.disabledReason !== "") return;
        switch (id) {
        case "wifi": Network.setWifiEnabled(!Network.wifiEnabled); break;
        case "bluetooth": Bt.setEnabled(!Bt.enabled); break;
        case "dark": Theme.toggleMode(); break;
        case "dnd": Dnd.toggle(); break;
        case "nightlight": NightLight.setActive(!NightLight.active); break;
        case "awake": Idle.setKeepAwake(!Idle.keepAwake); break;
        case "focus": if (Focus.running) Focus.stop(); else Focus.start(Number(Config.get("focus.default")) || 50, ""); break;
        case "power": Power.cycleProfile(); break;
        }
    }
    function _tileAlternate(id: string, x: real, y: real): void {
        const t = tiles.find(e => e.id === id);
        if (!t) return;
        if (t.page !== "") { _openPage(t.page, {}); return; }
        if (t.settings !== "") {
            SurfaceManager.open("settings", { page: t.settings }, monitorName);
            closeRequested();
            return;
        }
        if (t.menu === "" || t.disabledReason !== "") return;
        const model = t.menu === "dnd" ? D.dndMenu({ on: Dnd.on })
                    : D.focusMenu({ running: Focus.running }, Config.get("focus.durations") || [Number(Config.get("focus.default"))]);
        _openMenu(model, main.mapToItem(null, x, y));
    }
    function _sliderMoved(id: string, value: real): void {
        if (id === "volume") Audio.setVolume(value / 100);
        else if (id === "mic") Audio.setMicVolume(value / 100);
        else if (id === "brightness") Brightness.set(value / 100);
    }
    function _sliderGlyph(id: string): void {
        if (id === "volume") Audio.toggleMute();
        else if (id === "mic") Audio.toggleMicMute();
    }
    // Push a page (SurfaceManager.open("deck", { page, … })).
    function _openPage(id: string, args: var): void {
        SurfaceManager.open("deck", Object.assign({}, args || {}, { page: id }), monitorName);
    }
    function _media(action: string): void {
        const p = players[Math.max(0, Math.min(mediaIndex, players.length - 1))] || null;
        if (!p) return;
        Media.choose(p);
        if (action === "toggle") Media.toggle();
        else if (action === "next") Media.next();
        else if (action === "previous") Media.previous();
        else if (action === "raise" && p.canRaise) {
            p.raise();
            closeRequested();
        }
    }
    function _footer(id: string, x: real, y: real): void {
        if (id === "capture") {
            _openMenu(D.captureMenu(Capture.available), main.mapToItem(null, x, y));
        } else if (id === "settings") {
            SurfaceManager.open("settings", {}, monitorName);
            closeRequested();
        } else if (id === "lock") {
            closeRequested();
            Session.lock();
        } else if (id === "session") {
            // an interactive notch mode: the rules close the Deck (it morphs into the sheet)
            SurfaceManager.open("session", {}, monitorName);
        }
    }
    function _openMenu(model: var, at: point): void {
        SurfaceManager.openMenu(monitorName, { anchorX: at.x, anchorY: at.y, owner: "deck", model: model,
                                               onTriggered: row => root._menuAction(row) });
    }
    // A menu row chosen (deck.js menu action ids).
    function _menuAction(row: var): void {
        const id = String(row && row.id || "");
        if (id === "dnd:1h") Dnd.forSeconds(3600);
        else if (id === "dnd:tomorrow") Dnd.untilTime("08:00");
        else if (id === "dnd:on") Dnd.turnOn();
        else if (id === "dnd:off") Dnd.turnOff();
        else if (id === "focus:stop") Focus.stop();
        else if (id.indexOf("focus:") === 0) Focus.start(Number(id.substring(6)), "");
        else if (id.indexOf("capture:") === 0) {
            closeRequested();
            const what = id.substring(8);
            if (what === "region") Capture.region();
            else if (what === "window") Capture.window();
            else if (what === "screen") Capture.screen();
            else if (what === "record") Capture.record();
        }
    }
    // Enter / Space (alternate: Shift+Enter) on the focused item of the main view.
    function _activateFocused(alternate: bool): void {
        const f = focusAt, at = U.indexOfRow(rows, f.row);
        if (at < 0) return;
        const kind = rows[at].kind;
        if (kind === "tiles") {
            const r = main.itemRect(f.item);
            if (alternate) _tileAlternate(f.item, r ? r.x + r.width - Tokens.tile.chevronWidth / 2 : 0, r ? r.y + r.height : 0);
            else _toggleTile(f.item);
        } else if (kind === "slider") {
            const s = sliders.find(x => x.id === f.item);
            if (alternate && s) _openPage(s.page, s.pageArgs);
            else _sliderGlyph(f.item);
        } else if (kind === "media") {
            _media(alternate ? "raise" : "toggle");
        } else if (kind === "power") {
            _openPage("power", {});
        } else if (kind === "footer") {
            const r = main.itemRect(f.item);
            _footer(f.item, r ? r.x + r.width / 2 : 0, r ? r.y + r.height : 0);
        }
    }
    // The open (M-16 in, the focus, the section target) and the close (M-16 out; no content fade
    // when another surface is the hero, 04 §3 rule 8).
    function _begin(): void {
        if (!open) return;
        closeAnim.stop();
        _frameLogged = false;
        _plainExit = false;
        focusAt = D.NO_FOCUS;
        _previousRows = rows;
        keyboardNav = false;
        pulse = D.NO_FOCUS;
        const a = players.indexOf(Media.active);
        mediaIndex = a >= 0 ? a : 0;
        _lastView = view;
        _leavingView = "";
        _pageProgress = 1;
        slotA.pageId = view !== "main" ? view : "";
        slotB.pageId = "";
        if (_progress === 0) _shownHeight = targetHeight;
        _pendingSection = args && args.section ? D.sectionTarget(args.section, rows) : null;
        root.forceActiveFocus();
        // hyprsunset may have started after the shell (aptus-sunset): ask again now
        if (!NightLight.available) NightLight.refresh();
        // the profiles daemon may have stopped or started since (deck.md §11)
        Power.refreshDaemon();
        if (Motion.reduced) {
            _progress = 1;
            _shownHeight = targetHeight;
            _contentRise = 0;
            contentIn.start();
        } else {
            openAnim.start();
            contentIn.start();
        }
    }
    function _end(): void {
        openAnim.stop();
        contentIn.stop();
        pageAnim.stop();
        pulseTimer.stop();
        const m = monitorState;
        _plainExit = !m || m.instant || m.hero !== "deck";
        closeAnim.start();
    }
    // The pages changed (push / pop): M-17 from the view that leaves.
    function _pagesChanged(previousView: string): void {
        _lastView = view;
        if (view === previousView || !open) return;
        if (view !== "main" && slotA.pageId !== view && slotB.pageId !== view) {
            if (slotA.pageId === "" || slotA.pageId !== previousView) slotA.pageId = view;
            else slotB.pageId = view;
        }
        _direction = view === "main" ? -1 : 1;
        _leavingView = previousView;
        _pageProgress = 0;
        pageAnim.restart();
    }
    function _pageDone(): void {
        _pageProgress = 1;
        _leavingView = "";
        if (slotA.pageId !== view) slotA.pageId = "";
        if (slotB.pageId !== view) slotB.pageId = "";
        if (view === "main") Qt.callLater(_applySection);
    }
    // Scroll the main view so a row shows, then pulse an item (§9).
    function _applySection(): void {
        const t = _pendingSection;
        if (!t || view !== "main" || !open) return;
        _pendingSection = null;
        main.ensureVisible(t.row);
        pulse = D.NO_FOCUS;
        pulse = t;
        pulseTimer.restart();
    }
    // Write the DeckState entry.
    function _publish(): void {
        if (monitorName === "") return;
        if (_publishedAs !== "" && _publishedAs !== monitorName) DeckState.set(_publishedAs, null);
        _publishedAs = monitorName;
        DeckState.set(monitorName, Object.assign({}, _entry, { height: Math.round(bulge.height) }));
    }
    // The tile and slider inputs read from the services (deck.js shapes).
    function _tileInput(): var {
        const now = _now;
        return {
            wifi: { available: Network.available, hasWifi: Network.hasWifi, enabled: Network.wifiEnabled,
                    hardwareEnabled: Network.wifiHardwareEnabled, connected: Network.ssid !== "", ssid: Network.ssid,
                    strength: Network.strength },
            bluetooth: { available: Bt.available, enabled: Bt.enabled, blocked: Bt.blocked, connected: Bt.connected },
            dark: { mode: Config.loaded ? String(Config.get("appearance.mode")) : "dark", resolved: Tokens.mode },
            dnd: { available: Dnd.available, on: Dnd.on, until: Dnd.until ? F.time(Dnd.until) : "" },
            nightlight: { available: NightLight.available, active: NightLight.active, temperature: NightLight.temperature,
                          schedule: NightLight.schedule,
                          from: NightLight.plan && NightLight.plan.nextStart ? F.time(NightLight.plan.nextStart) : "" },
            awake: { on: Idle.keepAwake },
            focus: { available: Focus.available, running: Focus.running, paused: Focus.paused,
                     minutesLeft: Focus.endsAt ? Math.max(0, Math.ceil((Focus.endsAt.getTime() - now) / 60000)) : 0 },
            power: { available: Power.profilesAvailable, profile: Power.profile }
        };
    }
    function _sliderInput(): var {
        return {
            volume: { ready: Audio.ready, value: Audio.volume, muted: Audio.muted,
                      max: (Config.get("audio.allowBoost") ? Tokens.surfaces.osd.volumeBoostMax : Tokens.surfaces.osd.volumeMax) / 100,
                      step: Number(Config.get("audio.step")) || 5 },
            mic: { ready: Audio.ready && Audio.defaultSourceId >= 0, value: Audio.micVolume, muted: Audio.micMuted },
            brightness: { available: Brightness.hasBacklight, value: Brightness.brightness,
                          step: Number(Config.get("brightness.step")) || 5 }
        };
    }
    function _powerInput(): var {
        return { hasBattery: Power.hasBattery, percentage: Power.percentage, charging: Power.charging, pluggedIn: Power.pluggedIn,
                 timeToEmpty: Power.timeToEmpty, timeToFull: Power.timeToFull, profilesAvailable: Power.profilesAvailable,
                 profile: Power.profile };
    }
    // M-17 for a view: the one coming in slides from the push side and fades in; the one leaving
    // slides the other way and fades out.
    function _xOf(id: string): real {
        if (id === view) return _direction * _slide * (1 - _pageProgress);
        if (id === _leavingView) return -_direction * _slide * _pageProgress;
        return 0;
    }
    function _opacityOf(id: string): real {
        if (id === view) return _pageProgress;
        if (id === _leavingView) return 1 - _pageProgress;
        return 0;
    }
    function _componentOf(id: string): Component {
        return id === "network" ? wifiPage : id === "bluetooth" ? bluetoothPage : id === "sound" ? soundPage
             : id === "display" ? displayPage : id === "power" ? powerPage : null;
    }
    function _setUp(slot: Loader): void {
        const p = slot.item as DeckPage;
        if (!p) return;
        p.monitorName = Qt.binding(() => root.monitorName);
        p.active = Qt.binding(() => root.open && root.view === slot.pageId);
        p.keyboardNav = Qt.binding(() => root.keyboardNav);
        p.maxContentHeight = Qt.binding(() => Math.max(0, root._contentMax - root._t.pageHeaderHeight));
        p.pageArgs = Qt.binding(() => root.args || ({}));
        p.backRequested.connect(() => SurfaceManager.back(root.monitorName));
    }

    // ── M-16 ──
    ParallelAnimation {
        id: openAnim
        NumberAnimation {
            target: root; property: "_progress"; to: 1
            duration: Motion.ms("surface", false)
            easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.enter
        }
    }
    SequentialAnimation {
        id: contentIn
        PropertyAction { target: root; property: "_contentRise"; value: Motion.reduced ? 0 : Motion.catalogueValue("deck.contentRise") }
        PauseAnimation { duration: Motion.reduced ? 0 : root._t.contentDelayMs }
        ParallelAnimation {
            NumberAnimation {
                target: root; property: "_contentOpacity"; to: 1
                duration: Motion.reduced ? Motion.reducedCrossfade : Motion.ms("fade", false)
                easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.enter
            }
            NumberAnimation {
                target: root; property: "_contentRise"; to: 0
                duration: Motion.ms("fade", false)
                easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.enter
            }
        }
        ScriptAction { script: root._applySection() }
    }
    ParallelAnimation {
        id: closeAnim
        NumberAnimation {
            target: root; property: "_contentOpacity"; to: 0
            duration: root._plainExit ? 0 : Motion.reduced ? Motion.reducedCrossfade : Motion.exitContentFade
            easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.exit
        }
        SequentialAnimation {
            PauseAnimation { duration: root._plainExit ? 0 : Motion.reduced ? Motion.reducedCrossfade : Motion.exitGeometryDelay }
            NumberAnimation {
                target: root; property: "_progress"; to: 0
                duration: Motion.reduced ? 0 : Motion.ms("surface", true)
                easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.exit
            }
        }
    }
    // M-17
    NumberAnimation {
        id: pageAnim
        target: root
        property: "_pageProgress"
        from: 0
        to: 1
        duration: Motion.reduced ? Motion.reducedCrossfade : Motion.ms("page", root._direction < 0)
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Motion.standard
        onFinished: root._pageDone()
    }
    Behavior on _shownHeight {
        enabled: root._progress >= 1 && !Motion.reduced
        SpringAnimation {
            spring: Motion.springs.gentle.spring
            damping: Motion.springs.gentle.damping
            mass: Motion.springs.gentle.mass
            epsilon: Motion.springs.gentle.epsilon
        }
    }
    Timer {
        id: pulseTimer
        interval: root._t.sectionPulseMs
        onTriggered: root.pulse = D.NO_FOCUS
    }
    Timer {
        interval: 30000
        repeat: true
        running: root.open && Focus.running
        onTriggered: root._now = Date.now()
    }
    // The perf log (07 §12): the first frame after the open.
    Connections {
        target: root.Window.window
        function onFrameSwapped(): void {
            if (root._frameLogged || root._openedAt === 0 || root._progress <= 0) return;
            root._frameLogged = true;
            Log.info("surface.deck", "perf: first frame " + (Date.now() - root._openedAt) + " ms (created → frame "
                     + (Date.now() - root._createdAt) + " ms)");
        }
    }

    Component { id: wifiPage; WifiPage {} }
    Component { id: bluetoothPage; BluetoothPage {} }
    Component { id: soundPage; SoundPage {} }
    Component { id: displayPage; DisplayPage {} }
    Component { id: powerPage; PowerPage {} }

    // The body: below the bar in the top-right corner, as tall as the bulge; it eats the clicks
    // between its controls (the away catcher lies under it).
    Item {
        id: body
        x: root.geometry.x
        y: root.geometry.y
        width: root._t.width
        height: root.bulge.height
        clip: true

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
        }
        Item {
            id: content
            x: Tokens.padDrawer
            y: Tokens.padDrawer + root._contentRise
            width: parent.width - 2 * Tokens.padDrawer
            height: Math.max(0, root._shownHeight - 2 * Tokens.padDrawer)
            opacity: root._contentOpacity

            DeckMain {
                id: main
                width: parent.width
                height: parent.height
                visible: root.view === "main" || root._leavingView === "main"
                x: root._xOf("main")
                opacity: root._opacityOf("main")
                maxHeight: root._contentMax
                tiles: root.tiles
                sliders: root.sliders
                powerRow: root.powerRow
                players: root.players
                mediaIndex: root.mediaIndex
                focusAt: root.focusAt
                keyboardNav: root.keyboardNav
                pulse: root.pulse
                onTileToggled: id => root._toggleTile(id)
                onTileAlternate: (id, x, y) => root._tileAlternate(id, x, y)
                onSliderMoved: (id, value) => root._sliderMoved(id, value)
                onSliderGlyphClicked: id => root._sliderGlyph(id)
                onSliderPage: id => {
                    const s = root.sliders.find(e => e.id === id);
                    if (s) root._openPage(s.page, s.pageArgs);
                }
                onMediaAction: action => root._media(action)
                onMediaPicked: index => {
                    root.mediaIndex = index;
                    Media.choose(root.players[index]);
                }
                onPowerClicked: root._openPage("power", {})
                onFooterClicked: (id, x, y) => root._footer(id, x, y)
            }
            Loader {
                id: slotA
                property string pageId: ""
                width: parent.width
                active: pageId !== ""
                visible: pageId !== "" && (pageId === root.view || pageId === root._leavingView)
                x: root._xOf(pageId)
                opacity: root._opacityOf(pageId)
                sourceComponent: root._componentOf(pageId)
                onLoaded: root._setUp(slotA)
            }
            Loader {
                id: slotB
                property string pageId: ""
                width: parent.width
                active: pageId !== ""
                visible: pageId !== "" && (pageId === root.view || pageId === root._leavingView)
                x: root._xOf(pageId)
                opacity: root._opacityOf(pageId)
                sourceComponent: root._componentOf(pageId)
                onLoaded: root._setUp(slotB)
            }
        }
    }
}
