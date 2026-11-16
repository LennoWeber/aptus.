pragma ComponentBehavior: Bound
// Spotlight with no query (surfaces/spotlight.md §2 "Empty"): 8 pinned tiles (64 × 72, icon 32,
// name `micro`), then 5 recent rows (44 high), staggered in from 140 ms after open, 18 ms apart
// (M-09). The selection walks the tiles (Left/Right) and the rows (Up/Down); index 0 … pinned
// count − 1 are tiles, the rest rows.
import QtQuick
import qs.core

Item {
    id: root

    // Row records (js/providers.js) of the pinned apps and the recent results.
    property var pinned: []
    property var recent: []
    // The selected item (-1 none): tiles first, then rows.
    property int selected: -1
    // The empty view appears for the first time in this open (the M-09 stagger runs; later
    // returns to the empty view show it at once).
    property bool firstShow: true
    // The tiles and rows exist (false until the M-09 stagger starts: the open's first frame is
    // the field alone, 07 §12; count, rowAt and next answer from the records either way).
    property bool populated: true

    // A tile or row was activated (click, or Enter from Spotlight) with these modifiers.
    signal activated(int index, int modifiers)
    // Right click on a tile or row: the action menu at (x, y) in window coordinates.
    signal menuRequested(int index, real x, real y)
    // The pointer chose an item (hover selects, §2 rows).
    signal hovered(int index)

    readonly property var _t: Tokens.surfaces.spotlight
    // The number of selectable items (tiles + rows).
    readonly property int count: pinned.length + recent.length

    implicitHeight: (pinned.length > 0 ? _t.pinnedTileHeight + Tokens.s4 : 0) + recent.length * _t.rowHeight

    // The Row of an index (tile or recent row), null outside.
    function rowAt(index: int): var {
        if (index < 0) return null;
        if (index < pinned.length) return pinned[index];
        return recent[index - pinned.length] || null;
    }
    // The index a navigation key leads to from `from` (Left/Right in tiles, Up/Down between
    // tiles and rows), -1 when the key does not move.
    function next(from: int, key: int): int {
        const tiles = pinned.length;
        if (count === 0) return -1;
        if (from < 0) return 0;
        if (from < tiles) {
            if (key === Qt.Key_Left) return from > 0 ? from - 1 : -1;
            if (key === Qt.Key_Right) return from + 1 < tiles ? from + 1 : -1;
            if (key === Qt.Key_Down) return recent.length > 0 ? tiles : -1;
            return -1;
        }
        if (key === Qt.Key_Up) return from > tiles ? from - 1 : (tiles > 0 ? 0 : -1);
        if (key === Qt.Key_Down) return from + 1 < count ? from + 1 : -1;
        return -1;
    }
    // The selected item's rectangle in window coordinates (the menu's anchor).
    function itemRect(index: int): rect {
        const item = index < pinned.length ? tiles.itemAt(index) : rows.itemAt(index - pinned.length);
        if (!item) return Qt.rect(0, 0, 0, 0);
        const p = item.mapToItem(null, 0, 0);
        return Qt.rect(p.x, p.y, item.width, item.height);
    }

    // After the open's stagger, items recreated by a model change appear at once.
    Timer {
        interval: root._t.emptyStaggerEndMs
        running: root.firstShow
        onTriggered: root.firstShow = false
    }
    Row {
        id: tileRow
        visible: root.pinned.length > 0
        Repeater {
            id: tiles
            model: root.populated ? root.pinned : []
            delegate: PinnedTile {
                id: tile
                required property var modelData
                required property int index
                row: tile.modelData
                selected: root.selected === tile.index
                staggerIndex: tile.index
                stagger: root.firstShow
                onClicked: modifiers => root.activated(tile.index, modifiers)
                onRightClicked: (x, y) => root.menuRequested(tile.index, x, y)
                onHovered: root.hovered(tile.index)
            }
        }
    }
    Column {
        y: tileRow.visible ? root._t.pinnedTileHeight + Tokens.s4 : 0
        width: parent.width
        Repeater {
            id: rows
            model: root.populated ? root.recent : []
            delegate: ResultRow {
                id: recentRow
                width: parent ? parent.width : 0
                selected: root.selected === root.pinned.length + recentRow.index
                quickKey: "⌃" + (recentRow.index + 1)
                stagger: root.firstShow
                staggerIndex: root.pinned.length + recentRow.index
                onClicked: modifiers => root.activated(root.pinned.length + recentRow.index, modifiers)
                onRightClicked: (x, y) => root.menuRequested(root.pinned.length + recentRow.index, x, y)
                onHovered: root.hovered(root.pinned.length + recentRow.index)
            }
        }
    }
}
