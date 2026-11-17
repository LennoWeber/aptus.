// The "hardware" of a test double: a JSON file under $APTUS_SYSFS (only under APTUS_TEST, inside
// the test HOME) that the e2e test, the double and the test bin's fake tools all read and write
// (tests/e2e/s5env.py). A change from outside (the test, a fake tool) arrives through the watch.
// The double never writes back a `data` it read earlier: `update` reads the file again
// synchronously (blockLoading), changes that fresh document and writes it (read-modify-write in
// one JS turn), so a fake's change that the watch has not delivered yet is kept. The writers do
// not overlap otherwise: the fakes run as the shell's children and the double acts on their result
// after they exit; the test writes between its steps.
// Owner: S5.
import QtQuick
import qs.core

QtObject {
    id: root

    // The file's name under $APTUS_SYSFS ("aptus-test-network.json").
    property string name: ""
    // The document now ({} until read; `defaults` when the file is missing).
    property var data: ({})
    // What `data` is when there is no file.
    property var defaults: ({})
    // The file was read once (or found missing).
    property bool loaded: false
    // Write a new document: `data` at once, the file after it (atomically).
    function write(doc: var): void { throw new Error("not implemented"); }
    // Read the file again, let `fn(doc)` change that fresh document, write it.
    function update(fn: var): void { throw new Error("not implemented"); }

    // The text last written by the double (its own write coming back is not a change).
    property string _written: ""
    readonly property string _path: Paths.test && Paths.sysfsOverride !== "" && name !== "" ? Paths.sysfsOverride + "/" + name : ""
    // The file: read synchronously (update's fresh read), written atomically.
    readonly property WatchedFile _file: WatchedFile {
        path: root._path
        blockLoading: true
        atomicWrites: true
    }
}
