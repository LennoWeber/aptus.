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
//     folded: string (text case- and diacritic-folded, services/js/fold.js),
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
//     url: null | string (with a scheme added when it had none),
//     path: null | string (expanded `~`),
//     verb: string (the first word, folded, for the action-verb bias of §6) }

// The scopes in footer-hint order (§2 footer: `/ files  : emoji  v clipboard  > run  + jot  ? keys`).
var SCOPES = [
    { id: "files", prefix: "/", label: "Files", glyph: "description", hint: "files", placeholder: "Search files…" },
    { id: "emoji", prefix: ":", label: "Emoji", glyph: "mood", hint: "emoji", placeholder: "Search emoji and symbols…" },
    { id: "clipboard", prefix: "v", label: "Clipboard", glyph: "content_paste", hint: "clipboard", placeholder: "Search the clipboard…" },
    { id: "run", prefix: ">", label: "Run", glyph: "terminal", hint: "run", placeholder: "Run a command…" },
    { id: "jot", prefix: "+", label: "Jot", glyph: "edit_note", hint: "jot", placeholder: "Jot a note… ([] makes a todo)" },
    { id: "keys", prefix: "?", label: "Keys", glyph: "keyboard", hint: "keys", placeholder: "Search keybinds…" }
]
// The everything scope's placeholder (§2).
var PLACEHOLDER = "Search apps, files, actions…"

// The Scope record of an id ("" or unknown: null).
function scopeById(id) { throw new Error("not implemented") }

// The scope a field text engages as typed: { scope: id, rest: string } when `text` starts with a
// scope prefix (`/ : > + ?` alone or before more text; `v` only followed by a space), else null.
function detectScope(text) { throw new Error("not implemented") }

// Parse the field text in a scope into a Parsed record. opts: { webShortcuts: { key: url },
// longChars: int (longQueryChars), home: string ($HOME, for `~` paths) }.
function parse(text, scope, opts) { throw new Error("not implemented") }

// The plain-text patterns of §4 (each null/false when the text is not one).
// Arithmetic, units, bases, dates or time zones: worth asking aptus-calc.
function looksLikeCalc(text) { throw new Error("not implemented") }
// `#9acfae`, `#9cf`, `rgb(154 207 174)`, `rgb(154, 207, 174)`, `hsl(…)`: { hex, input }.
function parseColour(text) { throw new Error("not implemented") }
// `10m`, `25 min tea`, `timer 25 min tea`, `1h30`: { ms, label, alarm: false };
// `alarm 7:30 [label]`: { at: "07:30", label, alarm: true }.
function parseDuration(text) { throw new Error("not implemented") }
// `stopwatch`.
function isStopwatch(text) { throw new Error("not implemented") }
// The argument after "focus" (`40`, `40 write the spec`, ""): { minutes (0 = the default
// length), intent }; the Focus action of js/actions.js parses its argument with it (focus has one
// home: the catalogue).
function parseFocus(text) { throw new Error("not implemented") }
// `https://…`, `http://…`, `github.com/x/y` (a dotted host with a letters-only TLD and a path or
// nothing after it): the URL with its scheme.
function parseUrl(text) { throw new Error("not implemented") }
// `~/…`, `/…` (absolute; `./…` is not a path): the expanded path.
function parsePath(text, home) { throw new Error("not implemented") }
// A web shortcut: `<key> <terms>` with key in webShortcuts: { key, url, terms }, else null.
function parseWeb(text, shortcuts) { throw new Error("not implemented") }
