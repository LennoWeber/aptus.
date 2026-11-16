pragma ComponentBehavior: Bound
// The overview: the bar's lower edge drops into workspace cards (surfaces/overview.md §2). The
// workspace pills morph into the cards (M-14, shared elements), windows show as live thumbnails at
// their real positions, typing filters, windows can be dragged between cards (M-15), F2 renames.
// Loaded only while open or closing (DrawerSlot); its bulge is the dock `topFull`.
// Its own choreography replaces Choreographed's (the cards leave the pills at t = 0, so the root
// neither fades nor rises): the field fades in from fieldFadeDelayMs, the thumbnails from
// overview.thumbDelay; the close reverses the morph over overview.out.
// Owner: S7.
import QtQuick
import QtQuick.Effects
import Quickshell.Wayland
import Quickshell.Widgets
import qs.core
import qs.components
import qs.services
import "js/overview.js" as O
import "../bar/js/bar.js" as B

Drawer {
    id: root

    choreographed: false
    opacity: 1
    transform: []

    // M-14: the bar's workspace pills (Bar.pillRects, monitor coordinates
    // [{ workspace, x, y, width, height }]), passed in by MonitorShell.
    property var pillRects: []

    // The typed filter (overview.js filter).
    property string query: ""
    // The selection (overview.js selection): a card by workspace id, or a window in it.
    property var selection: ({ card: -1, address: "" })
    // The workspace id whose label is a rename field (F2), -1 when none.
    property int renaming: -1

    // This monitor's Hyprland record ({ name, x, y, width, height, scale, activeWorkspace }).
    readonly property var monitorRecord: Hypr.monitor(monitorName)
    // The layout (overview.js layout) and the cards (overview.js cards) of this monitor.
    readonly property var layout: O.layoutFor(Math.max(1, width), Math.max(1, height), {
        barHeight: Tokens.barHeight, edge: Tokens.frameEdge, padding: Tokens.padDrawer,
        labelGap: Tokens.s3, labelHeight: Tokens.font("bodyStrong").lineHeight
    }, _t, Motion.catalogueValue("overview.drop"))
    readonly property var cards: O.cardsFor(Hypr.workspaces, monitorName)
    // Workspace id → the windows drawn in its card (overview.js window rects, drawing order).
    readonly property var windowsByCard: {
        const out = {};
        for (const c of cards)
            if (c.kind === "workspace")
                out[c.id] = O.windowRects(Hypr.windows, monitorRecord, c.id, layout, _t, Tokens.windowRadius);
        return out;
    }
    // Workspace id → its windows' addresses in reading order (overview.js readingOrder).
    readonly property var orderByCard: {
        const out = {};
        for (const id in windowsByCard) out[id] = O.readingOrder(windowsByCard[id]);
        return out;
    }
    // The filter's result for `query` (overview.js filter).
    readonly property var filter: O.filterFor(query, Hypr.windows, Hypr.workspaces, monitorName, cards, orderByCard)
    // M-14 progress: 0 = every card on its pill, 1 = every card in its slot (the dropped edge's
    // height over its target, so frame, pills and cards move as one).
    readonly property real progress: Math.max(0, Math.min(1, _drop / Math.max(1, layout.bodyHeight)))
    // P-09: the thumbnails capture live (at most surfaces.overview.liveThumbMax windows on this
    // monitor's cards); beyond, each is captured once (again after a resize) and only the
    // selected window is live (phase 5: a refresh every second cost as much CPU as live).
    readonly property bool _live: {
        let n = 0;
        for (const id in windowsByCard) n += windowsByCard[id].length;
        return n <= _t.liveThumbMax;
    }
    // What OverviewState shows for this monitor (see OverviewState.monitors).
    readonly property var _entry: ({
        open: open, query: query, card: selection.card, address: selection.address, renaming: renaming,
        cards: cards.map(c => c.id), matches: Object.keys(filter.matched).length, elsewhere: filter.elsewhere,
        dragging: _dragAddress, live: _live, ready: open && progress >= 1 && _windowsMade && _thumbShown
    })
    // The dragged window's address ("" none): _entry reads this, not _drag, which changes on
    // every pointer move.
    readonly property string _dragAddress: _drag ? _drag.address : ""

    // The dropped edge's animated height below the bar (spring.notch in, `exit` overview.out).
    property real _drop: 0
    // The card row's horizontal scroll (keeps the selected card visible; centred beyond 5 cards).
    property real _scroll: O.scrollFor(layout, cards.length, O.cardIndex(cards, selection.card))
    Behavior on _scroll { StandardAnimation { duration: Motion.ms("small", false) } }
    // The field and the thumbnails show (fieldFadeDelayMs / overview.thumbDelay after the open;
    // false again when the close starts).
    property bool _fieldShown: false
    property bool _thumbShown: false
    // A window being dragged (M-15): { address, from (its workspace id), grab: { x, y } (the
    // pointer inside the thumbnail), x, y, width, height (the proxy's rect in overview
    // coordinates), to (the workspace id under the pointer; NEW, NONE) }, or null.
    property var _drag: null
    // A dropped window flies from here into its slot in card `to` ({ address, to, x, y, width,
    // height } in overview coordinates), or null.
    property var _flyFrom: null
    // When the overview opened (ms; the perf log of 07 §12: first frame, thumbnails).
    property real _openedAt: 0
    // When the item was created (the perf log), and whether the windows exist: they are made
    // after the first frame, which their captures would delay past the 16.7 ms budget (P-09).
    readonly property real _createdAt: Date.now()
    property bool _windowsMade: false
    // The monitor name the entry was published under (monitorName is "" by the time the
    // overview of a removed output is destroyed).
    property string _publishedAs: ""
    // The window focused when the overview opened (Hypr.activeWindow, else Hypr.focusOrder[0]):
    // while the overview holds the keyboard Hyprland may report no active window. The focused
    // ring, the initial selection and Shift+Enter use it.
    property string _focused: ""
    // The query whose first match was selected last (onFilterChanged).
    property string _appliedQuery: ""
    // The cards before the last change (reconcile() keeps the selection near where it was).
    property var _previousCards: []

    readonly property var _t: Tokens.surfaces.overview
    readonly property ListModel _cardModel: ListModel {}
    // The perf log's state: whether the first frame and the thumbnails were logged, how many
    // thumbnails arrived since the open.
    property bool _frameLogged: true
    property bool _thumbsLogged: true
    property var _thumbsArrived: ({})
    // The windows closed from here since the open (address → true): their captures stopped.
    property var _closing: ({})
    // Hypr.windows by address.
    readonly property var _windowByAddress: {
        const out = {};
        for (const w of Hypr.windows) out[w.address] = w;
        return out;
    }

    bulge.dock: "topFull"
    bulge.shown: _drop > 0
    bulge.height: _drop
    bulge.shadow: false
    busy: _drop > 0 || stageFade.running

    keys: [{ keys: "Type", does: "Find a window" }, { keys: "← →", does: "Previous / next workspace" },
           { keys: "↑ ↓", does: "Windows in the workspace" }, { keys: "Enter", does: "Go there" },
           { keys: "Shift+Enter", does: "Move the focused window here" }, { keys: "F2", does: "Rename the workspace" },
           { keys: "Ctrl+Delete", does: "Close the window" }, { keys: "1 – 0", does: "Go to workspace" },
           { keys: "Esc", does: "Close" }]

    onOpenChanged: {
        // the args arrive after `open` (DrawerSlot): the rest a turn later
        if (open) {
            _openedAt = Date.now();
            Qt.callLater(_begin);
        } else {
            _end();
        }
    }
    onCardsChanged: _cardsChanged()
    onOrderByCardChanged: _cardsChanged()
    // The first match is selected when the query changes: on the filter's change, which follows
    // the query's (in onQueryChanged the filter is still the previous query's).
    onFilterChanged: {
        if (query === _appliedQuery) return;
        _appliedQuery = query;
        if (filter.first) selection = filter.first;
    }
    on_EntryChanged: _publish()
    onWindowsByCardChanged: _tryFly()
    Component.onDestruction: OverviewState.set(_publishedAs, null)

    // The Esc ladder (05 §3): a rename in progress is cancelled first; then the overview closes.
    function back(): bool {
        if (renaming < 0) return false;
        renaming = -1;
        field.forceFocus();
        return true;
    }

    // Enter: go to the selected window (or the card's workspace; "new": the first free one) and
    // close; with a filter that matches only on another monitor, jump there (filter elsewhere).
    function _activate(): void {
        if (filter.active && !filter.first) {
            if (filter.elsewhere) _jumpElsewhere();
            return;
        }
        if (selection.address !== "") _goToWindow(selection.address);
        else if (selection.card !== O.NONE) _goToWorkspace(selection.card);
    }
    // Shift+Enter: move the window focused at open (_focused) to the selected card's workspace
    // (onto "new": the first free one); the overview stays.
    function _moveFocusedHere(): void {
        if (_focused === "" || selection.card === O.NONE) return;
        Hypr.moveToWorkspace(_focused, String(_resolve(selection.card)));
    }
    // Go to a workspace (a card click, a digit key; NEW: the first free one) and close.
    function _goToWorkspace(id: int): void {
        const target = _resolve(id);
        closeRequested();
        Hypr.focusWorkspace(String(target));
    }
    // Go to a window (a window click, Enter) and close: the surface closes first, then the
    // focus is dispatched (the keyboard is back with Hyprland by then).
    function _goToWindow(address: string): void {
        closeRequested();
        Hypr.focusWindow(address);
    }
    // "N matches on <monitor>": close here, focus that monitor, open its overview with the query.
    function _jumpElsewhere(): void {
        const e = filter.elsewhere, q = query;
        if (!e) return;
        closeRequested();
        Hypr.focusMonitor(e.monitor);
        SurfaceManager.open("overview", { query: q }, e.monitor);
    }
    // F2: the selected card's label becomes a field (not on "new").
    function _startRename(): void {
        if (selection.card <= O.NEW) return;
        renaming = selection.card;
    }
    // The rename field's Enter: save the name (empty removes it, Hypr.setWorkspaceName).
    function _finishRename(text: string): void {
        if (renaming < 0) return;
        Hypr.setWorkspaceName(renaming, text);
        renaming = -1;
        field.forceFocus();
    }
    // Ctrl+Delete, a middle click: close a window. Its capture stops first: Hyprland 0.57.1
    // never creates the frame of a capture request that arrives after its window went (no
    // `failed` either), and Quickshell's later destroy of that frame is a fatal protocol error
    // that ends the shell (wave-3 e2e, design/probes.md P-09). With the capture stopped no
    // request for the window is sent after the close; its frame in flight was created while
    // the window was mapped, so destroying it is fine. A window that stays (its app asks
    // first) shows its icon until the next open.
    function _closeWindow(address: string): void {
        if (address === "") return;
        const c = Object.assign({}, _closing);
        c[address] = true;
        _closing = c;
        Hypr.closeWindow(address);
    }
    // The field's key filter: ← → ↑ ↓, Enter, Shift+Enter, F2, Ctrl+Delete and the digits (no
    // text typed) act on the overview; everything else types. True when taken.
    function _onKey(event: var): bool {
        if (!open) return false;
        const k = event.key, mods = event.modifiers;
        const dir = k === Qt.Key_Left ? "left" : k === Qt.Key_Right ? "right" : k === Qt.Key_Up ? "up" : k === Qt.Key_Down ? "down" : "";
        if (dir !== "") {
            selection = O.navigate(selection, dir, cards, orderByCard);
            return true;
        }
        if (k === Qt.Key_Return || k === Qt.Key_Enter) {
            if (mods & Qt.ShiftModifier) _moveFocusedHere();
            else _activate();
            return true;
        }
        if (k === Qt.Key_F2) {
            _startRename();
            return true;
        }
        if (k === Qt.Key_Delete && (mods & Qt.ControlModifier)) {
            _closeWindow(selection.address);
            return true;
        }
        if (query === "" && !(mods & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
            const id = O.digitWorkspace(event.text);
            if (id !== O.NONE) {
                _goToWorkspace(id);
                return true;
            }
        }
        return false;
    }
    // M-15: a drag past the threshold started on a window, moved, ended (overview coordinates of
    // the pointer). The end moves the window (onto "new": the first free workspace) or flies it
    // back.
    function _dragStart(address: string, x: real, y: real): void {
        const r = _windowRect(address);
        if (!r) return;
        // a fly still running ends where it was going; its timeout must not clear a later one
        flyTimeout.stop();
        flyAnim.complete();
        _flyFrom = null;
        _drag = { address: address, from: r.card, grab: { x: x - r.x, y: y - r.y }, x: r.x, y: r.y,
                  width: r.width, height: r.height, to: O.NONE };
    }
    function _dragMove(x: real, y: real): void {
        if (!_drag) return;
        const to = O.dropTarget(layout, cards, _scroll, x, y);
        _drag = Object.assign({}, _drag, { x: x - _drag.grab.x, y: y - _drag.grab.y, to: to === _drag.from ? O.NONE : to });
    }
    function _dragEnd(x: real, y: real): void {
        if (!_drag) return;
        const d = _drag, to = O.dropTarget(layout, cards, _scroll, x, y);
        const moves = to !== O.NONE && to !== d.from;
        const target = moves ? _resolve(to) : d.from;
        _drag = null;
        _flyFrom = Motion.reduced ? null : { address: d.address, to: target, x: d.x, y: d.y, width: d.width, height: d.height };
        if (moves) Hypr.moveToWorkspace(d.address, String(target));
        _tryFly();
    }
    // Write _entry into OverviewState (on every change; removed on destruction).
    function _publish(): void {
        if (monitorName === "") return;
        _publishedAs = monitorName;
        OverviewState.set(monitorName, _entry);
    }

    // The open: the selection, the query, the focus; the edge drops, the field and the
    // thumbnails follow.
    function _begin(): void {
        if (!open) return;
        _frameLogged = false;
        _thumbsLogged = false;
        _thumbsArrived = {};
        _closing = {};
        _focused =Hypr.activeWindow ? Hypr.activeWindow.address : (Hypr.focusOrder[0] || "");
        Hypr.refreshWindows();
        dropOut.stop();
        stageFade.stop();
        stage.opacity = 1;
        query = args && args.query ? String(args.query) : "";
        selection = O.initialSelection(cards, orderByCard, args, _focused);
        if (filter.first) selection = filter.first;
        _appliedQuery = query;
        _previousCards = cards;
        if (Motion.reduced) {
            stage.opacity = 0;
            stageFade.to = 1;
            stageFade.start();
        }
        _drop = layout.bodyHeight;
        thumbTimer.interval = Motion.reduced ? 0 : Motion.catalogueValue("overview.thumbDelay");
        fieldTimer.interval = Motion.reduced ? 0 : _t.fieldFadeDelayMs;
        thumbTimer.restart();
        fieldTimer.restart();
        field.forceFocus();
        if (args && args.rename) _startRename();
    }
    // The close: field and thumbnails go, the edge rises back over overview.out (reduced motion:
    // the stage crossfades out, then the edge jumps).
    function _end(): void {
        thumbTimer.stop();
        fieldTimer.stop();
        _fieldShown = false;
        _thumbShown = false;
        renaming = -1;
        _drag = null;
        if (Motion.reduced) {
            stageFade.to = 0;
            stageFade.start();
        } else {
            dropOut.start();
        }
    }
    // The cards or their windows changed: keep the selection valid; a rename or a drag whose
    // workspace or window is gone ends.
    function _cardsChanged(): void {
        B.syncIds(_cardModel, cards.map(c => c.id));
        if (!open) return;
        selection = O.reconcile(selection, _previousCards, cards, orderByCard);
        _previousCards = cards;
        if (renaming >= 0 && O.cardIndex(cards, renaming) < 0) {
            renaming = -1;
            field.forceFocus();
        }
        if (_drag && !_windowRect(_drag.address)) _drag = null;
    }
    // "new" (NEW) → the first free workspace of this monitor; other ids as they are.
    function _resolve(id: int): int {
        return id === O.NEW ? O.firstFree(Hypr.workspaces, cards, Hypr.monitors.map(m => m.name), monitorName) : id;
    }
    // A window's rect in overview coordinates and its card: { card, x, y, width, height }, or null.
    function _windowRect(address: string): var {
        for (let i = 0; i < cards.length; i++) {
            const rects = windowsByCard[cards[i].id] || [];
            for (const r of rects) {
                if (r.address !== address) continue;
                const s = O.slotRect(layout, cards.length, i, _scroll);
                return { card: cards[i].id, x: s.x + r.x, y: s.y + r.y, width: r.width, height: r.height };
            }
        }
        return null;
    }
    // Start the fly once the dropped window is in its target card (gives up after a second).
    function _tryFly(): void {
        if (!_flyFrom || flyAnim.running) return;
        const t = _windowRect(_flyFrom.address);
        if (!t || t.card !== _flyFrom.to) {
            if (!flyTimeout.running) flyTimeout.start();
            return;
        }
        flyTimeout.stop();
        flyer.address = _flyFrom.address;
        flyX.from = _flyFrom.x;
        flyX.to = t.x;
        flyY.from = _flyFrom.y;
        flyY.to = t.y;
        flyW.from = _flyFrom.width;
        flyW.to = t.width;
        flyH.from = _flyFrom.height;
        flyH.to = t.height;
        flyAnim.start();
    }
    // A thumbnail captured its first frame (the perf log: when all of them are there).
    function _thumbArrived(address: string): void {
        if (_thumbsLogged) return;
        // a restarted capture arrives twice: each window counts once
        _thumbsArrived[address] = true;
        let n = 0;
        for (const id in windowsByCard) n += windowsByCard[id].length;
        if (Object.keys(_thumbsArrived).length >= n) {
            _thumbsLogged = true;
            Log.info("surface.overview", "perf: thumbnails " + (Date.now() - _openedAt) + " ms (" + n + " windows, live " + _live + ")");
        }
    }

    Component.onCompleted: B.syncIds(_cardModel, cards.map(c => c.id))

    Timer {
        id: thumbTimer
        onTriggered: root._thumbShown = true
    }
    Timer {
        id: fieldTimer
        onTriggered: root._fieldShown = true
    }
    Timer {
        id: flyTimeout
        // the moved window did not arrive in its card: give up after a few fly lengths
        interval: 4 * Motion.catalogueValue("drag.fly")
        onTriggered: root._flyFrom = null
    }
    Behavior on _drop {
        enabled: root.open && !Motion.reduced
        NotchSpring {}
    }
    NumberAnimation {
        id: dropOut
        target: root
        property: "_drop"
        to: 0
        duration: Motion.catalogueValue("overview.out")
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Motion.exit
    }
    // Reduced motion (04 §7): the stage crossfades; on close the edge jumps up after it.
    NumberAnimation {
        id: stageFade
        target: stage
        property: "opacity"
        duration: Motion.reducedCrossfade
        onFinished: if (!root.open) root._drop = 0
    }
    ParallelAnimation {
        id: flyAnim
        NumberAnimation { id: flyX; target: flyer; property: "x"; duration: Motion.catalogueValue("drag.fly"); easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.standard }
        NumberAnimation { id: flyY; target: flyer; property: "y"; duration: Motion.catalogueValue("drag.fly"); easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.standard }
        NumberAnimation { id: flyW; target: flyer; property: "width"; duration: Motion.catalogueValue("drag.fly"); easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.standard }
        NumberAnimation { id: flyH; target: flyer; property: "height"; duration: Motion.catalogueValue("drag.fly"); easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.standard }
        // the fly that ended is cleared; a newer drop waiting for its fly starts now
        onFinished: {
            if (root._flyFrom && root._flyFrom.address === flyer.address) root._flyFrom = null;
            else root._tryFly();
        }
    }
    // The perf log (07 §12): the first frame after the open.
    Connections {
        target: root.Window.window
        function onFrameSwapped(): void {
            if (root._frameLogged || root._openedAt === 0) return;
            root._frameLogged = true;
            Log.info("surface.overview", "perf: first frame " + (Date.now() - root._openedAt) + " ms (created → frame " + (Date.now() - root._createdAt) + " ms)");
            root._windowsMade = true;
        }
    }

    Item {
        id: stage
        anchors.fill: parent

        // The dimmed area below the dropped edge; clicks fall through to the away catcher.
        Rectangle {
            x: Tokens.frameEdge
            y: root.layout.top + root._drop
            width: root.width - 2 * Tokens.frameEdge
            height: Math.max(0, root.height - Tokens.frameEdge - y)
            radius: Tokens.frameInnerRadius
            color: Tokens.scrim
            opacity: root._t.backdropScrimAlpha * root.progress
        }
        // The dropped body eats clicks between the cards (only the dimmed area closes).
        MouseArea {
            y: root.layout.top
            width: root.width
            height: root._drop
            acceptedButtons: Qt.AllButtons
        }
        Field {
            id: field
            x: root.layout.field.x
            y: root.layout.field.y
            width: root.layout.field.width
            height: root.layout.field.height
            glyph: "search"
            placeholder: "Type to find a window…"
            text: root.query
            keyFilter: event => root._onKey(event)
            opacity: root._fieldShown ? 1 : 0
            Behavior on opacity { StandardAnimation { duration: Motion.ms("fade", !root._fieldShown) } }
            onEdited: t => root.query = t
        }
        // "N matches on <monitor>": centred in the gap between the field and the card row
        Label {
            x: field.x
            y: field.y + field.height
            width: field.width
            height: root.layout.row.y - y
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            visible: root.filter.elsewhere !== null && root._fieldShown
            type: "micro"
            ink: "meta"
            text: root.filter.elsewhere ? root.filter.elsewhere.count + (root.filter.elsewhere.count === 1 ? " match on " : " matches on ")
                                          + root.filter.elsewhere.monitor + "  ·  Enter jumps there" : ""
        }
        // The card row, clipped at the frame's sides and the dropped edge (the cards start on
        // the pills in the bar).
        Item {
            id: rowClip
            x: root.layout.row.x
            width: root.layout.row.width
            height: root.layout.top + root._drop
            clip: true

            Item {
                x: -rowClip.x
                Repeater {
                    model: root._cardModel
                    delegate: OverviewCard {
                        id: cardItem
                        required property int wsId
                        readonly property int _i: O.cardIndex(root.cards, wsId)
                        readonly property var _rects: root.windowsByCard[wsId] || []
                        readonly property ListModel _winModel: ListModel {}

                        card: _i >= 0 ? root.cards[_i] : ({ kind: "workspace", id: wsId, name: "", label: String(wsId), active: false, windows: 0 })
                        pillRect: O.pillRect(root.pillRects, card, root.layout)
                        slotRect: O.slotRect(root.layout, root.cards.length, Math.max(0, _i), root._scroll)
                        progress: root.progress
                        labelGap: root.layout.labelGap
                        labelHeight: root.layout.labelHeight
                        selected: root.selection.card === wsId && root.selection.address === ""
                        dimmed: root.filter.active && !root.filter.cards[wsId]
                        dropTarget: root._drag !== null && root._drag.to === wsId
                        renaming: root.renaming === wsId
                        thumbShown: root._thumbShown
                        on_RectsChanged: B.syncIds(_winModel, _rects.map(r => r.address), "address")
                        Component.onCompleted: B.syncIds(_winModel, _rects.map(r => r.address), "address")
                        onClicked: root._goToWorkspace(wsId)
                        onRenameAccepted: text => root._finishRename(text)

                        Repeater {
                            model: root._windowsMade ? cardItem._winModel : null
                            delegate: OverviewWindow {
                                required property string address
                                // a window that left the card is removed in the same turn
                                rect: cardItem._rects.find(r => r.address === address)
                                      || ({ address: address, x: 0, y: 0, width: 0, height: 0, radius: 0, floating: false, fullscreen: false })
                                window: root._windowByAddress[address] || ({})
                                live: root.open && (root._live || selected)
                                closing: !!root._closing[address]
                                thumbShown: root._thumbShown
                                selected: root.selection.address === address
                                focused: address === root._focused
                                matched: root.filter.active && !!root.filter.matched[address]
                                // the drop target's windows dim, so its accentWash shows (M-15)
                                dimmed: (root.filter.active && !root.filter.matched[address]) || cardItem.dropTarget
                                dragging: root._drag !== null && root._drag.address === address
                                visible: !(root._flyFrom !== null && root._flyFrom.address === address)
                                on_HasThumbChanged: if (_hasThumb) root._thumbArrived(address)
                                onClicked: root._goToWindow(address)
                                onMiddleClicked: root._closeWindow(address)
                                onDragStarted: (x, y) => root._dragStart(address, x, y)
                                onDragMoved: (x, y) => root._dragMove(x, y)
                                onDragEnded: (x, y) => root._dragEnd(x, y)
                            }
                        }
                    }
                }
            }
        }
        // M-15: the dragged window's proxy follows the pointer, lifted.
        Item {
            id: proxy
            visible: root._drag !== null
            x: root._drag ? root._drag.x : 0
            y: root._drag ? root._drag.y : 0
            width: root._drag ? root._drag.width : 0
            height: root._drag ? root._drag.height : 0
            scale: Motion.reduced ? 1 : Motion.catalogueValue("drag.liftScale")
            RectangularShadow {
                anchors.fill: parent
                radius: Tokens.surfaces.overview.windowRadiusMin
                blur: Tokens.shadowBlur
                offset.y: Tokens.shadowOffsetY
                color: Tokens.shadow
            }
            ClippingRectangle {
                anchors.fill: parent
                radius: Tokens.surfaces.overview.windowRadiusMin
                color: Tokens.raised
                ScreencopyView {
                    anchors.fill: parent
                    captureSource: root._dragAddress !== "" ? (Hypr.toplevel(root._dragAddress) || { wayland: null }).wayland : null
                    live: true
                }
            }
        }
        // M-15: a dropped window flies into its slot.
        ClippingRectangle {
            id: flyer
            property string address: ""
            visible: flyAnim.running
            radius: Tokens.surfaces.overview.windowRadiusMin
            color: Tokens.raised
            ScreencopyView {
                anchors.fill: parent
                captureSource: flyer.visible ? (Hypr.toplevel(flyer.address) || { wayland: null }).wayland : null
                live: true
            }
        }
    }
}
