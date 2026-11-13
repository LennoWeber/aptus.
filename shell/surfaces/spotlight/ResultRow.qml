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
    // TODO(phase): icon slot (rowIconSize): AppIcon for icon, Glyph for glyph, Label emoji (Noto
    //   Color Emoji via Tokens.font('emoji')?) for emoji, Swatch for swatch; title Label
    //   bodyStrong with StyledText: matched ranges in ink.main, the rest ink.sec (escape the text
    //   first); subtitle micro ink.meta; trailing: Switch for toggle, Keycap quickKey, or
    //   typeLabel ink.meta; radius 8; Wash current/hover.
    readonly property var row: modelData
    property bool selected: false
    // TODO(phase): title becomes row.confirm, glyph 'warning' in Tokens.crit; reverts when
    //   false.
    // Waiting for the second Enter of a destructive action.
    property bool confirming: false
    // "⌃1" … "⌃9" for the first nine rows, "" otherwise.
    property string quickKey: ""
    // TODO(phase): opacity 0 → 1 after staggerIndex · Motion.staggerStep (reduced motion: none).
    // Stagger in (a row that was not visible before, M-10), with its delay.
    property bool stagger: false
    property int staggerIndex: 0

    signal clicked(int modifiers)
    signal rightClicked(real x, real y)
    signal hovered()
    signal toggled()

    implicitHeight: Tokens.surfaces.spotlight.rowHeight
}
