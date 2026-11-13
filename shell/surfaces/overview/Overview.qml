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
import qs.components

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
    // TODO(phase): binds Hypr.monitor(monitorName).
    readonly property var monitorRecord: null
    // The layout (overview.js layout) and the cards (overview.js cards) of this monitor.
    // TODO(phase): layout binds layoutFor(width, height, geo from Tokens, surfaces.overview,
    // overview.drop); cards binds cardsFor(Hypr.workspaces, monitorName).
    readonly property var layout: null
    readonly property var cards: []
    // Workspace id → the windows drawn in its card (overview.js window rects, drawing order).
    // TODO(phase): binds windowRects(Hypr.windows, monitorRecord, id, layout, …) per card.
    readonly property var windowsByCard: ({})
    // Workspace id → its windows' addresses in reading order (overview.js readingOrder).
    // TODO(phase): binds readingOrder of each card's windowsByCard entry.
    readonly property var orderByCard: ({})
    // The filter's result for `query` (overview.js filter).
    // TODO(phase): binds filterFor(query, Hypr.windows, Hypr.workspaces, monitorName, cards,
    // orderByCard).
    readonly property var filter: ({ active: false, matched: {}, cards: {}, first: null, elsewhere: null })
    // M-14 progress: 0 = every card on its pill, 1 = every card in its slot (the dropped edge's
    // height over its target, so frame, pills and cards move as one).
    // TODO(phase): binds _drop / layout.bodyHeight, clamped to 0..1.
    readonly property real progress: 0
    // P-09: the thumbnails capture live (at most surfaces.overview.liveThumbMax windows on this
    // monitor's cards); beyond, each is captured once (again after a resize) and only the
    // selected window is live (phase 5: a refresh every second cost as much CPU as live).
    // TODO(phase): binds the window count of windowsByCard against liveThumbMax.
    readonly property bool _live: true
    // What OverviewState shows for this monitor (see OverviewState.monitors).
    // TODO(phase): binds { open, query, card, address, renaming, cards, matches, elsewhere,
    // dragging, live } from the state above.
    readonly property var _entry: ({})

    // The dropped edge's animated height below the bar (spring.notch in, `exit` overview.out).
    property real _drop: 0
    // The card row's horizontal scroll (keeps the selected card visible; centred beyond 5 cards).
    property real _scroll: 0
    // The field and the thumbnails show (fieldFadeDelayMs / overview.thumbDelay after the open;
    // false again when the close starts).
    property bool _fieldShown: false
    property bool _thumbShown: false
    // A window being dragged (M-15): { address, from (its workspace id), grab: { x, y } (the
    // pointer inside the thumbnail), x, y, width, height (the proxy's rect in overview
    // coordinates), to (the workspace id under the pointer; NEW, NONE) }, or null.
    property var _drag: null
    // A dropped window flies from here into its slot in card `to` ({ address, to (the workspace
    // id it lands in; its own card when it flies back), x, y, width, height } in overview
    // coordinates), or null.
    property var _flyFrom: null
    // When the overview opened (ms; the perf log of 07 §12: first frame, thumbnails) and when
    // this item was created (the log's "created → frame" includes the load).
    property real _openedAt: 0
    readonly property real _createdAt: Date.now()
    // Phase 5: the windows are made after the first frame (their captures starting with the
    // overview cost the first frame 18–30 ms; after it, 3–11 ms).
    property bool _windowsMade: false
    // The monitor this overview's OverviewState entry was published under (monitorName is ""
    // again by the time an output's removal destroys it: phase 5).
    property string _publishedAs: ""
    // The window focused when the overview opened (Hypr.activeWindow, else Hypr.focusOrder[0]):
    // while the overview holds the keyboard Hyprland may report no active window. The focused
    // ring, the initial selection and Shift+Enter use it.
    property string _focused: ""
    // The cards before the last change (reconcile() keeps the selection near where it was).
    property var _previousCards: []

    // The Esc ladder (05 §3): a rename in progress is cancelled first; then the overview closes.
    function back(): bool { throw new Error("not implemented"); }

    // Enter: go to the selected window (or the card's workspace; "new": the first free one) and
    // close; with a filter that matches only on another monitor, jump there (filter elsewhere).
    function _activate(): void { throw new Error("not implemented"); }
    // Shift+Enter: move the window focused at open (_focused) to the selected card's workspace
    // (onto "new": the first free one); the overview stays.
    function _moveFocusedHere(): void { throw new Error("not implemented"); }
    // Go to a workspace (a card click, a digit key; NEW: the first free one) and close.
    function _goToWorkspace(id: int): void { throw new Error("not implemented"); }
    // Go to a window (a window click, Enter) and close: the surface closes first, then the
    // focus is dispatched (the keyboard is back with Hyprland by then).
    function _goToWindow(address: string): void { throw new Error("not implemented"); }
    // "N matches on <monitor>": close here, focus that monitor, open its overview with the query.
    function _jumpElsewhere(): void { throw new Error("not implemented"); }
    // F2: the selected card's label becomes a field (not on "new").
    function _startRename(): void { throw new Error("not implemented"); }
    // The rename field's Enter: save the name (empty removes it, Hypr.setWorkspaceName).
    function _finishRename(text: string): void { throw new Error("not implemented"); }
    // Ctrl+Delete, a middle click: close a window.
    function _closeWindow(address: string): void { throw new Error("not implemented"); }
    // The field's key filter: ← → ↑ ↓, Enter, Shift+Enter, F2, Ctrl+Delete and the digits (no
    // text typed) act on the overview; everything else types. True when taken.
    function _onKey(event: var): bool { throw new Error("not implemented"); }
    // M-15: a drag past the threshold started on a window, moved, ended (overview coordinates of
    // the pointer). The end moves the window (onto "new": the first free workspace) or flies it
    // back.
    function _dragStart(address: string, x: real, y: real): void { throw new Error("not implemented"); }
    function _dragMove(x: real, y: real): void { throw new Error("not implemented"); }
    function _dragEnd(x: real, y: real): void { throw new Error("not implemented"); }
    // Write _entry into OverviewState (on every change; removed on destruction).
    function _publish(): void { throw new Error("not implemented"); }

    // TODO(phase): bulge: dock "topFull", shown while _drop > 0, height _drop, no shadow (the
    // frame itself drops).
    // TODO(phase): busy while _drop > 0, so DrawerSlot unloads the overview after its close.
    // TODO(phase): keys: the "?" rows (type, ← →, ↑ ↓, Enter, Shift+Enter, F2, Ctrl+Delete, 1–0,
    // Esc).
    // Phase 6: reconcile() and navigate() check the selection and cards they get (overview
    // invariant); the selection Overview writes is always one of theirs.
    // TODO(phase): onCardsChanged / onOrderByCardChanged → selection = reconcile(…),
    // _previousCards = cards; a renaming or dragged target that is gone ends (−1 / null).
    // TODO(phase): onQueryChanged → selection = filter.first when there is one (the first match
    // is selected).
    // TODO(phase): open: _openedAt in onOpenChanged (args arrive after open: the rest a turn
    // later); _focused, Hypr.refreshWindows(), selection =
    // initialSelection(…), args.query → query, args.rename → _startRename().
    // TODO(phase): opening: _drop springs to layout.bodyHeight (NotchSpring); timers set
    // _thumbShown after overview.thumbDelay and _fieldShown after fieldFadeDelayMs.
    // TODO(phase): closing: _fieldShown / _thumbShown false, _drop to 0 over overview.out
    // (`exit`); the selected card shrinks back into its pill with the rest.
    // TODO(phase): reduced motion (04 §7): _drop jumps, contents crossfade
    // (Motion.reducedCrossfade), progress jumps to 1 (no travel), no fly.
    // TODO(phase): the dimmed area below the dropped edge: scrim × backdropScrimAlpha, its top
    // corners the frame's inner radius; clicks fall through to the away catcher.
    // TODO(phase): a MouseArea over the dropped body (y < layout.top + _drop) eats clicks between
    // the cards, so only the dimmed area closes the overview.
    // TODO(phase): the Field: layout.field, `search` glyph, "Type to find a window…", text ↔
    // query, keyFilter _onKey, opacity _fieldShown; it takes the focus on open.
    // TODO(phase): the "N matches on <monitor>" line below the field while filter.elsewhere
    // (micro, ink.meta), centred in the padDrawer gap above the card row (phase 5: field
    // bottom + s2 overlapped the row).
    // TODO(phase): the card row: a clip from row.x to its right edge and from y 0 down to the
    // dropped edge (the cards start on the pills in the bar; phase 5: the row's bottom cut the
    // rename field); cards in overview coordinates.
    // TODO(phase): in it an OverviewCard per card: pillRect(pillRects, card, layout), slotRect(…,
    // _scroll), progress, labelGap / labelHeight, selected, dimmed, dropTarget, renaming.
    // TODO(phase): card signals: clicked → _goToWorkspace(card.id) ("new": the first free one),
    // renameAccepted → _finishRename.
    // TODO(phase): in each card a Repeater of OverviewWindow over a ListModel synced by address
    // (B.syncIds: a title change keeps the delegates and their captures), made once _windowsMade:
    // rect, window record, live = _live or selected, thumbShown.
    // TODO(phase): window state: selected (selection.address), focused (address = _focused),
    // matched / dimmed from filter (and dimmed in the drop target card, so its accentWash shows:
    // phase 5), dragging (address = _drag's); hidden (visible) while it is _flyFrom's.
    // TODO(phase): window signals: clicked → _goToWindow, middleClicked → _closeWindow, the drag
    // signals → _dragStart / _dragMove / _dragEnd.
    // TODO(phase): _scroll binds scrollFor(layout, cards.length, the selected card) with a
    // Behavior (standard).
    // TODO(phase): the drag proxy above the row: the dragged window's capture at _drag's rect,
    // scale drag.liftScale, shadow (M-15).
    // TODO(phase): the fly: when the moved window appears in its new card, it flies from
    // _flyFrom into its slot (drag.fly, `standard`); hidden there until it lands.
    // TODO(phase): on_EntryChanged → _publish; Component.onDestruction → OverviewState.set(
    // _publishedAs, null).
    // TODO(phase): the perf log (07 §12): the first frameSwapped after _openedAt (then
    // _windowsMade), and when every window has its thumbnail.
    // TODO(phase): when a rename ends, the field takes the focus back.
}
