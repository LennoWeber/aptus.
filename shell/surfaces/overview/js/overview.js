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
//   { scale: card px per logical monitor px (cardScale), cardWidth, cardHeight, newWidth, gap,
//     bodyHeight (from the bar's lower edge down to the dropped edge), field: rect, row: rect (the
//     visible strip of cards, x/width inside the frame's edges, height = card + label),
//     labelHeight, labelGap }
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
function cardLabel(record) { throw new Error("not implemented") }

// The cards of `monitor`: its normal workspaces that have windows or are active, in id order,
// then the "new" card (workspace records of hypr.js).
function cardsFor(workspaces, monitor) { throw new Error("not implemented") }

// The layout for a monitor of width × height (logical px) showing `count` cards (the "new" card
// included). geo: { barHeight, edge (the frame's side band), labelHeight (bodyStrong line) };
// tokens: Tokens.surfaces.overview; drop: motion.catalogue.overview.drop (the edge's y).
function layoutFor(width, height, count, geo, tokens, drop) { throw new Error("not implemented") }

// The index of the card with workspace id `id` in `cards`, or −1.
function cardIndex(cards, id) { throw new Error("not implemented") }

// The width of the card row's content (every card and the gaps between them).
function contentWidth(layout, count) { throw new Error("not implemented") }

// Card i's slot (see the header) among `count` cards (the last one is "new"), for the row
// scrolled by `scroll` (content narrower than the row: centred, scroll ignored).
function slotRect(layout, count, i, scroll) { throw new Error("not implemented") }

// The scroll that keeps card i visible: 0 while everything fits; beyond maxCardsBeforeScroll the
// selected card is centred, clamped to the content's ends.
function scrollFor(layout, count, i) { throw new Error("not implemented") }

// The windows of `workspaceId` drawn into its card (window rects, drawing order: tiled below
// floating, older focus below newer; a fullscreen window fills the card; radius windowRadius ×
// scale, at least tokens.windowRadiusMin). monitor: Hypr's record (x, y: the monitor's logical
// origin); tokens: Tokens.surfaces.overview; windowRadius: Tokens.geometry.windowRadius.
function windowRects(windows, monitor, workspaceId, layout, tokens, windowRadius) { throw new Error("not implemented") }

// The addresses of a card's window rects in reading order (top to bottom, then left to right).
function readingOrder(rects) { throw new Error("not implemented") }

// Whether a window matches a query: title, class or its workspace's name contain it, ignoring
// case (an empty query matches everything).
function matches(window, workspaceName, query) { throw new Error("not implemented") }

// The filter's result (see the header) for `query` over every window (Hypr.windows), the
// workspace records, this monitor's cards and each card's reading order (id → [address]).
function filterFor(query, windows, workspaces, monitor, cards, order) { throw new Error("not implemented") }

// The selection after a key (DIRECTIONS): ← → move between cards (a card itself selected), ↑ ↓
// between the selected card's windows in reading order (↑ from the first window: the card
// itself). order: card id → [address] (reading order).
function navigate(selection, direction, cards, order) { throw new Error("not implemented") }

// The selection when the overview opens: the card of args.workspace (Rename…), else the active
// workspace's card with the focused window selected when it is there, else the first card.
function initialSelection(cards, order, args, focusedAddress) { throw new Error("not implemented") }

// The first free workspace of `monitor` for a drop on "new": the first of its fixed ids
// (hypr.js fixedIds) that has no window and is not a card; without fixed ids (or all taken),
// the first id above 10 that no workspace uses. monitorNames in Hyprland's order.
function firstFree(workspaces, cards, monitorNames, monitor) { throw new Error("not implemented") }

// The card under an overview point while dragging: the workspace id (NEW for "new"), or NONE.
function dropTarget(layout, cards, scroll, x, y) { throw new Error("not implemented") }

// The workspace id of a digit key with no text typed: "1"–"9" → 1–9, "0" → 10; NONE otherwise.
function digitWorkspace(text) { throw new Error("not implemented") }

// The rectangle between a (t = 0) and b (t = 1).
function lerpRect(a, b, t) { throw new Error("not implemented") }

// Where card i comes from in M-14: its pill's rectangle (Bar.pillRects, monitor coordinates)
// when the strip has one, else a zero-width rectangle at the right end of the pills (the "new"
// card, a workspace with no pill), else at the row's centre on the bar.
function pillRect(pillRects, card, layout) { throw new Error("not implemented") }
