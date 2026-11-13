pragma Singleton
// Switcher: Alt+Tab logic: MRU order, the 150 ms threshold, commit (surfaces/overview.md §1).
// Owner: S7. The decisions are services/js/switcher.js's; this file feeds it and acts on its
// effects. The MRU order is Hypr's (`focusOrder`, from `activewindowv2`).
import QtQuick
import Quickshell
import qs.core

Singleton {
    id: root

    // The state machine (switcher.js state): "idle" | "armed" | "shown".
    property string phase: "idle"
    // The cards (switcher.js items), snapshot of the first Alt+Tab; [] when idle.
    property var items: []
    // The selected card, -1 when idle.
    property int index: -1
    // The monitor the switcher opened on ("" when idle).
    property string monitor: ""

    // Alt+Tab: first press arms the 150 ms threshold, later presses move the selection.
    function next(): void { Log.info("service.switcher", "next: not available yet"); }
    function previous(): void { Log.info("service.switcher", "previous: not available yet"); }
    // Alt released (the release bind; also Enter): focus the selected window and close.
    function commit(): void { Log.info("service.switcher", "commit: not available yet"); }
    // Esc: close without switching.
    function cancel(): void { Log.info("service.switcher", "cancel: not available yet"); }
    // A card was clicked: select it and commit.
    function pick(index: int): void { throw new Error("not implemented"); }
    // Alt+` (Alt+^): select the next window of the selected card's app.
    function cycleApp(): void { throw new Error("not implemented"); }
    // Q (or a middle click on card `index`, −1 = the selected one): close that window; its card
    // leaves once Hyprland reports it gone.
    function closeWindow(index: int): void { throw new Error("not implemented"); }
    // What `aptus msg shell state` lists: { phase, index, monitor, items: [address] }.
    function summary(): var { throw new Error("not implemented"); }

    // Feed one switcher.js event through step() and run its effects (arm, disarm, open, close,
    // focus) in order.
    function _apply(event: var): void { throw new Error("not implemented"); }
    // The snapshot of the first Alt+Tab: switcher.js itemsFor on the focused monitor.
    function _snapshot(): var { throw new Error("not implemented"); }
    // Hypr.windows changed: a "gone" event per item whose window is no longer there.
    function _onWindows(): void { throw new Error("not implemented"); }
}
