// One output or input device of the Sound page (surfaces/deck.md §8 Sound): a radio row (the
// device's glyph and name; selecting it makes it the default) and, on the selected device, its
// volume slider with a mute glyph. Right click (or Shift+Enter) asks for its profile menu when it
// has profiles.
// Owner: S5.
import QtQuick
import qs.core
import qs.components
import "../../services/js/levels.js" as L

Item {
    id: root

    // A pages.js device row.
    property var record: ({ id: "", nodeId: -1, title: "", glyph: "", current: false, hasProfiles: false, volume: 0, muted: false })
    // The volume's maximum in percent (osd.volumeMax, Audio.maxPercent for outputs) and its step
    // in percent (audio.step).
    property int maxPercent: Tokens.surfaces.osd.volumeMax
    property int step: 5
    property bool keyboardFocus: false

    // The radio: make it the default.
    signal selected()
    signal volumeMoved(real value)
    signal muteToggled()
    // Its profile menu, anchored at a point of this row.
    signal menuRequested(real x, real y)

    readonly property int _percent: Math.round(record.volume * 100)

    implicitHeight: row.height + (record.current ? slider.height : 0)

    ListRow {
        id: row
        width: parent.width
        glyph: root.record.current ? "radio_button_checked" : "radio_button_unchecked"
        title: root.record.title
        current: root.record.current
        onActivated: root.selected()
        onContextRequested: (x, y) => { if (root.record.hasProfiles) root.menuRequested(x, y); }
        FocusRing {
            target: row
            targetRadius: Tokens.rowRadius
            shown: root.keyboardFocus
        }
    }
    Glyph {
        anchors.right: more.visible ? more.left : row.right
        anchors.rightMargin: Tokens.padRowH
        anchors.verticalCenter: row.verticalCenter
        name: root.record.glyph
        colour: Tokens.inkMeta
    }
    IconButton {
        id: more
        anchors.right: row.right
        anchors.verticalCenter: row.verticalCenter
        visible: root.record.hasProfiles
        glyph: "more_horiz"
        tooltip: "Profile"
        onClicked: root.menuRequested(x + width / 2, y + height)
    }
    Slider {
        id: slider
        anchors.top: row.bottom
        x: Tokens.padRowH
        width: parent.width - 2 * Tokens.padRowH
        height: Tokens.surfaces.deck.sliderHeight
        visible: root.record.current
        from: 0
        to: root.maxPercent
        step: root.step
        value: root._percent
        glyph: L.volumeGlyph(root.record.volume, root.record.muted).glyph
        valueText: String(root._percent)
        accessibleName: root.record.title
        onMoved: value => root.volumeMoved(value / 100)
        onGlyphClicked: root.muteToggled()
    }
}
