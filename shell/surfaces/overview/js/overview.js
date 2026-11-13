.pragma library
.import "../../../services/js/hypr.js" as H
// The overview of surfaces/overview.md §2 as pure functions: which cards a monitor shows, the
// layout of the dropped bar edge, where each window sits inside its card, the filter, keyboard
// navigation, the drop target of a drag, and the pill → card morph (M-14). Overview.qml feeds it
// Hypr's records; OverviewCard and OverviewWindow draw what comes out.
//
// Inputs are Hypr's plain records (services/js/hypr.js): window records { address, class,
// title, monitor, workspace, x, y, width, height, floating, pinned, fullscreen, hidden,
// focusHistoryId } (x, y, width, height: logical px in Hyprland's global layout) and workspace
// records { id, name, label, monitor, windows, apps, urgent, special, active, focused }; a monitor
// record { name, x, y, width, height, scale, activeWorkspace } where x, y are the monitor's
// logical origin in the global layout and width, height its physical pixels. The monitor's
// logical size comes from the Overview item itself (it covers the monitor), so a rotated
// monitor's transform needs no handling here.
//
// Workspace ids: a card, a selection, a rename, a drag and a drop name workspaces by id. NEW (0)
// is the "new" card; NONE (−1) is "none" everywhere.
//
// A card (one per used or active workspace of the monitor, in id order, then "new"):
//   { kind: "workspace" | "new", id: int (the workspace id; NEW for "new"), name: string ("" none),
//     label: string ("1 · Code", "3", "new"), active: bool (shown on the monitor), windows: int }
//
// A rect: { x, y, width, height }.
//
// The layout of one monitor's overview (overview coordinates = monitor-local logical px;
// tokens surfaces.overview and motion.catalogue.overview):
//   { width, height (the monitor's logical size), scale: card px per logical monitor px
//     (cardScale, or less when the row would not fit), cardWidth, cardHeight, newWidth, gap,
//     top (the bar's lower edge), bodyHeight (from there down to the dropped edge), field: rect,
//     row: rect (the visible strip of cards, x/width inside the frame's edges, height = card +
//     label), labelHeight, labelGap }
//
// A card's slot (slotRect): the card body's rect in overview coordinates with the row's scroll
// applied; its label sits labelGap below it, labelHeight high, as wide as the body.
//
// A window inside its card (card-local px of the slot's body), in drawing order (later is above):
//   { address, x, y, width, height, radius, floating: bool, fullscreen: bool }
// i.e. x = (window.x − monitor.x) × scale, clamped into the card.
//
// A selection: { card: int (workspace id; NEW, NONE), address: string (the selected window, ""
//   when the card itself is selected) }.
//
// The filter's result for a query (empty query: everything matches, nothing is ringed):
//   { active: bool (a query is typed), matched: { address: true } (this monitor's windows that
//     match), cards: { id: true } (cards with a match), first: selection | null (the first match
//     in card order, then reading order), elsewhere: { monitor, count } | null (the monitor with
//     the most matches when none is here) }
//
// A drop: { address, from: int (workspace id), to: int (workspace id; NEW = "new") }.

// The "new" card's id (workspace ids are ≥ 1 for normal workspaces) and "no workspace".
var NEW = 0
var NONE = -1
// The keys navigate() takes.
var DIRECTIONS = ["left", "right", "up", "down"]

// A card's label: "number · name" when the workspace is named, else the number; "new".
function cardLabel(record) {
    invariant(record && isInt(record.id), "cardLabel without a workspace id")
    throw new Error("not implemented")
}

// The cards of `monitor`: its normal workspaces that have windows or are active, in id order,
// then the "new" card (workspace records of hypr.js).
function cardsFor(workspaces, monitor) {
    invariant(Array.isArray(workspaces) && typeof monitor === "string", "cardsFor without workspaces or a monitor")
    // TODO(phase): the result passes checkCards.
    throw new Error("not implemented")
}

