// The session sheet (surfaces/session.md §4, Super+X): Lock, Log out, Restart, Shut down (and
// Suspend when power.allowSuspend) as tiles with keycaps, "Up 3 h 12 min · 7 windows open"
// below; 560 × 176 with the scrim behind (M-27). Lock and Suspend act at once; a risk tile starts
// a 3 s countdown ring, the same key or Enter acts now, Esc or any other key cancels.
// Owner: S6. The keys and the countdown are services/js/session.js's (sheet).
import QtQuick
import qs.components

NotchMode {
    id: root

    // The tiles (session.js tiles for power.allowSuspend).
    property var tiles: []
    // The sheet's state (session.js sheet state): { selected, armed }.
    property var sheet: ({ selected: 0, armed: "" })
    // The countdown's progress 0 → 1 while a risk tile is armed.
    property real countdown: 0
    // "Up 3 h 12 min" (from /proc/uptime, read when the sheet opens).
    property string uptime: ""

    // Esc (SurfaceManager's ladder, the only way Esc reaches the sheet): the "Escape" input
    // through _step; true while it cancelled a countdown, false to let the sheet close.
    function back(): bool { throw new Error("not implemented"); }
    // One input through session.js sheetStep; runs its act (Esc's "close" is back()'s answer).
    // TODO(phase): a throwing step is logged and disarms (a broken countdown never acts).
    function _step(input: var): void { throw new Error("not implemented"); }
    // Run a tile's action: close the sheet, then Session.lock / suspend / the graceful end.
    function _run(action: string): void { throw new Error("not implemented"); }

    // TODO(phase): scrim, the bulge size, the tiles, the line and the keys (Keys → _step).
    // TODO(phase): the countdown animation (catalogue sessionRing.countdown → "elapsed").
}
