// A QR code drawn from js/qr.js (the Wi-Fi share of surfaces/deck.md §8): dark modules in
// `ink.main` on a light quiet zone (scanners need dark on light, in both modes), deck.qrModule px
// per module, deck.qrQuiet modules of margin.
// Owner: S5.
import QtQuick
import qs.core
import "js/qr.js" as Q

Item {
    id: root

    // The text to encode ("" draws nothing).
    property string text: ""
    // The encoded matrix (qr.js), or null (empty or too long).
    readonly property var matrix: null
}
