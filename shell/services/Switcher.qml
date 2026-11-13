pragma Singleton
// Switcher: Alt+Tab logic: MRU order, the 150 ms threshold, commit (surfaces/overview.md §1).
// Owner: S7. The decisions are services/js/switcher.js's; this file feeds it and acts on its
// effects.
import QtQuick
import Quickshell
import qs.core

Singleton {
    id: root

    // window addresses, most recent first (from Hyprland `activewindowv2`, switcher.js bumpMru)
    property var mru: []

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
    // Alt released: focus the selected window and close.
    function commit(): void { Log.info("service.switcher", "commit: not available yet"); }
    // Esc / click outside: close without switching.
    function cancel(): void { Log.info("service.switcher", "cancel: not available yet"); }
}
