.pragma library
// The Deck's main view (surfaces/deck.md §2–§7, §9, §11): the tile records, the sliders, the power
// row, where a status item opens, the main view's rows and keyboard focus, the tile and footer
// menus, the drawer's geometry and height. Pure functions of plain data (S1 decision 1), tested by
// tests/qml/tst_deck_logic.qml.
//
// Tile ids (deck.tiles, 10-settings): "wifi" | "bluetooth" | "dark" | "dnd" | "nightlight" |
//   "awake" | "focus" | "power".
//
// The tile input (Deck reads the services; the services' own names):
//   { wifi: { available, hasWifi, enabled, hardwareEnabled, connected: bool, ssid, strength },
//     bluetooth: { available, enabled, blocked, connected: [{ name, battery }] },
//     dark: { mode: "dark" | "light" | "auto", resolved: "dark" | "light" },
//     dnd: { available, on, until: "" | "HH:mm" },
//     nightlight: { available, active, temperature, schedule: "off" | "sunset" | "custom",
//                   from: "" | "HH:mm" (the next scheduled start while off) },
//     awake: { on },
//     focus: { available, running, minutesLeft },
//     power: { available (the profiles daemon runs), profile: "power-saver" | "balanced" | "performance" } }
//
// A tile record (Tile's inputs plus what its chevron does):
//   { id, glyph, label (the short form of §3), stateText, on: bool, hasPage: bool (a chevron),
//     page: "" | the page id the chevron opens, menu: "" | "dnd" | "focus" (the chevron opens a
//     menu instead), settings: "" | the settings page the chevron opens ("appearance"),
//     disabledReason: "" | why (03 §8: faint, the tooltip says it) }
// A tile that is gone (Bluetooth without an adapter, §11) has no record; the others close up.
//
// The slider input: { volume: { ready, value 0..1.5, muted, max 1 | 1.5, step (audio.step) },
//   mic: { ready, value 0..1, muted }, brightness: { available, value 0..1, step (brightness.step) } }
// A slider record:
//   { id: "volume" | "mic" | "brightness", value (percent), from, to, step (percent),
//     glyph, levelGlyphs: [] | the volume glyphs, valueText ("45", "—" while the device is away,
//     §11), enabled: bool, page: "sound" | "display", pageArgs: {} | { section: "input" } }
//
// The power-row input: { hasBattery, percentage, charging, pluggedIn, timeToEmpty, timeToFull (s),
//   profilesAvailable, profile }
// The power row: { hasBattery, glyph, ink: "main" | "warn" | "crit", text ("64 % · 3 h 10 min
//   left", "64 % · 1 h 05 min to full", "Plugged in", "Fully charged"), profile: "" | "Balanced" }
//
// The main view's rows, top to bottom (the keyboard model; a row exists only while it is shown):
//   [{ id: "tiles0" | "tiles1" | "volume" | "mic" | "brightness" | "media" | "power" | "footer",
//      kind: "tiles" | "slider" | "media" | "power" | "footer",
//      section: "tiles" | "sliders" | "media" | "power" | "footer" (Tab moves between these),
//      items: [item id] (tiles: tile ids; footer: FOOTER ids; the others: [the row id]) }]
// The focus: { row: row id, item: item id }, both "" when nothing is focused (the ring shows only
//   after keyboard navigation, Deck._keyboard).
//
// Where a status item opens (§2, §9): a section target { row: row id, item: item id } of the main
//   view: the row is scrolled into view and the item pulsed (`hover` wash, deck.sectionPulseMs).
//   Status sections (bar.js): "power" | "sound" | "bluetooth" | "network" | "dnd" | "privacy".
//
// A menu row (Menu.model via SurfaceManager.openMenu): { id, label, glyph?, checked?, enabled? }.
//   Menu action ids: "dnd:hour" | "dnd:tomorrow" | "dnd:on" | "dnd:off" | "focus:<minutes>" |
//   "focus:stop" | "capture:region" | "capture:window" | "capture:screen" | "capture:record".
//
// Footer button ids: "settings" | "capture" | "lock" | "session".
//
// Geometry (monitor-local logical px): { x (the body's left edge), y (the bar's bottom edge),
//   width, maxHeight (monitor − bar − edge − deck.maxHeightReserve) }.
