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

    readonly property Column column: Column {}
}
