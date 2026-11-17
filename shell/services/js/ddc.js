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
function detectArgs() { throw new Error("not implemented") }
function getArgs(bus) {
    invariant(bus >= 0 && Math.floor(bus) === bus, "not an I2C bus: " + bus)
    throw new Error("not implemented")
}
function setArgs(bus, value) {
    invariant(bus >= 0 && Math.floor(bus) === bus, "not an I2C bus: " + bus)
    invariant(value >= 0 && value <= 65535 && Math.floor(value) === value, "not a VCP value: " + value)
    throw new Error("not implemented")
}
// The displays in detect's output.
function parseDetect(text) { throw new Error("not implemented") }
// { current, max } in getvcp's output, or null.
function parseGet(text) { throw new Error("not implemented") }
// "card1-DP-1" → "DP-1".
function connectorOf(drm) { throw new Error("not implemented") }

// Invariants (phase 6): they throw "ddc invariant: …".
function invariant(cond, message) { if (!cond) throw new Error("ddc invariant: " + message) }
