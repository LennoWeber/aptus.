// The logout "still open" card (session.md §5 step 3): "Zen and 1 other window are still open"
// with Show (focus the first), Close anyway (risk: kill their processes, continue) and Cancel.
// It takes the keyboard while it shows (← → Tab move between the buttons, Enter presses, Esc is
// Cancel).
// Owner: S6.
import QtQuick
import qs.components

NotchCard {
    id: root

    // The card holds the keyboard. The Notch hands it over only on a change (onReplyingChanged),
    // so it starts false and turns true once the card is created.
    property bool replying: false
    // The focused button: 0 Show, 1 Close anyway, 2 Cancel.
    property int focusIndex: 0

    // Press a button: 0 Show (Session.showStillOpen), 1 Close anyway, 2 Cancel.
    function _press(index: int): void { throw new Error("not implemented"); }

    // TODO(phase): the text and three Buttons (Close anyway in the risk style), the focus ring.
    // TODO(phase): the key item (← → Tab, Enter, Esc); `replying` on after creation.
}
