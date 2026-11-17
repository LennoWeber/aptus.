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
    readonly property var player: null
}
