pragma Singleton
// Frecency: what was chosen before, for which query (surfaces/spotlight.md §6, §9). Keeps the
// store of ~/.local/state/aptus/frecency.json in memory and writes it frecencyWriteDelayMs after
// the last change (atomic). Store shape and weights: services/js/frecency.js. Owner: S4.
import QtQuick
import Quickshell
import qs.core

Singleton {
    id: root

    // TODO(phase): loaded from Paths.frecencyState once (WatchedFile, blockLoading false):
    //   FJ.normalise(JSON.parse(text), now, Tokens.surfaces.spotlight); junk → empty and a
    //   Log.warn.
    // The store (js/frecency.js), read once at startup.
    property var store: ({ v: 1, results: {}, prefixes: {}, hidden: [] })
    property bool loaded: false
    // Bumped on every change (bindings that rank re-evaluate).
    property int revision: 0
    // A write is due (the debounce timer runs).
    property bool _dirty: false

    // TODO(phase): FJ.record(store, id, query, Date.now(), w); _changed().
    // A result was chosen after typing `query` ("" from the empty view).
    function record(id: string, query: string): void { throw new Error("not implemented"); }
    // TODO(phase): FJ.boost(store, id, query, Date.now(), w).
    // The prefix boost (0 … frecencyBoostMax) and the global boost (0 … frecencyGlobalMax).
    function boost(id: string, query: string): real { throw new Error("not implemented"); }
    // TODO(phase): FJ.globalBoost(store, id, Date.now(), w).
    function globalBoost(id: string): real { throw new Error("not implemented"); }
    // TODO(phase): FJ.recentIds(store, n, '').
    // The n most recent choices (any provider; ids), and the n most used apps (desktop ids).
    function recent(n: int): var { throw new Error("not implemented"); }
    // TODO(phase): FJ.topIds(store, n, 'app:') without the prefix.
    function topApps(n: int): var { throw new Error("not implemented"); }
    // TODO(phase): FJ.recentIds(store, n, 'cmd:') without the prefix.
    // The command history (`> cmd`), most recent first.
    function commands(n: int): var { throw new Error("not implemented"); }
    // TODO(phase): FJ.hide; _changed().
    // Hide from results (§5.2) and its check.
    function hide(id: string): void { throw new Error("not implemented"); }
    // TODO(phase): FJ.isHidden(store, id).
    function hidden(id: string): bool { throw new Error("not implemented"); }
    // TODO(phase): FJ.unhide; _changed() (Settings › Spotlight lists hidden results, S9).
    function unhide(id: string): void { throw new Error("not implemented"); }
    // TODO(phase): atomic write through WatchedFile.setText (atomicWrites true) of
    //   JSON.stringify(FJ.prune(store)); _dirty = false; also on Quickshell aboutToQuit?
    //   (Singleton Component.onDestruction).
    // Write the store now (the debounce fired, or the shell quits).
    function flush(): void { throw new Error("not implemented"); }
    // TODO(phase): revision++; _dirty = true; restart the frecencyWriteDelayMs Timer → flush().
    // Mark the store changed and arm the debounced write.
    function _changed(): void { throw new Error("not implemented"); }
}