// The layout for a monitor of width × height (logical px). geo: { barHeight, edge (the frame's
// side band), padding (the drawer padding), labelGap, labelHeight (bodyStrong line) }; tokens:
// Tokens.surfaces.overview; drop: motion.catalogue.overview.drop (the dropped edge's y). The
// card scale is cardScale, or less when a card row at that scale would not fit between the field
// and the dropped edge (a tall or portrait monitor): the edge stays at `drop`.
function layoutFor(width, height, geo, tokens, drop) {
    invariant(width > 0 && height > 0, "layoutFor " + width + " × " + height)
    invariant(geo && geo.barHeight > 0 && geo.edge >= 0 && geo.padding >= 0 && geo.labelGap >= 0 && geo.labelHeight > 0, "layoutFor geometry incomplete")
    checkTokens(tokens)
    invariant(drop > geo.barHeight, "the dropped edge " + drop + " above the bar")
    // TODO(phase): degenerate sizes are clamped (row.x ≤ width / 2, row.width ≥ 1: the overview is
    // created before its size arrives), so the result always passes checkLayout.
    throw new Error("not implemented")
}

// The index of the card with workspace id `id` in `cards`, or −1.
function cardIndex(cards, id) {
    checkCards(cards)
    invariant(isInt(id), "cardIndex of " + id)
    throw new Error("not implemented")
}

// The width of the card row's content (every card and the gaps between them).
function contentWidth(layout, count) {
    checkLayout(layout)
    invariant(isInt(count) && count >= 0, "contentWidth of " + count)
    throw new Error("not implemented")
}

// Card i's slot (see the header) among `count` cards (the last one is "new"), for the row
// scrolled by `scroll` (content narrower than the row: centred, scroll ignored).
function slotRect(layout, count, i, scroll) {
    checkLayout(layout)
    invariant(isInt(count) && count >= 1 && isInt(i) && i >= 0 && i < count, "slotRect " + i + " of " + count)
    invariant(scroll >= 0, "slotRect scrolled by " + scroll)
    throw new Error("not implemented")
}

// The scroll that keeps card i visible: 0 while the content fits the row (at 1920 px that is
// maxCardsBeforeScroll workspace cards plus "new"); beyond, card i is centred, clamped to the
// content's ends; i = −1 keeps 0.
function scrollFor(layout, count, i) {
    checkLayout(layout)
    invariant(isInt(count) && count >= 0 && isInt(i) && i >= -1 && i < Math.max(1, count), "scrollFor " + i + " of " + count)
    // TODO(phase): the result: 0 ≤ scroll ≤ max(0, contentWidth − row.width).
    throw new Error("not implemented")
}

// The windows of `workspaceId` drawn into its card (window rects, drawing order: tiled below
// floating, older focus below newer; a fullscreen window fills the card; radius windowRadius ×
// scale, at least tokens.windowRadiusMin). monitorRecord: Hypr's record (x, y: the monitor's
// logical origin); tokens: Tokens.surfaces.overview; windowRadius: Tokens.geometry.windowRadius.
function windowRects(windows, monitorRecord, workspaceId, layout, tokens, windowRadius) {
    invariant(Array.isArray(windows), "windowRects without windows")
    invariant(isInt(workspaceId) && workspaceId >= 1, "windowRects of workspace " + workspaceId)
    checkLayout(layout)
    checkTokens(tokens)
    invariant(windowRadius >= 0, "windowRects radius " + windowRadius)
    // TODO(phase): the result: every rect inside the card (0 ≤ x, x + width ≤ cardWidth, the same for y).
    throw new Error("not implemented")
}

// The addresses of a card's window rects in reading order (top to bottom, then left to right).
function readingOrder(rects) {
    invariant(Array.isArray(rects), "readingOrder without rects")
    throw new Error("not implemented")
}

// Whether a window matches a query: title, class or its workspace's name contain it, ignoring
// case (an empty query matches everything).
function matches(window, workspaceName, query) {
    invariant(window && typeof window === "object", "matches without a window")
    invariant(typeof query === "string", "matches with a query that is no string")
    throw new Error("not implemented")
}

