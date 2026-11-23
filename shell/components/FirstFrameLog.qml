// The 07 §12 first-frame measurement: after start(t0) the first frame `window` swaps while
// `ready` emits `swapped` once (ms since t0, ms since this object's creation, about its owner's)
// and, when `category` is set, logs "perf: first frame <ms> ms (created → frame <ms> ms)" there.
// Connected only from start() to that frame, not on every frame.
//
//     FirstFrameLog { id: firstFrame; window: root.Window.window; category: "surface.overview" }
//     … firstFrame.start(openedAt)
// Owner: S3 (shared).
import QtQuick
import qs.core

QtObject {
    id: root

    // The window whose frames count (an item's Window.window).
    property QtObject window: null
    // The log category ("" logs nothing; `swapped` still fires).
    property string category: ""
    // A frame counts only while this holds (e.g. the open animation has started).
    property bool ready: true
    // When this object was created (ms): the "created → frame" time.
    readonly property real createdAt: Date.now()
    // Waiting for the first frame since start(), and when that started (ms).
    property bool _waiting: false
    property real _from: 0

    // The first frame after start(): ms since its t0, ms since createdAt.
    signal swapped(real ms, real createdMs)

    // Measure from t0 (ms, Date.now() based) to the next frame.
    function start(t0: real): void {
        _from = t0;
        _waiting = true;
    }
    function _frame(): void {
        if (!ready) return;
        _waiting = false;
        const now = Date.now(), ms = now - _from, created = now - createdAt;
        if (category !== "") Log.info(category, "perf: first frame " + ms + " ms (created → frame " + created + " ms)");
        swapped(ms, created);
    }

    readonly property Connections _frames: Connections {
        target: root.window
        enabled: root._waiting
        function onFrameSwapped(): void { root._frame(); }
    }
}
