pragma ComponentBehavior: Bound
// The Deck's main view (surfaces/deck.md §2): two rows of toggle tiles, the sliders, the media
// card (only with a player), the power row, a hairline and the footer. It shows the records the
// Deck computes (deck.js) and reports what was clicked; the Deck acts and drives the keyboard.
// Owner: S5.
import QtQuick
import qs.core
import qs.components
import qs.services

Item {
    id: root

    // deck.js records.
    property var tiles: []
    property var sliders: []
    property var powerRow: ({ hasBattery: false, glyph: "", ink: "main", text: "", profile: "" })
    // Media players (MprisPlayer objects) and the one shown.
    property var players: []
    property int mediaIndex: 0
    // The keyboard focus (deck.js focus), whether its ring shows, the pulsing item ("" none).
    property var focusAt: ({ row: "", item: "" })
    property bool keyboardNav: false
    property string pulse: ""

    signal tileToggled(string id)
    // The chevron or a right click: the tile's page or menu (anchor in this item's coordinates).
    signal tileAlternate(string id, real x, real y)
    signal sliderMoved(string id, real value)
    signal sliderGlyphClicked(string id)
    signal sliderPage(string id)
    // "previous" | "toggle" | "next" | "raise" on the shown player; picked: the pager.
    signal mediaAction(string action)
    signal mediaPicked(int index)
    signal powerClicked()
    signal footerClicked(string id, real x, real y)

    readonly property var _t: Tokens.surfaces.deck

    // A row's rect in this item (scrolling a section into view), or null.
    function rowRect(id: string): var { throw new Error("not implemented"); }
    // An item's rect in this item (a tile's menu anchor), or null.
    function itemRect(id: string): var { throw new Error("not implemented"); }
}
