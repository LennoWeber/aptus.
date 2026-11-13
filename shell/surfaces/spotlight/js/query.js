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

// Top-level domains a bare host may end in to count as a URL without a path (`example.com`); with
// a path any letters-only TLD counts (`github.com/x/y`). File names like `notes.md` stay text.
var URL_TLDS = ["com", "org", "net", "de", "io", "dev", "app", "eu", "uk", "at", "ch", "fr", "nl", "it", "es",
                "edu", "gov", "info", "me", "co", "ai", "social", "so", "tv", "xyz"]

// The Scope record of an id ("" or unknown: null).
function scopeById(id) {
    for (var i = 0; i < SCOPES.length; i++) if (SCOPES[i].id === id) return SCOPES[i]
    return null
}

// The scope a field text engages as typed: { scope: id, rest: string } when `text` starts with a
// scope prefix (`/ : > + ?` alone or before more text; `v` only followed by a space), else null.
function detectScope(text) {
    invariant(typeof text === "string", "text is not a string")
    if (text.length >= 2 && (text.charAt(0) === "v" || text.charAt(0) === "V") && text.charAt(1) === " ")
        return { scope: "clipboard", rest: text.substring(2) }
    var c = text.charAt(0)
    if (c === "" || "/:>+?".indexOf(c) < 0) return null
    for (var i = 0; i < SCOPES.length; i++) {
        if (SCOPES[i].prefix === c) {
            var rest = text.substring(1)
            return { scope: SCOPES[i].id, rest: rest.charAt(0) === " " ? rest.substring(1) : rest }
        }
    }
    return null
}

// Parse the field text in a scope into a Parsed record. opts: { webShortcuts: { key: url },
// longChars: int (longQueryChars), home: string ($HOME, for `~` paths) }.
function parse(text, scope, opts) {
    invariant(typeof text === "string", "text is not a string")
    invariant(scope === "" || scopeById(scope) !== null, "unknown scope")
    invariant(opts && typeof opts.longChars === "number" && opts.longChars > 0, "opts.longChars missing")
    invariant(opts && typeof opts.home === "string" && opts.home.charAt(0) === "/", "opts.home is not absolute")
    var t = text.replace(/^\s+/, "")
    var long = t.indexOf("\n") >= 0 || t.length > opts.longChars
    var mode = "", web = null
    if (scope === "" && !long) {
        if (/^=(\s|$)/.test(t) || /^=\S/.test(t)) {
            mode = "calc"
            t = t.replace(/^=\s*/, "")
        } else if (/^ws(\s|$)/i.test(t)) {
            mode = "workspaces"
            t = t.replace(/^ws\s*/i, "")
        } else {
            web = parseWeb(t, opts.webShortcuts || {})
            if (web) mode = "web"
        }
    }
    var trimmed = t.trim()
    var folded = Fold.fold(trimmed)
    var verbMatch = /^\S+/.exec(folded)
    var patterns = { calc: false, colour: null, duration: null, stopwatch: false, url: null, path: null,
                     verb: verbMatch ? verbMatch[0] : "" }
    if (mode === "calc") patterns.calc = trimmed !== ""
    else if (scope === "" && long) patterns.calc = looksLikeCalc(trimmed)
    else if (scope === "" && mode === "") {
        patterns.calc = looksLikeCalc(trimmed)
        patterns.colour = parseColour(trimmed)
        patterns.duration = parseDuration(trimmed)
        patterns.stopwatch = isStopwatch(trimmed)
        patterns.url = parseUrl(trimmed)
        patterns.path = parsePath(trimmed, opts.home)
    }
    return { raw: text, scope: scope, text: t, folded: folded, mode: mode, web: web, long: long, patterns: patterns }
}

