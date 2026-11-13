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

    // Read the history again (Spotlight's clipboard scope opens; clip.changed was touched).
    function refresh(): void { throw new Error("not implemented"); }
    // The full text of an entry (cliphist decode), delivered to `done(text)`; "" on failure.
    function decode(id: string, done: var): void { throw new Error("not implemented"); }
    // The thumbnail file of an image entry (decoded into ~/.cache/aptus/clip/<id>.<format> on first
    // use), delivered to `done(path)`; "" on failure.
    function thumbnail(id: string, done: var): void { throw new Error("not implemented"); }
    // Put an entry back on the clipboard (cliphist decode | wl-copy).
    function copy(id: string): void { throw new Error("not implemented"); }
    // Put a text on the clipboard (wl-copy; calculator results, paths, colours).
    function copyText(text: string): void { throw new Error("not implemented"); }
    // Copy, then paste into `window` once it has focus again (≤ pasteFocusWaitMs): Ctrl+V, or
    // Ctrl+Shift+V for clipboard.terminalClasses; when the window is gone: copy only and the
    // "Copied" event (§10).
    function paste(id: string, window: string): void { throw new Error("not implemented"); }
    function pasteText(text: string, window: string): void { throw new Error("not implemented"); }
    // Type a text into `window` once it has focus again (emoji, §5: wtype).
    function typeText(text: string, window: string): void { throw new Error("not implemented"); }
    // Pin / unpin an entry (through `aptus-clip-store pin|unpin <id>`, the pins file's one writer;
    // the shell re-reads clip-pins.json when it answers).
    function pin(id: string): void { throw new Error("not implemented"); }
    function unpin(id: string): void { throw new Error("not implemented"); }
    // Delete one entry; delete every entry that is not pinned (Delete all…, risk).
    function remove(id: string): void { throw new Error("not implemented"); }
    function clear(): void { throw new Error("not implemented"); }
    // Wait for `window` to have focus, then send the keys (wtype) or the text.
    function _whenFocused(window: string, then: var): void { throw new Error("not implemented"); }
}
