// One slider row of the Deck (surfaces/deck.md §4): the Slider (glyph click mutes, value at the
// end, "—" while the device is away, §11) and its chevron to the page. 32 high (deck.sliderHeight).
// Owner: S5.
import QtQuick
import qs.core
import qs.components

Item {
    id: root

    // A deck.js slider record.
    property var record: ({ id: "", value: 0, from: 0, to: 100, step: 5, glyph: "", levelGlyphs: [], valueText: "", enabled: false, page: "", pageArgs: ({}) })
    property bool keyboardFocus: false
    property bool pulsing: false

    signal moved(real value)
    signal glyphClicked()
    signal pageRequested()
}