// The plain-text patterns of §4 (each null/false when the text is not one).
// Arithmetic, units, bases, dates or time zones: worth asking aptus-calc.
function looksLikeCalc(text) {
    var t = String(text).trim().toLowerCase()
    if (t === "" || t.length > 200) return false
    if (/^(0x[0-9a-f]+|0b[01]+|0o[0-7]+)$/.test(t)) return true
    if (/^\d[\d.,_]*\s+(in|to|as)\s+(hex|bin|oct|dec|binary|octal|decimal|hexadecimal)$/.test(t)) return true
    if (/\d\s*%\s*of\s+\S/.test(t)) return true
    if (/^days?\s+(until|till|to|since)\s+\S/.test(t)) return true
    if (/^(today|tomorrow|yesterday)\s*[-+]\s*\d/.test(t)) return true
    if (/^week(\s+\d{1,2})?$/.test(t)) return true
    if (/^time\s+in\s+[a-z]/.test(t)) return true
    if (/^\d{1,2}(:\d{2})?\s*(am|pm)?\s+in\s+[a-z]/.test(t)) return true
    // a unit conversion: a number, a unit, a connector and a target
    if (/^-?\d[\d.,]*\s*[a-zµ°'"²³\/]+(\s+[a-z²³\/]+)?\s+(in|to|as|into)\s+[a-zµ°'"²³\/ ]+$/.test(t)) return true
    // a function call with a number: `sqrt 2`, `sin(1)`
    if (/^(sqrt|cbrt|ln|log|log2|log10|exp|sin|cos|tan|asin|acos|atan|abs|round|floor|ceil|fact)\s*\(?\s*[-\d(.]/.test(t)) return true
    // arithmetic: an operator between operands, or a parenthesised number expression
    if (/[\d).]\s*([-+*\/×÷^%·]|\*\*)\s*[-\d(.a-z]/.test(t) && /\d/.test(t) && /^[-+\d\s().,*\/×÷^%·a-z_]+$/.test(t)) {
        // words must be functions or constants
        var words = t.match(/[a-z_]+/g) || []
        var known = ["sqrt", "cbrt", "ln", "log", "log2", "log10", "exp", "sin", "cos", "tan", "asin", "acos",
                     "atan", "abs", "round", "floor", "ceil", "fact", "pi", "e", "tau", "x"]
        for (var i = 0; i < words.length; i++) if (known.indexOf(words[i]) < 0) return false
        return true
    }
    if (/^-\s*\d[\d.,]*\s*$/.test(t)) return false
    return false
}

// `#9acfae`, `#9cf`, `rgb(154 207 174)`, `rgb(154, 207, 174)`, `hsl(…)`: { hex, input }.
function parseColour(text) {
    var t = String(text).trim()
    var m = /^#([0-9a-fA-F]{3}|[0-9a-fA-F]{6})$/.exec(t)
    if (m) {
        var h = m[1].toLowerCase()
        if (h.length === 3) h = h.charAt(0) + h.charAt(0) + h.charAt(1) + h.charAt(1) + h.charAt(2) + h.charAt(2)
        return { hex: "#" + h, input: t }
    }
    m = /^rgb\(\s*(\d{1,3})\s*[,\s]\s*(\d{1,3})\s*[,\s]\s*(\d{1,3})\s*\)$/i.exec(t)
    if (m) {
        var r = +m[1], g = +m[2], b = +m[3]
        if (r > 255 || g > 255 || b > 255) return null
        return { hex: Colour.rgbToHex([r, g, b]), input: t }
    }
    m = /^hsl\(\s*(\d+(?:\.\d+)?)(?:deg)?\s*[,\s]\s*(\d+(?:\.\d+)?)%?\s*[,\s]\s*(\d+(?:\.\d+)?)%?\s*\)$/i.exec(t)
    if (m) {
        var hh = +m[1], ss = +m[2], ll = +m[3]
        if (hh > 360 || ss > 100 || ll > 100) return null
        return { hex: hslToHex(hh, ss, ll), input: t }
    }
    return null
}

// `10m`, `25 min tea`, `timer 25 min tea`, `1h30`: { ms, label, alarm: false };
// `alarm 7:30 [label]`: { at: "07:30", label, alarm: true }.
function parseDuration(text) {
    var t = String(text).trim()
    var m = /^alarm\s+(\d{1,2})(?::(\d{2}))?\s*(am|pm)?(?:\s+(.*))?$/i.exec(t)
    if (m) {
        var hour = +m[1], minute = m[2] ? +m[2] : 0
        var ampm = (m[3] || "").toLowerCase()
        if (ampm === "pm" && hour < 12) hour += 12
        if (ampm === "am" && hour === 12) hour = 0
        if (hour > 23 || minute > 59) return null
        return { at: (hour < 10 ? "0" : "") + hour + ":" + (minute < 10 ? "0" : "") + minute, label: (m[4] || "").trim(), alarm: true }
    }

    t = t.replace(/^timer\s+/i, "")
    m = /^(\d+(?:[.,]\d+)?)\s*(s|sec|secs|seconds?|m|min|mins|minutes?|h|hr|hrs|hours?)(?:\s*(\d+)\s*(?:m|min|mins|minutes?)?)?(?:\s+(.*))?$/i.exec(t)
    if (!m) return null
    var label = (m[4] || "").trim()
    if (/^(in|to|as|into)\s/i.test(label)) return null           // `5 m in ft` is a conversion
    var n = parseFloat(m[1].replace(",", "."))
    var unit = m[2].charAt(0).toLowerCase()
    var ms = n * (unit === "s" ? 1000 : unit === "m" ? 60000 : 3600000)
    if (m[3]) {
        if (unit !== "h") return null
        ms += (+m[3]) * 60000
    }
    if (!(ms >= 1000) || ms > 24 * 3600000) return null
    return { ms: Math.round(ms), label: label, alarm: false }
}

// `stopwatch`.
function isStopwatch(text) { return /^stop\s?watch$/i.test(String(text).trim()) }

// The argument after "focus" (`40`, `40 write the spec`, ""): { minutes (0 = the default
// length), intent }; the Focus action of js/actions.js parses its argument with it (focus has one
// home: the catalogue).
function parseFocus(text) {
    var t = String(text).trim()
    if (t === "") return { minutes: 0, intent: "" }
    var m = /^(\d{1,3})\s*(?:m|min|mins|minutes)?(?:\s+(.*))?$/i.exec(t)
    if (!m) return null
    var minutes = +m[1]
    if (minutes < 1 || minutes > 600) return null
    return { minutes: minutes, intent: (m[2] || "").trim() }
}

// `https://…`, `http://…`, `github.com/x/y` (a dotted host with a letters-only TLD and a path or
// nothing after it): the URL with its scheme.
function parseUrl(text) {
    var t = String(text).trim()
    if (t === "" || /\s/.test(t)) return null
    if (/^(https?|file):\/\/\S+$/i.test(t)) return t
    var m = /^((?:www\.)?[a-z0-9-]+(?:\.[a-z0-9-]+)*\.([a-z]{2,}))(:\d+)?(\/\S*)?$/i.exec(t)
    if (!m) return null
    if (!m[4] && !/^www\./i.test(t) && URL_TLDS.indexOf(m[2].toLowerCase()) < 0) return null
    return "https://" + t
}

// `~/…`, `/…` (absolute; `./…` is not a path): the expanded path.
function parsePath(text, home) {
    invariant(typeof home === "string" && home.charAt(0) === "/", "home is not absolute")
    var t = String(text).trim()
    if (t === "~") return home
    if (t.indexOf("~/") === 0) return home + t.substring(1)
    if (/^\/[^\s\/]/.test(t) || t === "/") return t
    return null
}

// The colour preview's rows (§7): [{ label: 'HEX'|'RGB'|'HSL'|'OKLCH', value }] (CSS syntax).
function colourFormats(hex) {
    invariant(/^#[0-9a-f]{6}$/.test(hex), "not a canonical #rrggbb")
    var rgb = Colour.hexToRgb(hex)
    var hsl = hexToHsl(hex)
    var lch = Colour.oklabToOklch(Colour.hexToOklab(hex))
    function r(x, d) { var f = Math.pow(10, d); return Math.round(x * f) / f }
    return [
        { label: "HEX", value: hex },
        { label: "RGB", value: "rgb(" + rgb[0] + " " + rgb[1] + " " + rgb[2] + ")" },
        { label: "HSL", value: "hsl(" + r(hsl[0], 1) + " " + r(hsl[1], 1) + "% " + r(hsl[2], 1) + "%)" },
        { label: "OKLCH", value: "oklch(" + r(lch[0] * 100, 1) + "% " + r(lch[1], 3) + " " + r(lch[2], 1) + ")" }
    ]
}
// "#rrggbb" ↔ [h, s, l].
function hexToHsl(hex) {
    invariant(/^#[0-9a-fA-F]{6}$/.test(hex), "not a #rrggbb colour")
    var c = Colour.hexToRgb(hex)
    var r = c[0] / 255, g = c[1] / 255, b = c[2] / 255
    var max = Math.max(r, g, b), min = Math.min(r, g, b)
    var l = (max + min) / 2, h = 0, s = 0
    var d = max - min
    if (d > 0) {
        s = d / (1 - Math.abs(2 * l - 1))
        if (max === r) h = ((g - b) / d) % 6
        else if (max === g) h = (b - r) / d + 2
        else h = (r - g) / d + 4
        h *= 60
        if (h < 0) h += 360
    }
    return [h, s * 100, l * 100]
}
function hslToHex(h, s, l) {
    invariant(h >= 0 && h <= 360 && s >= 0 && s <= 100 && l >= 0 && l <= 100, "hsl out of range")
    var S = s / 100, L = l / 100
    var c = (1 - Math.abs(2 * L - 1)) * S
    var hp = (h % 360) / 60
    var x = c * (1 - Math.abs(hp % 2 - 1))
    var rgb = hp < 1 ? [c, x, 0] : hp < 2 ? [x, c, 0] : hp < 3 ? [0, c, x] : hp < 4 ? [0, x, c] : hp < 5 ? [x, 0, c] : [c, 0, x]
    var m = L - c / 2
    return Colour.rgbToHex([(rgb[0] + m) * 255, (rgb[1] + m) * 255, (rgb[2] + m) * 255])
}
// A web shortcut: `<key> <terms>` with key in webShortcuts: { key, url, terms }, else null.
function parseWeb(text, shortcuts) {
    invariant(shortcuts !== null && typeof shortcuts === "object", "webShortcuts is not a map")
    var m = /^(\S+)\s+(\S[\s\S]*)$/.exec(String(text))
    if (!m) return null
    var key = m[1].toLowerCase()
    if (!Object.prototype.hasOwnProperty.call(shortcuts, key)) return null
    return { key: key, url: String(shortcuts[key]), terms: m[2].trim() }
}

// Invariants (phase 6): they throw "query invariant: …".
function invariant(cond, message) { if (!cond) throw new Error("query invariant: " + message) }
