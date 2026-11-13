pragma ComponentBehavior: Bound
// Spotlight with no query (surfaces/spotlight.md §2 "Empty"): 8 pinned tiles (64 × 72, icon 32,
// name `micro`), then 5 recent rows (44 high), staggered in from 140 ms after open, 18 ms apart
// (M-09). The selection walks the tiles (Left/Right) and the rows (Up/Down); index 0 … pinned
// count − 1 are tiles, the rest rows.
import QtQuick
import qs.core
import qs.components

Item {
    id: root

    // TODO(phase): a Row of PinnedTile (pinnedTileCount at most), then a Column of ResultRow-
    //   like rows (recent; quickKey ⌃1…⌃5 as in §2's sketch).
    // Row records (js/providers.js) of the pinned apps and the recent results.
    property var pinned: []
    property var recent: []
    // The selected item (-1 none): tiles first, then rows.
    property int selected: -1
    // TODO(phase): stagger: tile i delay emptyStaggerStartMs + i·pinnedStaggerMs, rows after the
    //   tiles, all done by emptyStaggerEndMs; reduced motion: no stagger.
    // The empty view appears for the first time in this open (the M-09 stagger runs; later
    // returns to the empty view show it at once).
    property bool firstShow: true

    // A tile or row was activated (click, or Enter from Spotlight) with these modifiers.
    signal activated(int index, int modifiers)
    // Right click on a tile or row: the action menu at (x, y) in this item.
    signal menuRequested(int index, real x, real y)
    // The pointer chose an item (hover selects, §2 rows).
    signal hovered(int index)

    // TODO(phase): pinned.length + recent.length.
    // The number of selectable items (tiles + rows).
    readonly property int count: 0
    // TODO(phase): index < pinned.length ? pinned[index] : recent[index − pinned.length] (null
    //   outside).
    // The Row of an index (tile or recent row), null outside.
    function rowAt(index: int): var { throw new Error("not implemented"); }
    // TODO(phase): tiles: Left/Right ±1 within tiles, Down → first row; rows: Up/Down ±1, Up
    //   from the first row → the tile at 0; -1 when it would leave.
    // The index a navigation key leads to from `from` (Left/Right in tiles, Up/Down between
    // tiles and rows), -1 when the key does not move.
    function next(from: int, key: int): int { throw new Error("not implemented"); }
    // TODO(phase): mapToItem(root, …) of the tile or row.
    // The selected item's rectangle in this item's coordinates (the menu's anchor).
    function itemRect(index: int): rect { throw new Error("not implemented"); }
}
