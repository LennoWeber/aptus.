// The logout "still open" card (session.md §5 step 3): "Zen and 1 other window are still open"
// with Show (focus the first), Close anyway (risk: kill their processes, continue) and Cancel.
// It takes the keyboard while it shows (← → Tab move between the buttons, Enter presses, Esc is
// Cancel).
// Owner: S6.
import QtQuick
import qs.components

NotchCard {
    id: root

    // The card holds the keyboard (the Notch passes it to SurfaceManager.setReplying).
    property bool replying: true
    // The focused button: 0 Show, 1 Close anyway, 2 Cancel.
    property int focusIndex: 0

    // Press a button: 0 Show (Session.showStillOpen), 1 Close anyway, 2 Cancel.
    function _press(index: int): void { throw new Error("not implemented"); }

    // TODO(phase): content: the text (payload.text), three Buttons (Close anyway in the risk
    // style), the focused one ringed; a key item with the focus: ← → Tab Shift+Tab, Enter, Esc;
    // `replying` turned on after creation so the Notch hands the card the keyboard.
}
