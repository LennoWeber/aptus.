// services/js/sound.js: device kinds and records, playing streams, device profiles from pw-dump.
import QtQuick
import QtTest
import "../../shell/services/js/sound.js" as S

TestCase {
    name: "s5sound"

    function node(id, props, audio, extra) {
        return Object.assign({ id: id, name: "n" + id, description: "Node " + id, nickname: "", properties: props,
                               audio: audio }, extra || {})
    }

    function test_kinds() {
        compare(S.kindOf({ "device.form-factor": "headphone" }, true), "headphones")
        compare(S.kindOf({ "device.form-factor": "headset", "device.bus": "bluetooth" }, true), "headset")
        compare(S.kindOf({ "node.name": "alsa_output.pci-0000_00_1f.3.hdmi-stereo" }, true), "hdmi")
        compare(S.kindOf({ "device.bus": "bluetooth" }, true), "bluetooth")
        compare(S.kindOf({ "device.bus": "usb" }, false), "usb")
        compare(S.kindOf({}, true), "speaker")
        compare(S.kindOf({}, false), "mic")
    }
    function test_device_record() {
        const r = S.deviceRecord(node(51, { "media.class": "Audio/Sink", "device.id": 44 }, { volume: 0.45, muted: false }), 51)
        compare(r.kind, "speaker")
        compare(r.glyph, "speaker")
        verify(r.isDefault)
        compare(r.volume, 0.45)
        compare(r.deviceId, 44)
        const away = S.deviceRecord(node(52, { "media.class": "Audio/Source" }, null), 51)
        compare(away.volume, 0)
        compare(away.deviceId, -1)
        compare(away.kind, "mic")
    }
    function test_streams_and_active_ids() {
        const s = S.streamRecord(node(70, { "application.name": "Firefox", "application.icon-name": "firefox" },
                                      { volume: 1, muted: true }), false)
        compare(s.app, "Firefox")
        compare(s.icon, "firefox")
        verify(s.muted && !s.input)
        const ids = S.activeStreamIds([{ source: { id: 70 }, target: { id: 51 }, state: 6 },
                                       { source: { id: 71 }, target: { id: 51 }, state: 5 },
                                       { source: { id: 70 }, target: { id: 52 }, state: 6 }], 6)
        compare(ids, [70, 51, 52])
    }
    function test_profiles_from_pw_dump() {
        const dump = JSON.stringify([
            { id: 44, type: "PipeWire:Interface:Device", info: { params: {
                EnumProfile: [{ index: 0, name: "off", description: "Off", available: "yes" },
                              { index: 1, name: "output:analog-stereo", description: "Analog Stereo Output", available: "yes" },
                              { index: 2, name: "output:hdmi-stereo", description: "Digital Stereo (HDMI) Output", available: "no" },
                              { index: 3, name: "pro-audio", description: "Pro Audio", available: "unknown" }],
                Profile: [{ index: 1, name: "output:analog-stereo" }] } } },
            { id: 51, type: "PipeWire:Interface:Node", info: {} }])
        const p = S.profilesOf(dump, 44)
        compare(p.map(x => x.index), [0, 1, 3])
        verify(p[1].current && !p[0].current)
        compare(p[1].description, "Analog Stereo Output")
        compare(S.profilesOf(dump, 51), [])
        compare(S.profilesOf("not json", 44), [])
        compare(S.profileArgs(44, 3), ["set-profile", "44", "3"])
    }
}
