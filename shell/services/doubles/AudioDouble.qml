// The Audio service's test double (APTUS_TEST only): AudioBackend's interface. Without a file it
// is S3's in-memory double (one sink "Test speakers" at 50 %, one source "Test microphone");
// with aptus-test-audio.json (services/js/sound.js describes it) the devices and streams come
// from there, and `ready: false` in it is PipeWire away (§11). Nothing reaches PipeWire.
// Owner: S3 (the in-memory double, moved here from Audio.qml), S5 (the file).
import QtQuick
import qs.core

QtObject {
    id: root

    // ── AudioBackend's interface ──
    readonly property bool ready: true
    readonly property real volume: 0.5
    readonly property bool muted: false
    readonly property bool micMuted: false
    readonly property real micVolume: 0.7
    readonly property string sinkName: "Test speakers"
    readonly property string sourceName: "Test microphone"
    readonly property int defaultSinkId: -1
    readonly property int defaultSourceId: -1
    readonly property var sinks: []
    readonly property var sources: []
    readonly property var streams: []
    function setVolume(v: real): void { throw new Error("not implemented"); }
    function setMuted(m: bool): void { throw new Error("not implemented"); }
    function setMicMuted(m: bool): void { throw new Error("not implemented"); }
    function setMicVolume(v: real): void { throw new Error("not implemented"); }
    function setDefaultSink(id: int): void { throw new Error("not implemented"); }
    function setDefaultSource(id: int): void { throw new Error("not implemented"); }
    function setNodeVolume(id: int, v: real): void { throw new Error("not implemented"); }
    function setNodeMuted(id: int, m: bool): void { throw new Error("not implemented"); }

    // ── The double ──
    readonly property HardwareFile file: HardwareFile { name: "aptus-test-audio.json" }
    // A node of the file (a sink, source or stream) changed, written back; without a file the
    // in-memory default sink and source change instead (S3's double).
    function _setNode(id: int, fields: var): void { throw new Error("not implemented"); }
}
