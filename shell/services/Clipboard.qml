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

    // TODO(phase): Run `cliphist version` once at startup (code 0); under APTUS_TEST only from
    //   Paths.test bin dir or PATH inside the nested session (cliphist is safe: it only touches
    //   the -db-path database).
    // cliphist is installed (else the clipboard scope shows an empty state).
    property bool available: false
    // The history (Clip entries, pinned first, then newest first) and the pinned ids.
    property var entries: []
    property var pins: []
    // The history was read at least once since the shell started.
    property bool loaded: false
    // A paste-back is waiting for its window to regain focus (≤ pasteFocusWaitMs).
    property bool pasting: false

    // TODO(phase): Run cliphist -config-path <state>/cliphist.none -db-path Paths.clipboardDb
    //   list (every cliphist call carries both, see store.py); entries = C.parseList(stdout, pins)
    //   after reading the pins file (WatchedFile Paths.clipPins); WatchedFile on Paths.clipChanged
    //   → refresh while a Spotlight shows the clipboard (else mark stale and refresh on the next
    //   open).
    // Read the history again (Spotlight's clipboard scope opens; clip.changed was touched).
    function refresh(): void { throw new Error("not implemented"); }
    // TODO(phase): Run cliphist decode <id> (stdin = the list line is not needed in 0.7: decode
    //   takes the id) → done(stdout).
    // The full text of an entry (cliphist decode), delivered to `done(text)`; "" on failure.
    function decode(id: string, done: var): void { throw new Error("not implemented"); }
    // TODO(phase): cached path Paths.clipCache/<id>.<format>; missing → Run sh -c 'cliphist -db-
    //   path … decode "$1" > "$2"' with mkdir -p (0700) → done(path) | done('').
    // The thumbnail file of an image entry (decoded into ~/.cache/aptus/clip/<id>.<format> on first
    // use), delivered to `done(path)`; "" on failure.
    function thumbnail(id: string, done: var): void { throw new Error("not implemented"); }
    // TODO(phase): Run sh -c 'cliphist -db-path "$1" decode "$2" | wl-copy' (wl-copy forks and
    //   serves the selection).
    // Put an entry back on the clipboard (cliphist decode | wl-copy).
    function copy(id: string): void { throw new Error("not implemented"); }
    // TODO(phase): Run wl-copy -- text (argument, no shell).
    // Put a text on the clipboard (wl-copy; calculator results, paths, colours).
    function copyText(text: string): void { throw new Error("not implemented"); }
    // TODO(phase): copy(id), then _whenFocused(window, send keys); window gone (not in
    //   Hypr.windows) → event 'Copied'.
    // Copy, then paste into `window` once it has focus again (≤ pasteFocusWaitMs): Ctrl+V, or
    // Ctrl+Shift+V for clipboard.terminalClasses; when the window is gone: copy only and the
    // "Copied" event (§10).
    function paste(id: string, window: string): void { throw new Error("not implemented"); }
    // TODO(phase): copyText(text), then like paste.
    function pasteText(text: string, window: string): void { throw new Error("not implemented"); }
    // TODO(phase): _whenFocused(window, wtype -- text); window gone → copyText + event 'Copied'.
    // Type a text into `window` once it has focus again (emoji, §5: wtype).
    function typeText(text: string, window: string): void { throw new Error("not implemented"); }
    // TODO(phase): Run aptus-clip-store pin <id> → re-read pins, refresh.
    // Pin / unpin an entry (through `aptus-clip-store pin|unpin <id>`, the pins file's one writer;
    // the shell re-reads clip-pins.json when it answers).
    function pin(id: string): void { throw new Error("not implemented"); }
    // TODO(phase): Run aptus-clip-store unpin <id> → re-read pins, refresh.
    function unpin(id: string): void { throw new Error("not implemented"); }
    // TODO(phase): Run sh -c 'printf "%s\t\n" "$2" | cliphist … delete' (0.7 deletes the entry
    //   whose id starts the stdin line: checked in phase 5); refresh; unpin when pinned.
    // Delete one entry; delete every entry that is not pinned (Delete all…, risk).
    function remove(id: string): void { throw new Error("not implemented"); }
    // TODO(phase): delete every entry not pinned (one sh -c loop over the list lines through
    //   cliphist delete), refresh.
    function clear(): void { throw new Error("not implemented"); }
    // TODO(phase): pasting = true; Timer polling Hypr.activeWindow.address every 15 ms up to
    //   pasteFocusWaitMs; when it equals window → then(); timeout → copy stays, event 'Copied';
    //   keys: wtype -M ctrl [-M shift] -k v -m … for terminalClasses (case-insensitive class
    //   match).
    // Wait for `window` to have focus, then send the keys (wtype) or the text.
    function _whenFocused(window: string, then: var): void { throw new Error("not implemented"); }
}
