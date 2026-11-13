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

    // TODO(phase): the derived properties below as bindings: monitorRecord Hypr.monitor(
    // monitorName); layout overview.js layoutFor(width, height, geo, tokens, drop);
    // cards cardsFor(Hypr.workspaces, monitorName); windowsByCard / orderByCard windowRects /
    // readingOrder per card; filter filterFor(query, …); progress _drop / layout.bodyHeight.
    // This monitor's Hyprland record ({ name, x, y, width, height, scale, activeWorkspace }).
    readonly property var monitorRecord: null
    // The layout (overview.js layout) and the cards (overview.js cards) of this monitor.
    readonly property var layout: null
    readonly property var cards: []
    // Workspace id → the windows drawn in its card (overview.js window rects, drawing order).
    readonly property var windowsByCard: ({})
    // Workspace id → its windows' addresses in reading order (overview.js readingOrder).
    readonly property var orderByCard: ({})
    // The filter's result for `query` (overview.js filter).
    readonly property var filter: ({ active: false, matched: {}, cards: {}, first: null, elsewhere: null })
    // M-14 progress: 0 = every card on its pill, 1 = every card in its slot (the dropped edge's
    // height over its target, so frame, pills and cards move as one).
    readonly property real progress: 0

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
    // A dropped window flies from here into its new slot ({ address, x, y, width, height } in
    // overview coordinates), or null.
    property var _flyFrom: null
    // When the overview opened (ms; the perf log of 07 §12: first frame, thumbnails).
    property real _openedAt: 0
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
    // Write this monitor's entry into OverviewState (removed on destruction).
    function _publish(): void { throw new Error("not implemented"); }

    // TODO(phase): bulge (dock "topFull", shown while _drop > 0, height _drop, shadow false);
    // busy: _drop > 0 (DrawerSlot unloads after the close); keys (the "?" rows).
    // TODO(phase): onCardsChanged (and the reading order) → selection = reconcile(selection,
    // _previousCards, cards, orderByCard), _previousCards = cards.
    // TODO(phase): onOpenChanged: open → _openedAt, _focused, Hypr's refresh of the clients, selection =
    // initialSelection (args.workspace, args.rename → _startRename, args.query → query), _drop
    // springs to layout.bodyHeight (NotchSpring), the field / thumbnail timers start; close →
    // _fieldShown / _thumbShown false, _drop to 0 over overview.out (`exit`).
    // TODO(phase): the dimmed area below the dropped edge (scrim × backdropScrimAlpha, its top
    // corners following the frame's inner radius); clicks there fall through to the away
    // catcher (it closes the overview and focuses the window under the pointer).
    // TODO(phase): the Field (fieldWidth × fieldHeight, centred, `search` glyph, placeholder
    // "Type to find a window…", text ↔ query, keyFilter: _onKey, forceFocus on open; opacity
    // _fieldShown) and the "N matches on <monitor>" line when filter.elsewhere.
    // TODO(phase): the card row: a clipped Item (layout.row) with an OverviewCard per card
    // (pillRect overview.js pillRect, slotRect slotRect(…, _scroll), progress, selected, dimmed,
    // dropTarget, renaming, thumbShown) holding its OverviewWindows (rect, window, live per
    // P-09, selected, focused = Hypr.activeWindow, matched, dimmed, dragging); _scroll follows
    // scrollFor(selection) (standard).
    // TODO(phase): the drag proxy (the dragged window's capture at _drag's rect, drag.liftScale,
    // shadow) above the row, and the fly (_flyFrom → the new slot, drag.fly, `standard`).
    // TODO(phase): onSelection / query / cards / _drag changes → _publish; Component.onDestruction
    // → OverviewState.set(monitorName, null); the perf log (first frame, thumbnails) of 07 §12.
}
