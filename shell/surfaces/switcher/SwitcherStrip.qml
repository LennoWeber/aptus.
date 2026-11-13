pragma ComponentBehavior: Bound
// The Alt+Tab switcher strip, a notch mode (surfaces/overview.md §1): one card per window of the
// Switcher service's snapshot, the selection as a `current` wash moving on spring.snappy (M-13),
// the strip scrolling past surfaces.switcher.maxWidth with the selection centred.
// Owner: S7.
import QtQuick
import qs.components

NotchMode {
    id: root

    // The cards: Switcher.items (switcher.js items) and the selection Switcher.index.
    readonly property var items: []
    readonly property int index: -1
    // Whether the cards carry a workspace badge (the windows span workspaces, switcher.js).
    readonly property bool badges: false

    // The strip's geometry (switcher.js geometry): bulge size, content width and the scroll that
    // keeps the selection centred.
    readonly property var _geometry: ({ width: 0, height: 0, contentWidth: 0, scroll: 0 })
    // The selection wash's x in content coordinates (follows the selected card on spring.snappy).
    property real _highlightX: 0
    // The content's scroll offset (animated toward _geometry.scroll).
    property real _scroll: 0
    // The cards keyed by address (bar.js syncIds pattern): a leaving card keeps its delegate for
    // its M-21 exit while the others close the gap.
    readonly property ListModel _model: ListModel {}
    // The addresses that are leaving (their window closed): they fade and slide out, then go.
    property var _leaving: ({})
}
