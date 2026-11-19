// The Audio service's test double (APTUS_TEST only): AudioBackend's interface. Without a file it
// is S3's in-memory double (one sink "Test speakers" at 50 %, one source "Test microphone");
// with aptus-test-audio.json (services/js/sound.js describes it) the devices and streams come
// from there, and `ready: false` in it is PipeWire away (§11). Nothing reaches PipeWire.
// Owner: S3 (the in-memory double, moved here from Audio.qml), S5 (the file).
import QtQuick
import "../js/sound.js" as SO

QtObject {
    id: root

    // ── AudioBackend's interface ──
    readonly property bool isDouble: true
    readonly property var _doc: file.present ? file.data : _memory
    readonly property bool ready: _doc.ready !== false
    readonly property var _sink: (_doc.sinks || []).find(n => n.id === _doc.defaultSink) || null
    readonly property var _source: (_doc.sources || []).find(n => n.id === _doc.defaultSource) || null
    readonly property real volume: ready && _sink ? Number(_sink.volume) : 0
    readonly property bool muted: ready && !!_sink && _sink.muted === true
    readonly property bool micMuted: ready && !!_source && _source.muted === true
    readonly property real micVolume: ready && _source ? Number(_source.volume) : 0
    readonly property string sinkName: _sink ? _sink.description : ""
    readonly property string sourceName: _source ? _source.description : ""
    readonly property int defaultSinkId: ready && _sink ? _sink.id : -1
    readonly property int defaultSourceId: ready && _source ? _source.id : -1
    readonly property var sinks: ready ? (_doc.sinks || []).map(n => SO.deviceRecord(_shape(n, "Audio/Sink"), defaultSinkId)) : []
    readonly property var sources: ready ? (_doc.sources || []).map(n => SO.deviceRecord(_shape(n, "Audio/Source"), defaultSourceId)) : []
    readonly property var streams: ready ? (_doc.streams || []).filter(s => s.playing !== false).map(s => ({
        id: s.id, app: s.app, icon: s.icon || "", volume: Number(s.volume), muted: s.muted === true, input: s.input === true })) : []
    function setVolume(v: real): void { if (_sink) _setNode(_sink.id, { volume: v }); }
    function setMuted(m: bool): void { if (_sink) _setNode(_sink.id, { muted: m }); }
    function setMicMuted(m: bool): void { if (_source) _setNode(_source.id, { muted: m }); }
    function setMicVolume(v: real): void { if (_source) _setNode(_source.id, { volume: v }); }
    function setDefaultSink(id: int): void { _change(d => { d.defaultSink = id; }); }
    function setDefaultSource(id: int): void { _change(d => { d.defaultSource = id; }); }
    function setNodeVolume(id: int, v: real): void { _setNode(id, { volume: v }); }
    function setNodeMuted(id: int, m: bool): void { _setNode(id, { muted: m }); }

    // ── The double ──
    readonly property HardwareFile file: HardwareFile { name: "aptus-test-audio.json" }
    // S3's in-memory double (no file).
    property var _memory: ({
        ready: true, defaultSink: 1, defaultSource: 2,
        sinks: [{ id: 1, name: "test_speakers", description: "Test speakers", properties: {}, volume: 0.5, muted: false }],
        sources: [{ id: 2, name: "test_mic", description: "Test microphone", properties: {}, volume: 0.7, muted: false }],
        streams: []
    })
    function _shape(n: var, mediaClass: string): var {
        return { id: n.id, name: n.name || "", description: n.description || "", nickname: "", isSink: mediaClass === "Audio/Sink",
                 properties: Object.assign({ "media.class": mediaClass }, n.properties || {}),
                 audio: { volume: Number(n.volume), muted: n.muted === true } };
    }
    // A change of the document: the file's (read-modify-write) or the in-memory one's.
    function _change(fn: var): void {
        if (file.present) { file.update(fn); return; }
        const d = JSON.parse(JSON.stringify(_memory));
        fn(d);
        _memory = d;
    }
    // A node of the document (a sink, source or stream) changed.
    function _setNode(id: int, fields: var): void {
        _change(d => {
            for (const list of [d.sinks || [], d.sources || [], d.streams || []])
                for (const n of list) if (n.id === id) Object.assign(n, fields);
        });
    }
}
