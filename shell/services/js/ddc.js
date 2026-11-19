.pragma library
// The Ddc service's ddcutil side (surfaces/deck.md §8 Display): external monitors' brightness
// over DDC/CI, only when `ddcutil` is installed and finds a display; otherwise the Display page
// shows no external rows. Tested by tests/qml/tst_s5_power.qml (with the other small libraries).
//
// A display (Ddc.displays): { bus: int (/dev/i2c-N), connector: "DP-1" (the DRM connector
//   without the card prefix, as Hyprland names it), model: string, brightness: percent 0..100
//   (round(current × 100 / max)) | -1 (not read yet), max: int (VCP 10's raw maximum; a write of
//   percent p sends round(p × max / 100)) }.
// `ddcutil detect --brief` output: blocks "Display N" with "I2C bus: /dev/i2c-N", "DRM connector:
//   card1-DP-1", "Monitor: MFG:Model:Serial"; "Invalid display" blocks are skipped.
// `ddcutil --bus N getvcp 10 --brief` output: "VCP 10 C <current> <max>".
//
// The test (no DDC double in QML: the service runs ddcutil through Apps._tool in tests too): the
// fake ddcutil of tests/e2e/s5env.py answers detect / getvcp / setvcp from
// $APTUS_SYSFS/aptus-test-ddc.json ({ displays: [{ bus, connector, model, brightness (raw), max }] })
// and writes setvcp back to it; no file: no display.

// The arguments of detect, getvcp 10, setvcp 10.
function detectArgs() { return ["detect", "--brief"] }
function getArgs(bus) {
    invariant(bus >= 0 && Math.floor(bus) === bus, "not an I2C bus: " + bus)
    return ["--bus", String(bus), "getvcp", "10", "--brief"]
}
function setArgs(bus, value) {
    invariant(bus >= 0 && Math.floor(bus) === bus, "not an I2C bus: " + bus)
    invariant(value >= 0 && value <= 65535 && Math.floor(value) === value, "not a VCP value: " + value)
    return ["--bus", String(bus), "setvcp", "10", String(value)]
}
// The displays in detect's output (valid ones only; brightness not read yet).
function parseDetect(text) {
    var out = [], blocks = String(text).split(/\n(?=\S)/)
    for (var i = 0; i < blocks.length; i++) {
        var b = blocks[i]
        if (!/^Display \d+/.test(b)) continue                  // "Invalid display", "Phantom display"
        var bus = /I2C bus:\s*\/dev\/i2c-(\d+)/.exec(b)
        if (!bus) continue
        var drm = /DRM connector:\s*(\S+)/.exec(b)
        var mon = /Monitor:\s*(.*)/.exec(b)
        out.push({ bus: Number(bus[1]), connector: drm ? connectorOf(drm[1]) : "", model: mon ? mon[1].trim() : "",
                   brightness: -1, max: 100 })
    }
    return out
}
// { current, max } in getvcp's output, or null.
function parseGet(text) {
    var m = /VCP\s+10\s+C\s+(\d+)\s+(\d+)/.exec(String(text))
    if (!m || Number(m[2]) <= 0) return null
    return { current: Number(m[1]), max: Number(m[2]) }
}
// "card1-DP-1" → "DP-1".
function connectorOf(drm) { return String(drm).replace(/^card\d+-/, "") }
// Percent ↔ VCP value of a display with `max`.
function percentOf(current, max) { return max > 0 ? Math.max(0, Math.min(100, Math.round(current * 100 / max))) : 0 }
function valueOf(percent, max) { return Math.max(0, Math.min(max, Math.round(percent * max / 100))) }

// Invariants (phase 6): they throw "ddc invariant: …".
function invariant(cond, message) { if (!cond) throw new Error("ddc invariant: " + message) }
