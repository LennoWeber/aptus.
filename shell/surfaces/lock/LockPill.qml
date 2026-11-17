pragma ComponentBehavior: Bound
// The lock's password pill (session.md §1): 320 × 44, sunken, radius 22, placeholder "Password
// for <user>", the dots, a glyph at the end (lock; fingerprint while the reader listens; a check
// once PAM said yes). A wrong password shakes it ±8 px three times over 320 ms and clears the
// field; the field keeps the keyboard.
// Owner: S6.
import QtQuick
import qs.core
import qs.components

Item {
    id: root

    // The user's name for the placeholder.
    property string user: ""
    // PAM is checking: Enter waits, the glyph pulses once.
    property bool busy: false
    // PAM said yes: the glyph turns into a check.
    property bool accepted: false
    // The fingerprint glyph shows (Session.fingerprint is "verify" or "pam").
    property bool fingerprint: false
    // Session.wrongCount: a change shakes the pill and clears the field.
    property int wrongCount: 0
    // The shake's offset in px (from _shakeT: ±catalogue lock.shake, shakeCount oscillations,
    // dying out over shakeMs).
    readonly property real _shake: {
        const a = Motion.catalogueValue("lock.shake"), n = Motion.catalogueValue("lock.shakeCount");
        return a * Math.sin(_shakeT * 2 * Math.PI * n) * (1 - _shakeT);
    }
    property real _shakeT: 0
    // The typed text (tests read the length through Session, never the text).
    readonly property int length: input.length

    // Enter with the typed password.
    signal submitted(string password)

    // Take the keyboard.
    function forceFocus(): void { input.forceActiveFocus(); }
    // Empty the field (after an answer; it keeps the keyboard).
    function clear(): void { input.clear(); }

    implicitWidth: Tokens.surfaces.lock.pillWidth
    implicitHeight: Tokens.surfaces.lock.pillHeight
    Accessible.role: Accessible.EditableText
    Accessible.name: "Password for " + user
    Accessible.passwordEdit: true

    onWrongCountChanged: {
        clear();
        if (!Motion.reduced) shake.restart();
    }
    onBusyChanged: if (busy && !Motion.reduced) pulse.restart()

    Item {
        id: body
        width: root.width
        height: root.height
        x: root._shake
        Rectangle {
            anchors.fill: parent
            radius: Tokens.surfaces.lock.pillRadius
            color: Tokens.sunken
        }
        TextInput {
            id: input
            anchors.left: parent.left
            anchors.leftMargin: Tokens.s7
            anchors.right: glyph.left
            anchors.rightMargin: Tokens.s5
            anchors.verticalCenter: parent.verticalCenter
            focus: true
            clip: true
            echoMode: TextInput.Password
            passwordMaskDelay: 0
            passwordCharacter: "●"
            color: Tokens.inkMain
            selectionColor: Tokens.selectionBg
            selectedTextColor: Tokens.selectionFg
            font.family: Tokens.font("field").family
            font.pixelSize: Tokens.font("field").pixelSize
            font.weight: Tokens.font("field").weight
            // a steady caret (04 §1 rule 5)
            cursorDelegate: Rectangle {
                width: Tokens.field.caret
                color: Tokens.accent
                visible: input.activeFocus
            }
            onAccepted: {
                if (root.busy || root.accepted) return;
                root.submitted(text);
            }
            Keys.onPressed: event => {
                // Ctrl+Backspace empties (05 §5); Esc empties too (the lock has no way out)
                if ((event.key === Qt.Key_Backspace && (event.modifiers & Qt.ControlModifier)) || event.key === Qt.Key_Escape) {
                    input.clear();
                    event.accepted = true;
                }
            }
        }
        Label {
            anchors.fill: input
            visible: input.text === "" && input.preeditText === ""
            text: "Password for " + root.user
            type: "body"
            ink: "faint"
        }
        Glyph {
            id: glyph
            anchors.right: parent.right
            anchors.rightMargin: Tokens.s6
            anchors.verticalCenter: parent.verticalCenter
            size: Tokens.glyphRow
            name: root.accepted ? "check" : root.fingerprint ? "fingerprint" : "lock"
            colour: root.accepted ? Tokens.accent : Tokens.inkMeta
            on: root.accepted
        }
    }

    NumberAnimation {
        id: shake
        target: root
        property: "_shakeT"
        from: 0
        to: 1
        duration: Motion.catalogueMs("lock.shakeMs", false)
    }
    SequentialAnimation {
        id: pulse
        NumberAnimation {
            target: glyph; property: "opacity"; to: 0.4; duration: Motion.ms("fade", false)
            easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.standard
        }
        NumberAnimation {
            target: glyph; property: "opacity"; to: 1; duration: Motion.ms("fade", false)
            easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.standard
        }
    }
}
