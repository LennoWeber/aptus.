pragma Singleton
// What each monitor's overview shows now, for `aptus msg shell state` (the e2e tests): written by
// the Overview while it is loaded, removed when it unloads (an entry exists only then). Nothing in
// the shell reads it.
// Owner: S7.
import QtQuick
import Quickshell

Singleton {
    id: root

    // Monitor name → { open: bool, query, card: int (selected workspace id; 0 new, −1 none),
    // address: string (selected window, "" none), renaming: int (−1 none), cards: [workspace id,
    // 0 for "new"], matches: int, elsewhere: { monitor, count } | null, dragging: string
    // (address, "" none), live: bool (the thumbnails capture live, P-09), ready: bool (open, the
    // edge dropped, the windows made and the thumbnails shown: what a test waits for) }.
    property var monitors: ({})

    // Set or remove (entry null) a monitor's entry. Removing "" (an overview that never
    // published) changes nothing.
    function set(monitor: string, entry: var): void {
        if (monitor === "") {
            if (entry !== null) throw new Error("overview invariant: an OverviewState entry without a monitor");
            return;
        }
        const m = Object.assign({}, monitors);
        if (entry === null) delete m[monitor];
        else m[monitor] = entry;
        monitors = m;
    }
}
