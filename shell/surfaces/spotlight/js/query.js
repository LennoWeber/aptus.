.pragma library
// The query grammar of surfaces/spotlight.md §3–§4: scope prefixes and their chips, and the
// plain-text patterns of the everything scope. Pure: Spotlight.qml calls parse() on every edit.
//
// Scopes: "" (everything), "files", "clipboard", "emoji", "run", "jot", "keys". A prefix engages
// its scope as the first character of the field (`/ : > + ?`; `v` only as `v `); the chip takes the
// prefix and the field keeps the rest (decision 10 of the S4 plan). `= `, `ws ` and web shortcuts
// stay in the text and narrow the rows without a chip.
//
// A Scope record (SCOPES): { id, prefix: string, label: string (the chip), glyph: string,
//   hint: string (the footer hint in the empty view), placeholder: string }
//
// A Parsed query:
//   { raw: string (the field text as typed, prefix included when no chip took it),
//     scope: string (the scope id, "" everything),
//     text: string (the query without prefix and mode words, trimmed at the start),
//     folded: string (text case- and diacritic-folded, js/rank.js fold),
//     mode: "" | "calc" (`= `) | "workspaces" (`ws `) | "web" (a web shortcut),
//     web: null | { key: string, url: string (with %s), terms: string },
//     long: bool (multi-line or > longQueryChars characters: only calculator, "Jot this", web),
//     patterns: Patterns }
//
// Patterns (the everything scope's top-hit rows; null / false when absent):
//   { calc: bool (looks like arithmetic, units, bases, dates or time zones: ask aptus-calc),
//     colour: null | { hex: "#rrggbb", input: string },
//     duration: null | { ms: int, label: string, alarm: false } | { at: "HH:MM", label, alarm: true },
//     stopwatch: bool,
//     focus: null | { minutes: int (0 = the default length), intent: string },
//     url: null | string (with a scheme added when it had none),
//     path: null | string (expanded `~`),
//     verb: string (the first word, for the action-verb bias of §6) }
