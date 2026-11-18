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
    function focusField(): void {
        if (renaming) renameField.forceFocus();
        else if (pinField.visible) pinField.forceFocus();
    }

    readonly property string _phase: pairing ? pairing.phase : ""
    // A PIN: 1–16 letters or digits; a passkey: six digits (bluetooth.js pinLine checks again).
    readonly property bool _pinValid: _phase === "passkey" ? /^[0-9]{6}$/.test(pinField.text)
                                                          : /^[0-9A-Za-z]{1,16}$/.test(pinField.text)
    function _submitPin(): void { if (_pinValid) pinEntered(pinField.text); }

    implicitHeight: column.implicitHeight
    onRenamingChanged: {
        if (renaming) { renameField.text = record.name; Qt.callLater(focusField); }
        else _releaseKeyboard();
    }
    on_PhaseChanged: {
        pinField.text = "";
        if (_phase === "pin" || _phase === "passkey") Qt.callLater(focusField);
        else _releaseKeyboard();
    }
    // A field that hides keeps the keyboard (Qt leaves it on a hidden TextInput, which would eat
    // the next Esc): the row takes it, and keys reach the page and the Deck again.
    function _releaseKeyboard(): void {
        for (let p = Window.activeFocusItem; p; p = p.parent) if (p === root) { root.forceActiveFocus(); return; }
    }

    Column {
        id: column
        width: parent.width
        spacing: Tokens.s2

        Item {
            width: parent.width
            height: row.height
            visible: !root.renaming
            ListRow {
                id: row
                width: parent.width
                glyph: root.record.glyph
                title: root.record.name
                subtitle: root.record.subtitle
                current: root.record.connected
                enabled: root._phase === "" || root._phase === "failed"
                onActivated: root.activated()
                onContextRequested: (x, y) => root.menuRequested(x, y)
                FocusRing {
                    target: row
                    targetRadius: Tokens.rowRadius
                    shown: root.keyboardFocus
                }
            }
            IconButton {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                visible: root.record.paired || root.record.connected
                glyph: "more_horiz"
                tooltip: "More"
                onClicked: root.menuRequested(x + width / 2, y + height)
            }
        }
        // Rename: the name in a field; Enter keeps it, Esc goes back.
        Field {
            id: renameField
            width: parent.width
            visible: root.renaming
            placeholder: "Device name"
            // Enter taken here (before TextInput's accepted): the field hides as it acts
            keyFilter: event => {
                if (event.key === Qt.Key_Escape) root.renameCancelled();
                else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { if (renameField.text.trim() !== "") root.renamed(renameField.text.trim()); }
                else return false;
                return true;
            }
        }
        // The pairing view (pages.js pairingView): the digits to confirm or type, a PIN field, the error.
        Label {
            x: Tokens.padRowH
            width: parent.width - 2 * Tokens.padRowH
            visible: root._phase === "confirm" || root._phase === "authorize" || root._phase === "display"
            wrapMode: Text.WordWrap
            ink: "sec"
            text: root._phase === "confirm" ? "Does the device show this code?"
                : root._phase === "authorize" ? "Allow " + root.record.name + " to pair?"
                : "Type this code on the device, then press Enter there."
        }
        Label {
            x: Tokens.padRowH
            visible: (root._phase === "confirm" || root._phase === "display") && root.pairing.passkey !== ""
            type: "heading"
            tabular: true
            text: root.pairing ? root.pairing.passkey.replace(/^(\d{3})(\d{3})$/, "$1 $2") : ""
        }
        Field {
            id: pinField
            width: parent.width
            visible: root._phase === "pin" || root._phase === "passkey"
            placeholder: root._phase === "passkey" ? "Six-digit passkey" : "PIN"
            keyFilter: event => {
                if (event.key === Qt.Key_Escape) root.confirmed(false);
                else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) root._submitPin();
                else return false;
                return true;
            }
        }
        Label {
            x: Tokens.padRowH
            width: parent.width - 2 * Tokens.padRowH
            visible: root._phase === "failed"
            wrapMode: Text.WordWrap
            ink: "sec"
            text: root.pairing ? root.pairing.error : ""
        }
        Row {
            x: Tokens.padRowH
            spacing: Tokens.gapDrawerItem
            visible: root._phase !== "" && root._phase !== "pairing"
            Button {
                visible: root._phase === "confirm" || root._phase === "authorize"
                variant: "primary"
                text: root._phase === "authorize" ? "Allow" : "Confirm"
                onClicked: root.confirmed(true)
            }
            Button {
                visible: root._phase === "pin" || root._phase === "passkey"
                variant: "primary"
                text: "Pair"
                disabledReason: root._pinValid ? "" : (root._phase === "passkey" ? "Six digits" : "1 to 16 letters or digits")
                onClicked: root._submitPin()
            }
            Button {
                visible: root._phase === "failed"
                variant: "primary"
                text: "Try again"
                onClicked: root.activated()
            }
            Button {
                variant: "quiet"
                text: root._phase === "failed" ? "Close" : "Cancel"
                onClicked: root.confirmed(false)
            }
        }
    }
}
