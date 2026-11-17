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
}
