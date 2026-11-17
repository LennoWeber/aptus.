pragma ComponentBehavior: Bound
// The Deck's footer (surfaces/deck.md §7), 36 high: quiet icon buttons with tooltips: Settings
// (Super+S), Capture (the capture choice), Lock (Super+L), Session (Super+X, morphs into the
// session sheet).
// Owner: S5.
import QtQuick
import qs.core
import qs.components

Item {
    id: root

    // The focused button id ("" none; deck.js footer ids) and whether its ring shows.
    property string focusItem: ""
    property bool keyboardNav: false

    // A button was clicked: its id and its centre bottom (the capture menu's anchor) in this item.
    signal clicked(string id, real x, real y)

    // The buttons: { id, glyph, tooltip }.
    readonly property var buttons: []

    // A button's rect in this item, or null.
    function buttonRect(id: string): var { throw new Error("not implemented"); }
}
