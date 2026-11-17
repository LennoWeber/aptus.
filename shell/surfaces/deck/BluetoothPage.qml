pragma ComponentBehavior: Bound
// The Deck's Bluetooth page (surfaces/deck.md §8 Bluetooth): the adapter switch; connected
// devices first (battery % if reported), then paired, then "Nearby" while discovering (only while
// this page shows, at most deck.bluetoothDiscoveryMaxMs). A click connects or disconnects; right
// click or the chevron: Disconnect, Forget (risk), Rename, trust. A nearby device pairs: "Pairing…",
// a passkey to confirm (six digits, Confirm / Cancel) or a PIN field.
// Owner: S5.
import QtQuick
import qs.core
import qs.components
import qs.services
import "js/pages.js" as P

DeckPage {
    id: root

    title: "Bluetooth"
    hasSwitch: true
    switchName: "Bluetooth"

    // The list (pages.js Bluetooth sections).
    readonly property var sections: []
    // The device being renamed ("" none) and the name typed.
    property string renaming: ""
    property string newName: ""
    readonly property ListModel rowModel: ListModel {}

    function pageKey(event: var): bool { throw new Error("not implemented"); }
    function rowRect(id: string): var { throw new Error("not implemented"); }
    // A click: connect / disconnect, or pair a nearby device.
    function _rowClicked(address: string): void { throw new Error("not implemented"); }
    function _menu(address: string, x: real, y: real): void { throw new Error("not implemented"); }
    function _menuAction(address: string, row: var): void { throw new Error("not implemented"); }
}
