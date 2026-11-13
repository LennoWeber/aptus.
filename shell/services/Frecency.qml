pragma Singleton
// Frecency: what was chosen before, for which query (surfaces/spotlight.md §6, §9). Keeps the
// store of ~/.local/state/aptus/frecency.json in memory and writes it frecencyWriteDelayMs after
// the last change (atomic). Store shape and weights: services/js/frecency.js. Owner: S4.
import QtQuick
import Quickshell
import qs.core
import "js/frecency.js" as FJ

Singleton {
    id: root

    // The store (js/frecency.js), read once at startup.
    property var store: FJ.empty()
    property bool loaded: false
    // Bumped on every change (bindings that rank re-evaluate).
    property int revision: 0
    // A write is due (the debounce timer runs).
    property bool _dirty: false
    readonly property var _w: Tokens.surfaces.spotlight

    // A result was chosen after typing `query` ("" from the empty view).
    function record(id: string, query: string): void {
        FJ.record(store, id, query, Date.now(), _w);
        _changed();
    }
    // The prefix boost (0 … frecencyBoostMax) and the global boost (0 … frecencyGlobalMax).
    function boost(id: string, query: string): real { return FJ.boost(store, id, query, Date.now(), _w); }
    function globalBoost(id: string): real { return FJ.globalBoost(store, id, Date.now(), _w); }
    // The n most recent choices (any provider; ids), and the n most used apps (desktop ids).
    function recent(n: int): var { return FJ.recentIds(store, n, ""); }
    function topApps(n: int): var { return FJ.topIds(store, n, "app:", Date.now(), _w).map(id => id.substring(4)); }
    // The command history (`> cmd`), most recent first.
    function commands(n: int): var { return FJ.recentIds(store, n, "cmd:").map(id => id.substring(4)); }
    // Hide from results (§5.2) and its check.
    function hide(id: string): void {
        FJ.hide(store, id);
        _changed();
    }
    function hidden(id: string): bool { return FJ.isHidden(store, id); }
    // Settings › Spotlight lists hidden results (S9).
    function unhide(id: string): void {
        FJ.unhide(store, id);
        _changed();
    }
    // Write the store now (the debounce fired, or the shell quits).
    function flush(): void {
        if (!_dirty || !loaded) return;
        writeTimer.stop();
        _dirty = false;
        file.setText(JSON.stringify(FJ.prune(store, Date.now(), _w)) + "\n");
    }
    // Mark the store changed and arm the debounced write.
    function _changed(): void {
        revision++;
        _dirty = true;
        writeTimer.restart();
    }
    function _load(text: string): void {
        let obj = null;
        try {
            obj = JSON.parse(text);
        } catch (e) {
            Log.warn("service.frecency", "frecency.json is not JSON; starting empty");
        }
        // choices made before the file was read stay (they are newer)
        const fresh = FJ.normalise(obj, Date.now(), _w);
        for (const id in store.results) for (const t of store.results[id]) FJ.record(fresh, id, "", t, _w);
        store = fresh;
        loaded = true;
        revision++;
    }

    Timer {
        id: writeTimer
        interval: root._w.frecencyWriteDelayMs
        onTriggered: root.flush()
    }
    WatchedFile {
        id: file
        path: Paths.frecencyState
        atomicWrites: true
        onLoaded: if (!root.loaded) root._load(file.text())
        onLoadFailed: if (!root.loaded) { root.loaded = true; root.revision++; }
    }
    Component.onDestruction: flush()
}
