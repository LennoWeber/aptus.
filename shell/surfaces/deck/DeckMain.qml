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

    // deck.js records. The delegates come from the id models below (bar.js syncIds), so a
    // rebuilt record list keeps every Tile and slider alive (M-18's state roll, a drag in
    // progress); each delegate looks its record up by id.
    property var tiles: []
    property var sliders: []
    property var powerRow: ({ hasBattery: false, glyph: "", ink: "main", text: "", profile: "" })
    readonly property ListModel tileModel: ListModel {}
    readonly property ListModel sliderModel: ListModel {}
    // Media players (MprisPlayer objects) and the one shown.
    property var players: []
    property int mediaIndex: 0
    // The keyboard focus (deck.js focus), whether its ring shows, the pulsing item (a section
    // target { row, item }; both "" none: "power" is a tile and the power row).
    property var focusAt: ({ row: "", item: "" })
    property bool keyboardNav: false
    property var pulse: ({ row: "", item: "" })
    // The height the Deck may give the view (deck.js geometry); taller content scrolls.
    property real maxHeight: 0
    // The content's own height (the Deck's target height follows it).
    readonly property real naturalHeight: 0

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
    // Scroll so a row shows (a section target, the keyboard focus).
    function ensureVisible(id: string): void { throw new Error("not implemented"); }
    // An item's rect in this item (a tile's menu anchor), or null.
    function itemRect(id: string): var { throw new Error("not implemented"); }
}
