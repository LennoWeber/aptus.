// The Audio service's backend: Quickshell.Services.Pipewire (S3's default sink and source, S5's
// devices, streams and per-node volumes), read and driven here. Never loaded under APTUS_TEST:
// AudioDouble (services/doubles) has the same interface. Records from services/js/sound.js.
// Owner: S3 (moved here from Audio.qml unchanged), S5 (devices, streams).
import QtQuick
import Quickshell.Services.Pipewire

QtObject {
    id: root

    // ── The interface (AudioDouble has the same) ──
    // PipeWire is bound and the default sink has its audio (false while PipeWire restarts, §11).
    readonly property bool ready: false
    // The default sink: volume 0..1.5, muted, description; the default source: muted, volume, description.
    readonly property real volume: 0
    readonly property bool muted: false
    readonly property bool micMuted: false
    readonly property real micVolume: 0
    readonly property string sinkName: ""
    readonly property string sourceName: ""
    readonly property int defaultSinkId: -1
    readonly property int defaultSourceId: -1
    // Device and stream records (sound.js).
    readonly property var sinks: []
    readonly property var sources: []
    readonly property var streams: []
    // S3's setters of the default devices.
    function setVolume(v: real): void { throw new Error("not implemented"); }
    function setMuted(m: bool): void { throw new Error("not implemented"); }
    function setMicMuted(m: bool): void { throw new Error("not implemented"); }
    function setMicVolume(v: real): void { throw new Error("not implemented"); }
    // The default devices (Pipewire.preferredDefaultAudioSink / Source).
    function setDefaultSink(id: int): void { throw new Error("not implemented"); }
    function setDefaultSource(id: int): void { throw new Error("not implemented"); }
    // Any node's volume and mute (devices and streams).
    function setNodeVolume(id: int, v: real): void { throw new Error("not implemented"); }
    function setNodeMuted(id: int, m: bool): void { throw new Error("not implemented"); }
    // The module's node of an id, or null.
    function _node(id: int): var { throw new Error("not implemented"); }
}
