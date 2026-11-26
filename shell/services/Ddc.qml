pragma Singleton
pragma ComponentBehavior: Bound
// Ddc: external monitors' brightness over DDC/CI (surfaces/deck.md §8 Display). `ddcutil` is
// optional: missing, or finding no display, the Display page shows no external rows. Detects
// when the Display page opens; writes are throttled while a slider drags, one ddcutil at a time
// (two on one bus can fail), the latest value last. Parsers: services/js/ddc.js. Programs from
// Apps.tool (the test bin under APTUS_TEST, a fake ddcutil there).
// Owner: S5.
import QtQuick
import Quickshell
import qs.core
import "js/ddc.js" as D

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
    property bool _writing: false

    // The monitor set the last detection ran for ("" before the first one).
    property string _detectedFor: ""
    readonly property string _monitorSet: Hypr.monitors.map(m => m.name).sort().join(",")

    // Find the displays and read their brightness (the Display page opens). ddcutil detect is slow:
    // it runs once, and again only when the monitors changed; otherwise the known buses are re-read.
    function detect(): void {
        if (detecting) return;
        if (_detectedFor !== "" && _detectedFor === _monitorSet) {
            for (const d of displays) _read(d.bus);
            return;
        }
        detecting = true;
        const forSet = _monitorSet;
        Apps.tool("ddcutil", D.detectArgs(), (out, err, code) => {
            if (code === 127) Log.info("service.ddc", "ddcutil is not installed");
            const found = code === 0 ? D.parseDetect(out) : [];
            found.sort((a, b) => a.connector < b.connector ? -1 : 1);
            displays = found;
            detecting = false;
            if (code === 0 || code === 127) _detectedFor = forSet;
            for (const d of found) _read(d.bus);
        });
    }
    // Set a display's brightness (0..100), throttled to deck.writeThrottleMs while a slider drags.
    function setBrightness(bus: int, value: int): void {
        const v = Math.max(0, Math.min(100, Math.round(value)));
        _set(bus, { brightness: v });
        _pending = { bus: bus, value: v };
        if (!throttle.running && !_writing) _flush();
    }
    // Send the pending write.
    function _flush(): void {
        if (!_pending) return;
        const p = _pending, d = displays.find(x => x.bus === p.bus);
        _pending = null;
        if (!d) return;
        _writing = true;
        throttle.restart();
        Apps.tool("ddcutil", D.setArgs(p.bus, D.valueOf(p.value, d.max)), (out, err, code) => {
            _writing = false;
            if (code !== 0) Log.info("service.ddc", "setvcp on bus " + p.bus + ": exit " + code + " " + err.trim());
            if (_pending && !throttle.running) _flush();
        });
    }
    function _read(bus: int): void {
        Apps.tool("ddcutil", D.getArgs(bus), (out, err, code) => {
            const g = code === 0 ? D.parseGet(out) : null;
            if (g) _set(bus, { brightness: D.percentOf(g.current, g.max), max: g.max });
        });
    }
    function _set(bus: int, fields: var): void {
        displays = displays.map(d => d.bus === bus ? Object.assign({}, d, fields) : d);
    }
    Timer { id: throttle; interval: Tokens.surfaces.deck.writeThrottleMs; onTriggered: if (root._pending && !root._writing) root._flush() }
}
