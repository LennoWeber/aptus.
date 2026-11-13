// The Alt+Tab switcher's logic (services/js/switcher.js, surfaces/overview.md §1).
import QtQuick
import QtTest
import "../../shell/services/js/switcher.js" as S

TestCase {
    name: "switcherlogic"

    readonly property var t: ({ altThresholdMs: 150, cardWidth: 176, cardHeight: 140, cardPitch: 184, padding: 16,
                                maxWidth: 1400 })
    function item(a, cls, ws) {
        return { address: a, "class": cls || "kitty", title: a, workspace: ws === undefined ? 1 : ws, monitor: "eDP-1",
                 scratch: false, hidden: false }
    }

    // An invariant of the switcher refuses the call (any other exception is not a refusal).
    function refuses(f) {
        try { f() } catch (e) { return String(e.message).indexOf("switcher invariant:") === 0 }
        return false
    }

    // No invariant refuses the call (it may still throw for another reason, e.g. a stub).
    function accepts(f) {
        try { f() } catch (e) { return String(e.message).indexOf("switcher invariant:") !== 0 }
        return true
    }

    function test_invariants_take_legal_calls() {
        const idle = { phase: "idle", items: [], index: -1, monitor: "" }
        // the idle no-ops: the release bind's commit, a stale threshold, late closed / gone
        for (const e of [{ kind: "commit" }, { kind: "threshold" }, { kind: "closed", monitor: "eDP-1" },
                         { kind: "gone", address: "0x1" }, { kind: "cancel" }, { kind: "refused" }])
            verify(accepts(() => S.step(idle, e)), e.kind)
        // next with nothing to switch, or before Hypr knows the focused monitor
        verify(accepts(() => S.step(idle, { kind: "next", items: [], monitor: "eDP-1" })))
        verify(accepts(() => S.step(idle, { kind: "next", items: [item("0x1")], monitor: "" })))
        verify(accepts(() => S.step({ phase: "shown", items: [item("0x1"), item("0x2")], index: 1, monitor: "eDP-1" },
                                    { kind: "close" })))
        verify(accepts(() => S.without([], -1, "0x1")))
        verify(accepts(() => S.rowsFor([], [])))
        // the rows lag the items: an index past the rows, and -1 while idle
        verify(accepts(() => S.geometry(0, 1, t)))
        verify(accepts(() => S.geometry(0, -1, t)))
        verify(accepts(() => S.cardX(0, t)))
    }

    function test_invariants_reject_broken_state() {
        const idle = { phase: "idle", items: [], index: -1, monitor: "" }
        // states
        verify(refuses(() => S.step({ phase: "open", items: [], index: -1, monitor: "" }, { kind: "cancel" })))
        verify(refuses(() => S.step({ phase: "idle", items: [item("0x1")], index: -1, monitor: "" }, { kind: "cancel" })))
        verify(refuses(() => S.step({ phase: "shown", items: [item("0x1")], index: 1, monitor: "eDP-1" }, { kind: "cancel" })))
        verify(refuses(() => S.step({ phase: "armed", items: [item("0x1")], index: 0, monitor: "" }, { kind: "cancel" })))
        verify(refuses(() => S.step({ phase: "shown", items: [item("0x1"), item("0x1")], index: 0, monitor: "eDP-1" },
                                    { kind: "cancel" })))
        // events
        verify(refuses(() => S.step(idle, { kind: "tab" })))
        verify(refuses(() => S.step(idle, { kind: "next", monitor: "eDP-1" })))
        verify(refuses(() => S.step(idle, { kind: "pick" })))
        verify(refuses(() => S.step(idle, { kind: "close", index: 1.5 })))
        verify(refuses(() => S.step(idle, { kind: "gone", address: "" })))
        verify(refuses(() => S.step(idle, { kind: "opened" })))
        // helpers
        verify(refuses(() => S.itemsFor([], [], [], "eDP-1", "everywhere")))
        verify(refuses(() => S.wrap(0, 1, 0)))
        verify(refuses(() => S.nextOfApp([item("0x1")], 1)))
        verify(refuses(() => S.without([item("0x1")], 2, "0x1")))
        verify(refuses(() => S.rowsFor([{ address: "0x1", item: item("0x1") }], [])))
        verify(refuses(() => S.geometry(3, -2, t)))
        verify(refuses(() => S.geometry(3, Infinity, t)))
        verify(refuses(() => S.rowsFor([{ address: "0x1", item: item("0x2"), leaving: false }], [])))
        verify(refuses(() => S.geometry(3, 0, { cardWidth: 176 })))
        verify(refuses(() => S.cardX(-1, t)))
    }
}
