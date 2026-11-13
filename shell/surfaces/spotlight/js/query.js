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
.import "../../../services/js/fold.js" as Fold
.import "../../../core/js/colour.js" as Colour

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

// TODO(phase): SCOPES.find(s => s.id === id) || null.
// The Scope record of an id ("" or unknown: null).
function scopeById(id) { throw new Error("not implemented") }

// TODO(phase): first char in `/ : > + ?` → that scope, rest = text.slice(1) with one leading space dropped; `v
//   ` → clipboard; `/` followed by a path-like rest stays the files scope (decision 10, the open-
//   path row comes from parsePath on '/' + rest).
// The scope a field text engages as typed: { scope: id, rest: string } when `text` starts with a
// scope prefix (`/ : > + ?` alone or before more text; `v` only followed by a space), else null.
function detectScope(text) {
    invariant(typeof text === "string", "text is not a string")
    throw new Error("not implemented")
}

// TODO(phase): trim-start; long = /\n/ or length > opts.longChars; in the everything scope: `= ` → mode calc,
//   `ws ` / `ws` → workspaces, parseWeb → web; patterns only in the everything scope (calc also
//   in mode calc); verb = first folded word; folded = Fold.fold(text).
// Parse the field text in a scope into a Parsed record. opts: { webShortcuts: { key: url },
// longChars: int (longQueryChars), home: string ($HOME, for `~` paths) }.
function parse(text, scope, opts) {
    invariant(typeof text === "string", "text is not a string")
    invariant(scope === "" || scopeById(scope) !== null, "unknown scope")
    invariant(opts && typeof opts.longChars === "number" && opts.longChars > 0, "opts.longChars missing")
    invariant(opts && typeof opts.home === "string" && opts.home.charAt(0) === "/", "opts.home is not absolute")
    throw new Error("not implemented")
}

// TODO(phase): digits with an operator or unit word, `0x`/`0b`/`0o`, `% of`, a function name + number (sqrt
//   2), `days until|since`, `today ±`, `week N`, `HH:MM in`, `time in`; never for a lone number
//   or plain words.
// The plain-text patterns of §4 (each null/false when the text is not one).
// Arithmetic, units, bases, dates or time zones: worth asking aptus-calc.
function looksLikeCalc(text) { throw new Error("not implemented") }
// TODO(phase): `#rgb`/`#rrggbb` (hex), `rgb(r g b)` / `rgb(r, g, b)` 0..255, `hsl(h s% l%)`; return the
//   canonical lower-case #rrggbb (core colour.js rgbToHex).
// `#9acfae`, `#9cf`, `rgb(154 207 174)`, `rgb(154, 207, 174)`, `hsl(…)`: { hex, input }.
function parseColour(text) { throw new Error("not implemented") }
// TODO(phase): `<n>s|m|min|h|hr` (also `1h30`, `1h 30m`), optional `timer ` before, the rest is the label;
//   `alarm H:MM [label]` → at zero-padded; reject 0 and > 24 h.
// `10m`, `25 min tea`, `timer 25 min tea`, `1h30`: { ms, label, alarm: false };
// `alarm 7:30 [label]`: { at: "07:30", label, alarm: true }.
function parseDuration(text) { throw new Error("not implemented") }
// TODO(phase): folded text === 'stopwatch' (or 'stop watch').
// `stopwatch`.
function isStopwatch(text) { throw new Error("not implemented") }
// TODO(phase): `` → { minutes: 0, intent: '' }; `<n> [intent]` with 1 ≤ n ≤ 600; anything else null.
// The argument after "focus" (`40`, `40 write the spec`, ""): { minutes (0 = the default
// length), intent }; the Focus action of js/actions.js parses its argument with it (focus has one
// home: the catalogue).
function parseFocus(text) { throw new Error("not implemented") }
// TODO(phase): scheme http(s)/file → as is; bare `host.tld[/path]` without spaces (tld letters ≥ 2, no `..`) →
//   'https://' + text; never for a number like 1.5.
// `https://…`, `http://…`, `github.com/x/y` (a dotted host with a letters-only TLD and a path or
// nothing after it): the URL with its scheme.
function parseUrl(text) { throw new Error("not implemented") }
// TODO(phase): starts with `~/` or `~` alone → home + rest; starts with `/` and has no spaces at the end → as
//   is; else null.
// `~/…`, `/…` (absolute; `./…` is not a path): the expanded path.
function parsePath(text, home) {
    invariant(typeof home === "string" && home.charAt(0) === "/", "home is not absolute")
    throw new Error("not implemented")
}
// TODO(phase): first word (folded) is a key of shortcuts and more text follows → { key, url: shortcuts[key],
//   terms: rest }.
// TODO(phase): colour.js hexToRgb / hexToOklab → oklabToOklch for oklch; hsl via the standard
//   formulas (hexToHsl, hslToHex below).
// The colour preview's rows (§7): [{ label: 'HEX'|'RGB'|'HSL'|'OKLCH', value }] (CSS syntax).
function colourFormats(hex) {
    invariant(/^#[0-9a-f]{6}$/.test(hex), "not a canonical #rrggbb")
    throw new Error("not implemented")
}
// TODO(phase): the CSS formulas; h 0…360, s and l 0…100 rounded to 1 decimal.
// "#rrggbb" ↔ [h, s, l].
function hexToHsl(hex) {
    invariant(/^#[0-9a-fA-F]{6}$/.test(hex), "not a #rrggbb colour")
    throw new Error("not implemented")
}
function hslToHex(h, s, l) {
    invariant(h >= 0 && h <= 360 && s >= 0 && s <= 100 && l >= 0 && l <= 100, "hsl out of range")
    throw new Error("not implemented")
}
// A web shortcut: `<key> <terms>` with key in webShortcuts: { key, url, terms }, else null.
function parseWeb(text, shortcuts) {
    invariant(shortcuts !== null && typeof shortcuts === "object", "webShortcuts is not a map")
    throw new Error("not implemented")
}

// Invariants (phase 6): they throw "query invariant: …".
function invariant(cond, message) { if (!cond) throw new Error("query invariant: " + message) }
