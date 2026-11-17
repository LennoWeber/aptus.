pragma Singleton
pragma ComponentBehavior: Bound
// Ddc: external monitors' brightness over DDC/CI (surfaces/deck.md §8 Display). `ddcutil` is
// optional: missing, or finding no display, the Display page shows no external rows. Detects
// when the Display page opens and an external monitor is connected; writes are throttled while a
// slider drags. Parsers: services/js/ddc.js. Programs from Apps._tool (the test bin under
// APTUS_TEST, a fake ddcutil there).
// Owner: S5.
import QtQuick
import Quickshell
import qs.core

Singleton {
    id: root

    // ddcutil ran and found at least one display.
    readonly property bool available: displays.length > 0
    // Displays (ddc.js display), in connector order.
    property var displays: []
    // A detection is running.
    property bool detecting: false
    // A write waiting for the throttle: { bus, value } or null.
    property var _pending: null

    // Find the displays and read their brightness (the Display page opens with an external monitor).
    function detect(): void { throw new Error("not implemented"); }
    // Set a display's brightness (0..100), throttled to deck.writeThrottleMs while a slider drags.
    function setBrightness(bus: int, value: int): void { throw new Error("not implemented"); }
    // Send the pending write.
    function _flush(): void { throw new Error("not implemented"); }
}
