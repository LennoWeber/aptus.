pragma Singleton
// Switcher: Alt+Tab logic: MRU order, the 150 ms threshold, commit (surfaces/overview.md §1).
// Owner: S7. The decisions are services/js/switcher.js's; this file feeds it and acts on its
// effects. The MRU order is Hypr's (`focusOrder`, from `activewindowv2`).
import QtQuick
import Quickshell
import qs.core
import "js/switcher.js" as S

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
    function next(): void { _apply({ kind: "next", items: phase === "idle" ? _snapshot() : items, monitor: Hypr.focusedMonitor }); }
    function previous(): void { _apply({ kind: "prev", items: phase === "idle" ? _snapshot() : items, monitor: Hypr.focusedMonitor }); }
    // Alt released (the release bind; also Enter): focus the selected window and close.
    function commit(): void { _apply({ kind: "commit" }); }
    // Esc: close without switching.
    function cancel(): void { _apply({ kind: "cancel" }); }
    // A card was clicked: select it and commit.
    function pick(index: int): void { _apply({ kind: "pick", index: index }); }
    // Alt+` (Alt+^): select the next window of the selected card's app.
    function cycleApp(): void { _apply({ kind: "cycleApp" }); }
    // Q: close the selected window; a middle click: close card `index`'s window. The card leaves
    // once Hyprland reports the window gone.
    function closeSelected(): void { _apply({ kind: "close" }); }
    function closeWindow(index: int): void { _apply({ kind: "close", index: index }); }
    // What `aptus msg shell state` lists: { phase, index, monitor, badges, items: [address],
    // focused: the MRU's first address (what the shell knows is focused; the tests wait on it) }.
    function summary(): var {
        return { phase: phase, index: index, monitor: monitor, badges: S.spansWorkspaces(items),
                 items: items.map(i => i.address), focused: Hypr.focusOrder[0] || "" };
    }

    // Feed one switcher.js event through step(): write the new state first, then run its effects
    // (arm, disarm, open, close, focus, closeWindow) in order (an effect may feed an event back
    // synchronously: a close reports "closed"; an open SurfaceManager refuses or queues feeds
    // "refused").
    function _apply(event: var): void {
        let r;
        try {
            r = S.step({ phase: phase, items: items, index: index, monitor: monitor }, event);
        } catch (e) {
            // a broken state never sticks: back to idle, closing what is open
            Log.error("service.switcher", event.kind + ": " + e.message);
            const fx = phase === "armed" ? [{ kind: "disarm" }] : phase === "shown" ? [{ kind: "close", monitor: monitor }] : [];
            r = { state: S.idle(), effects: fx };
        }
        phase = r.state.phase;
        items = r.state.items;
        index = r.state.index;
        monitor = r.state.monitor;
        for (const e of r.effects) {
            Log.debug("service.switcher", event.kind + " → " + e.kind);
            if (e.kind === "arm") thresholdTimer.restart();
            else if (e.kind === "disarm") thresholdTimer.stop();
            else if (e.kind === "open") {
                if (!SurfaceManager.open("switcher", {}, monitor)) _apply({ kind: "refused" });
            } else if (e.kind === "close") SurfaceManager.close("switcher", e.monitor);
            else if (e.kind === "focus") Hypr.focusWindow(e.address);
            else if (e.kind === "closeWindow") Hypr.closeWindow(e.address);
        }
    }
    // The snapshot of the first Alt+Tab: switcher.js itemsFor on the focused monitor.
    function _snapshot(): var {
        // anything but "all" is the current monitor (a hand-edited setting never throws here)
        return S.itemsFor(Hypr.windows, Hypr.workspaces, Hypr.focusOrder, Hypr.focusedMonitor,
                          Config.get("switcher.scope") === "all" ? "all" : "monitor");
    }
    // Hypr.windows changed: a "gone" event per item whose window is no longer there.
    function _onWindows(): void {
        if (phase === "idle") return;
        const open = {};
        for (const w of Hypr.windows) open[w.address] = true;
        for (const it of items.slice()) if (!open[it.address]) _apply({ kind: "gone", address: it.address });
    }

    Timer {
        id: thresholdTimer
        interval: Tokens.surfaces.switcher.altThresholdMs
        onTriggered: root._apply({ kind: "threshold" })
    }
    Connections {
        target: Hypr
        function onWindowsChanged(): void { root._onWindows(); }
    }
    Connections {
        target: SurfaceManager
        function onSurfaceOpened(monitor: string, surface: string): void {
            if (surface === "switcher") root._apply({ kind: "opened", monitor: monitor });
        }
        function onSurfaceClosed(monitor: string, surface: string): void {
            if (surface === "switcher") root._apply({ kind: "closed", monitor: monitor });
        }
    }
}
