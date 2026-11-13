pragma ComponentBehavior: Bound
// Spotlight's result rows (surfaces/spotlight.md §2): 44 high, 8 visible (352), then scrolling;
// the first nine carry `⌃1`–`⌃9`; the selected row has the `current` wash. The height follows the
// row count with spring.gentle (M-10); rows that were not visible before stagger in, the others
// stay still.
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
    property var shownIds: []

    // A row was activated by click with these modifiers.
    signal activated(int index, int modifiers)
    // Right click on a row: the action menu anchored at (x, y) in this item.
    signal menuRequested(int index, real x, real y)
    // Hover selects.
    signal hovered(int index)
    // A setting row's inline switch was flipped (Shift+Enter does the same, §5).
    signal toggled(int index)

    // The list's height for the row count (≤ maxListHeight): the target only; the bulge animates
    // to it with the mode's sizeSpring ("gentle", M-10), in one place.
    readonly property real listHeight: 0

    // Scroll so the row is visible.
    function ensureVisible(index: int): void { throw new Error("not implemented"); }
    // A row's rectangle in this item's coordinates (the menu's anchor).
    function rowRect(index: int): rect { throw new Error("not implemented"); }
}
