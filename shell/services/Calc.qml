pragma Singleton
// Calc: the persistent aptus-calc child (surfaces/spotlight.md §9). Started on the first Spotlight
// open and kept running; JSON lines on stdin/stdout, every request carries the keystroke's
// sequence number and answers to older sequences are dropped.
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
import qs.core

Singleton {
    id: root

    // TODO(phase): true after the first answer line; false when the process stops (restart on
    //   the next ask, at most once per 5 s).
    // The helper runs and answers.
    property bool ready: false
    // The newest answer (null before the first), and the newest sequence number asked.
    property var answer: null
    property int asked: -1
    // TODO(phase): asked > (answer ? answer.seq : -1) while the process runs.
    // A request is in flight for `asked` (Enter waits for it on a calc-shaped query, §10).
    readonly property bool pending: false

    // A fresh answer for the newest request (never a stale one).
    signal answered(var answer)

    // TODO(phase): a Process (persistent, stdinEnabled, SplitParser on stdout: Run is one-shot,
    //   the Network monitor is the precedent) running Paths.bin + '/aptus-calc'.
    // Start the helper if it does not run (the first Spotlight open; again after it died).
    function start(): void { throw new Error("not implemented"); }
    // TODO(phase): asked = seq; write JSON.stringify({ seq, q }) + '\n'; start() first when not
    //   running.
    // Ask for the query of keystroke `seq` (newer than every earlier request).
    function ask(query: string, seq: int): void { throw new Error("not implemented"); }
    // TODO(phase): JSON.parse in try; drop when seq < asked; answer = obj; answered(obj).
    // One line of the helper's stdout: parse, drop stale or malformed answers, publish.
    function _line(text: string): void { throw new Error("not implemented"); }
}
