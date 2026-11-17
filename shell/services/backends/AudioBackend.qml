// The Audio service's backend: Quickshell.Services.Pipewire (S3's default sink and source, S5's
// devices, streams and per-node volumes), read and driven here. Never loaded under APTUS_TEST:
// AudioDouble (services/doubles) has the same interface. Records from services/js/sound.js.
// Owner: S3 (moved here from Audio.qml unchanged), S5 (devices, streams).
import QtQuick
import Quickshell.Services.Pipewire
import "../js/sound.js" as SO

QtObject {
    id: root

    // ── The interface (AudioDouble has the same) ──
    readonly property bool isDouble: false
    // PipeWire is bound and the default sink has its audio (false while PipeWire restarts, §11).
    readonly property bool ready: Pipewire.ready && !!sink && !!sink.audio
    // The default sink: volume 0..1.5, muted, description; the default source: muted, volume, description.
    readonly property real volume: sink && sink.audio ? sink.audio.volume : 0
    readonly property bool muted: sink && sink.audio ? sink.audio.muted : false
    readonly property bool micMuted: source && source.audio ? source.audio.muted : false
    readonly property real micVolume: source && source.audio ? source.audio.volume : 0
    readonly property string sinkName: sink ? (sink.description || sink.nickname || sink.name) : ""
    readonly property string sourceName: source ? (source.description || source.nickname || source.name) : ""
    readonly property int defaultSinkId: sink ? sink.id : -1
    readonly property int defaultSourceId: source ? source.id : -1
    // Device and stream records (sound.js).
    readonly property var sinks: _devices.filter(n => n.isSink).map(n => SO.deviceRecord(n, defaultSinkId))
    readonly property var sources: _devices.filter(n => !n.isSink).map(n => SO.deviceRecord(n, defaultSourceId))
    readonly property var streams: _streams.map(n => SO.streamRecord(n, n.isSink))
    // S3's setters of the default devices.
    function setVolume(v: real): void { if (sink && sink.audio) sink.audio.volume = v; }
    function setMuted(m: bool): void { if (sink && sink.audio) sink.audio.muted = m; }
    function setMicMuted(m: bool): void { if (source && source.audio) source.audio.muted = m; }
    function setMicVolume(v: real): void { if (source && source.audio) source.audio.volume = v; }
    // The default devices (Pipewire.preferredDefaultAudioSink / Source).
    function setDefaultSink(id: int): void { const n = _node(id); if (n) Pipewire.preferredDefaultAudioSink = n; }
    function setDefaultSource(id: int): void { const n = _node(id); if (n) Pipewire.preferredDefaultAudioSource = n; }
    // Any node's volume and mute (devices and streams).
    function setNodeVolume(id: int, v: real): void { const n = _node(id); if (n && n.audio) n.audio.volume = v; }
    function setNodeMuted(id: int, m: bool): void { const n = _node(id); if (n && n.audio) n.audio.muted = m; }

    // ── The module side ──
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    readonly property var _nodes: Pipewire.nodes.values
    // Hardware and virtual audio devices (not streams): "Audio/Sink", "Audio/Source".
    readonly property var _devices: _nodes.filter(n => !n.isStream && n.audio
                                                  && ["Audio/Sink", "Audio/Source"].indexOf(n.properties["media.class"]) >= 0)
    // Application streams that play or record now (an Active link touches them).
    readonly property var _streams: {
        const ids = SO.activeStreamIds(Pipewire.linkGroups.values, PwLinkState.Active);
        return _nodes.filter(n => n.isStream && n.audio && ids.indexOf(n.id) >= 0);
    }
    // The module's node of an id, or null.
    function _node(id: int): var { return _nodes.find(n => n.id === id) || null; }
    // Volumes are live only on bound nodes.
    readonly property PwObjectTracker _tracker: PwObjectTracker {
        objects: [Pipewire.defaultAudioSink, Pipewire.defaultAudioSource].concat(root._devices, root._streams)
    }
}
