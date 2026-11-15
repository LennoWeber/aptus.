// The overview's logic (surfaces/overview/js/overview.js, surfaces/overview.md §2).
import QtQuick
import QtTest
import "../../shell/surfaces/overview/js/overview.js" as O

TestCase {
    name: "overviewlogic"

    readonly property var t: ({ fieldHeight: 40, fieldWidth: 480, cardWidth: 304, cardHeight: 171, cardScale: 0.158,
                                cardGap: 16, maxCardsBeforeScroll: 5, windowRadiusMin: 4, newCardWidth: 136,
                                liveThumbMax: 10 })
    readonly property var geo: ({ barHeight: 32, edge: 6, padding: 16, labelGap: 6, labelHeight: 19 })
    // A layout as layoutFor gives it for 1920 × 1080 (written out: the stub has no body yet).
    readonly property var layout: ({ width: 1920, height: 1080, scale: 304 / 1920, cardWidth: 304, cardHeight: 171, newWidth: 136,
                                     gap: 16, top: 32, bodyHeight: 298, field: { x: 720, y: 48, width: 480, height: 40 },
                                     row: { x: 22, y: 104, width: 1876, height: 196 }, labelHeight: 19, labelGap: 6 })
    readonly property var cards: [{ kind: "workspace", id: 1, name: "", label: "1", active: true, windows: 1 },
                                  { kind: "new", id: 0, name: "", label: "new", active: false, windows: 0 }]

    // Hypr records (hypr.js)
    function ws(id, extra) {
        return Object.assign({ id: id, name: "", label: String(id), monitor: "eDP-1", windows: 1, special: false, active: false },
                             extra || {})
    }
    function win(a, wsId, x, y, w, h, extra) {
        return Object.assign({ address: a, "class": "kitty", title: "t" + a, workspace: wsId, x: x, y: y, width: w, height: h,
                               floating: false, fullscreen: false, hidden: false, focusHistoryId: 1 }, extra || {})
    }
    function wsCards(ids) {
        return ids.map(id => ({ kind: "workspace", id: id, name: "", label: String(id), active: false, windows: 1 }))
                  .concat([{ kind: "new", id: 0, name: "", label: "new", active: false, windows: 0 }])
    }

    function test_cards() {
        const list = [ws(3), ws(1, { name: "Code", active: true }), ws(2, { windows: 0 }), ws(4, { windows: 0, active: true }),
                      ws(6, { monitor: "DP-1" }), ws(-98, { special: true, name: "special:scratch" })];
        const c = O.cardsFor(list, "eDP-1");
        compare(c.map(x => x.id), [1, 3, 4, 0]);
        compare(c[0].label, "1 · Code");
        compare(c[0].active, true);
        compare(c[3].kind, "new");
        compare(O.cardsFor([], "eDP-1").map(x => x.kind), ["new"]);
        compare(O.cardIndex(c, 4), 2);
        compare(O.cardIndex(c, 9), -1);
    }

    function test_layout() {
        const l = O.layoutFor(1920, 1080, geo, t, 330);
        compare(l, layout);
        // portrait: the cards shrink so the row still ends above the dropped edge
        const p = O.layoutFor(1080, 1920, geo, t, 330);
        verify(p.scale < 0.158);
        verify(p.row.y + p.row.height <= 330 - geo.padding + 1);
        compare(p.bodyHeight, 298);
        // not sized yet: still a valid layout
        const z = O.layoutFor(1, 1, geo, t, 330);
        verify(z.row.width >= 1 && z.row.x + z.row.width <= 1);
    }

    function test_row_slots_and_scroll() {
        compare(O.contentWidth(layout, 3), 2 * 320 + 136);
        compare(O.contentWidth(layout, 0), 0);
        // fits: centred, scroll ignored
        let s = O.slotRect(layout, 3, 0, 50);
        compare(s, { x: 22 + (1876 - 776) / 2, y: 104, width: 304, height: 171 });
        compare(O.slotRect(layout, 3, 2, 0).width, 136);
        compare(O.scrollFor(layout, 3, 2), 0);
        // 8 cards: 2376 > 1876, card 4 centred, the ends clamped
        compare(O.scrollFor(layout, 8, 4), 4 * 320 + 152 - 938);
        compare(O.scrollFor(layout, 8, 0), 0);
        compare(O.scrollFor(layout, 8, 7), 2376 - 1876);
        compare(O.scrollFor(layout, 8, -1), 0);
        compare(O.slotRect(layout, 8, 1, 100).x, 22 - 100 + 320);
        // the drop target under a point
        compare(O.dropTarget(layout, wsCards([1, 2]), 0, s.x + 10, 150), 1);
        compare(O.dropTarget(layout, wsCards([1, 2]), 0, s.x + 2 * 320 + 10, 150), 0);
        compare(O.dropTarget(layout, wsCards([1, 2]), 0, s.x - 5, 150), -1);
        compare(O.dropTarget(layout, wsCards([1, 2]), 0, s.x + 10, 40), -1);
    }

    function test_window_rects() {
        const sx = 304 / 1920, sy = 171 / 1080;
        const list = [win("0x1", 1, 0, 32, 960, 1048, { focusHistoryId: 0 }), win("0x2", 1, 960, 32, 960, 1048, { focusHistoryId: 2 }),
                      win("0x3", 1, 400, 300, 600, 400, { floating: true }), win("0x4", 2, 0, 0, 100, 100),
                      win("0x5", 1, 0, 0, 10, 10, { hidden: true }), win("0x6", 1, -500, 900, 3000, 400, { focusHistoryId: 3 })];
        const r = O.windowRects(list, { x: 0, y: 0 }, 1, layout, t, 10);
        // tiled below floating; among tiled, the older focus (higher id) below
        compare(r.map(x => x.address), ["0x6", "0x2", "0x1", "0x3"]);
        fuzzyCompare(r[2].y, 32 * sy, 1e-6);
        fuzzyCompare(r[2].width, 960 * sx, 1e-6);
        compare(r[3].floating, true);
        compare(r[2].radius, 4);                   // 10 × 0.158 < windowRadiusMin
        // clamped into the card
        compare(r[0].x, 0);
        verify(r[0].x + r[0].width <= 304 && r[0].y + r[0].height <= 171);
        // a monitor elsewhere in the layout, and a fullscreen window filling the card
        const f = O.windowRects([win("0x7", 3, 1920, 0, 1920, 1080, { fullscreen: true }), win("0x8", 3, 2880, 540, 960, 540)],
                                { x: 1920, y: 0 }, 3, layout, t, 10);
        compare(f[1], { address: "0x7", x: 0, y: 0, width: 304, height: 171, radius: 4, floating: false, fullscreen: true });
        fuzzyCompare(f[0].x, 960 * sx, 1e-6);
        // reading order: top to bottom, then left to right
        compare(O.readingOrder([{ address: "0xb", x: 50, y: 2 }, { address: "0xa", x: 0, y: 0 }, { address: "0xc", x: 0, y: 80 }]),
                ["0xa", "0xb", "0xc"]);
    }

    function test_filter() {
        verify(O.matches({ title: "Firefox — Docs", "class": "firefox" }, "", "docs"));
        verify(O.matches({ title: "x", "class": "Kitty" }, "", "KIT"));
        verify(O.matches({ title: "x", "class": "y" }, "Code", "cod"));
        verify(O.matches({ title: "x" }, "", " "));
        verify(!O.matches({ title: "x", "class": "y" }, "", "z"));
        const records = [ws(1, { name: "Code" }), ws(2), ws(6, { monitor: "DP-1" }), ws(7, { monitor: "HDMI-A-1" })];
        const windows = [win("0x1", 1, 0, 0, 1, 1, { title: "vim" }), win("0x2", 2, 0, 0, 1, 1, { title: "mail" }),
                         win("0x3", 2, 0, 0, 1, 1, { title: "vim notes" }), win("0x6", 6, 0, 0, 1, 1, { title: "zed" }),
                         win("0x7", 7, 0, 0, 1, 1, { title: "zed 2" }), win("0x8", 7, 0, 0, 1, 1, { title: "zed 3" })];
        const cards = O.cardsFor(records, "eDP-1");     // card 1 named "Code"
        const order = { 1: ["0x1"], 2: ["0x2", "0x3"] };
        let f = O.filterFor("", windows, records, "eDP-1", cards, order);
        compare(f.active, false);
        compare(f.first, null);
        f = O.filterFor("VIM", windows, records, "eDP-1", cards, order);
        compare(f.matched, { "0x1": true, "0x3": true });
        compare(f.cards, { 1: true, 2: true });
        compare(f.first, { card: 1, address: "0x1" });
        compare(f.elsewhere, null);
        f = O.filterFor("code", windows, records, "eDP-1", cards, order);
        compare(f.first, { card: 1, address: "0x1" });
        // nothing here: the monitor with the most matches
        f = O.filterFor("zed", windows, records, "eDP-1", cards, order);
        compare(f.first, null);
        compare(f.elsewhere, { monitor: "HDMI-A-1", count: 2 });
    }

    function test_navigation_and_selection() {
        const cards = wsCards([1, 3]);
        const order = { 1: ["0x1", "0x2"], 3: [] };
        compare(O.navigate({ card: 1, address: "" }, "right", cards, order), { card: 3, address: "" });
        compare(O.navigate({ card: 0, address: "" }, "right", cards, order), { card: 0, address: "" });
        compare(O.navigate({ card: 1, address: "0x2" }, "left", cards, order), { card: 1, address: "" });
        compare(O.navigate({ card: 1, address: "" }, "down", cards, order), { card: 1, address: "0x1" });
        compare(O.navigate({ card: 1, address: "0x1" }, "down", cards, order), { card: 1, address: "0x2" });
        compare(O.navigate({ card: 1, address: "0x2" }, "down", cards, order), { card: 1, address: "0x2" });
        compare(O.navigate({ card: 1, address: "0x2" }, "up", cards, order), { card: 1, address: "0x1" });
        compare(O.navigate({ card: 1, address: "0x1" }, "up", cards, order), { card: 1, address: "" });
        compare(O.navigate({ card: 3, address: "" }, "down", cards, order), { card: 3, address: "" });
        compare(O.navigate({ card: -1, address: "" }, "left", cards, order), { card: 1, address: "" });
        compare(O.navigate({ card: -1, address: "" }, "left", [], {}), { card: -1, address: "" });
        // opening
        const active = [{ kind: "workspace", id: 1, name: "", label: "1", active: false, windows: 2 },
                        { kind: "workspace", id: 3, name: "", label: "3", active: true, windows: 1 }, cards[2]];
        const ord = { 1: ["0x1", "0x2"], 3: ["0x5"] };
        compare(O.initialSelection(active, ord, {}, "0x5"), { card: 3, address: "0x5" });
        compare(O.initialSelection(active, ord, null, "0x1"), { card: 3, address: "" });
        compare(O.initialSelection(active, ord, { workspace: 1, rename: true }, "0x5"), { card: 1, address: "" });
        compare(O.initialSelection(active, ord, { workspace: 8 }, "0x5"), { card: 3, address: "0x5" });
        compare(O.initialSelection(cards, order, {}, ""), { card: 1, address: "" });
        compare(O.initialSelection([], {}, {}, ""), { card: -1, address: "" });
        // after a change
        compare(O.reconcile({ card: 1, address: "0x2" }, cards, cards, order), { card: 1, address: "0x2" });
        compare(O.reconcile({ card: 1, address: "0x9" }, cards, cards, order), { card: 1, address: "" });
        compare(O.reconcile({ card: 1, address: "0x2" }, cards, wsCards([3]), order), { card: 3, address: "" });
        compare(O.reconcile({ card: 3, address: "" }, wsCards([1, 2, 3]), wsCards([1, 2]), order), { card: 0, address: "" });
        compare(O.reconcile({ card: 2, address: "" }, wsCards([1, 2]), wsCards([1]), {}), { card: 0, address: "" });
        compare(O.reconcile({ card: 2, address: "" }, wsCards([2]), [], {}), { card: -1, address: "" });
    }

    function test_first_free_digits_lerp_pills() {
        // eDP-1 alone holds 1–10: 1 has windows, 2 is the active empty card, 3 exists empty
        const list = [ws(1), ws(2, { windows: 0, active: true }), ws(3, { windows: 0 })];
        const cards = O.cardsFor(list, "eDP-1");
        compare(O.firstFree(list, cards, ["eDP-1"], "eDP-1"), 3);
        // DP-1 primary: 1–5 on DP-1, 6–10 on eDP-1
        compare(O.firstFree([ws(6), ws(7)], wsCards([6, 7]), ["DP-1", "eDP-1"], "eDP-1"), 8);
        compare(O.firstFree([ws(1)], wsCards([1]), ["DP-1", "eDP-1"], "DP-1"), 2);
        // a third monitor (no fixed ids), and one Hyprland does not list yet: above 10
        compare(O.firstFree([ws(11, { monitor: "HDMI-A-1" })], [], ["DP-1", "eDP-1", "HDMI-A-1"], "HDMI-A-1"), 12);
        compare(O.firstFree([], [], ["eDP-1"], "DP-2"), 11);
        compare(O.digitWorkspace("1"), 1);
        compare(O.digitWorkspace("0"), 10);
        compare(O.digitWorkspace("a"), -1);
        compare(O.digitWorkspace("12"), -1);
        compare(O.digitWorkspace(""), -1);
        const a = { x: 0, y: 0, width: 10, height: 20 }, b = { x: 100, y: 50, width: 30, height: 40 };
        compare(O.lerpRect(a, b, 0), a);
        compare(O.lerpRect(a, b, 1), b);
        compare(O.lerpRect(a, b, 0.5), { x: 50, y: 25, width: 20, height: 30 });
        const pills = [{ workspace: 1, x: 100, y: 4, width: 24, height: 24 }, { workspace: 3, x: 130, y: 4, width: 40, height: 24 }];
        compare(O.pillRect(pills, { id: 3 }, layout), { x: 130, y: 4, width: 40, height: 24 });
        compare(O.pillRect(pills, { id: 0 }, layout), { x: 170, y: 4, width: 0, height: 24 });
        compare(O.pillRect([], { id: 1 }, layout), { x: 22 + 938, y: 16, width: 0, height: 0 });
    }

    // An invariant of the overview refuses the call (any other exception is not a refusal).
    function refuses(f) {
        try { f() } catch (e) { return String(e.message).indexOf("overview invariant:") === 0 }
        return false
    }

    // No invariant refuses the call (it may still throw for another reason, e.g. a stub).
    function accepts(f) {
        try { f() } catch (e) { return String(e.message).indexOf("overview invariant:") !== 0 }
        return true
    }

    function test_invariants_take_legal_calls() {
        const none = { card: -1, address: "" }
        verify(accepts(() => O.cardIndex([], 1)))
        verify(accepts(() => O.navigate(none, "right", [], {})))
        verify(accepts(() => O.navigate({ card: 1, address: "0x1" }, "down", cards, { 1: ["0x1"] })))
        verify(accepts(() => O.navigate({ card: 0, address: "" }, "left", cards, {})))
        // reconcile takes a stale selection (its card gone)
        verify(accepts(() => O.reconcile({ card: 7, address: "0x9" }, cards, cards, {})))
        verify(accepts(() => O.slotRect(layout, 1, 0, 0)))
        verify(accepts(() => O.scrollFor(layout, 0, -1)))
        // the drop's spring overshoots
        verify(accepts(() => O.lerpRect({ x: 0, y: 0, width: 10, height: 4 }, { x: 5, y: 5, width: 30, height: 20 }, 1.03)))
        // a portrait monitor, and a monitor that Hyprland's list does not know yet
        verify(accepts(() => O.layoutFor(1080, 1920, geo, t, 330)))
        verify(accepts(() => O.firstFree([], cards, ["eDP-1"], "DP-1")))
        verify(accepts(() => O.dropTarget(layout, cards, 0, -40, 2000)))
    }

    function test_invariants_reject_broken_state() {
        // layout inputs
        verify(refuses(() => O.layoutFor(0, 1080, geo, t, 330)))
        verify(refuses(() => O.layoutFor(1920, 1080, geo, t, 20)))
        verify(refuses(() => O.layoutFor(1920, 1080, geo, { cardScale: 0.158 }, 330)))
        verify(refuses(() => O.contentWidth({ width: 1920 }, 2)))
        // cards: order, the "new" card last
        verify(refuses(() => O.cardIndex([cards[1], cards[0]], 1)))
        verify(refuses(() => O.cardIndex([cards[0]], 1)))
        verify(refuses(() => O.cardIndex([cards[0], cards[0], cards[1]], 1)))
        // slots and scroll
        verify(refuses(() => O.slotRect(layout, 2, 2, 0)))
        verify(refuses(() => O.slotRect(layout, 2, 0, -5)))
        verify(refuses(() => O.scrollFor(layout, 2, 2)))
        // selections and navigation
        verify(refuses(() => O.navigate({ card: 0, address: "0x1" }, "left", cards, {})))
        verify(refuses(() => O.navigate({ card: 1, address: "" }, "back", cards, {})))
        verify(refuses(() => O.reconcile({ card: 1 }, cards, cards, {})))
        verify(refuses(() => O.navigate({ card: 1, address: "" }, "left", cards, { 1: "0x1" })))
        // the rest
        verify(refuses(() => O.windowRects([], null, 0, layout, t, 10)))
        verify(refuses(() => O.firstFree([], cards, ["eDP-1"], null)))
        verify(refuses(() => O.navigate({ card: 4, address: "" }, "left", cards, {})))
        verify(refuses(() => O.navigate({ card: 1, address: "0x2" }, "up", cards, { 1: ["0x1"] })))
        verify(refuses(() => O.navigate({ card: -5, address: "" }, "up", cards, {})))
        verify(refuses(() => O.lerpRect({ x: 0, y: 0, width: 1, height: 1 }, { x: 0, y: 0, width: 1, height: 1 }, "0.5")))
        verify(refuses(() => O.dropTarget(layout, cards, 0, null, 3)))
        verify(refuses(() => O.matches({ title: "a" }, "", null)))
        verify(refuses(() => O.digitWorkspace(1)))
        verify(refuses(() => O.lerpRect({ x: 0, y: 0, width: -1, height: 0 }, { x: 0, y: 0, width: 1, height: 1 }, 0.5)))
        verify(refuses(() => O.pillRect(null, cards[0], layout)))
    }
}
