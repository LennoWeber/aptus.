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

    // A freeze window grabbed its output: keep the result, report "captured".
    function _grabbed(monitor: string, result: var): void { throw new Error("not implemented"); }
    // A lock surface finished the unlock fade; a veil swapped its first frame; a veil faded out.
    // Each reports to Session once every current screen has.
    function _surfaceGone(monitor: string): void { throw new Error("not implemented"); }
    function _veilReady(monitor: string): void { throw new Error("not implemented"); }
    function _veilFaded(monitor: string): void { throw new Error("not implemented"); }
    // Drop the frozen images (Session's freeImages, and every return to unlocked).
    function _freeImages(): void { throw new Error("not implemented"); }
    // The names of the current screens.
    function _screenNames(): var { throw new Error("not implemented"); }

    // TODO(phase): children: Variants of FreezeWindow while Session.lockPhase is "capturing";
    // WlSessionLock (locked: S.holdsLock(phase); surface: WlSessionLockSurface with LockSurface,
    // primary = SurfaceManager.activeMonitor; secure/locked changes → Session.lockEvent);
    // Variants of Veil in unlocking/veil; Variants of DimOverlay while Idle.dimmed on monitors
    // other than Session.internalMonitor(); a LazyLoader of KeepAwake while Idle.keepAwake;
    // Connections to Session for freeImages.
}
