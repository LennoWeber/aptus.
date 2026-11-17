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
// A profile (profilesOf): { index, name, description, available: bool, current: bool }.
//
// The test double's file ($APTUS_SYSFS/aptus-test-audio.json, tests/e2e/s5env.py):
//   { ready: bool (false: PipeWire is away, §11), defaultSink: id, defaultSource: id,
//     sinks: [{ id, name, description, properties, volume, muted }],
//     sources: [...], streams: [{ id, app, icon, volume, muted, input, playing }],
//     profiles: { deviceId: [{ index, name, description, available }] }, profile: { deviceId: index } }
// No file: S3's in-memory defaults (one sink "Test speakers" at 50 %, one source "Test microphone").
