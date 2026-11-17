pragma ComponentBehavior: Bound
// The lock's bottom row (session.md §1): the notification count on the left (counts only, never
// titles: lock.showNotificationCount), the playing track with ◁ ⏸ ▷ in the middle (lock.showMedia;
// the controls work without unlocking), battery and network on the right.
// Owner: S6.
import QtQuick
import qs.core
import qs.components
import qs.services
import "../../services/js/levels.js" as Lv

Item {
    id: root

    // The monitor this row is on (only the primary monitor shows it).
    property string monitorName: ""

    readonly property var _bar: Tokens.surfaces.bar || ({})
    readonly property var _battery: Power.hasBattery
        ? Lv.batteryGlyph(Math.round(Power.percentage), Power.charging, _bar.batteryWarnPercent || 15, _bar.batteryCritPercent || 7) : null
    readonly property var _network: Lv.networkGlyph(Network.kind, Network.online, Network.strength)
    readonly property var _player: Media.active
    readonly property bool _showMedia: !!Config.get("lock.showMedia") && _player !== null && !Media.hidden
                                       && String(_player.trackTitle || "") !== ""

    implicitHeight: Tokens.hitMin + 2 * Tokens.s4

    // Left: the count only.
    Label {
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        visible: !!Config.get("lock.showNotificationCount") && Notifications.unread > 0
        type: "body"
        ink: "sec"
        tabular: true
        text: Notifications.unread === 1 ? "1 notification" : Notifications.unread + " notifications"
    }
    // Middle: the track and its controls.
    Row {
        anchors.centerIn: parent
        visible: root._showMedia
        spacing: Tokens.s4
        Label {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, Tokens.s10 * 7)
            type: "body"
            ink: "sec"
            text: root._player ? [root._player.trackTitle, root._player.trackArtist].filter(s => !!s).join(" — ") : ""
        }
        IconButton {
            anchors.verticalCenter: parent.verticalCenter
            glyph: "skip_previous"
            tooltip: "Previous"
            enabled: root._player !== null && root._player.canGoPrevious
            onClicked: Media.previous()
        }
        IconButton {
            anchors.verticalCenter: parent.verticalCenter
            glyph: root._player && root._player.isPlaying ? "pause" : "play_arrow"
            tooltip: root._player && root._player.isPlaying ? "Pause" : "Play"
            onClicked: Media.toggle()
        }
        IconButton {
            anchors.verticalCenter: parent.verticalCenter
            glyph: "skip_next"
            tooltip: "Next"
            enabled: root._player !== null && root._player.canGoNext
            onClicked: Media.next()
        }
    }
    // Right: battery and network.
    Row {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: Tokens.s5
        Glyph {
            anchors.verticalCenter: parent.verticalCenter
            visible: Network.available
            name: root._network.glyph
            colour: ComponentShared.ink(root._network.ink)
            size: Tokens.glyphRow
        }
        Row {
            anchors.verticalCenter: parent.verticalCenter
            visible: root._battery !== null
            spacing: Tokens.s2
            Glyph {
                anchors.verticalCenter: parent.verticalCenter
                name: root._battery ? (root._battery.overlay || root._battery.glyph) : ""
                colour: ComponentShared.ink(root._battery ? root._battery.ink : "main")
                size: Tokens.glyphRow
            }
            Label {
                anchors.verticalCenter: parent.verticalCenter
                type: "body"
                ink: "sec"
                tabular: true
                text: Math.round(Power.percentage) + " %"
            }
        }
    }
}
