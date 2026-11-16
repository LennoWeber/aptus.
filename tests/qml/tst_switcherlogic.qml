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

    // Hypr records (hypr.js) for itemsFor.
    readonly property var workspaces: [
        { id: 1, name: "1", monitor: "eDP-1", special: false }, { id: 2, name: "2", monitor: "eDP-1", special: false },
        { id: 6, name: "6", monitor: "DP-1", special: false },
        { id: -98, name: "special:scratch", monitor: "DP-1", special: true },
        { id: -97, name: "special:other", monitor: "eDP-1", special: true }]
    function win(a, ws, fh, extra) {
        return Object.assign({ address: a, "class": "kitty", title: "t" + a, workspace: ws, monitor: "", hidden: false,
                               focusHistoryId: fh }, extra || {})
    }
    readonly property var windows: [win("0xa", 1, 3), win("0xb", 2, 0), win("0xc", 6, 1), win("0xd", -98, 2),
                                    win("0xe", -97, 4), win("0xf", 1, 5, { hidden: true })]
    function addrs(list) { return list.map(x => x.address) }
    function idleState() { return S.idle() }
    // feed events to step() in turn; the effects of every step, flattened
    function run(state, events) {
        let fx = [];
        for (const e of events) {
            const r = S.step(state, e);
            state = r.state;
            fx = fx.concat(r.effects);
        }
        return { state: state, effects: fx };
    }
    function next(items) { return { kind: "next", items: items, monitor: "eDP-1" } }

    function test_items_mru_scope_scratch() {
        // focusOrder first, then Hyprland's focusHistoryId; the other special workspace left out
        let items = S.itemsFor(windows, workspaces, ["0xa"], "eDP-1", "monitor");
        compare(addrs(items), ["0xa", "0xb", "0xd", "0xf"]);
        compare(items[2].scratch, true);           // the scratch window, though on DP-1
        compare(items[3].hidden, true);
        compare(items[0].monitor, "eDP-1");
        items = S.itemsFor(windows, workspaces, ["0xc", "0xb"], "eDP-1", "all");
        compare(addrs(items), ["0xc", "0xb", "0xd", "0xa", "0xf"]);
        // a window record whose workspace is unknown keeps its own monitor; duplicates once
        items = S.itemsFor([win("0x1", 9, 0, { monitor: "eDP-1" }), win("0x1", 9, 0, { monitor: "eDP-1" })], [], [], "eDP-1", "monitor");
        compare(addrs(items), ["0x1"]);
        // Quickshell's id of a special workspace is -1; -1 without a record is "no workspace"
        const scratch = [{ id: -1, name: "special:scratch", monitor: "DP-1", special: true }];
        items = S.itemsFor([win("0x5", -1, 0)], scratch, [], "eDP-1", "monitor");
        compare(items.length, 1);
        compare(items[0].scratch, true);
        compare(S.itemsFor([win("0x5", -1, 0)], [], [], "eDP-1", "all").length, 0);
        verify(!S.spansWorkspaces([item("0x1", "a", 1), item("0x2", "a", 1)]));
        verify(S.spansWorkspaces([item("0x1", "a", 1), item("0x2", "a", 2)]));
    }

    function test_quick_switch_before_the_threshold() {
        const items = [item("0x1"), item("0x2"), item("0x3")];
        // Alt+Tab, released at once: the previous window, nothing shown
        let r = run(idleState(), [next(items), { kind: "commit" }]);
        compare(r.state.phase, "idle");
        compare(r.effects, [{ kind: "arm" }, { kind: "disarm" }, { kind: "focus", address: "0x2" }]);
        // Alt+Shift+Tab: the last one; Tab twice: the third
        r = run(idleState(), [{ kind: "prev", items: items, monitor: "eDP-1" }, { kind: "commit" }]);
        compare(r.effects[2].address, "0x3");
        r = run(idleState(), [next(items), next(items), { kind: "commit" }]);
        compare(r.effects[2].address, "0x3");
        // a single window: it is selected
        r = run(idleState(), [next([item("0x1")]), { kind: "commit" }]);
        compare(r.effects[2].address, "0x1");
    }

    function test_shown_strip_and_its_ways_out() {
        const items = [item("0x1", "a"), item("0x2", "b"), item("0x3", "a")];
        let r = run(idleState(), [next(items), { kind: "threshold" }]);
        compare(r.state.phase, "shown");
        compare(r.effects, [{ kind: "arm" }, { kind: "open" }]);
        // the open is reported; Tab wraps; release commits: close first, then focus
        r = run(r.state, [{ kind: "opened", monitor: "eDP-1" }, next(items), next(items), { kind: "commit" }]);
        compare(r.effects, [{ kind: "close", monitor: "eDP-1" }, { kind: "focus", address: "0x1" }]);
        compare(r.state.phase, "idle");
        // Esc: close, no focus
        r = run(idleState(), [next(items), { kind: "threshold" }, { kind: "cancel" }]);
        compare(r.effects.slice(2), [{ kind: "close", monitor: "eDP-1" }]);
        // a click on card 2
        r = run(idleState(), [next(items), { kind: "threshold" }, { kind: "pick", index: 2 }]);
        compare(r.effects.slice(2), [{ kind: "close", monitor: "eDP-1" }, { kind: "focus", address: "0x3" }]);
        // closed from outside (another surface, the monitor left): idle without effects
        r = run(idleState(), [next(items), { kind: "threshold" }, { kind: "closed", monitor: "eDP-1" }, { kind: "commit" }]);
        compare(r.state.phase, "idle");
        compare(r.effects.length, 2);
        // refused (locked, polkit): idle
        r = run(idleState(), [next(items), { kind: "threshold" }, { kind: "refused" }]);
        compare(r.state.phase, "idle");
        // a stray open while idle is closed again
        r = run(idleState(), [{ kind: "opened", monitor: "DP-1" }]);
        compare(r.effects, [{ kind: "close", monitor: "DP-1" }]);
        // a pick while only armed (no strip yet) does nothing
        r = run(idleState(), [next(items), { kind: "pick", index: 0 }]);
        compare(r.state.phase, "armed");
        compare(r.state.index, 1);
    }

    function test_cycle_close_and_gone() {
        const items = [item("0x1", "a"), item("0x2", "b"), item("0x3", "a"), item("0x4", "a")];
        let r = run(idleState(), [next(items), { kind: "threshold" }, { kind: "cycleApp" }]);
        compare(r.state.index, 1);                 // "b" has no other window
        r = run(r.state, [{ kind: "prev", items: items, monitor: "eDP-1" }, { kind: "cycleApp" }, { kind: "cycleApp" }]);
        compare(r.state.index, 3);
        compare(S.nextOfApp(items, 3), 0);
        // Q: the selected card's window; a middle click: card 0's
        r = run(r.state, [{ kind: "close" }, { kind: "close", index: 0 }]);
        compare(r.effects, [{ kind: "closeWindow", address: "0x4" }, { kind: "closeWindow", address: "0x1" }]);
        compare(r.state.items.length, 4);          // the cards stay until the windows go
        // the selected window goes: the selection stays on the index (here the last, so it moves left)
        r = run(r.state, [{ kind: "gone", address: "0x4" }]);
        compare(addrs(r.state.items), ["0x1", "0x2", "0x3"]);
        compare(r.state.index, 2);
        // a window left of the selection goes: the selection stays on its window
        r = run(r.state, [{ kind: "gone", address: "0x1" }]);
        compare(r.state.index, 1);
        compare(r.state.items[1].address, "0x3");
        // the last ones go: the strip closes
        r = run(r.state, [{ kind: "gone", address: "0x2" }, { kind: "gone", address: "0x3" }]);
        compare(r.state.phase, "idle");
        compare(r.effects, [{ kind: "close", monitor: "eDP-1" }]);
        // every window gone while armed: the timer stops
        r = run(idleState(), [next([item("0x1")]), { kind: "gone", address: "0x1" }]);
        compare(r.effects, [{ kind: "arm" }, { kind: "disarm" }]);
        // idle no-ops
        r = run(idleState(), [{ kind: "commit" }, { kind: "threshold" }, { kind: "gone", address: "0x1" }, { kind: "cycleApp" },
                               { kind: "close" }, next([]), { kind: "next", items: [item("0x1")], monitor: "" }]);
        compare(r.state, S.idle());
        compare(r.effects, []);
    }

    function test_helpers() {
        compare(S.wrap(0, -1, 3), 2);
        compare(S.wrap(2, 1, 3), 0);
        compare(S.wrap(0, 1, 1), 0);
        let w = S.without([item("0x1"), item("0x2")], 1, "0x9");
        compare(w.index, 1);
        w = S.without([item("0x1")], 0, "0x1");
        compare(w, { items: [], index: -1 });
        // rows: a leaving card stays where it was until dropped
        const a = item("0x1"), b = item("0x2"), c = item("0x3");
        let rows = S.rowsFor([], [a, b, c]);
        compare(rows.map(r => r.leaving), [false, false, false]);
        rows = S.rowsFor(rows, [a, c]);
        compare(addrs(rows), ["0x1", "0x2", "0x3"]);
        compare(rows[1].leaving, true);
        rows = S.rowsFor(rows, [c]);
        compare(addrs(rows), ["0x1", "0x2", "0x3"]);
        rows = S.dropRow(rows, "0x2");
        compare(addrs(rows), ["0x1", "0x3"]);
        rows = S.dropRow(rows, "0x3");             // not leaving: stays
        compare(addrs(rows), ["0x1", "0x3"]);
        // a first row leaving goes in front
        compare(addrs(S.rowsFor([{ address: "0x1", item: a, leaving: false }, { address: "0x2", item: b, leaving: false }], [b])),
                ["0x1", "0x2"]);
    }

    function test_geometry() {
        let g = S.geometry(3, 1, t);
        compare(g.width, 3 * 184 + 16);
        compare(g.height, 140 + 16);
        compare(g.scroll, 0);
        // 10 cards: 1856 > 1400, the selection centred, clamped at the ends
        g = S.geometry(10, 5, t);
        compare(g.width, 1400);
        compare(g.contentWidth, 1840);
        compare(g.scroll, 5 * 184 + 92 - 692);
        compare(S.geometry(10, 0, t).scroll, 0);
        compare(S.geometry(10, 9, t).scroll, 1840 - 1384);
        // the rows lag the items: the index is clamped
        compare(S.geometry(0, 1, t).scroll, 0);
        compare(S.geometry(10, 14, t).scroll, 1840 - 1384);
        compare(S.cardX(0, t), 4);
        compare(S.cardX(2, t), 2 * 184 + 4);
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
