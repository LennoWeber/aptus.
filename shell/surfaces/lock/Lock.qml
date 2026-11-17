// The session lock and the unlock veil (surfaces/session.md §1, M-25), and the idle dim overlay of
// §2 on the external monitors.
// Owner: S6. Draws from Session.lockState and reports back through Session.lockEvent(), one event
// for all monitors each: the freeze windows exist while capturing, the WlSessionLock (never
// destroyed: a destroyed lock stays locked for good and Quickshell refuses a second one) is
// locked from locking through unlocking, the veils exist in unlocking and veil. Nothing here
// unlocks: only Session's phase does.
import QtQuick
import Quickshell

Scope {
    id: root

    // monitor name → the url of its frozen desktop (an ItemGrabResult's url; in memory only),
    // dropped once every lock surface finished its crossfade or the phase is unlocked again.
    property var images: ({})
    // monitor name → the ItemGrabResult behind `images` (kept alive while its url is in use).
    property var _grabs: ({})
    // The monitors that reported, per report kind, until all current screens have:
    // { captured: [name], contentGone: [name], veilReady: [name], veilDone: [name], settled: [name] }
    property var _reported: ({})

    // A freeze window grabbed its output: keep the result; "captured" once all have.
    function _grabbed(monitor: string, result: var): void { throw new Error("not implemented"); }
    // A per-monitor report (contentGone, veilReady, veilDone, and "settled": the lock surface
    // finished its intro crossfade); reports the event to Session once every current screen has.
    // TODO(phase): a kind unknown or foreign to the phase is logged and dropped; a monitor that
    // goes counts as reported (a gone screen never holds the unlock or the capture back).
    function _report(kind: string, monitor: string): void { throw new Error("not implemented"); }
    // Drop the frozen images.
    function _freeImages(): void { throw new Error("not implemented"); }
    // The names of the current screens.
    function _screenNames(): var { throw new Error("not implemented"); }

    // TODO(phase): freeze windows (Variants) while capturing; the WlSessionLock (locked =
    // S.holdsLock), its LockSurface per screen; secure / locked changes → Session.lockEvent.
    // TODO(phase): veils (Variants) in unlocking and veil; dim overlays while Idle.dimmed on the
    // monitors other than Session.internalMonitor(); free the images on unlocked.
}
