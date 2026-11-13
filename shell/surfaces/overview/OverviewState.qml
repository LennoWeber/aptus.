pragma Singleton
// What each monitor's overview shows now, for `aptus msg shell state` (the e2e tests): written by
// the Overview while it is loaded, removed when it unloads. Nothing in the shell reads it.
// Owner: S7.
import QtQuick
import Quickshell

Singleton {
    id: root

    // Monitor name → { loaded: true, query, card: int, window: string, renaming: int,
    // cards: [workspace id, 0 for "new"], matches: int, elsewhere: { monitor, count } | null,
    // dragging: string (address, "" none) }.
    property var monitors: ({})
}
