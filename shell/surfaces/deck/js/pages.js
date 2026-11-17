.pragma library
// The Deck's pages (surfaces/deck.md §8): the page records, the Wi-Fi and Bluetooth lists, the
// sound sections, the battery details, the display and night-light texts, a page's keyboard rows.
// Pure functions of plain data, tested by tests/qml/tst_deck_pages.qml.
//
// Page ids: "network" (Wi-Fi) | "bluetooth" | "sound" | "display" | "power": the status sections
//   that have a page (bar.js) plus "display" (the brightness chevron, the Night light chevron).
// A page record: { id, title, switchName: "" | the header switch's accessible name }.
//
// ── Wi-Fi ──────────────────────────────────────────────────────────────────────────────────────
// Input: Network.networks (Wi-Fi records, services/js/network.js), Network.attempt, the page's
//   expanded row.
// The list: [{ id: "current" | "known" | "other" | "more", title: "" | "Known networks" |
//   "Other networks", rows: [Wi-Fi row] }] (sections without rows are left out; "more" holds the
//   one "Other…" row for a hidden network).
// A Wi-Fi row: { id: "wifi:<ssid>" | "wifi:other", ssid, glyph (strength), secure: bool,
//   subtitle ("Connected", "Connecting…", "Wrong password", "Saved", ""), current: bool,
//   kind: "network" | "other", enterprise: bool }
// An expansion (WifiPage.expanded): { id: row id, mode: "details" (the current network: IP,
//   speed, Forget, Share, Disconnect) | "password" (a secured unknown network) | "share" (the QR
//   code) | "hidden" (Other…: name and password) | "enterprise" (Open in network settings) }, or null.
// A VPN row: { id: "vpn:<name>", name, active: bool, glyph }.
//
// ── Bluetooth ──────────────────────────────────────────────────────────────────────────────────
// Input: Bt.devices (device records, services/js/bluetooth.js), Bt.discovering, Bt.pairing.
// The list: [{ id: "connected" | "paired" | "nearby", title: "" | "Paired devices" | "Nearby",
//   rows: [device row] }]
// A device row: { id: "bt:<address>", address, name, glyph, subtitle ("Connected · 70 %",
//   "Connecting…", "Paired", "Pairing…", ""), connected: bool, paired: bool, busy: bool }
// The pairing view of a row (Bt.pairing of that device): { phase: "pairing" | "confirm" (six
//   digits, Confirm / Cancel) | "pin" (a field) | "display" (type this passkey on the device) |
//   "failed", passkey: "" | "123456", error: "" }.
// A device menu row: Menu rows "bt:disconnect" | "bt:connect" | "bt:forget" (risk, confirm) |
//   "bt:rename" | "bt:trust" | "bt:untrust".
//
// ── Sound ──────────────────────────────────────────────────────────────────────────────────────
// Input: Audio.sinks, Audio.sources, Audio.streams (records of services/js/sound.js).
// The page: { outputs: [device row], inputs: [device row], apps: [stream row] }
// A device row: { id: "sink:<id>" | "source:<id>", nodeId, title, glyph, current: bool (the
//   default device), hasProfiles: bool, volume 0..1.5, muted }
// A stream row: { id: "stream:<id>", nodeId, app, icon, volume, muted, input: bool }
// A profile menu row: { id: "profile:<index>", label, checked }
//
// ── Display ────────────────────────────────────────────────────────────────────────────────────
// The night-light texts: { state ("Off", "4000 K", "Auto · from 17:06"), schedule: "off" |
//   "sunset" | "custom", sun: "" | "Sunset 16:22 · sunrise 07:48" }
// An external monitor row: { id: "ddc:<bus>", name (the connector, "DP-1"), value 0..100 }
//
// ── Power ──────────────────────────────────────────────────────────────────────────────────────
// Battery details: [{ label, value }] in this order, each only when known: "Charge" ("64 %"),
//   "State" ("Charging", "Discharging", "Fully charged", "Not charging"), "Time left" / "Time to
//   full", "Energy rate" ("8.4 W"), "Health" ("93 %"), "Cycles" ("112").
// An idle stepper: { key: "idle.lockAfter" | "idle.screenOffAfter", label, minutes (0 = never),
//   text ("5 min", "Never") }; IDLE_STEPS the minute values it walks through.
//
// ── Keyboard ───────────────────────────────────────────────────────────────────────────────────
// A page's focusable rows, top to bottom: [{ id, kind: "switch" | "row" | "slider" | "segmented"
//   | "field" | "button" | "stepper" }]; the page focus is a row id ("" none). ↑ ↓ move,
//   Enter activates, Space toggles the header switch or a row's switch, Shift+Enter opens a row's
//   menu, ← → move a slider, a segmented control or a stepper.
