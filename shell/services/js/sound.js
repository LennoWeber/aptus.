.pragma library
// The Audio service's device and stream records (surfaces/deck.md §8 Sound, §10, §11): device
// kinds and glyphs from PipeWire node properties, which application streams are playing or
// recording, and device profiles (Quickshell.Services.Pipewire has none: read with `pw-dump`,
// set with `wpctl set-profile`). Tested by tests/qml/tst_s5_sound.qml.
//
// A device record (Audio.sinks / Audio.sources; Spotlight reads id and description):
//   { id (node id), name (node.name), description, kind: "speaker" | "headphones" | "headset" |
//     "hdmi" | "bluetooth" | "usb" | "mic" | "other", glyph, isDefault: bool, volume 0..1.5,
//     muted: bool, deviceId: int (the PipeWire device behind it, −1 none) }
// A stream record (Audio.streams; only streams playing or recording now):
//   { id (node id), app (application.name), icon (application.icon-name or the binary),
//     volume, muted, input: bool (a recording stream) }
// A module-shaped node (what nodeRecord reads; a Quickshell PwNode or the double's object):
//   { id, name, description, nickname, properties: { "media.class", "device.id",
//     "device.bus", "device.form-factor", "device.icon-name", "application.name", … },
//     audio: { volume, muted } | null }
// A module-shaped link group: { source: node, target: node, state (PwLinkState) }.
// A profile (profilesOf): { index, name, description, available: bool, current: bool }.
//
// The test double's file ($APTUS_SYSFS/aptus-test-audio.json, tests/e2e/s5env.py):
//   { ready: bool (false: PipeWire is away, §11), defaultSink: id, defaultSource: id,
//     sinks: [{ id, name, description, properties, volume, muted }],
//     sources: [...], streams: [{ id, app, icon, volume, muted, input, playing }],
//     profiles: { deviceId: [{ index, name, description, available }] }, profile: { deviceId: index } }
// No file: S3's in-memory defaults (one sink "Test speakers" at 50 %, one source "Test microphone").

// Device kinds → glyphs.
var GLYPHS = { speaker: "speaker", headphones: "headphones", headset: "headset_mic", hdmi: "tv",
               bluetooth: "bluetooth_audio", usb: "usb", mic: "mic", other: "volume_up" }

// The kind of a device node from its properties (sink or source).
function kindOf(properties, isSink) { throw new Error("not implemented") }
// The device record of a module-shaped node.
function deviceRecord(node, defaultId) { throw new Error("not implemented") }
// The stream record of a module-shaped stream node.
function streamRecord(node, input) { throw new Error("not implemented") }
// The ids of the stream nodes that play or record now: an Active link group touches them.
function activeStreamIds(linkGroups, activeState) { throw new Error("not implemented") }
// The PipeWire device id of a node (device.id), −1 none.
function deviceIdOf(node) { throw new Error("not implemented") }
// The profiles of a device in `pw-dump` output (JSON text): EnumProfile with Profile current.
function profilesOf(dumpText, deviceId) {
    invariant(typeof dumpText === "string", "pw-dump output is not text")
    invariant(deviceId >= 0, "no device id")
    throw new Error("not implemented")
}
// `wpctl set-profile <device> <index>` arguments.
function profileArgs(deviceId, index) {
    invariant(deviceId >= 0 && Math.floor(deviceId) === deviceId, "not a device id: " + deviceId)
    invariant(index >= 0 && Math.floor(index) === index, "not a profile index: " + index)
    throw new Error("not implemented")
}

// Invariants (phase 6): they throw "sound invariant: …".
function invariant(cond, message) { if (!cond) throw new Error("sound invariant: " + message) }
