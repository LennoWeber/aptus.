pragma ComponentBehavior: Bound
// The overview: the bar's lower edge drops into workspace cards (surfaces/overview.md §2). The
// workspace pills morph into the cards (M-14, shared elements), windows show as live thumbnails at
// their real positions, typing filters, windows can be dragged between cards (M-15), F2 renames.
// Loaded only while open or closing (DrawerSlot); its bulge is the dock `topFull`.
// Owner: S7.
import QtQuick
import qs.components

Drawer {
    id: root

    // M-14: the bar's workspace pills (Bar.pillRects, monitor coordinates
    // [{ workspace, x, y, width, height }]), passed in by MonitorShell.
    property var pillRects: []

    // The typed filter (overview.js filter).
    property string query: ""
    // The selection (overview.js selection): a card, or a window inside it.
    property var selection: ({ card: -1, window: "" })
    // The workspace id whose label is a rename field (F2), 0 when none.
    property int renaming: 0

    // This monitor's Hyprland record ({ name, x, y, width, height, scale, activeWorkspace }).
    readonly property var monitorRecord: null
    // The layout (overview.js layout) and the cards (overview.js cards) of this monitor.
    readonly property var layout: null
    readonly property var cards: []
    // Workspace id → the windows drawn in its card (overview.js window rects, drawing order).
    readonly property var windowsByCard: ({})
    // The filter's result for `query` (overview.js filter).
    readonly property var filter: ({ active: false, matched: {}, cards: {}, first: null, elsewhere: null })
    // M-14 progress: 0 = every card on its pill, 1 = every card in its slot (the dropped edge's
    // height over its target, so frame, pills and cards move as one).
    readonly property real progress: 0

    // The dropped edge's animated height below the bar (spring.notch in, `exit` overview.out).
    property real _drop: 0
    // The card row's horizontal scroll (keeps the selected card visible; centred beyond 5 cards).
    property real _scroll: 0
    // A window being dragged (M-15): { address, workspace, grab: {x, y} (pointer inside the
    // thumbnail), x, y, width, height (the proxy's rect in overview coordinates), target: int
    // (workspace id under the pointer, 0 = "new", -1 none) }, or null.
    property var _drag: null
    // A dropped window flies from here into its new slot ({ address, x, y, width, height } in
    // overview coordinates), or null.
    property var _flyFrom: null
    // When the overview opened (ms; the perf log of 07 §12: first frame, thumbnails).
    property real _openedAt: 0
}
