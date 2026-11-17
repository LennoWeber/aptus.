pragma ComponentBehavior: Bound
// The Deck's Power page (surfaces/deck.md §8 Power): the battery (percentage, state, time left,
// energy rate, health, cycles when reported), the profile (Power saver / Balanced / Performance),
// idle (lock after, screen off after: the same settings as the settings window) and the lid
// ("When the lid closes": Lock / Suspend).
// Owner: S5.
import QtQuick
import qs.core
import qs.components
import qs.services
import "js/pages.js" as P

DeckPage {
    id: root

    title: "Power"

    // Battery details (pages.js) and the two idle steppers.
    readonly property var batteryRows: []
    readonly property var steppers: []
}
