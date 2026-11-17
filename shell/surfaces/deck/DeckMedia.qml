pragma ComponentBehavior: Bound
// The Deck's media card (surfaces/deck.md §5), 72 high: cover 48, title, artist, previous /
// play-pause / next, the app icon; a click on the text raises the player's window. Several
// players: pager dots, `[` `]` switch. Present only while a player exists.
// Owner: S5.
import QtQuick
import qs.core
import qs.components

Item {
    id: root

    // MprisPlayer objects (Media.players) and the one shown.
    property var players: []
    property int index: 0
    property bool keyboardFocus: false

    // "previous" | "toggle" | "next" | "raise"
    signal action(string name)
    signal picked(int index)

    // The player shown (players[index], clamped), or null.
    readonly property var player: players.length > 0 ? players[Math.max(0, Math.min(index, players.length - 1))] : null
    readonly property var _t: Tokens.surfaces.deck
    readonly property string _art: player ? String(player.trackArtUrl || "") : ""

    implicitHeight: _t.mediaCardHeight

    Rectangle {
        id: card
        anchors.fill: parent
        radius: Tokens.cardRadius
        color: Tokens.raised
        FocusRing {
            target: card
            targetRadius: card.radius
            shown: root.keyboardFocus
        }
    }
    Item {
        id: cover
        x: Tokens.padTile
        width: root._t.mediaCoverSize
        height: width
        anchors.verticalCenter: parent.verticalCenter
        Thumb {
            anchors.fill: parent
            visible: root._art !== ""
            radius: Tokens.rowRadius
            source: root._art
        }
        Rectangle {
            anchors.fill: parent
            visible: root._art === ""
            radius: Tokens.rowRadius
            color: Tokens.sunken
            AppIcon {
                anchors.centerIn: parent
                size: parent.width / 2
                icon: root.player ? String(root.player.desktopEntry || "") : ""
                name: root.player ? String(root.player.identity || "") : ""
            }
        }
    }
    // The text: title, artist (with the app icon); a click raises the player's window.
    Item {
        anchors.left: cover.right
        anchors.leftMargin: Tokens.s5
        anchors.right: controls.left
        anchors.rightMargin: Tokens.s4
        anchors.verticalCenter: parent.verticalCenter
        height: text.implicitHeight
        Column {
            id: text
            width: parent.width
            spacing: Tokens.s1
            Label {
                width: parent.width
                type: "bodyStrong"
                elide: Text.ElideRight
                text: root.player ? (root.player.trackTitle || root.player.identity || "") : ""
            }
            Row {
                width: parent.width
                spacing: Tokens.s2
                AppIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    size: Tokens.appIconPill
                    icon: root.player ? String(root.player.desktopEntry || "") : ""
                    name: root.player ? String(root.player.identity || "") : ""
                }
                Label {
                    width: parent.width - x
                    anchors.verticalCenter: parent.verticalCenter
                    type: "body"
                    ink: "meta"
                    elide: Text.ElideRight
                    text: root.player ? String(root.player.trackArtist || root.player.identity || "") : ""
                }
            }
            PagerDots {
                visible: root.players.length > 1
                count: root.players.length
                current: Math.max(0, Math.min(root.index, root.players.length - 1))
                onPicked: index => root.picked(index)
            }
        }
        MouseArea {
            anchors.fill: parent
            anchors.bottomMargin: root.players.length > 1 ? Tokens.pagerDots.size + Tokens.s1 : 0
            cursorShape: Qt.PointingHandCursor
            enabled: !!root.player && root.player.canRaise
            onClicked: root.action("raise")
        }
    }
    Row {
        id: controls
        anchors.right: parent.right
        anchors.rightMargin: Tokens.s4
        anchors.verticalCenter: parent.verticalCenter
        IconButton {
            glyph: "skip_previous"
            tooltip: "Previous"
            disabledReason: root.player && root.player.canGoPrevious ? "" : "Not available"
            onClicked: root.action("previous")
        }
        IconButton {
            glyph: root.player && root.player.isPlaying ? "pause" : "play_arrow"
            tooltip: root.player && root.player.isPlaying ? "Pause" : "Play"
            disabledReason: root.player && root.player.canTogglePlaying ? "" : "Not available"
            onClicked: root.action("toggle")
        }
        IconButton {
            glyph: "skip_next"
            tooltip: "Next"
            disabledReason: root.player && root.player.canGoNext ? "" : "Not available"
            onClicked: root.action("next")
        }
    }
}
