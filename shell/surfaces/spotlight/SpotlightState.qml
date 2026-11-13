pragma Singleton
// The live Spotlight's summary (decision 5 of the S4 plan): what `aptus msg shell state` reports and
// the e2e tests read, plus the timings of 07 §12. The Spotlight instance writes it; it survives
// the instance (the last open's timings stay readable after close).
import QtQuick
import Quickshell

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
    // The summary as one object (`shell state`: Ipc.serviceSummary's "spotlight").
    function summary(): var {
        return { open: open, monitor: monitor, query: query, scope: scope, rows: rows.slice(0, 20), selected: selected,
                 selectedId: selectedId, preview: preview, quickLook: quickLook, confirmId: confirmId,
                 openToFrameMs: openToFrameMs, keyToRowsMs: keyToRowsMs, keyToRowsMaxMs: keyToRowsMaxMs,
                 keyToFrameMs: keyToFrameMs, keyToFrameMaxMs: keyToFrameMaxMs };
    }
}
