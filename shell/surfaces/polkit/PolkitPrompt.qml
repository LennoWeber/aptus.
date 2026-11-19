pragma ComponentBehavior: Bound
// The polkit authentication prompt (surfaces/session.md §6): 480 wide, the requesting app's icon
// (else the shield glyph), the message, the action id with Details › (the action id in full; the
// requesting program is not in Quickshell's AuthFlow), a segmented control when several
// identities may answer, the password field ("Password for lenno"), Cancel and Authenticate; the
// scrim behind (M-27), exclusive keyboard. A wrong password shakes the field and shows the
// agent's message; the flow stays open. Every close that is not a move to another monitor
// cancels the flow (Session._polkitClosed).
// Owner: S6. The flow is Session.polkitFlow (Quickshell's AuthFlow, or the test double's).
import QtQuick
import Quickshell
import qs.core
import qs.components
import qs.services

NotchMode {
    id: root

    // Session.polkitFlow (its selectedIdentity is the identity choice).
    property var flow: Session.polkitFlow
    // Details › is open.
    property bool details: false
    // Session.polkitWrongCount: a change shakes the field and clears it.
    property int wrongCount: Session.polkitWrongCount
    // The shake's offset in px (from _shakeT, as the lock's pill: catalogue lock.shake).
    readonly property real _shake: {
        const a = Motion.catalogueValue("lock.shake"), n = Motion.catalogueValue("lock.shakeCount");
        return a * Math.sin(_shakeT * 2 * Math.PI * n) * (1 - _shakeT);
    }
    property real _shakeT: 0

    readonly property real _pad: Tokens.s7
    readonly property var _identities: flow && flow.identities ? Array.from(flow.identities) : []
    readonly property int _identityIndex: flow ? _identities.indexOf(flow.selectedIdentity) : -1
    readonly property string _identityName: _identityIndex >= 0 ? _nameOf(_identities[_identityIndex])
                                                                : Session.userName
    readonly property string _actionId: flow ? String(flow.actionId || "") : ""
    readonly property string _message: flow ? String(flow.message || "") : ""
    readonly property string _supplementary: flow ? String(flow.supplementaryMessage || "") : ""
    // The requesting app's icon (AuthFlow.iconName) when the icon theme has it, else the shield.
    readonly property string _icon: flow ? String(flow.iconName || "") : ""
    readonly property bool _hasIcon: _icon !== "" && Quickshell.iconPath(_icon, true) !== ""

    scrim: true
    bulgeWidth: Tokens.surfaces.polkit.width
    bulgeHeight: body.implicitHeight + 2 * _pad
    keys: [
        { keys: "Enter", does: "Authenticate" },
        { keys: "Esc", does: details ? "Hide the details" : "Cancel" }
    ]

    // Esc: closes Details first (true), else lets the prompt close (false; the close cancels).
    function back(): bool {
        if (details) {
            details = false;
            return true;
        }
        return false;
    }
    // Authenticate / Enter: the field's text to the flow.
    function _submit(): void {
        if (!flow || flow.isCompleted) return;
        Session.polkitSubmit(field.text);
    }
    // An identity's name (Quickshell's Identity, or the double's { displayName }).
    function _nameOf(identity: var): string {
        if (!identity) return "";
        return String(identity.displayName || identity.name || identity);
    }

    onWrongCountChanged: {
        field.clear();
        field.forceFocus();
        if (!Motion.reduced) shake.restart();
    }
    Component.onCompleted: field.forceFocus()

    NumberAnimation {
        id: shake
        target: root
        property: "_shakeT"
        from: 0
        to: 1
        duration: Motion.catalogueMs("lock.shakeMs", false)
    }

    Column {
        id: body
        x: root._pad
        y: root._pad
        width: root.bulgeWidth - 2 * root._pad
        spacing: Tokens.s5
        // The icon and the message.
        Row {
            width: parent.width
            spacing: Tokens.gapRowIcon
            Item {
                id: iconBox
                width: Tokens.glyphToast
                height: Tokens.glyphToast
                Glyph {
                    visible: !root._hasIcon
                    name: "shield"
                    size: Tokens.glyphToast
                    colour: Tokens.accent
                }
                AppIcon {
                    visible: root._hasIcon
                    icon: root._hasIcon ? root._icon : ""
                    size: Tokens.glyphToast
                }
            }
            Label {
                width: parent.width - iconBox.width - parent.spacing
                type: "title"
                wrapMode: Text.WordWrap
                maximumLineCount: 3
                text: root._message !== "" ? root._message : "Authentication is required"
            }
        }
        // The meta line: the action id and Details ›.
        Item {
            width: parent.width
            height: Math.max(meta.implicitHeight, detailsButton.implicitHeight)
            Label {
                id: meta
                anchors.left: parent.left
                anchors.right: detailsButton.left
                anchors.rightMargin: Tokens.s4
                anchors.verticalCenter: parent.verticalCenter
                type: "micro"
                ink: "meta"
                text: root._actionId
            }
            Button {
                id: detailsButton
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                variant: "quiet"
                text: root.details ? "Details ‹" : "Details ›"
                onClicked: root.details = !root.details
            }
        }
        // Details: the action id in full and the agent's supplementary message.
        Label {
            visible: root.details
            width: parent.width
            type: "body"
            ink: "sec"
            wrapMode: Text.WrapAnywhere
            elide: Text.ElideNone
            text: "Action: " + root._actionId + (root._supplementary !== "" && !root.flow.supplementaryIsError ? "\n" + root._supplementary : "")
        }
        // Several identities: a segmented control.
        Segmented {
            visible: root._identities.length > 1
            width: parent.width
            options: root._identities.map((id, i) => ({ value: i, label: root._nameOf(id) }))
            value: root._identityIndex
            onSelected: value => Session.polkitIdentity(Number(value))
        }
        // The field.
        Field {
            id: field
            x: root._shake
            width: parent.width
            password: true
            glyph: "key"
            placeholder: "Password for " + root._identityName
            onAccepted: root._submit()
        }
        // The agent's message (wrong password and the like).
        Label {
            visible: root._supplementary !== "" && !!root.flow && root.flow.supplementaryIsError
            width: parent.width
            type: "body"
            ink: "crit"
            wrapMode: Text.WordWrap
            maximumLineCount: 2
            text: root._supplementary
        }
        Row {
            anchors.right: parent.right
            spacing: Tokens.s4
            Button {
                text: "Cancel"
                onClicked: root.closeRequested()
            }
            Button {
                text: "Authenticate"
                variant: "primary"
                onClicked: root._submit()
            }
        }
    }
}
