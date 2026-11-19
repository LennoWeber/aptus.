// One tile of the session sheet (session.md §4): 120 × 96, raised, radius 12; the glyph, the
// label and the keycap. While armed a countdown ring runs around the glyph and the label reads
// "Restarting in 3…".
// Owner: S6.
import QtQuick
import qs.core
import qs.components
import "../../services/js/session.js" as S

Item {
    id: root

    // session.js tile.
    property var tile: ({})
    // The keyboard selection is here (← → move it).
    property bool selected: false
    // This tile counts down.
    property bool armed: false
    // The countdown's progress 0 → 1 (armed only).
    property real progress: 0
    // The countdown's length in seconds (sessionRing.countdown).
    property real seconds: Motion.catalogueMs("sessionRing.countdown", false) / 1000

    // A click on the tile.
    signal activated()

    readonly property var _t: Tokens.surfaces.session
    readonly property string _label: armed && tile.risk ? S.countdownText(tile, (1 - progress) * seconds) : String(tile.label || "")

    implicitWidth: _t.tileWidth
    implicitHeight: _t.tileHeight
    Accessible.role: Accessible.Button
    Accessible.name: _label

    Rectangle {
        id: face
        anchors.fill: parent
        radius: root._t.tileRadius
        color: mouse.pressed ? Tokens.washPressed : mouse.containsMouse ? Tokens.raisedHot : Tokens.raised
        border.width: root.armed ? Tokens.frameLineWidth : 0
        border.color: Tokens.crit
    }
    FocusRing {
        target: face
        targetRadius: root._t.tileRadius
        shown: root.selected
    }
    Column {
        anchors.centerIn: parent
        spacing: Tokens.s3
        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            width: Tokens.glyphToast + 2 * Tokens.s4
            height: width
            Ring {
                anchors.fill: parent
                visible: root.armed
                progress: root.progress
                colour: Tokens.crit
            }
            Glyph {
                anchors.centerIn: parent
                name: String(root.tile.glyph || "")
                size: Tokens.glyphToast
                colour: root.armed ? Tokens.crit : Tokens.inkMain
            }
        }
        // "Shutting down in 3…" takes two lines; the keycap gives way while armed
        Label {
            anchors.horizontalCenter: parent.horizontalCenter
            width: root.width - 2 * Tokens.s3
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            maximumLineCount: 2
            type: "bodyStrong"
            ink: root.armed ? "crit" : "main"
            text: root._label
        }
        Keycap {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: !root.armed
            text: String(root.tile.key || "")
        }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        onClicked: root.activated()
    }
}
