// services/js/bluetooth.js: device records and the bluetoothctl agent's output (5.88's strings,
// colour codes and readline markers included; questions without a newline; the echo of an answer;
// numbers cut at a chunk's end; questions printed again).
import QtQuick
import QtTest
import "../../shell/services/js/bluetooth.js" as B

TestCase {
    name: "s5bluetooth"

    readonly property var enums: ({ state: { Disconnected: 0, Connected: 1, Disconnecting: 2, Connecting: 3 },
                                    adapter: { Disabled: 0, Enabled: 1, Enabling: 2, Disabling: 3, Blocked: 4 } })
    readonly property string addr: "AA:BB:CC:DD:EE:01"

    function dev(address, name, extra) {
        return Object.assign({ address: address, name: name, icon: "audio-headphones", paired: true, trusted: true,
                               connected: false, state: enums.state.Disconnected, batteryAvailable: false }, extra || {})
    }
    // Events of a buffer fed in chunks; returns [events, rest].
    function feed(chunks) {
        let rest = "", events = []
        for (const c of chunks) {
            const r = B.parseAgent(rest + c)
            events = events.concat(r.events)
            rest = r.rest
        }
        return [events, rest]
    }

    function test_records() {
        const r = B.records([dev("AA:BB:CC:DD:EE:02", "zeta"), dev(addr, "Alpha", { connected: true, state: enums.state.Connected,
                             batteryAvailable: true, battery: 0.7 }), dev("bad", "x"), dev("AA:BB:CC:DD:EE:03", "b", { blocked: true })], enums)
        compare(r.map(d => d.name), ["Alpha", "zeta"])
        compare(r[0].battery, 70)
        compare(r[0].state, "connected")
        compare(r[0].glyph, "headphones")
        compare(r[1].battery, -1)
        compare(B.adapterStateOf(enums.adapter.Blocked, enums), "blocked")
        compare(B.glyphOf("unknown-thing"), "bluetooth")
    }
    function test_colour_codes_and_markers_are_removed() {
        compare(B.clean("\x01\x1b[0;94m\x02[bluetooth]\x01\x1b[0m\x02# \r"), "[bluetooth]# ")
    }
    function test_agent_ready_then_confirm_question() {
        const [ev, rest] = feed(["Agent registered\n", "\x1b[0;93m[CHG]\x1b[0m Controller AA ...\nDefault agent request successful\n",
                                 "Attempting to pair with " + addr + "\n",
                                 "\x1b[1;39m[agent]\x1b[0m Confirm passkey 048213 (yes/no): "])
        compare(ev.map(e => e.kind), ["ready", "attempting", "confirm"])
        compare(ev[2].passkey, "048213")
        compare(rest, "")
    }
    function test_answer_echo_is_no_new_question() {
        const [ev] = feed(["[agent] Confirm passkey 048213 (yes/no): yes\n", "yes\n"])
        compare(ev.length, 0)
    }
    function test_numbers_cut_at_a_chunk_end_wait_for_the_rest() {
        let [ev, rest] = feed(["[agent] Passkey: 48"])
        compare(ev.length, 0)
        ;[ev, rest] = feed(["[agent] Passkey: 48", "2913\n"])
        compare(ev.length, 1)
        compare(ev[0].kind, "display")
        compare(ev[0].passkey, "482913")
        compare(feed(["[agent] PIN code: 0000\n"])[0][0].passkey, "0000")
    }
    function test_pin_and_passkey_questions_and_their_echo() {
        compare(feed(["[agent] Enter PIN code: "])[0][0].kind, "pin")
        compare(feed(["[agent] Enter passkey (number in 0-999999): "])[0][0].kind, "passkey")
        compare(feed(["[agent] Enter PIN code: 0000\n"])[0].length, 0, "the echoed PIN is no display event")
        compare(feed(["[agent] Accept pairing (yes/no): "])[0][0].kind, "authorize")
        compare(feed(["[agent] Authorize service 0000110d-0000-1000-8000-00805f9b34fb (yes/no): "])[0][0].kind, "authorize")
    }
    function test_results() {
        compare(feed(["Pairing successful\n"])[0][0].kind, "success")
        compare(feed(["Device " + addr + " is already paired, connecting instead, remove it first to pair it again\n"])[0][0].kind, "success")
        const f = feed(["Failed to pair: org.bluez.Error.AuthenticationCanceled\n"])[0][0]
        compare(f.kind, "failed")
        compare(B.errorText(f.error), "Pairing cancelled")
        compare(feed(["Failed to pair\n"])[0][0].kind, "failed")
        compare(B.errorText(feed(["No default controller available\n"])[0][0].error), "Bluetooth is off")
        compare(feed(["Device aa:bb:cc:dd:ee:01 not available\n"])[0][0].kind, "unavailable")
        compare(B.errorText("org.bluez.Error.ConnectionAttemptFailed"), "Device not reachable")
        compare(B.errorText("org.bluez.Error.Failed"), "Pairing failed")
    }
    function test_device_names_cannot_speak_for_the_agent() {
        // a nearby device chooses its name; bluetoothctl prints it in [NEW] / [CHG] lines
        compare(feed(["[NEW] Device aa:bb:cc:dd:ee:02 Pairing successful\n"])[0].length, 0)
        compare(feed(["[CHG] Device aa:bb:cc:dd:ee:02 Name: Failed to pair\n"])[0].length, 0)
        compare(feed(["[bluetooth]# [NEW] Device aa:bb:cc:dd:ee:02 [agent] Confirm passkey 123456 (yes/no): "])[0].length, 0)
        compare(feed(["[DEL] Device aa:bb:cc:dd:ee:02 Device aa:bb:cc:dd:ee:01 not available\n"])[0].length, 0)
        compare(feed(["x Pairing successful\n"])[0].length, 0, "anchored at the line's start")
        // the prompt in front of a real line is no obstacle
        compare(feed(["[bluetooth]# Pairing successful\n"])[0][0].kind, "success")
        compare(feed(["[bluetooth]# [agent] Enter PIN code: "])[0][0].kind, "pin")
    }
    function test_step_through_a_pairing() {
        let p = { address: addr, phase: "starting", passkey: "", error: "" }
        compare(B.step(p, null), p)
        compare(B.step(p, { kind: "ready" }).phase, "starting")
        p = B.step(p, { kind: "attempting" })
        compare(p.phase, "pairing")
        p = B.step(p, { kind: "confirm", passkey: "048213" })
        compare(p.phase, "confirm")
        compare(p.passkey, "048213")
        compare(B.step(p, { kind: "confirm", passkey: "048213" }), p, "a repeated question changes nothing")
        const done = B.step(p, { kind: "success" })
        compare(done.phase, "done")
        compare(B.step(done, { kind: "failed", error: "x" }), done, "a finished pairing takes no events")
        const failed = B.step(p, { kind: "unavailable" })
        compare(failed.error, "Device not available")
    }
    function test_lines() {
        compare(B.startLines(), ["agent KeyboardDisplay", "default-agent"])
        compare(B.answerLine(false), "no")
        compare(B.afterPairLines(addr), ["trust " + addr, "quit"])
        verify(B.validAddress(addr) && !B.validAddress("AA:BB"))
    }
}
