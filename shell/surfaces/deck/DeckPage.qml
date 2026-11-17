pragma ComponentBehavior: Bound
// The base of the Deck's pages (surfaces/deck.md §8): the header (back chevron, `title`, a quiet
// note such as "Scanning", the page's main switch on the right), a hairline, and the page's
// content below it, which scrolls when the Deck reaches its maximum height. The Deck forwards
// keys to handleKey (phase 3); a page with an expanded row takes Esc there first.
// Owner: S5.
import QtQuick
import qs.core
import qs.components

Item {
    id: root

    // The page's content (the rows), placed below the header.
    default property alias content: column.data

    // Set by the Deck.
    property string monitorName: ""
    // This page is on top (not leaving); a page that is leaving takes no keys and stops its scans.
    property bool active: false
    property bool keyboardNav: false
    // The height the Deck may give the content (its maximum minus the header).
    property real maxContentHeight: 0

    // Set by the page.
    property string title: ""
    // The header's quiet note ("Scanning", "" none).
    property string note: ""
    property bool hasSwitch: false
    property bool switchOn: false
    property string switchName: ""
    // Disabled with a reason ("Blocked by hardware switch").
    property string switchReason: ""
    // The page's keyboard rows (pages.js) and the focused row id ("" none; "switch": the header's).
    property var rows: []
    property string focusId: ""
    // What DeckState shows of the page (its own summary).
    property var summary: ({})

    signal switchToggled(bool on)
    // The header's back chevron (the Deck pops the page, as Esc does).
    signal backRequested()

    // The page's content: a column in a Flickable below the header (deck.pageHeaderHeight),
    // scrolling once it is taller than maxContentHeight.
    Flickable {
        id: scroller
        y: Tokens.surfaces.deck.pageHeaderHeight
        width: root.width
        height: Math.min(column.implicitHeight, root.maxContentHeight)
        contentHeight: column.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: column
            width: scroller.width
        }
    }

    // A key from the Deck (this page on top): ↑ ↓ over `rows`, Space the header switch; a page
    // adds its own in pageKey. True when taken (an Esc taken collapses an expanded row).
    function handleKey(event: var): bool { throw new Error("not implemented"); }
    // The page's own keys (Enter on a row, Shift+Enter, ← → on a slider…); false: not taken.
    function pageKey(event: var): bool { return false; }
    // Scroll the content so a row shows.
    function ensureVisible(id: string): void { throw new Error("not implemented"); }
    // A row's rect in the content (ensureVisible, menu anchors), or null; pages override it.
    function rowRect(id: string): var { return null; }
    // A menu anchored at a point of this page (monitor-local through mapToItem).
    function openMenu(model: var, x: real, y: real, onTriggered: var): void { throw new Error("not implemented"); }
}
