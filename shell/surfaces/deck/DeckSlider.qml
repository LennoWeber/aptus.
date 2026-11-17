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

    implicitHeight: Tokens.surfaces.deck.sliderHeight

    PulseWash {
        anchors.fill: parent
        radius: Tokens.rowRadius
        pulsing: root.pulsing
    }
    Slider {
        anchors.left: parent.left
        anchors.right: chevron.left
        anchors.rightMargin: Tokens.s2
        anchors.verticalCenter: parent.verticalCenter
        enabled: root.record.enabled === true
        value: root.record.value
        from: root.record.from
        to: root.record.to
        step: root.record.step
        glyph: root.record.glyph
        levelGlyphs: root.record.levelGlyphs || []
        valueText: root.record.valueText
        accessibleName: root.record.name || ""
        keyboardFocus: root.keyboardFocus
        onMoved: value => root.moved(value)
        onGlyphClicked: root.glyphClicked()
    }
    IconButton {
        id: chevron
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        glyph: "chevron_right"
        tooltip: root.record.page === "display" ? "Display" : "Sound"
        onClicked: root.pageRequested()
    }
}
