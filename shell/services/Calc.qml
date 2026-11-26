pragma Singleton
// Calc: the aptus-calc child (surfaces/spotlight.md §9). Started when Spotlight opens and stopped
// surfaces.spotlight.calcIdleStopMs after it closed (stopSoon; an open meanwhile keeps it); JSON
// lines on stdin/stdout, every request carries the keystroke's sequence number and answers to
// older sequences are dropped.
//
// A request: { seq: int, q: string }
// An Answer (Calc.answer, answered()):
//   { seq: int, kind: "number" | "unit" | "base" | "date" | "time" | "none",
//     title: string (the row title, e.g. "= 84"), value: string (the exact result as shown),
//     copy: string (what Enter copies), expr: string (the normalised expression),
//     detail: [{ label: string, value: string }] (the preview's other units / bases / forms) }
// Owner: S4.
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

Singleton {
    id: root

    // The helper runs and answers (false again when it stops; the next ask restarts it, at most
    // once per 5 s).
    property bool ready: false
    // The newest answer (null before the first), and the newest sequence number asked.
    property var answer: null
    property int asked: -1
    // A request is in flight for `asked` (Enter waits for it on a calc-shaped query, §10).
    readonly property bool pending: proc.running && asked > (answer ? answer.seq : -1)
    // When the helper was last started (ms; the restart limit).
    property real _startedAt: 0
    // The process has started (stdin is open) and the request line waiting for that.
    property bool _live: false
    property string _queued: ""

    // A fresh answer for the newest request (never a stale one).
    signal answered(var answer)

    // Start the helper if it does not run (a Spotlight open; again after it died or idled out).
    function start(): void {
        idleStop.stop();
        if (proc.running) return;
        const now = Date.now();
        if (now - _startedAt < 5000) return;
        _startedAt = now;
        proc.running = true;
    }
    // Ask for the query of keystroke `seq` (newer than every earlier request).
    function ask(query: string, seq: int): void {
        if (seq <= asked) return;
        asked = seq;
        // the helper refuses longer queries anyway; never send a huge line
        const line = JSON.stringify({ seq: seq, q: query.length > Tokens.surfaces.spotlight.longQueryChars ? "" : query }) + "\n";
        if (_live) {
            proc.write(line);
        } else {
            _queued = line;
            start();
        }
    }
    // Spotlight closed: stop the helper after calcIdleStopMs unless start() comes first.
    function stopSoon(): void {
        if (proc.running) idleStop.restart();
    }
    // One line of the helper's stdout: parse, drop stale or malformed answers, publish.
    function _line(text: string): void {
        let obj = null;
        try {
            obj = JSON.parse(text);
        } catch (e) {
            Log.warn("service.calc", "malformed answer line");
            return;
        }
        ready = true;
        if (!obj || typeof obj.seq !== "number" || obj.seq < asked) return;
        answer = obj;
        answered(obj);
    }

    Process {
        id: proc
        command: [Paths.bin + "/aptus-calc"]
        stdinEnabled: true
        stdout: SplitParser { onRead: line => root._line(line) }
        stderr: SplitParser { onRead: line => Log.warn("service.calc", line) }
        onStarted: {
            root._live = true;
            if (root._queued !== "") write(root._queued);
            root._queued = "";
        }
        onRunningChanged: if (!running) { root.ready = false; root._live = false; }
    }
    Timer {
        id: idleStop
        interval: Tokens.surfaces.spotlight.calcIdleStopMs
        onTriggered: {
            // an idle stop is no crash: the next open starts it at once (no restart limit)
            root._startedAt = 0;
            proc.running = false;
        }
    }
}