// The filter's result (see the header) for `query` over every window (Hypr.windows), the
// workspace records, this monitor's cards and each card's reading order (id → [address]).
function filterFor(query, windows, workspaces, monitor, cards, order) {
    invariant(typeof query === "string" && typeof monitor === "string", "filterFor without a query or monitor")
    invariant(Array.isArray(windows) && Array.isArray(workspaces), "filterFor without windows or workspaces")
    checkCards(cards)
    checkOrder(order)
    // TODO(phase): the result: first is a match on a card here; elsewhere only when nothing matches here.
    throw new Error("not implemented")
}

// The selection after a key (DIRECTIONS): ← → move between cards (a card itself selected), ↑ ↓
// between the selected card's windows in reading order (↑ from the first window: the card
// itself). order: card id → [address] (reading order).
function navigate(selection, direction, cards, order) {
    checkSelection(selection)
    invariant(DIRECTIONS.indexOf(direction) >= 0, "unknown direction " + direction)
    checkCards(cards)
    checkOrder(order)
    // reconcile() has run after every change of the cards and the order, so the selection is one
    // of theirs (reconcile itself takes stale selections).
    invariant(selection.card === NONE || cards.some(function (c) { return c.id === selection.card }), "navigate from card " + selection.card + ", which is gone")
    invariant(selection.address === "" || (order[selection.card] || []).indexOf(selection.address) >= 0,
              "navigate from window " + selection.address + ", which is not on card " + selection.card)
    // TODO(phase): the result passes checkSelection and names a card (or NONE without cards).
    throw new Error("not implemented")
}

// The selection when the overview opens: the card of args.workspace (Rename…), else the active
// workspace's card with the focused window selected when it is there, else the first card.
// args: the overview's open args { workspace?, rename?, query? } (query: set by the caller,
// filter.first then wins). focusedAddress: the window focused when the overview opened.
function initialSelection(cards, order, args, focusedAddress) {
    checkCards(cards)
    checkOrder(order)
    invariant(args === undefined || args === null || typeof args === "object", "initialSelection args " + args)
    invariant(typeof focusedAddress === "string", "initialSelection without a focused address")
    throw new Error("not implemented")
}

// A selection made valid again after the cards or windows changed (a window closed or moved, a
// workspace emptied and its card gone): the same card and window when both still exist; the
// card alone when its window left it; else the card now at the old card's position (the one
// before it when it was the last); NONE only without cards.
function reconcile(selection, previousCards, cards, order) {
    checkSelection(selection)
    checkCards(previousCards)
    checkCards(cards)
    checkOrder(order)
    // TODO(phase): the result names a card of `cards` (NONE only without cards) and a window of it.
    throw new Error("not implemented")
}

// The first free workspace of `monitor` for "new" (a drop on it, Shift+Enter, Enter or a click
// on it, which go to that empty workspace): the first of its fixed ids
// (hypr.js fixedIds) that has no window and is not a card; without fixed ids (or all taken),
// the first id above 10 that no workspace uses. monitorNames in Hyprland's order.
function firstFree(workspaces, cards, monitorNames, monitor) {
    invariant(Array.isArray(workspaces) && Array.isArray(monitorNames), "firstFree without workspaces or monitors")
    checkCards(cards)
    // a monitor missing from monitorNames (Hyprland's list lags a hotplug) has no fixed ids
    invariant(typeof monitor === "string", "firstFree without a monitor")
    // TODO(phase): the result is ≥ 1, has no window and is no card.
    throw new Error("not implemented")
}

// The card under an overview point while dragging: the workspace id (NEW for "new"), or NONE.
function dropTarget(layout, cards, scroll, x, y) {
    checkLayout(layout)
    checkCards(cards)
    invariant(scroll >= 0 && isNum(x) && isNum(y), "dropTarget at " + x + ", " + y + " scrolled " + scroll)
    throw new Error("not implemented")
}

