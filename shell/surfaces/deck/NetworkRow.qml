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
import "../../services/js/network.js" as N

Item {
    id: root

    // A pages.js Wi-Fi row and its expansion mode ("" collapsed).
    property var record: ({ id: "", ssid: "", label: "", glyph: "", secure: false, subtitle: "", current: false, kind: "network", enterprise: false })
    property string mode: ""
    // Network.attempt when it is this row's, else null; Network.details for the current network.
    property var attempt: null
    property var details: ({ ssid: "", ip: "", rate: "", loading: false })
    // The QR payload ("" while the password is being read; "-" none: open, enterprise, unknown).
    property string sharePayload: ""
    property bool keyboardFocus: false
    // The password field shows its text (the eye).
    property bool reveal: false
    // The keyboard's button in the details view (← → move, Enter presses; -1 none): 0 Share,
    // 1 Disconnect, 2 Forget.
    property int buttonFocus: -1

    signal activated()
    signal connectRequested(string ssid, string password)
    signal forgetRequested()
    signal shareRequested()
    signal disconnectRequested()
    signal settingsRequested()
    // Esc in the field, or Cancel: back to the collapsed row.
    signal collapseRequested()

    // Put the keyboard into the row's field (password or hidden name).
    function focusField(): void {
        if (mode === "password") password.forceFocus();
        else if (mode === "hidden") hiddenName.forceFocus();
    }

    readonly property bool _connecting: attempt !== null && attempt.phase === "connecting"
    // Forget asks once in the button (bar.md §3): a second click within the confirm time runs it.
    property bool _confirmForget: false
    function _escape(event: var): bool {
        if (event.key !== Qt.Key_Escape) return false;
        root.collapseRequested();
        return true;
    }
    // A field's keys: Esc collapses, Enter runs `enter` (taken here, before TextInput's accepted:
    // the connect disables the field, and an Enter it ignored would reach the page as a row click).
    function _fieldKey(event: var, enter: var): bool {
        if (_escape(event)) return true;
        if (event.key !== Qt.Key_Return && event.key !== Qt.Key_Enter) return false;
        enter();
        return true;
    }
    // Enter on the focused button of the details view (the share view: Done).
    function pressButton(): void {
        if (mode === "share") { collapseRequested(); return; }
        if (mode !== "details") return;
        if (buttonFocus === 0) shareRequested();
        else if (buttonFocus === 1) disconnectRequested();
        else if (buttonFocus === 2) forgetButton.press();
    }
    // A hidden network's name: 1–32 bytes (an SSID's limit; network.js refuses longer ones).
    readonly property bool _nameTooLong: N.utf8Length(hiddenName.text.trim()) > 32
    function _connect(): void {
        if (_connecting) return;
        if (mode === "hidden") {
            if (hiddenName.text.trim() !== "" && !_nameTooLong) connectRequested(hiddenName.text.trim(), hiddenPassword.text);
        } else if (password.text !== "") {
            connectRequested(record.ssid, password.text);
        }
    }

    implicitHeight: column.implicitHeight
    // A field that hides keeps the keyboard (Qt leaves it on a hidden TextInput, which would eat
    // the next Esc): the row takes it, and keys reach the page and the Deck again.
    function _releaseKeyboard(): void {
        for (let p = Window.activeFocusItem; p; p = p.parent) if (p === root) { root.forceActiveFocus(); return; }
    }
    // A failed attempt keeps the field and gives it the keyboard back (the field was disabled).
    on_ConnectingChanged: if (!_connecting && (mode === "password" || mode === "hidden"))
        Qt.callLater(() => { if (root.mode === "password") password.forceFocus(); else if (root.mode === "hidden") hiddenPassword.forceFocus(); })
    onModeChanged: {
        if (mode !== "password" && mode !== "hidden") _releaseKeyboard();
        _confirmForget = false;
        reveal = false;
        buttonFocus = -1;
        if (mode === "password" || mode === "hidden") Qt.callLater(focusField);
        if (mode === "") { password.text = ""; hiddenName.text = ""; hiddenPassword.text = ""; }
    }

    Timer {
        id: forgetTimer
        interval: Tokens.surfaces.spotlight.destructiveConfirmMs
        onTriggered: root._confirmForget = false
    }

    Column {
        id: column
        width: parent.width
        spacing: Tokens.s2

        Item {
            width: parent.width
            height: row.height
            ListRow {
                id: row
                width: parent.width
                glyph: root.record.glyph
                title: root.record.label
                subtitle: root.record.subtitle
                current: root.record.current || root.mode !== ""
                onActivated: root.activated()
                FocusRing {
                    target: row
                    targetRadius: Tokens.rowRadius
                    shown: root.keyboardFocus
                }
            }
            Glyph {
                anchors.right: parent.right
                anchors.rightMargin: Tokens.padRowH
                anchors.verticalCenter: parent.verticalCenter
                visible: root.record.secure
                name: root.record.enterprise ? "badge" : "lock"
                size: Tokens.glyphBar
                colour: Tokens.inkMeta
            }
        }
        // details: IP, speed, Share, Disconnect, Forget
        Column {
            x: Tokens.padRowH
            width: parent.width - 2 * Tokens.padRowH
            spacing: Tokens.s2
            visible: root.mode === "details"
            Repeater {
                model: root.details.loading ? [{ label: "Reading…", value: "" }]
                     : [{ label: "IP address", value: root.details.ip || "—" }].concat(root.details.rate ? [{ label: "Speed", value: root.details.rate }] : [])
                delegate: Item {
                    required property var modelData
                    width: parent ? parent.width : 0
                    height: Tokens.listRow.height - Tokens.s4
                    Label { anchors.verticalCenter: parent.verticalCenter; ink: "meta"; text: parent.modelData.label }
                    Label { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; tabular: true; text: parent.modelData.value }
                }
            }
            Row {
                spacing: Tokens.gapDrawerItem
                Button { glyph: "qr_code_2"; text: "Share"; keyboardFocus: root.buttonFocus === 0; onClicked: root.shareRequested() }
                Button { glyph: "link_off"; text: "Disconnect"; keyboardFocus: root.buttonFocus === 1; onClicked: root.disconnectRequested() }
                Button {
                    id: forgetButton
                    function press(): void {
                        if (!root._confirmForget) { root._confirmForget = true; forgetTimer.restart(); return; }
                        root._confirmForget = false;
                        root.forgetRequested();
                    }
                    variant: "risk"
                    keyboardFocus: root.buttonFocus === 2
                    glyph: "delete"
                    text: root._confirmForget ? "Press again to forget" : "Forget"
                    onClicked: press()
                }
            }
        }
        // share: the QR code of the network (generated locally)
        Column {
            width: parent.width
            spacing: Tokens.s4
            visible: root.mode === "share"
            QrCode {
                id: qr
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.sharePayload === "-" ? "" : root.sharePayload
            }
            Label {
                x: Tokens.padRowH
                width: parent.width - 2 * Tokens.padRowH
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                ink: "meta"
                text: root.sharePayload === "" ? "Reading the password…"
                    : root.sharePayload === "-" ? "This network cannot be shared as a QR code"
                    : qr.matrix === null ? "Too long for a QR code"
                    : "Scan with a phone's camera to join " + root.record.ssid
            }
            Button {
                anchors.horizontalCenter: parent.horizontalCenter
                variant: "quiet"
                text: "Done"
                onClicked: root.collapseRequested()
            }
        }
        // password (a secured unknown network) and hidden (Other…: the name and a password)
        Field {
            id: hiddenName
            width: parent.width
            visible: root.mode === "hidden"
            enabled: !root._connecting
            placeholder: "Network name"
            keyFilter: event => root._fieldKey(event, () => hiddenPassword.forceFocus())
        }
        Row {
            width: parent.width
            spacing: Tokens.s2
            visible: root.mode === "password" || root.mode === "hidden"
            Field {
                id: password
                width: parent.width - eye.width - parent.spacing
                visible: root.mode === "password"
                enabled: !root._connecting
                password: !root.reveal
                placeholder: "Password"
                keyFilter: event => root._fieldKey(event, () => root._connect())
            }
            Field {
                id: hiddenPassword
                width: parent.width - eye.width - parent.spacing
                visible: root.mode === "hidden"
                enabled: !root._connecting
                password: !root.reveal
                placeholder: "Password (empty for an open network)"
                keyFilter: event => root._fieldKey(event, () => root._connect())
            }
            IconButton {
                id: eye
                anchors.verticalCenter: parent.verticalCenter
                glyph: root.reveal ? "visibility_off" : "visibility"
                tooltip: root.reveal ? "Hide the password" : "Show the password"
                onClicked: root.reveal = !root.reveal
            }
        }
        Row {
            spacing: Tokens.gapDrawerItem
            visible: root.mode === "password" || root.mode === "hidden"
            Button {
                variant: "primary"
                text: root._connecting ? "Connecting…" : "Connect"
                disabledReason: root._connecting ? "Connecting"
                              : root.mode === "hidden" && root._nameTooLong ? "A network name has at most 32 bytes" : ""
                onClicked: root._connect()
            }
            Button { variant: "quiet"; text: "Cancel"; onClicked: root.collapseRequested() }
        }
        // enterprise (802.1X): the network settings
        Label {
            x: Tokens.padRowH
            width: parent.width - 2 * Tokens.padRowH
            visible: root.mode === "enterprise"
            wrapMode: Text.WordWrap
            ink: "sec"
            text: "This network signs in with an account (802.1X)."
        }
        Button {
            x: Tokens.padRowH
            visible: root.mode === "enterprise"
            text: "Open in network settings"
            onClicked: root.settingsRequested()
        }
    }
}
