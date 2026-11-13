pragma Singleton
// Frecency: what was chosen before, for which query (surfaces/spotlight.md §6, §9). Keeps the
// store of ~/.local/state/aptus/frecency.json in memory and writes it frecencyWriteDelayMs after
// the last change (atomic). Store shape and weights: services/js/frecency.js. Owner: S4.
import QtQuick
import Quickshell
import qs.core

Singleton {
    id: root

    // The store (js/frecency.js), read once at startup.
    property var store: ({ v: 1, results: {}, prefixes: {}, hidden: [] })
    property bool loaded: false
    // Bumped on every change (bindings that rank re-evaluate).
    property int revision: 0
    // A write is due (the debounce timer runs).
    property bool _dirty: false
}
