// The session lock and the unlock veil (surfaces/session.md §1, M-25), and the idle windows of §2
// (the external monitors' dim overlay, the Keep awake surface).
// Owner: S6. Draws from Session.lockPhase and reports back through Session.lockEvent(): the
// freeze windows exist while capturing, the WlSessionLock is locked from locking through
// unlocking, the veils exist in unlocking and veil. Nothing here unlocks: only Session's phase does.
import QtQuick
import Quickshell

Scope {
    id: root

    // monitor name → the url of its frozen desktop (an ItemGrabResult's url; in memory only), until
    // Session's freeImages.
    property var images: ({})
    // monitor name → the ItemGrabResult behind `images` (kept alive while its url is in use).
    property var _grabs: ({})
    // The monitors whose veil window swapped its first frame (unlocking).
    property var _veilsReady: []
    // The monitors whose lock surface finished the unlock fade (unlocking).
    property var _contentGone: []
    // The monitors whose veil finished its fade (veil).
    property var _veilsDone: []
}
