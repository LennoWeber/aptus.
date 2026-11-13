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
    readonly property var layout: ({ width: 1920, height: 1080, scale: 0.158, cardWidth: 304, cardHeight: 171, newWidth: 136,
                                     gap: 16, top: 32, bodyHeight: 298, field: { x: 720, y: 48, width: 480, height: 40 },
                                     row: { x: 22, y: 104, width: 1876, height: 196 }, labelHeight: 19, labelGap: 6 })
    readonly property var cards: [{ kind: "workspace", id: 1, name: "", label: "1", active: true, windows: 1 },
                                  { kind: "new", id: 0, name: "", label: "new", active: false, windows: 0 }]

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
