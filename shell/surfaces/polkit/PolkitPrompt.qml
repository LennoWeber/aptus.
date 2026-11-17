// The polkit authentication prompt (surfaces/session.md §6): 480 wide, the requesting app's icon
// (else the shield glyph), the message, the action id with Details › (the action id in full; the
// requesting program is not in Quickshell's AuthFlow), a segmented control when several
// identities may answer, the password field ("Password for lenno"), Cancel and Authenticate; the
// scrim behind (M-27), exclusive keyboard. A wrong password shakes the field and shows the
// agent's message; the flow stays open. Every close that is not a move to another monitor
// cancels the flow (Session._polkitClosed).
// Owner: S6. The flow is Session.polkitFlow (Quickshell's AuthFlow, or the test double's).
import QtQuick
import qs.components

NotchMode {
    id: root

    // Session.polkitFlow (its selectedIdentity is the identity choice).
    property var flow: null
    // Details › is open.
    property bool details: false
    // Session.polkitWrongCount: a change shakes the field and clears it.
    property int wrongCount: 0
    // The shake's offset in px (animated).
    property real _shake: 0

    // Esc: closes Details first (true), else lets the prompt close (false; the close cancels).
    function back(): bool { throw new Error("not implemented"); }
    // Authenticate / Enter: the field's text to the flow.
    function _submit(): void { throw new Error("not implemented"); }

    // TODO(phase): scrim, the bulge size, icon, message, meta line, Details, Segmented identities.
    // TODO(phase): the password Field, the agent's message, Cancel and Authenticate; the shake.
}
