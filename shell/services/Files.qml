pragma Singleton
// Files: recent files and file search (surfaces/spotlight.md §5 Files, §9). Recent: GTK's
// ~/.local/share/recently-used.xbel (read only) plus the files aptus opened this session; search:
// plocate then fd under files.roots, debounced 120 ms, the running search stopped (SIGTERM) by the
// next keystroke. Records: services/js/files.js. Owner: S4.
import QtQuick
import Quickshell
import qs.core

Singleton {
    id: root

    // Recent files (File records, most recent first).
    property var recent: []
    // Files aptus opened this session (File records; merged into recent).
    property var opened: []
    // The newest search's sequence number, its hits (File records), and whether it still runs.
    property int searchSeq: -1
    property var results: []
    property bool searching: false
    // plocate exists and its database is younger than plocateStaleDays (else fd only, §10).
    property bool plocateUsable: false

    // A search finished for this sequence number (plocate, and fd when plocate gave too few).
    signal searched(int seq, var files)
}
