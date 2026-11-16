pragma ComponentBehavior: Bound
// Spotlight's result rows (surfaces/spotlight.md §2): 44 high, 8 visible (352), then scrolling;
// the first nine carry `⌃1`–`⌃9`; the selected row has the `current` wash. The height follows the
// row count with spring.gentle (M-10); rows that were not visible before stagger in, the others
// stay still.
//
// A ListView over the rows array (phase 5: about 4 ms per rebuild, only visible rows are created,
// against 16 ms average and 158 ms worst for a Repeater of 50).
import QtQuick
import qs.core
import qs.components

Item {
    id: root

    // Row records (js/providers.js), ranked.
    property var rows: []
    // The selected row (-1 none).
    property int selected: -1
    // The id of the destructive row waiting for its second Enter ("" none; §5.1).
    property string confirmId: ""
    // The ids that were on screen before the last update (new rows stagger, these do not).
    property var shownIds: ({})

    // A row was activated by click with these modifiers.
    signal activated(int index, int modifiers)
    // Right click on a row: the action menu anchored at (x, y) in window coordinates.
    signal menuRequested(int index, real x, real y)
    // Hover selects.
    signal hovered(int index)
    // A setting row's inline switch was flipped (Shift+Enter does the same, §5).
    signal toggled(int index)

    readonly property var _t: Tokens.surfaces.spotlight
    // The ids on screen now (the next update's shownIds).
    property var _seen: ({})

    // The list's height for the row count (≤ maxListHeight): the target only; the bulge animates
    // to it with the mode's sizeSpring ("gentle", M-10), in one place.
    readonly property real listHeight: Math.min(rows.length, _t.visibleRows) * _t.rowHeight

    // Scroll so the row is visible.
    function ensureVisible(index: int): void {
        if (index >= 0 && index < rows.length) view.positionViewAtIndex(index, ListView.Contain);
    }
    // A row's rectangle in window coordinates (the menu's anchor).
    function rowRect(index: int): rect {
        const p = view.mapToItem(null, 0, index * _t.rowHeight - view.contentY);
        return Qt.rect(p.x, p.y, view.width, _t.rowHeight);
    }

    onRowsChanged: {
        shownIds = _seen;
        const now = {};
        for (let i = 0; i < Math.min(rows.length, _t.visibleRows); i++) now[rows[i].id] = true;
        _seen = now;
    }

    implicitHeight: listHeight

    List {
        id: view
        anchors.fill: parent
        model: root.rows
        currentIndex: root.selected
        keyNavigation: false
        interactive: root.rows.length > root._t.visibleRows
        delegate: ResultRow {
            id: rowItem
            width: view.width
            selected: rowItem.index === root.selected
            confirming: rowItem.row.id === root.confirmId
            quickKey: rowItem.index < root._t.keycapRows ? "⌃" + (rowItem.index + 1) : ""
            stagger: !root.shownIds[rowItem.row.id] && Object.keys(root.shownIds).length > 0
            staggerIndex: rowItem.index
            onClicked: modifiers => root.activated(rowItem.index, modifiers)
            onRightClicked: (x, y) => root.menuRequested(rowItem.index, x, y)
            onHovered: root.hovered(rowItem.index)
            onToggled: root.toggled(rowItem.index)
        }
    }
}
