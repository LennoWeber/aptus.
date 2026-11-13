.pragma library
// The overview of surfaces/overview.md §2 as pure functions: which cards a monitor shows, the
// layout of the dropped bar edge, where each window sits inside its card, the filter, keyboard
// navigation, the drop target of a drag, and the pill → card morph (M-14). Overview.qml feeds it
// Hypr's records; OverviewCard and OverviewWindow draw what comes out.
//
// Inputs are Hypr's plain records (services/js/hypr.js): window records { address, class,
// title, monitor, workspace, x, y, width, height, floating, pinned, fullscreen, hidden,
// focusHistoryId } and workspace records { id, name, label, monitor, windows, apps, urgent,
// special, active, focused }; a monitor record { name, x, y, width, height, scale,
// activeWorkspace } (pixels; the logical size is width / scale × height / scale).
//
// A card (one per used or active workspace of the monitor, in id order, then "new"):
//   { kind: "workspace" | "new", id: int (the workspace id; 0 for "new"), name: string ("" none),
//     label: string ("1 · Code", "3", "new"), active: bool (shown on the monitor), windows: int }
//
// The layout of one monitor's overview (monitor-local logical px; tokens surfaces.overview and
// motion.catalogue.overview):
//   { scale: card px per monitor px (cardScale), cardWidth, cardHeight, newWidth, gap,
//     bodyHeight (from the bar's lower edge down to the dropped edge), field: rect, row: rect (the
//     visible strip of cards, x/width inside the frame's edges), labelHeight, labelGap }
// where a rect is { x, y, width, height }.
//
// A window inside its card (card-local px), in drawing order (later is above):
//   { address, x, y, width, height, radius, floating: bool, fullscreen: bool }
//
// A selection: { card: int (index into the cards, -1 none), window: string (address, "" when
//   the card itself is selected) }.
//
// The filter's result for a query (empty query: everything matches, nothing is ringed):
//   { active: bool (a query is typed), matched: { address: true } (this monitor's windows that
//     match), cards: { id: true } (cards with a match), first: selection | null (the first match
//     in card order, then reading order), elsewhere: { monitor, count } | null (the monitor with
//     the most matches when none is here) }
//
// A drop: { address, from: int (workspace id), to: int (workspace id; 0 = "new") }.
