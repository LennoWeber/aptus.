pragma ComponentBehavior: Bound
// One row of the Bluetooth page (surfaces/deck.md §8): device glyph, name, state line; while it
// pairs: "Pairing…", the six-digit passkey with Confirm / Cancel, a PIN field, or the digits to
// type on the device; while it is renamed: a field.
// Owner: S5.
import QtQuick
import qs.core
import qs.components

Item {
    id: root

    // A pages.js device row and the pairing view of it (pages.js), or null.
    property var record: ({ id: "", address: "", name: "", glyph: "", subtitle: "", connected: false, paired: false, busy: false })
    property var pairing: null
    property bool renaming: false
    property bool keyboardFocus: false

    signal activated()
    signal menuRequested(real x, real y)
    signal confirmed(bool yes)
    signal pinEntered(string pin)
    signal renamed(string name)
    signal renameCancelled()

    // Put the keyboard into the row's field (PIN or rename).
    function focusField(): void { throw new Error("not implemented"); }
}
