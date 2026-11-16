pragma Singleton
pragma ComponentBehavior: Bound
// Files: recent files and file search (surfaces/spotlight.md §5 Files, §9). Recent: GTK's
// ~/.local/share/recently-used.xbel (read only) plus the files aptus opened this session; search:
// plocate then fd under files.roots, debounced 120 ms, the running search stopped (SIGTERM) by the
// next keystroke. Records: services/js/files.js. Programs come from Apps._tool (the test bin
// under APTUS_TEST). Owner: S4.
import QtQuick
import Quickshell
import qs.core
import "js/files.js" as FJ
import "js/apps.js" as AJ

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
    // The xbel records (before merging with `opened`).
    property var _xbel: []
    // The query waiting for the debounce, and the runs of the current search.
    property string _query: ""
    property var _runs: []
    // The apps per mime type (Open with ▸), cached.
    property var _openWith: ({})
    readonly property var _w: Tokens.surfaces.spotlight

    // A search finished for this sequence number (plocate, and fd when plocate gave too few).
    signal searched(int seq, var files)

    // Re-read recently-used.xbel (on start and when it changes) and drop entries that are gone.
    function refreshRecent(): void {
        const parsed = FJ.parseXbel(xbelFile.text(), Paths.home).slice(0, 50);
        if (parsed.length === 0) { _xbel = []; _merge(); return; }
        Apps.spawn(["sh", "-c", 'for p in "$@"; do [ -e "$p" ] && printf "%s\\n" "$p"; done', "_"].concat(parsed.map(f => f.path)),
                   out => {
            const there = out.split("\n");
            _xbel = parsed.filter(f => there.indexOf(f.path) >= 0);
            _merge();
        });
    }
    // Search for the query of keystroke `seq` after filesDebounceMs; a newer call stops the older
    // one (SIGTERM through Run.stop); "" only stops.
    function search(query: string, seq: int): void {
        searchSeq = seq;
        _stop();
        _query = query.trim();
        if (_query === "") {
            results = [];
            searching = false;
            debounce.stop();
            return;
        }
        searching = true;
        debounce.restart();
    }
    // Open a file or folder with its default app (xdg-open via Hyprland exec); remembers it.
    function open(path: string): void {
        Apps.exec(AJ.shQuote(Apps._tool("xdg-open")) + " " + AJ.shQuote(path));
        _noteOpened(path);
    }
    // Open with a given app (its desktop id; Open with ▸).
    function openWith(path: string, appId: string): void {
        Apps.launchWith(appId, "", [path], true);
        _noteOpened(path);
    }
    // Show in the file manager (org.freedesktop.FileManager1.ShowItems; xdg-open on the parent
    // when no file manager answers).
    function showInFolder(path: string): void {
        const uri = "file://" + encodeURI(path).replace(/'/g, "%27");
        Apps.spawn([Apps._tool("gdbus"), "call", "--session", "--timeout", "2", "--dest", "org.freedesktop.FileManager1",
                    "--object-path", "/org/freedesktop/FileManager1", "--method", "org.freedesktop.FileManager1.ShowItems",
                    "['" + uri + "']", ""], (out, err, code) => {
            if (code !== 0) open(path.replace(/\/[^\/]*$/, "") || "/");
        });
    }
    // Open a terminal in a folder.
    function openTerminal(dir: string): void {
        Apps.exec(AJ.shQuote(Paths.test ? Apps._tool(AJ.TERMINAL) : AJ.TERMINAL) + " --working-directory=" + AJ.shQuote(dir));
    }
    // Copy the file itself (text/uri-list) to the clipboard.
    function copyFile(path: string): void {
        Apps.spawn(["sh", "-c", 'printf "%s\\n" "$1" | "$2" --type text/uri-list >/dev/null 2>&1', "_",
                    "file://" + encodeURI(path), Apps._tool("wl-copy")], null);
    }
    // Move to the trash (gio trash); empty the trash (gio trash --empty).
    function trash(path: string): void {
        Apps.spawn([Apps._tool("gio"), "trash", "--", path], (out, err, code) => {
            SurfaceManager.post("event", { text: code === 0 ? "Moved to the trash" : "Could not move to the trash", glyph: "delete" });
            if (code === 0) {
                opened = opened.filter(f => f.path !== path);
                refreshRecent();
            }
        });
    }
    function emptyTrash(): void {
        Apps.spawn([Apps._tool("gio"), "trash", "--empty"], (out, err, code) => {
            SurfaceManager.post("event", { text: code === 0 ? "Trash emptied" : "Could not empty the trash", glyph: "delete_sweep" });
        });
    }
    // The apps that open the file's type (Open with ▸), delivered to `done([desktop id])`.
    function appsFor(path: string, done: var): void {
        Apps.spawn([Apps._tool("xdg-mime"), "query", "filetype", path], out => {
            const mime = out.trim();
            if (mime === "") { done([]); return; }
            if (_openWith[mime]) { done(_openWith[mime]); return; }
            Apps.spawn([Apps._tool("gio"), "mime", mime], text => {
                // "Registered applications:" / "Recommended applications:" list desktop files
                const ids = [];
                for (const line of text.split("\n")) {
                    const m = /^\s+(\S+)\.desktop\s*$/.exec(line);
                    if (m && ids.indexOf(m[1]) < 0 && Apps.byId[m[1]]) ids.push(m[1]);
                }
                _openWith[mime] = ids;
                done(ids);
            });
        });
    }
    // Preview content for a path of a kind, delivered to `done(content)`: text → { lines };
    // folder → { count, entries }; pdf → { thumb }; file/image → { size, modified, mime }.
    function preview(path: string, kind: string, done: var): void {
        const w = _w;
        if (kind === "text") {
            Apps.spawn(["sh", "-c", 'head -c 65536 -- "$1" | head -n "$2"', "_", path, String(w.previewTextLines)],
                       out => done({ lines: out.split("\n").slice(0, w.previewTextLines) }));
        } else if (kind === "folder") {
            Apps.spawn(["find", path, "-mindepth", "1", "-maxdepth", "1", "-printf", "%f\\n"], out => {
                const all = out.split("\n").filter(x => x !== "" && x.charAt(0) !== ".").sort((a, b) => a.localeCompare(b));
                done({ count: all.length, entries: all.slice(0, w.previewFolderEntries) });
            });
        } else if (kind === "pdf") {
            const prefix = Paths.cache + "/preview/" + Qt.md5(path);
            Apps.spawn(["sh", "-c", 'command -v pdftoppm >/dev/null || exit 3; mkdir -p "${2%/*}" && '
                        + '{ [ -s "$2.png" ] || pdftoppm -png -singlefile -f 1 -l 1 -scale-to 640 -- "$1" "$2"; }', "_", path, prefix],
                       (out, err, code) => done(code === 0 ? { thumb: prefix + ".png" } : { thumb: "" }));
        } else {
            Apps.spawn(["sh", "-c", 'stat -L -c "%s %Y" -- "$1" && (file --mime-type -b -- "$1" 2>/dev/null || echo)', "_", path], out => {
                const lines = out.split("\n");
                const st = (lines[0] || "").split(" ");
                done({ size: +st[0] || 0, modified: (+st[1] || 0) * 1000, mime: (lines[1] || "").trim() });
            });
        }
    }
    // Remember a file aptus opened (recent, this session).
    function _noteOpened(path: string): void {
        const isDir = recent.some(f => f.path === path && f.isDir);
        opened = [FJ.fileRecord(path, Paths.home, isDir, "aptus", Date.now())].concat(opened.filter(f => f.path !== path)).slice(0, 50);
        _merge();
    }
    function _merge(): void { recent = FJ.mergeRecent(_xbel, opened, 50); }
    // Stop the running plocate/fd of an older search (their answers are dropped by seq anyway).
    function _stop(): void {
        for (const r of _runs) r.stop();
        _runs = [];
        fdTimeout.stop();
    }
    // The debounced search starts: plocate, then fd when it gave too few.
    function _run(): void {
        const seq = searchSeq, q = _query;
        const roots = FJ.expandRoots((Config.get("files.roots") || []).filter(r => String(r).trim() !== "/"), Paths.home);
        if (roots.length === 0) {               // an empty files.roots: no search
            _finish(seq, [], {});
            return;
        }
        const opts = { roots: roots, excludes: Config.get("files.exclude") || [], home: Paths.home,
                       showHidden: Config.get("files.showHidden") === true, max: _w.filesPlocateLimit };
        const fd = found => {
            if (seq !== searchSeq) return;
            if (found.length >= _w.filesFdFallbackBelow) { _finish(seq, found, {}); return; }
            const r = _spawn([Apps._tool("fd")].concat(FJ.fdArgs(q, roots, opts.excludes, opts.showHidden, _w)), (out, err, code) => {
                fdTimeout.stop();
                if (seq !== searchSeq) return;
                const lines = out.split("\n");
                const more = FJ.filter(lines, opts);
                // fd ends a folder with "/" (plocate does not: its folders count as files)
                const dirs = {};
                for (const l of lines) if (l.length > 1 && l.endsWith("/")) dirs[l.replace(/\/+$/, "")] = true;
                _finish(seq, found.concat(more.filter(p => found.indexOf(p) < 0)), dirs);
            });
            fdTimeout.target = r;
            fdTimeout.restart();
        };
        if (!plocateUsable) { fd([]); return; }
        _spawn([Apps._tool("plocate")].concat(FJ.plocateArgs(q, _w.filesPlocateLimit)), (out, err, code) => {
            if (seq !== searchSeq) return;
            fd(code === 0 ? FJ.filter(out.split("\n"), opts) : []);
        });
    }
    // A search Run kept in _runs until it finishes (stopped by the next keystroke).
    function _spawn(command: var, done: var): var {
        const r = runner.createObject(root, { command: command });
        _runs = _runs.concat([r]);
        r.finished.connect((out, err, code) => {
            _runs = _runs.filter(x => x !== r);
            r.destroy();
            done(out, err, code);
        });
        r.start();
        return r;
    }
    function _finish(seq: int, paths: var, dirs: var): void {
        if (seq !== searchSeq) return;
        searching = false;
        // `dirs`: the hits known to be folders (fd's trailing "/"); the rest count as files
        results = paths.map(p => FJ.fileRecord(p, Paths.home, dirs[p] === true, "search", 0));
        searched(seq, results);
    }

    Component {
        id: runner
        Run {}
    }
    Timer {
        id: debounce
        interval: root._w.filesDebounceMs
        onTriggered: root._run()
    }
    Timer {
        id: fdTimeout
        property var target: null
        interval: root._w.filesFdTimeoutMs
        onTriggered: if (target) target.stop()
    }
    WatchedFile {
        id: xbelFile
        path: Paths.dataHome + "/recently-used.xbel"
        debounce: 200
        onLoaded: root.refreshRecent()
        onLoadFailed: { root._xbel = []; root._merge(); }
    }
    Component.onCompleted: {
        // plocate and a database younger than plocateStaleDays (07 §13: under test the fake's)
        Apps.spawn(["sh", "-c", 'command -v "$1" >/dev/null || exit 3; db=/var/lib/plocate/plocate.db; [ -r "$db" ] || exit 4; '
                    + 'echo $(( $(date +%s) - $(stat -c %Y "$db") ))', "_", Apps._tool("plocate")], (out, err, code) => {
            plocateUsable = code === 0 && +out.trim() < root._w.plocateStaleDays * 86400;
            if (code === 0 && !plocateUsable) Log.info("service.files", "plocate database older than " + root._w.plocateStaleDays + " days: fd only");
        });
    }
}
