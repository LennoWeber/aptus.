pragma Singleton
// The live Spotlight's summary (decision 5 of the S4 plan): what `aptus msg shell state` reports and
// the e2e tests read, plus the timings of 07 §12. The Spotlight instance writes it; it survives
// the instance (the last open's timings stay readable after close).
import QtQuick
import Quickshell
import qs.core
import "js/rank.js" as R

Singleton {
    id: root

    // A Spotlight is open, on this monitor.
    property bool open: false
    property string monitor: ""
    // Its query, scope, rows ([{ id, provider, title }] in order), selection.
    property string query: ""
    property string scope: ""
    property var rows: []
    property int selected: -1
    property string selectedId: ""
    // The bulge shows a preview / Quick Look; a destructive row waits for its second Enter.
    property bool preview: false
    property bool quickLook: false
    property string confirmId: ""
    // 07 §12 (ms; -1 not measured): open → first frame, last keystroke → rows computed, the
    // slowest this open, and last keystroke → the frame that shows them (the slowest this open).
    property real openToFrameMs: -1
    property real keyToRowsMs: -1
    property real keyToRowsMaxMs: -1
    property real keyToFrameMs: -1
    property real keyToFrameMaxMs: -1
    // The newest keystroke sequence number handed out (monotonic for the shell's life: Calc and
    // Files answers carry it, and they outlive one Spotlight).
    property int lastSeq: 0

    // The next keystroke sequence number.
    function nextSeq(): int { return ++lastSeq; }
    // Hover selects only when the pointer itself moved: rows that appear under a resting pointer
    // (the bulge grows over it, the list changes) get an enter and a motion event too. The last
    // pointer position in window coordinates (-1 unknown: the first event only records it).
    property real pointerX: -1
    property real pointerY: -1
    function pointerMoved(x: real, y: real): bool {
        const known = pointerX >= 0;
        const moved = known && (Math.abs(x - pointerX) >= 1 || Math.abs(y - pointerY) >= 1);
        pointerX = x;
        pointerY = y;
        return moved;
    }
    // After a close: collect the closed Spotlight's garbage while nothing is typed (left alone,
    // the next open collects it between keystrokes, 07 §12) and keep the JS heap small (S4
    // phase 7: about 3 MB less RSS after searches, and no growth from one search to the next).
    // The ranking's fold memo goes too (rank.js clearFoldCache).
    function collectSoon(): void { collector.restart(); }
    // An open within that time: no collection between its keystrokes.
    function collectCancel(): void { collector.stop(); }
    readonly property Timer _collector: Timer {
        id: collector
        interval: Tokens.surfaces.spotlight.collectAfterCloseMs
        onTriggered: {
            const t0 = Date.now();
            R.clearFoldCache();
            gc();
            Log.debug("spotlight", "gc after close: " + (Date.now() - t0) + " ms");
        }
    }
    // The summary as one object (`shell state`: Ipc.serviceSummary's "spotlight").
    function summary(): var {
        return { open: open, monitor: monitor, query: query, scope: scope, rows: rows.slice(0, 20), selected: selected,
                 selectedId: selectedId, preview: preview, quickLook: quickLook, confirmId: confirmId,
                 openToFrameMs: openToFrameMs, keyToRowsMs: keyToRowsMs, keyToRowsMaxMs: keyToRowsMaxMs,
                 keyToFrameMs: keyToFrameMs, keyToFrameMaxMs: keyToFrameMaxMs };
    }
}
