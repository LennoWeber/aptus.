// One application stream of the Sound page (surfaces/deck.md §8 Apps): app icon, name, a slider
// and a mute button.
// Owner: S5.
import QtQuick
import qs.core
import qs.components

Item {
    id: root

    // A pages.js stream row.
    property var record: ({ id: "", nodeId: -1, app: "", icon: "", volume: 0, muted: false, input: false })
    property bool keyboardFocus: false

    signal volumeMoved(real value)
    signal muteToggled()
}
