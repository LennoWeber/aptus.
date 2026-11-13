pragma Singleton
// Switcher: Alt+Tab logic: MRU order, the 150 ms threshold, commit (surfaces/overview.md §1).
// Owner: S7. The decisions are services/js/switcher.js's; this file feeds it and acts on its
// effects. The MRU order is Hypr's (`focusOrder`, from `activewindowv2`).
import QtQuick
import Quickshell
import qs.core

Singleton {
    id: root

    // TODO(phase): import js/switcher.js; the four state properties are written by _apply only.
    // The state machine (switcher.js state): "idle" | "armed" | "shown".
    property string phase: "idle"
    // The cards (switcher.js items), snapshot of the first Alt+Tab; [] when idle.
    property var items: []
    // The selected card, -1 when idle.
    property int index: -1
    // The monitor the switcher opened on ("" when idle).
    property string monitor: ""

    // Alt+Tab: first press arms the 150 ms threshold, later presses move the selection.
    // TODO(phase): next/previous feed a next/prev event with the snapshot and the focused
    // monitor; the log lines go.
    function next(): void { Log.info("service.switcher", "next: not available yet"); }
    function previous(): void { Log.info("service.switcher", "previous: not available yet"); }
    // Alt released (the release bind; also Enter): focus the selected window and close.
    // TODO(phase): commit feeds a commit event (a no-op while idle: the bind fires on every Alt
    // release); cancel a cancel event.
    function commit(): void { Log.info("service.switcher", "commit: not available yet"); }
    // Esc: close without switching.
    function cancel(): void { Log.info("service.switcher", "cancel: not available yet"); }
    // A card was clicked: select it and commit.
    function pick(index: int): void { throw new Error("not implemented"); }
    // Alt+` (Alt+^): select the next window of the selected card's app.
    function cycleApp(): void { throw new Error("not implemented"); }
    // Q: close the selected window; a middle click: close card `index`'s window. The card leaves
    // once Hyprland reports the window gone.
    function closeSelected(): void { throw new Error("not implemented"); }
    function closeWindow(index: int): void { throw new Error("not implemented"); }
    // What `aptus msg shell state` lists: { phase, index, monitor, badges, items: [address] }.
    function summary(): var { throw new Error("not implemented"); }

    // Feed one switcher.js event through step(): write the new state first, then run its effects
    // (arm, disarm, open, close, focus, closeWindow) in order (an effect may feed an event back
    // synchronously: a close reports "closed"; an open SurfaceManager refuses or queues feeds
    // "refused").
    function _apply(event: var): void {
        // Phase 6: step() checks the state it gets and the event (switcher invariant).
        // TODO(phase): a step that throws is logged (Log.error) and the switcher drops to idle
        // (disarm, close where it is open), so a broken state never sticks.
        throw new Error("not implemented");
    }
    // The snapshot of the first Alt+Tab: switcher.js itemsFor on the focused monitor.
    function _snapshot(): var { throw new Error("not implemented"); }
    // Hypr.windows changed: a "gone" event per item whose window is no longer there.
    function _onWindows(): void { throw new Error("not implemented"); }

    // TODO(phase): the threshold Timer (surfaces.switcher.altThresholdMs, single shot) feeds a
    // threshold event; arm / disarm start and stop it.
    // Phase 5 (P-10): the release bind and the commit work 100/100 with Hypr.focusWindow's focus
    // replay (a focus dispatched while the strip still holds the keyboard is refused); no pause
    // fallback.
    // TODO(phase): Connections: Hypr.windows changes → _onWindows; SurfaceManager's switcher
    // opened / closed (with the monitor) feed opened / closed events.
}
