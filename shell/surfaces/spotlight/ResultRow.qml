// One Spotlight result (surfaces/spotlight.md §2): 44 high, radius 8; the icon 28 (an app icon, a
// glyph, an emoji or a swatch); the title in `bodyStrong` with the matched characters in `ink.main`
// and the rest in `ink.sec`; the subtitle in `micro` `ink.meta`; trailing the type in `ink.meta`
// or a keycap `⌃1`–`⌃9`; settings booleans show a switch. A destructive row waiting for its second
// Enter reads "Press Enter again to …" with a `warning` glyph in `crit` (§5.1). A "no results" row
// is `ink.meta` and not selectable (§10).
import QtQuick
import qs.core
import qs.components

Item {
    id: root

    // The Row record (js/providers.js) and its place, from the Repeater's model (the rows array).
    required property var modelData
    required property int index
    readonly property var row: modelData
    property bool selected: false
    // Waiting for the second Enter of a destructive action.
    property bool confirming: false
    // "⌃1" … "⌃9" for the first nine rows, "" otherwise.
    property string quickKey: ""
    // Stagger in (a row that was not visible before, M-10), with its delay.
    property bool stagger: false
    property int staggerIndex: 0

    signal clicked(int modifiers)
    signal rightClicked(real x, real y)
    signal hovered()
    signal toggled()

    implicitHeight: Tokens.surfaces.spotlight.rowHeight
}
