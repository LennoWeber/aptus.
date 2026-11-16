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

    // Esc: cancels an armed countdown (true), else lets the sheet close.
    function back(): bool { throw new Error("not implemented"); }
    // One key, click or the countdown's end through session.js sheetStep; runs its act.
    function _step(event: var): void { throw new Error("not implemented"); }
    // Run an act: close the sheet, then lock / suspend / start the graceful end.
    function _act(act: string): void { throw new Error("not implemented"); }

    // TODO(phase): scrim: true; bulge surfaces.session sheetWidth × sheetHeight; tiles from
    // S.tiles(power.allowSuspend); a row of SessionTile; the line (sheetLine, or armedLine while
    // armed) in ink.meta; Keys → _step; the countdown NumberAnimation over sessionRing.countdown →
    // elapsed; /proc/uptime read on open; keys for the "?" overlay.
}
