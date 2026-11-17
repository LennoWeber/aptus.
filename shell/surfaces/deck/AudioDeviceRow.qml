// One output or input device of the Sound page (surfaces/deck.md §8 Sound): a radio row (the
// device's glyph and name; selecting it makes it the default) and, on the selected device, its
// volume slider with a mute glyph. Right click (or Shift+Enter) asks for its profile menu when it
// has profiles.
// Owner: S5.
import QtQuick
import qs.core
import qs.components

Item {
    id: root

    // A pages.js device row.
    property var record: ({ id: "", nodeId: -1, title: "", glyph: "", current: false, hasProfiles: false, volume: 0, muted: false })
    // The volume's maximum (1, or 1.5 with audio.allowBoost; outputs only) and its step (audio.step).
    property real maxVolume: 1
    property real step: 0.05
    property bool keyboardFocus: false

    // The radio: make it the default.
    signal selected()
    signal volumeMoved(real value)
    signal muteToggled()
    // Its profile menu, anchored at a point of this row.
    signal menuRequested(real x, real y)
}
