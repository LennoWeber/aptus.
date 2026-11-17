// The Deck's power row (surfaces/deck.md §6), 36 high: battery glyph, "64 % · 3 h 10 min left",
// the profile name and a chevron; a click opens the Power page. Without a battery: the profile only.
// Owner: S5.
import QtQuick
import qs.core
import qs.components

Item {
    id: root

    // The deck.js power row.
    property var record: ({ hasBattery: false, glyph: "", ink: "main", text: "", profile: "" })
    property bool keyboardFocus: false
    property bool pulsing: false

    signal clicked()

    implicitHeight: Tokens.surfaces.deck.powerRowHeight

    Wash {
        id: wash
        anchors.fill: parent
        hovered: mouse.containsMouse
        pressed: mouse.pressed
        FocusRing {
            target: wash
            targetRadius: wash.radius
            shown: root.keyboardFocus
        }
    }
    PulseWash {
        anchors.fill: parent
        radius: Tokens.rowRadius
        pulsing: root.pulsing
    }
    Glyph {
        id: battery
        x: Tokens.padRowH
        anchors.verticalCenter: parent.verticalCenter
        visible: root.record.hasBattery
        name: root.record.glyph
        colour: root.record.ink === "crit" ? Tokens.crit : root.record.ink === "warn" ? Tokens.warn : Tokens.inkSec
    }
    Label {
        anchors.left: battery.visible ? battery.right : parent.left
        anchors.leftMargin: battery.visible ? Tokens.s4 : Tokens.padRowH
        anchors.right: profile.left
        anchors.rightMargin: Tokens.s4
        anchors.verticalCenter: parent.verticalCenter
        elide: Text.ElideRight
        tabular: true
        ink: root.record.hasBattery ? "main" : "meta"
        text: root.record.hasBattery ? root.record.text : "Power"
    }
    Label {
        id: profile
        anchors.right: chevron.left
        anchors.rightMargin: Tokens.s2
        anchors.verticalCenter: parent.verticalCenter
        ink: "meta"
        text: root.record.profile
    }
    Glyph {
        id: chevron
        anchors.right: parent.right
        anchors.rightMargin: Tokens.padRowH
        anchors.verticalCenter: parent.verticalCenter
        name: "chevron_right"
        colour: Tokens.inkMeta
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        onClicked: root.clicked()
    }
}
