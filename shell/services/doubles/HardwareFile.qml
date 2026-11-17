// The "hardware" of a test double: a JSON file under $APTUS_SYSFS (only under APTUS_TEST, inside
// the test HOME) that the e2e test, the double and the test bin's fake tools all read and write
// (tests/e2e/s5env.py). A change from outside (the test, a fake tool) arrives through the watch.
// Reads and writes are synchronous (FileView's blockAllReads and blockWrites; review of phase 4:
// blockLoading blocks only the first load): `update` reads the file again, changes that fresh
// document and writes it in one JS turn, so a fake's change that the watch has not delivered yet
// is kept, and a fake started right after a write reads the new document. A double without its
// file never creates one (`present`; AudioDouble is S3's in-memory double then).
// Owner: S5.
import QtQuick
import Quickshell.Io
import qs.core

QtObject {
    id: root

    // The file's name under $APTUS_SYSFS ("aptus-test-network.json").
    property string name: ""
    // The document now (`defaults` while the file is missing).
    property var data: defaults
    // What `data` is when there is no file.
    property var defaults: ({})
    // The file exists (and was read).
    property bool present: false
    // The file was read once (or found missing).
    property bool loaded: false
    // Write a new document: `data` at once, the file synchronously (atomically).
    function write(doc: var): void {
        if (_path === "") return;
        data = doc;
        present = true;
        _written = JSON.stringify(doc, null, 1);
        _file.setText(_written);
    }
    // Read the file again, let `fn(doc)` change that fresh document, write it. Without the file
    // nothing happens (the caller keeps its in-memory state).
    function update(fn: var): void {
        if (_path === "") return;
        _file.reload();
        _read();
        if (!present) return;
        const doc = JSON.parse(JSON.stringify(data));
        fn(doc);
        write(doc);
    }

    // The text last written by the double (its own write coming back is not a change).
    property string _written: ""
    readonly property string _path: Paths.test && Paths.sysfsOverride !== "" && name !== "" ? Paths.sysfsOverride + "/" + name : ""
    function _read(): void {
        const t = _file.text();
        loaded = true;
        if (t === "") { present = false; data = defaults; return; }
        if (t === _written) return;
        try {
            const d = JSON.parse(t);
            data = d && typeof d === "object" ? d : defaults;
            present = true;
        } catch (e) {
            Log.info("double", name + ": not JSON yet (" + e + ")");      // a writer in progress: the next change reads it whole
        }
    }
    readonly property FileView _file: FileView {
        path: root._path
        blockLoading: true
        blockAllReads: true
        blockWrites: true
        atomicWrites: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root._read()
        onLoadFailed: {
            root.present = false;
            root.data = root.defaults;
            root.loaded = true;
        }
    }
}
