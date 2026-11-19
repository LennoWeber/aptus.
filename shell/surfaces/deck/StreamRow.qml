// One application stream of the Sound page (surfaces/deck.md §8 Apps): app icon, name, a slider
// and a mute button.
// Owner: S5.
import QtQuick
import qs.core
import qs.components
import "../../services/js/levels.js" as L

Item {
    id: root

    // A pages.js stream row.
    property var record: ({ id: "", nodeId: -1, app: "", icon: "", volume: 0, muted: false, input: false })
    property bool keyboardFocus: false
    // The volume's step in percent (audio.step).
    property int step: 5

    signal volumeMoved(real value)
    signal muteToggled()

    readonly property int _percent: Math.round(record.volume * 100)

    implicitHeight: Tokens.listRow.height

    AppIcon {
        id: icon
        x: Tokens.padRowH
        anchors.verticalCenter: parent.verticalCenter
        size: Tokens.appIconRow
        icon: root.record.icon
        name: root.record.app
    }
    Label {
        id: name
        anchors.left: icon.right
        anchors.leftMargin: Tokens.s4
        anchors.verticalCenter: parent.verticalCenter
        width: Tokens.s10 * 2
        elide: Text.ElideRight
        text: root.record.app
    }
    Slider {
        anchors.left: name.right
        anchors.leftMargin: Tokens.s4
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        from: 0
        to: Math.max(100, root._percent)
        step: root.step
        value: root._percent
        glyph: root.record.input ? (root.record.muted ? L.GLYPHS.micOff : L.GLYPHS.mic)
                                 : L.volumeGlyph(root.record.volume, root.record.muted).glyph
        valueText: root.record.muted ? "Muted" : String(root._percent)
        accessibleName: root.record.app
        keyboardFocus: root.keyboardFocus
        onMoved: value => root.volumeMoved(value / 100)
        onGlyphClicked: root.muteToggled()
    }
}
