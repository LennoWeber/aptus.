.pragma library
// Text folding for matching (surfaces/spotlight.md §6: case- and diacritic-insensitive), shared by
// the services (the frecency prefix) and Spotlight (matching, emoji keys). Pure.

// Typographic characters folded to ASCII.
var SPECIAL = { "ß": "ss", "ẞ": "ss", "‘": "'", "’": "'", "‚": "'", "“": "\"", "”": "\"", "„": "\"",
                "–": "-", "—": "-", "‐": "-", "‑": "-" }

// Lower case, diacritics removed (NFD, combining marks dropped), ß → ss, typographic quotes and
// dashes to ASCII. The result has one character per input character except for ß (so match
// ranges map back through `foldMap`).
function fold(s) {
    invariant(typeof s === "string", "fold of a non-string")
    // the fast path: plain ASCII only needs lower case
    if (/^[\x00-\x7f]*$/.test(s)) return s.toLowerCase()
    return foldMap(s).text
}

// fold(s) plus the index in `s` of each character of the folded string: { text, map: [int] }.
function foldMap(s) {
    invariant(typeof s === "string", "foldMap of a non-string")
    var text = "", map = []
    for (var i = 0; i < s.length; i++) {
        var ch = s.charAt(i)
        var code = s.charCodeAt(i)
        if (code >= 0xd800 && code <= 0xdbff && i + 1 < s.length) {        // a surrogate pair stays one
            ch = s.substr(i, 2)
            var hi = i
            i++
            text += ch
            map.push(hi, hi)
            continue
        }
        var f = SPECIAL[ch]
        if (f === undefined) f = ch.normalize("NFD").replace(/[̀-ͯ]/g, "").toLowerCase()
        for (var k = 0; k < f.length; k++) map.push(i)
        text += f
    }
    return { text: text, map: map }
}

// Invariants (phase 6): they throw "fold invariant: …".
function invariant(cond, message) { if (!cond) throw new Error("fold invariant: " + message) }
