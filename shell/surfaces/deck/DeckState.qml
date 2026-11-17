pragma Singleton
// What each monitor's Deck shows now, for `aptus msg shell state` (the e2e tests): written by the
// Deck while it is loaded, removed when it unloads (an entry exists only then). Nothing in the
// shell reads it.
// Owner: S5.
import QtQuick
import Quickshell

Singleton {
    id: root

    // Monitor name → { open: bool, view: "main" | page id, ready: bool (open, grown and the
    // content shown: what a test waits for), height: the body's height now, targetHeight,
    // focus: { row, item } (main view) | page row id, keyboard: bool (the ring shows),
    // pulse: { row, item } (both "" none), tiles: [{ id, on, stateText, disabled }], sliders: [{ id, value,
    // text, enabled }], media: int (players), power: string (the power row's text),
    // page: the page's own summary ({} on the main view: WifiPage expanded row and attempt,
    // BluetoothPage pairing, …) }.
    property var monitors: ({})

    // Set or remove (entry null) a monitor's entry; removing "" (a Deck that never published)
    // changes nothing.
    function set(monitor: string, entry: var): void {
        if (monitor === "") return;
        const m = Object.assign({}, monitors);
        if (entry === null || entry === undefined) {
            if (!Object.prototype.hasOwnProperty.call(m, monitor)) return;
            delete m[monitor];
        } else {
            m[monitor] = entry;
        }
        monitors = m;
    }
}
