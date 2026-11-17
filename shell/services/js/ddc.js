.pragma library
// The Ddc service's ddcutil side (surfaces/deck.md §8 Display): external monitors' brightness
// over DDC/CI, only when `ddcutil` is installed and finds a display; otherwise the Display page
// shows no external rows. Tested by tests/qml/tst_s5_power.qml (with the other small libraries).
//
// A display (Ddc.displays): { bus: int (/dev/i2c-N), connector: "DP-1" (the DRM connector
//   without the card prefix, as Hyprland names it), model: string, brightness: 0..100 | -1
//   (not read yet), max: int }.
// `ddcutil detect --brief` output: blocks "Display N" with "I2C bus: /dev/i2c-N", "DRM connector:
//   card1-DP-1", "Monitor: MFG:Model:Serial"; "Invalid display" blocks are skipped.
// `ddcutil --bus N getvcp 10 --brief` output: "VCP 10 C <current> <max>".
