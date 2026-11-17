// A QR code drawn from js/qr.js (the Wi-Fi share of surfaces/deck.md §8): scanners need dark on
// light, so in both modes it uses the light mode's palette (Tokens.raw.palettes[raw.modes.light]:
// ink.main modules on its ground), not the current mode's; deck.qrModule px per module, deck.qrQuiet
// modules of margin. A payload too long for version 10-M draws nothing (WifiPage says so).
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
