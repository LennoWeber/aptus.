pragma Singleton
// Clipboard: history, pins and paste-back (surfaces/spotlight.md §5 Clipboard, §9). The history
// is cliphist's database in ~/.local/state/aptus/clipboard.db, filled by aptus-clipd
// (wl-paste --watch aptus-clip-store); this service reads it on demand and when
// <runtime>/clip.changed is touched, and copies, pastes, pins and deletes. Paste-back lives here
// (not in Spotlight): Spotlight is gone by the time the previous window has focus again.
// Records: services/js/clip.js. Owner: S4.
//
// Every cliphist call names the aptus database and a config path that never exists (02 §9: never
// the history of another session), runs under umask 077 (a new database is 0600), and takes
// its programs from Apps._tool (the test bin under APTUS_TEST).
import QtQuick
import Quickshell
import qs.core
import "js/clip.js" as CJ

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
    // Spotlight shows clipboard rows: a change is read at once (else on the next refresh).
    property bool watching: false
    // The history changed since it was last read.
    property bool stale: true
    // A refresh runs; another one was asked meanwhile.
    property bool _listing: false
    property bool _again: false
    // The focus wait of a paste-back: its window, what follows, when it started.
    property string _waitWindow: ""
    property var _waitThen: null
    property real _waitStart: 0
    // Polls in a row that found no monitor holding the keyboard (the layer drops it on its next
    // commit, and only then does Hyprland give it back to the window).
    property int _freePolls: 0

    // Read the history again (Spotlight's clipboard scope opens; clip.changed was touched).
    function refresh(): void {
        if (_listing) { _again = true; return; }
        _listing = true;
        pins = CJ.parsePins(pinsFile.text());
        Apps.spawn(_cliphist(["list"]), (out, err, code) => {
            _listing = false;
            if (code === 0) {
                entries = CJ.parseList(out, pins);
                stale = false;
            } else if (code > 0) {
                Log.info("service.clipboard", "cliphist list failed: " + err.trim());
            }
            loaded = true;
            if (_again) { _again = false; refresh(); }
        });
    }
    // The text of an entry (cliphist decode), its first `maxBytes` bytes, delivered to
    // `done(text)`; "" on failure.
    function decode(id: string, maxBytes: int, done: var): void {
        Apps.spawn(["sh", "-c", 'umask 077; "$1" -config-path "$2" -db-path "$3" decode "$4" | head -c "$5"',
                    "_", Apps._tool("cliphist"), _configNone(), Paths.clipboardDb, id, String(maxBytes)],
                   (out, err, code) => done(code === 0 ? out : ""));
    }
    // The thumbnail file of an image entry (decoded into ~/.cache/aptus/clip/<id>.<format> on first
    // use), delivered to `done(path)`; "" on failure.
    function thumbnail(id: string, done: var): void {
        const e = entries.find(x => x.id === id);
        // named by id and size: cliphist ids start again at 1 with a new database
        const size = e ? String(e.size).replace(/[^0-9A-Za-z]/g, "") : "";
        const path = Paths.clipCache + "/" + id + "-" + size + "." + (e && /^[a-z0-9]+$/.test(e.format) ? e.format : "png");
        Apps.spawn(["sh", "-c", 'umask 077; mkdir -p "$1" || exit 1; [ -s "$2" ] && exit 0; '
                    + '"$3" -config-path "$4" -db-path "$5" decode "$6" > "$2.part" && mv -f "$2.part" "$2"',
                    "_", Paths.clipCache, path, Apps._tool("cliphist"), _configNone(), Paths.clipboardDb, id],
                   (out, err, code) => done(code === 0 ? path : ""));
    }
    // Put an entry back on the clipboard (cliphist decode | wl-copy); `then()` after the copy.
    function copy(id: string, then: var): void {
        // wl-copy forks to serve the selection: its output must not keep our pipe open
        Apps.spawn(["sh", "-c", 'umask 077; "$1" -config-path "$2" -db-path "$3" decode "$4" | "$5" >/dev/null 2>&1',
                    "_", Apps._tool("cliphist"), _configNone(), Paths.clipboardDb, id, Apps._tool("wl-copy")],
                   (out, err, code) => { if (then) then(code === 0); });
    }
    // Put a text on the clipboard (wl-copy; calculator results, paths, colours).
    function copyText(text: string, then: var): void {
        Apps.spawn(["sh", "-c", 'printf %s "$1" | "$2" >/dev/null 2>&1', "_", text, Apps._tool("wl-copy")],
                   (out, err, code) => { if (then) then(code === 0); });
    }
    // Copy, then paste into `window` once it has focus again (≤ pasteFocusWaitMs): Ctrl+V, or
    // Ctrl+Shift+V for clipboard.terminalClasses; when the window is gone: copy only and the
    // "Copied" event (§10).
    function paste(id: string, window: string): void { copy(id, ok => { if (ok) _pasteInto(window); }); }
    function pasteText(text: string, window: string): void { copyText(text, ok => { if (ok) _pasteInto(window); }); }
    // Type a text into `window` once it has focus again (emoji, §5: wtype).
    function typeText(text: string, window: string): void {
        if (!_alive(window)) {
            copyText(text, null);
            _copied();
            return;
        }
        _whenFocused(window, () => Apps.spawn([Apps._tool("wtype"), "--", text], null));
    }
    // Pin / unpin an entry (through `aptus-clip-store pin|unpin <id>`, the pins file's one writer;
    // the shell re-reads clip-pins.json when it answers).
    function pin(id: string): void { _pins("pin", id); }
    function unpin(id: string): void { _pins("unpin", id); }
    // Delete one entry; delete every entry that is not pinned (Delete all…, risk).
    function remove(id: string): void {
        if (pins.indexOf(id) >= 0) _pins("unpin", id);
        _forget(id);
        Apps.spawn(["sh", "-c", 'umask 077; printf "%s\\t\\n" "$4" | "$1" -config-path "$2" -db-path "$3" delete',
                    "_", Apps._tool("cliphist"), _configNone(), Paths.clipboardDb, id], () => refresh());
    }
    function clear(): void {
        Apps.spawn(["sh", "-c", 'umask 077; "$1" -config-path "$2" -db-path "$3" list '
                    + '| awk -F "\\t" -v pins=" $4 " \'index(pins, " " $1 " ") == 0\' '
                    + '| "$1" -config-path "$2" -db-path "$3" delete',
                    "_", Apps._tool("cliphist"), _configNone(), Paths.clipboardDb, pins.join(" ")], () => refresh());
        _forget("");
    }
    // Delete the decoded images of an entry ("" = of every entry that is not pinned).
    function _forget(id: string): void {
        Apps.spawn(["sh", "-c", 'cd "$1" 2>/dev/null || exit 0; for f in *; do [ -e "$f" ] || continue; i=${f%%[.-]*}; '
                    + 'if [ -n "$2" ]; then [ "$i" = "$2" ] && rm -f -- "$f"; else case " $3 " in *" $i "*) ;; *) rm -f -- "$f" ;; esac; fi; done',
                    "_", Paths.clipCache, id, pins.join(" ")], null);
    }
    // cliphist's argv for args (the aptus database, never a user config).
    function _cliphist(args: var): var {
        return ["sh", "-c", 'umask 077; exec "$@"', "_", Apps._tool("cliphist"), "-config-path", _configNone(),
                "-db-path", Paths.clipboardDb].concat(args);
    }
    function _configNone(): string { return Paths.state + "/cliphist.none"; }
    function _pins(verb: string, id: string): void {
        Apps.spawn([Paths.bin + "/aptus-clip-store", verb, id], (out, err, code) => {
            if (code !== 0) Log.warn("service.clipboard", "aptus-clip-store " + verb + " failed: " + err.trim());
            pinsFile.reload();
            refresh();
        });
    }
    function _alive(window: string): bool { return window !== "" && Hypr.windows.some(w => w.address === window); }
    function _copied(): void { SurfaceManager.post("event", { text: "Copied", glyph: "content_copy" }); }
    function _pasteInto(window: string): void {
        if (!_alive(window)) { _copied(); return; }
        _whenFocused(window, () => {
            const w = Hypr.windows.find(x => x.address === window);
            const cls = String(w ? w["class"] : "").toLowerCase();
            const terms = (Config.get("clipboard.terminalClasses") || []).map(c => String(c).toLowerCase());
            const keys = terms.indexOf(cls) >= 0 ? ["-M", "ctrl", "-M", "shift", "-k", "v", "-m", "shift", "-m", "ctrl"]
                                                 : ["-M", "ctrl", "-k", "v", "-m", "ctrl"];
            Apps.spawn([Apps._tool("wtype")].concat(keys), null);
        });
    }
    // Wait for `window` to have focus, then run `then()`; timeout: the copy stays and "Copied".
    // Not at once: Hyprland's active window stays the app while a shell layer holds the keyboard,
    // so it also waits until no monitor has held the keyboard for two polls (a commit of the layer).
    function _whenFocused(window: string, then: var): void {
        pasting = true;
        _waitWindow = window;
        _waitThen = then;
        _waitStart = Date.now();
        _freePolls = 0;
        focusPoll.restart();
    }
    function _poll(): void {
        if (!pasting) return;
        const active = Hypr.activeWindow ? Hypr.activeWindow.address : "";
        const ms = SurfaceManager.monitors;
        _freePolls = Object.keys(ms).some(n => ms[n] && ms[n].keyboard) ? 0 : _freePolls + 1;
        if (active === _waitWindow && _freePolls >= 2) {
            focusPoll.stop();
            pasting = false;
            const then = _waitThen;
            _waitThen = null;
            then();
        } else if (Date.now() - _waitStart > Tokens.surfaces.spotlight.pasteFocusWaitMs) {
            focusPoll.stop();
            pasting = false;
            _waitThen = null;
            _copied();
        }
    }

    Timer {
        id: focusPoll
        interval: 15
        repeat: true
        onTriggered: root._poll()
    }
    WatchedFile {
        id: pinsFile
        path: Paths.clipPins
        blockLoading: true
    }
    WatchedFile {
        id: changed
        path: Paths.clipChanged
        debounce: 50
        onLoaded: {
            root.stale = true;
            if (root.watching) root.refresh();
        }
    }
    Component.onCompleted: Apps.spawn(_cliphist(["version"]), (out, err, code) => { available = code === 0; })
}
