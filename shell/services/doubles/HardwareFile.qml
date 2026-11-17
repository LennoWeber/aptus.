// The "hardware" of a test double: a JSON file under $APTUS_SYSFS (only under APTUS_TEST, inside
// the test HOME) that the e2e test, the double and the test bin's fake tools all read and write
// (tests/e2e/s5env.py). The double changes `data` and writes it back; a change from outside
// (the test, a fake tool) arrives through the watch.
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
    // `fn(copy)` changes a deep copy of `data`, which is then written.
    function update(fn: var): void { throw new Error("not implemented"); }

    // The text last written by the double (its own write coming back is not a change).
    property string _written: ""
    readonly property string _path: Paths.test && Paths.sysfsOverride !== "" && name !== "" ? Paths.sysfsOverride + "/" + name : ""
}
