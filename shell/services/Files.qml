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
    // TODO(phase): Run `plocate --version` and stat /var/lib/plocate/plocate.db mtime (sh -c
    //   stat -c %Y) once at startup; younger than plocateStaleDays.
    // plocate exists and its database is younger than plocateStaleDays (else fd only, §10).
    property bool plocateUsable: false

    // A search finished for this sequence number (plocate, and fd when plocate gave too few).
    signal searched(int seq, var files)

    // TODO(phase): WatchedFile on Paths.dataHome + '/recently-used.xbel' (read only);
    //   F.parseXbel → mergeRecent with opened; existence check of the newest 50 via one Run test
    //   -e loop.
    // Re-read recently-used.xbel (on start and when it changes) and drop entries that are gone.
    function refreshRecent(): void { throw new Error("not implemented"); }
    // TODO(phase): searchSeq = seq; stop the running plocate/fd (Run.stop: SIGTERM); query empty
    //   → results [] and return; debounce Timer filesDebounceMs → _run().
    // Search for the query of keystroke `seq` after filesDebounceMs; a newer call stops the older
    // one (SIGTERM through Run.stop); "" only stops.
    function search(query: string, seq: int): void { throw new Error("not implemented"); }
    // TODO(phase): Apps.exec(xdg-open <path>) (APTUS_TEST: the fake xdg-open from Paths.test
    //   bin; missing → Log.warn and nothing runs); _noteOpened.
    // Open a file or folder with its default app (xdg-open via Hyprland exec); remembers it.
    function open(path: string): void { throw new Error("not implemented"); }
    // TODO(phase): Apps.exec(AJ.launchCommand(app, '', [path], …).cmd) (the field codes of its
    //   exec line take the path).
    // Open with a given app (its desktop id; Open with ▸).
    function openWith(path: string, appId: string): void { throw new Error("not implemented"); }
    // TODO(phase): Run gdbus call --session --dest org.freedesktop.FileManager1 --object-path
    //   /org/freedesktop/FileManager1 --method org.freedesktop.FileManager1.ShowItems
    //   "['file://…']" ''; non-zero → open(parent dir).
    // Show in the file manager (org.freedesktop.FileManager1.ShowItems; xdg-open on the parent
    // when no file manager answers).
    function showInFolder(path: string): void { throw new Error("not implemented"); }
    // TODO(phase): Apps.exec(TERMINAL --working-directory=<dir>).
    // Open a terminal in a folder.
    function openTerminal(dir: string): void { throw new Error("not implemented"); }
    // TODO(phase): Run wl-copy --type text/uri-list file://<path>.
    // Copy the file itself (text/uri-list) to the clipboard.
    function copyFile(path: string): void { throw new Error("not implemented"); }
    // TODO(phase): Run gio trash <path>; event 'Moved to the trash'.
    // Move to the trash (gio trash); empty the trash (gio trash --empty).
    function trash(path: string): void { throw new Error("not implemented"); }
    // TODO(phase): Run gio trash --empty; event 'Trash emptied'.
    function emptyTrash(): void { throw new Error("not implemented"); }
    // TODO(phase): xdg-mime query filetype → gio mime <type> → the registered desktop ids,
    //   cached per mime type; done(ids). Spotlight asks when a file row is selected, so the
    //   synchronous menu (Ctrl+Enter, Ctrl+K) finds them in ctx.openWith.
    // The apps that open the file's type (Open with ▸), delivered to `done([desktop id])`.
    function appsFor(path: string, done: var): void { throw new Error("not implemented"); }
    // TODO(phase): text → Run head -c 65536 | first previewTextLines lines; folder → Run find
    //   -maxdepth 1 -mindepth 1 -printf '%f\n' | count + first previewFolderEntries sorted; pdf →
    //   pdftoppm -png -f 1 -l 1 -scale-to 640 into Paths.cache/preview/<hash>.png when pdftoppm
    //   exists; file/image → stat -c '%s %Y' + mime (file --mime-type -b).
    // Preview content for a path of a kind, delivered to `done(content)`: text → { lines };
    // folder → { count, entries }; pdf → { thumb }; file/image → { size, modified, mime }.
    function preview(path: string, kind: string, done: var): void { throw new Error("not implemented"); }
    // TODO(phase): opened = [record] + opened without that path (≤ 50); recent recomputed.
    // Remember a file aptus opened (recent, this session).
    function _noteOpened(path: string): void { throw new Error("not implemented"); }
    // TODO(phase): if plocateUsable: Run plocate args; filter with F.filter(roots, excludes,
    //   showHidden, max filesPlocateLimit); fewer than filesFdFallbackBelow → Run fd over roots
    //   with a filesFdTimeoutMs Timer that stops it; emit searched(seq, records) once per seq with
    //   the merged unique records; drop results when seq != searchSeq.
    // The debounced search starts: plocate, then fd when it gave too few.
    function _run(): void { throw new Error("not implemented"); }
}
