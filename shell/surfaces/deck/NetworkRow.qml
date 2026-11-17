pragma ComponentBehavior: Bound
// One row of the Wi-Fi page (surfaces/deck.md §8): strength glyph, name, a lock for secured
// networks, its state line; expanded: the details with Forget (risk), Share and Disconnect, the
// password row (`sunken` field with a show/hide eye, "Connecting…" disables it, a failure says why
// and keeps the text), the QR code, the hidden network's name and password, or "Open in network
// settings" for 802.1X.
// Owner: S5.
import QtQuick
import qs.core
import qs.components

Item {
    id: root

    // A pages.js Wi-Fi row and its expansion mode ("" collapsed).
    property var record: ({ id: "", ssid: "", glyph: "", secure: false, subtitle: "", current: false, kind: "network", enterprise: false })
    property string mode: ""
    // Network.attempt when it is this row's, else null; Network.details for the current network.
    property var attempt: null
    property var details: ({ ssid: "", ip: "", rate: "", loading: false })
    // The QR payload ("" while the password is being read).
    property string sharePayload: ""
    property bool keyboardFocus: false
    // The password field shows its text (the eye).
    property bool reveal: false

    signal activated()
    signal connectRequested(string ssid, string password)
    signal forgetRequested()
    signal shareRequested()
    signal disconnectRequested()
    signal settingsRequested()
    // Esc in the field, or Cancel: back to the collapsed row.
    signal collapseRequested()

    // Put the keyboard into the row's field (password or hidden name).
    function focusField(): void { throw new Error("not implemented"); }
}