// The workspace id of a digit key with no text typed: "1"–"9" → 1–9, "0" → 10; NONE otherwise.
function digitWorkspace(text) {
    invariant(typeof text === "string", "digitWorkspace of " + text)
    throw new Error("not implemented")
}

// The rectangle between a (t = 0) and b (t = 1).
function lerpRect(a, b, t) {
    checkRect(a)
    checkRect(b)
    // t may overshoot 1 a little (the drop's spring)
    invariant(isNum(t), "lerpRect at " + t)
    throw new Error("not implemented")
}

// Where a card comes from in M-14: its pill's rectangle (Bar.pillRects, monitor coordinates)
// when the strip has one, else a zero-width rectangle at the right end of the pills (the "new"
// card, a workspace with no pill), else at the row's centre in the bar (layout.top: the bar's
// lower edge).
function pillRect(pillRects, card, layout) {
    invariant(Array.isArray(pillRects), "pillRect without the pills")
    invariant(card && isInt(card.id), "pillRect without a card")
    checkLayout(layout)
    throw new Error("not implemented")
}

// Invariants (phase 6): they throw "overview invariant: …". The callers' arguments, the layout,
// the cards and the selection are checked; Hyprland's records are taken as they come (clamped
// into the card, never refused).
function invariant(cond, message) { if (!cond) throw new Error("overview invariant: " + message) }
function isNum(n) { return typeof n === "number" && isFinite(n) }
function isInt(n) { return isNum(n) && Math.floor(n) === n }

// Tokens.surfaces.overview as layout and windows read them.
function checkTokens(t) {
    invariant(t && t.cardScale > 0 && t.cardHeight > 0 && t.fieldHeight > 0 && t.fieldWidth > 0 && t.cardGap >= 0
              && t.newCardWidth > 0 && t.windowRadiusMin >= 0, "surfaces.overview tokens incomplete")
}

// A layout (see the header): positive sizes, the row inside the monitor.
function checkLayout(l) {
    invariant(l && l.width > 0 && l.height > 0 && l.scale > 0 && l.cardWidth > 0 && l.cardHeight > 0 && l.newWidth > 0,
              "layout without sizes")
    invariant(l.row && l.row.x >= 0 && l.row.width > 0 && l.row.x + l.row.width <= l.width, "the card row outside the monitor")
    invariant(l.bodyHeight > 0 && l.top >= 0, "layout without the dropped body")
}

// The cards (see the header): workspaces in ascending id order, each once, then exactly one
// "new" card last (an empty list only before the first cardsFor).
function checkCards(cards) {
    invariant(Array.isArray(cards), "cards is not a list")
    for (var i = 0; i < cards.length; i++) {
        var c = cards[i], last = i === cards.length - 1
        invariant(c && (c.kind === "workspace" || c.kind === "new") && isInt(c.id), "card " + i + " malformed")
        if (last) invariant(c.kind === "new" && c.id === NEW, "the last card is not \"new\"")
        else invariant(c.kind === "workspace" && c.id >= 1 && (i === 0 || c.id > cards[i - 1].id), "card " + c.id + " out of order")
    }
}

// A selection: a card id (NEW, NONE or a workspace) and a window address ("" for the card).
function checkSelection(s) {
    invariant(s && isInt(s.card) && s.card >= NONE && typeof s.address === "string", "selection malformed")
    invariant(s.card >= 1 || s.address === "", "a window selected on card " + s.card)
}

// The reading order: workspace id → list of addresses.
function checkOrder(order) {
    invariant(order && typeof order === "object", "order is not a map")
    for (var id in order) invariant(Array.isArray(order[id]), "order of " + id + " is not a list")
}

// A rect with finite numbers and no negative size.
function checkRect(r) {
    invariant(r && isNum(r.x) && isNum(r.y) && isNum(r.width) && isNum(r.height) && r.width >= 0 && r.height >= 0, "rect malformed")
}
