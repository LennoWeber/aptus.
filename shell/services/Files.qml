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

    // Re-read recently-used.xbel (on start and when it changes) and drop entries that are gone.
    function refreshRecent(): void { throw new Error("not implemented"); }
    // Search for the query of keystroke `seq` after filesDebounceMs; a newer call stops the older
    // one (SIGTERM through Run.stop); "" only stops.
    function search(query: string, seq: int): void { throw new Error("not implemented"); }
    // Open a file or folder with its default app (xdg-open via Hyprland exec); remembers it.
    function open(path: string): void { throw new Error("not implemented"); }
    // Open with a given app (its desktop id; Open with ▸).
    function openWith(path: string, appId: string): void { throw new Error("not implemented"); }
    // Show in the file manager (org.freedesktop.FileManager1.ShowItems; xdg-open on the parent
    // when no file manager answers).
    function showInFolder(path: string): void { throw new Error("not implemented"); }
    // Open a terminal in a folder.
    function openTerminal(dir: string): void { throw new Error("not implemented"); }
    // Copy the file itself (text/uri-list) to the clipboard.
    function copyFile(path: string): void { throw new Error("not implemented"); }
    // Move to the trash (gio trash); empty the trash (gio trash --empty).
    function trash(path: string): void { throw new Error("not implemented"); }
    function emptyTrash(): void { throw new Error("not implemented"); }
    // The apps that open the file's type (Open with ▸), delivered to `done([desktop id])`.
    function appsFor(path: string, done: var): void { throw new Error("not implemented"); }
    // Preview content for a path of a kind, delivered to `done(content)`: text → { lines };
    // folder → { count, entries }; pdf → { thumb }; file/image → { size, modified, mime }.
    function preview(path: string, kind: string, done: var): void { throw new Error("not implemented"); }
    // Remember a file aptus opened (recent, this session).
    function _noteOpened(path: string): void { throw new Error("not implemented"); }
    // The debounced search starts: plocate, then fd when it gave too few.
    function _run(): void { throw new Error("not implemented"); }
}
