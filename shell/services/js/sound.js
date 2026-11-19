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
function kindOf(properties, isSink) {
    var p = properties || {}
    var form = String(p["device.form-factor"] || ""), bus = String(p["device.bus"] || "")
    var named = String(p["device.icon-name"] || "") + " " + String(p["node.name"] || "") + " " + String(p["device.profile.name"] || "")
    if (form === "headphone") return "headphones"
    if (form === "headset" || form === "hands-free") return "headset"
    if (/hdmi|displayport/i.test(named)) return "hdmi"
    if (bus === "bluetooth") return "bluetooth"
    if (bus === "usb") return "usb"
    return isSink ? "speaker" : "mic"
}
// The device record of a module-shaped node.
function deviceRecord(node, defaultId) {
    var p = node.properties || {}
    var isSink = node.isSink === true || p["media.class"] === "Audio/Sink"
    var kind = kindOf(p, isSink)
    var audio = node.audio || null
    return {
        id: Number(node.id),
        name: String(node.name || ""),
        description: String(node.description || node.nickname || node.name || ""),
        kind: kind,
        glyph: GLYPHS[kind] || GLYPHS.other,
        isDefault: Number(node.id) === defaultId,
        volume: audio ? Number(audio.volume) || 0 : 0,
        muted: audio ? audio.muted === true : false,
        deviceId: deviceIdOf(node)
    }
}
// The stream record of a module-shaped stream node.
function streamRecord(node, input) {
    var p = node.properties || {}, audio = node.audio || null
    return {
        id: Number(node.id),
        app: String(p["application.name"] || node.description || node.nickname || node.name || ""),
        icon: String(p["application.icon-name"] || p["application.process.binary"] || ""),
        volume: audio ? Number(audio.volume) || 0 : 0,
        muted: audio ? audio.muted === true : false,
        input: input === true
    }
}
// The ids of the stream nodes that play or record now: an Active link group touches them.
function activeStreamIds(linkGroups, activeState) {
    var ids = []
    for (var i = 0; i < linkGroups.length; i++) {
        var g = linkGroups[i]
        if (!g || g.state !== activeState) continue
        var ends = [g.source, g.target]
        for (var j = 0; j < 2; j++) {
            var n = ends[j]
            if (n && ids.indexOf(Number(n.id)) < 0) ids.push(Number(n.id))
        }
    }
    return ids
}
// The PipeWire device id of a node (device.id), −1 none.
function deviceIdOf(node) {
    var v = node && node.properties ? node.properties["device.id"] : undefined
    var n = Number(v)
    return v === undefined || v === null || v === "" || !isFinite(n) ? -1 : n
}
// The profiles of a device in `pw-dump` output (JSON text): EnumProfile with Profile current;
// profiles that are not available ("no") are left out. [] when the device or its profiles are
// missing or the text is no JSON.
function profilesOf(dumpText, deviceId) {
    invariant(typeof dumpText === "string", "pw-dump output is not text")
    invariant(deviceId >= 0, "no device id")
    var objects
    try { objects = JSON.parse(dumpText) } catch (e) { return [] }
    if (!Array.isArray(objects)) return []
    for (var i = 0; i < objects.length; i++) {
        var o = objects[i]
        if (!o || o.id !== deviceId || o.type !== "PipeWire:Interface:Device") continue
        var params = (o.info && o.info.params) || {}
        var current = params.Profile && params.Profile.length > 0 ? params.Profile[0].index : -1
        var out = []
        var all = params.EnumProfile || []
        for (var j = 0; j < all.length; j++) {
            var e = all[j]
            if (e.available === "no") continue
            out.push({ index: Number(e.index), name: String(e.name || ""), description: String(e.description || e.name || ""),
                       available: true, current: e.index === current })
        }
        return out
    }
    return []
}
// `wpctl set-profile <device> <index>` arguments.
function profileArgs(deviceId, index) {
    invariant(deviceId >= 0 && Math.floor(deviceId) === deviceId, "not a device id: " + deviceId)
    invariant(index >= 0 && Math.floor(index) === index, "not a profile index: " + index)
    return ["set-profile", String(deviceId), String(index)]
}

// Invariants (phase 6): they throw "sound invariant: …".
function invariant(cond, message) { if (!cond) throw new Error("sound invariant: " + message) }
