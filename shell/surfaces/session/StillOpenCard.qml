pragma ComponentBehavior: Bound
// The logout "still open" card (session.md §5 step 3): "Zen and 1 other window are still open"
// with Show (focus the first), Close anyway (risk: kill their processes, continue) and Cancel.
// It takes the keyboard while it shows (← → Tab move between the buttons, Enter presses, Esc is
// Cancel).
// Owner: S6.
import QtQuick
import qs.core
import qs.components
import qs.services

NotchCard {
    id: root

    // The card holds the keyboard. The Notch hands it over only on a change (onReplyingChanged),
    // so it starts false and turns true once the card is created.
    property bool replying: false
    // The focused button: 0 Show, 1 Close anyway, 2 Cancel.
    property int focusIndex: 0
    // The bulge size the Notch reads from a result card's content (the card width × cardHeight).
    readonly property real bulgeWidth: Tokens.surfaces.card ? Tokens.surfaces.card.width : 0
    readonly property real bulgeHeight: cardHeight

    // Press a button: 0 Show (Session.showStillOpen), 1 Close anyway, 2 Cancel.
    function _press(index: int): void {
        if (index === 0) Session.showStillOpen();
        else if (index === 1) Session.closeAnyway();
        else Session.cancelEnd();
    }
    function _onKey(event: var): bool {
        switch (event.key) {
        case Qt.Key_Left: case Qt.Key_Backtab: focusIndex = (focusIndex + 2) % 3; return true;
        case Qt.Key_Right: case Qt.Key_Tab: focusIndex = (focusIndex + 1) % 3; return true;
        case Qt.Key_Return: case Qt.Key_Enter: case Qt.Key_Space: _press(focusIndex); return true;
        case Qt.Key_Escape: _press(2); return true;
        }
        return false;
    }

    // the Notch's Connections reach the card only once its loader has it (after this handler)
    Component.onCompleted: Qt.callLater(() => {
        root.replying = true;
        keyItem.forceActiveFocus();
    })

    Item {
        id: keyItem
        focus: true
        Keys.onPressed: event => { if (root._onKey(event)) event.accepted = true; }
    }
    Column {
        anchors.fill: parent
        anchors.margins: Tokens.padToast
        spacing: Tokens.s5
        Row {
            spacing: Tokens.gapToastIcon
            Glyph {
                anchors.verticalCenter: parent.verticalCenter
                name: "warning"
                size: Tokens.glyphToast
                colour: Tokens.warn
            }
            Label {
                anchors.verticalCenter: parent.verticalCenter
                width: root.width - 2 * Tokens.padToast - Tokens.glyphToast - Tokens.gapToastIcon
                type: "title"
                text: String(root.payload.text || "")
            }
        }
        Row {
            anchors.right: parent.right
            spacing: Tokens.s4
            Button {
                text: "Show"
                variant: "primary"
                keyboardFocus: root.focusIndex === 0
                onClicked: root._press(0)
            }
            Button {
                text: "Close anyway"
                variant: "risk"
                keyboardFocus: root.focusIndex === 1
                onClicked: root._press(1)
            }
            Button {
                text: "Cancel"
                keyboardFocus: root.focusIndex === 2
                onClicked: root._press(2)
            }
        }
    }
}
