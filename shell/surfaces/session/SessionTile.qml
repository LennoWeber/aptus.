// One tile of the session sheet (session.md §4): 120 × 96, raised, radius 12; the glyph, the
// label and the keycap. While armed a countdown ring runs around the glyph and the label reads
// "Restarting in 3…".
// Owner: S6.
import QtQuick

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

    // A click on the tile.
    signal activated()

    // TODO(phase): content: raised rectangle tileWidth × tileHeight, radius tileRadius, the
    // selected focus ring, the glyph (a Ring around it while armed), the label (armedLabel while
    // armed), the Keycap; hover wash; click → activated.
}
