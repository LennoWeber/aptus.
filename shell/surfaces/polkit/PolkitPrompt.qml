// The polkit authentication prompt (surfaces/session.md §6): 480 wide, the requesting app's icon
// (else the shield glyph), the message, "dnf · org.fedoraproject.dnf…" with Details › (the action
// id and the program), a segmented control when several identities may answer, the password field
// ("Password for lenno"), Cancel and Authenticate; the scrim behind (M-27), exclusive keyboard.
// A wrong password shakes the field and shows the agent's message; the flow stays open.
// Owner: S6. The flow is Session.polkitFlow (Quickshell's AuthFlow, or the test double's).
import QtQuick
import qs.components

NotchMode {
    id: root

    // Session.polkitFlow.
    property var flow: null
    // Details › is open.
    property bool details: false
    // The chosen identity (index into flow.identities).
    property int identity: 0
    // Session.polkitWrongCount: a change shakes the field and clears it.
    property int wrongCount: 0
    // The shake's offset in px (animated).
    property real _shake: 0

    // Esc: closes Details first (true), else cancels the request (Session.polkitCancel) and lets
    // the prompt close.
    function back(): bool { throw new Error("not implemented"); }
    // Authenticate / Enter: the field's text to the flow.
    function _submit(): void { throw new Error("not implemented"); }

    // TODO(phase): scrim: true; bulge surfaces.polkit width × the content's height; the icon
    // (flow.iconName, else shield), message, the meta line with Details ›, the details (action id,
    // program), Segmented for several identities, the password Field (placeholder from
    // flow.inputPrompt or "Password for <user>"), the supplementary message, Cancel and
    // Authenticate; the shake on wrongCount; the field takes the keyboard on open.
}
