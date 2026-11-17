pragma ComponentBehavior: Bound
// The Deck's Wi-Fi page (surfaces/deck.md §8 Wi-Fi): the radio switch; the current network first
// (expands to IP, speed, Forget, Share as a QR code, Disconnect), known networks in range, other
// networks by strength, "Other…" for a hidden one; a secured unknown network expands into a
// password row; enterprise networks open the network settings. Scans on open and every
// deck.wifiScanIntervalMs while it shows. VPNs at the bottom with switches.
// Owner: S5.
import QtQuick
import qs.core
import qs.components
import qs.services
import "js/pages.js" as P

DeckPage {
    id: root

    title: "Wi-Fi"
    hasSwitch: true
    switchName: "Wi-Fi"

    // The list (pages.js Wi-Fi sections) and the VPN rows.
    readonly property var sections: []
    readonly property var vpnRows: []
    // The expanded row (pages.js expansion), or null.
    property var expanded: null
    // The password typed in the expanded row (kept on a failure, §8).
    property string password: ""
    // The hidden network's name typed in "Other…".
    property string hiddenSsid: ""
    // The QR payload of the share view ("" while the password is read).
    property string sharePayload: ""
    // Row ids in the list model, stable across list changes (delegates keep their state).
    readonly property ListModel rowModel: ListModel {}

    function pageKey(event: var): bool { throw new Error("not implemented"); }
    function rowRect(id: string): var { throw new Error("not implemented"); }
    // A row clicked (pages.js wifiClick decides).
    function _rowClicked(id: string): void { throw new Error("not implemented"); }
    function _connect(ssid: string, password: string): void { throw new Error("not implemented"); }
    function _share(): void { throw new Error("not implemented"); }
    function _collapse(): void { throw new Error("not implemented"); }
    function _vpnToggled(name: string, on: bool): void { throw new Error("not implemented"); }
}
