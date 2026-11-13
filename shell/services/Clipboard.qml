pragma Singleton
// Clipboard: history, pins and paste-back (surfaces/spotlight.md §5 Clipboard, §9). The history
// is cliphist's database in ~/.local/state/aptus/clipboard.db, filled by aptus-clipd
// (wl-paste --watch aptus-clip-store); this service reads it on demand and when
// <runtime>/clip.changed is touched, and copies, pastes, pins and deletes. Paste-back lives here
// (not in Spotlight): Spotlight is gone by the time the previous window has focus again.
// Records: services/js/clip.js. Owner: S4.
import QtQuick
import Quickshell
import qs.core

Singleton {
    id: root

    // cliphist is installed (else the clipboard scope shows an empty state).
    property bool available: false
    // The history (Clip entries, pinned first, then newest first) and the pinned ids.
    property var entries: []
    property var pins: []
    // The history was read at least once since the shell started.
    property bool loaded: false
    // A paste-back is waiting for its window to regain focus (≤ pasteFocusWaitMs).
    property bool pasting: false
}
