.pragma library
// Matching and ranking of surfaces/spotlight.md §6. Pure; the weights come in as `w`
// (Tokens.surfaces.spotlight), so tests can pass the token values.
//
//   score = 100 · match + typeBias + frecency + context
//
// A Match (the best over a result's fields; null: no match):
//   { score: number (0–1 after the field factor), kind: "exact" | "prefix" | "wordStart" |
//     "substring" | "fuzzy" (the keys of w.matchScores; "fuzzy" scores between fuzzyMin and
//     fuzzyMax), field: "name" | "keyword" | "path",
//     ranges: [[start, length], …] (in the field's original text, for highlighting the title;
//     empty when the match was not on the title) }
//
// A Candidate (what a provider hands to rank before scoring):
//   { name: string (the title), keywords: [string] (× matchKeywordFactor), paths: [string]
//     (descriptions, paths, subtitles: × matchPathFactor) }
//
// Score parts of a Row (Row.parts, kept for tests and `shell state`):
//   { match: number, typeBias: number, frecency: number, context: number }
//
// A top hit (Row.topHit: a pattern row of §4, the calculator) has match 1.0 by definition and
// ranks first, still subject to the stability rule when it arrives late.
//
// Type order for ties (§6): apps, windows, actions, settings, files, then the rest; then name.
//
// The stability merge (§6): rows answered by a slow provider (Row.slow) more than
// slowResultStaleMs after the keystroke may not take the first row and never land above the
// current selection; a selection moved by hand keeps its result.
.import "../../../services/js/fold.js" as Fold

// Tie order of §6 (providers not listed come after, in this order among themselves: "others").
var TYPE_ORDER = ["apps", "windows", "actions", "settings", "files"]

// Characters that end a word (a word starts after them).
var WORD_BREAK = " -_./()[]:,+&@#"

// The folded positions where words start in a folded text (camelCase boundaries of the original
// text count too).
function wordStarts(fm, text) {
    var out = []
    var ft = fm.text
    for (var i = 0; i < ft.length; i++) {
        if (WORD_BREAK.indexOf(ft.charAt(i)) >= 0) continue
        if (i === 0 || WORD_BREAK.indexOf(ft.charAt(i - 1)) >= 0) { out.push(i); continue }
        var o = fm.map[i], p = fm.map[i - 1]
        if (o !== p) {
            var cur = text.charAt(o), prev = text.charAt(p)
            if (cur !== cur.toLowerCase() && prev === prev.toLowerCase() && prev !== prev.toUpperCase()) out.push(i)
        }
    }
    return out
}

// Folded positions → ranges [[start, length], …] in the original text, consecutive ones merged.
function toRanges(positions, fm, text) {
    var out = []
    for (var i = 0; i < positions.length; i++) {
        var o = fm.map[positions[i]]
        var len = (text.charCodeAt(o) >= 0xd800 && text.charCodeAt(o) <= 0xdbff) ? 2 : 1
        var last = out.length ? out[out.length - 1] : null
        if (last && last[0] + last[1] === o) last[1] += len
        else if (!last || last[0] + last[1] < o + len) out.push([o, len])
    }
    return out
}
function span(start, count) {
    var p = []
    for (var i = 0; i < count; i++) p.push(start + i)
    return p
}

// foldMap memo: candidate texts (app names, setting labels, …) repeat on every keystroke, so
// their folding is kept (bounded; cleared when full).
var FOLD_CACHE_MAX = 20000
var foldCache = Object.create(null)
var foldCacheSize = 0
function foldCached(text) {
    var fm = foldCache[text]
    if (fm !== undefined) return fm
    if (foldCacheSize >= FOLD_CACHE_MAX) { foldCache = Object.create(null); foldCacheSize = 0 }
    fm = /^[\x00-\x7f]*$/.test(text) ? asciiMap(text) : Fold.foldMap(text)
    foldCache[text] = fm
    foldCacheSize++
    return fm
}
// The fold map of an ASCII text: lower case, one character per character.
function asciiMap(text) {
    var map = new Array(text.length)
    for (var i = 0; i < text.length; i++) map[i] = i
    return { text: text.toLowerCase(), map: map }
}

// Match a folded query against one text: the best of exact, prefix, word start or acronym,
// substring and fuzzy subsequence from a word start (fewer gaps score higher, between fuzzyMin
// and fuzzyMax).
// `scores` is w.matchScores. Returns { score, kind, ranges } (ranges in `text`) or null.
function matchText(query, text, scores) {
    invariant(typeof query === "string" && typeof text === "string", "query and text must be strings")
    invariant(scores && scores.exact === 1 && scores.fuzzyMin <= scores.fuzzyMax, "matchScores malformed")
    if (query === "" || text === "") return null
    var fm = foldCached(text)
    var ft = fm.text
    if (ft === query) return { score: scores.exact, kind: "exact", ranges: [[0, text.length]] }
    if (ft.indexOf(query) === 0) return { score: scores.prefix, kind: "prefix", ranges: toRanges(span(0, query.length), fm, text) }
    var starts = wordStarts(fm, text)
    for (var i = 0; i < starts.length; i++) {
        if (starts[i] > 0 && ft.substr(starts[i], query.length) === query)
            return { score: scores.wordStart, kind: "wordStart", ranges: toRanges(span(starts[i], query.length), fm, text) }
    }
    // an acronym: every query character starts a word, in order (`vsc` → Visual Studio Code)
    if (query.length >= 2 && query.indexOf(" ") < 0) {
        var pos = [], w = 0
        for (var k = 0; k < query.length && w < starts.length; w++)
            if (ft.charAt(starts[w]) === query.charAt(k)) { pos.push(starts[w]); k++ }
        if (pos.length === query.length) return { score: scores.wordStart, kind: "wordStart", ranges: toRanges(pos, fm, text) }
    }
    var at = ft.indexOf(query)
    if (at >= 0) return { score: scores.substring, kind: "substring", ranges: toRanges(span(at, query.length), fm, text) }
    if (query.length < 2) return null
    // fuzzy: the greedy subsequence from a word start (`code` never matches inside "Record
    // region"); each break between matched characters is a gap
    var first = -1
    for (var st = 0; st < starts.length && first < 0; st++) if (ft.charAt(starts[st]) === query.charAt(0)) first = starts[st]
    if (first < 0) return null
    var positions = [first], from = first + 1
    for (var c = 1; c < query.length; c++) {
        if (query.charAt(c) === " ") continue
        var j = ft.indexOf(query.charAt(c), from)
        if (j < 0) return null
        positions.push(j)
        from = j + 1
    }
    var gaps = 0
    for (var g = 1; g < positions.length; g++) if (positions[g] !== positions[g - 1] + 1) gaps++
    if (gaps > Math.max(1, Math.floor(positions.length / 2))) return null       // scattered letters are noise
    var fuzzy = scores.fuzzyMax - (gaps / Math.max(1, positions.length - 1)) * (scores.fuzzyMax - scores.fuzzyMin)
    return { score: Math.max(scores.fuzzyMin, fuzzy), kind: "fuzzy", ranges: toRanges(positions, fm, text) }
}

// The best Match of a folded query over a Candidate's name, keywords and paths, with the field
// factors of w. Null when nothing matches.
function matchCandidate(query, candidate, w) {
    invariant(candidate && typeof candidate.name === "string", "a candidate without a name")
    invariant(w && w.matchKeywordFactor > 0 && w.matchPathFactor > 0, "weights missing")
    if (query === "") return null
    var best = null
    var m = matchText(query, candidate.name, w.matchScores)
    if (m) best = { score: m.score, kind: m.kind, field: "name", ranges: m.ranges }
    if (best && best.kind === "exact") return best
    var lists = [[candidate.keywords || [], w.matchKeywordFactor, "keyword"], [candidate.paths || [], w.matchPathFactor, "path"]]
    for (var l = 0; l < lists.length; l++) {
        var items = lists[l][0]
        for (var i = 0; i < items.length; i++) {
            if (!items[i]) continue
            var k = matchText(query, String(items[i]), w.matchScores)
            if (k && (!best || k.score * lists[l][1] > best.score))
                best = { score: k.score * lists[l][1], kind: k.kind, field: lists[l][2], ranges: [] }
        }
    }
    return best
}

// typeBias of §6 for a provider: the type's bias, +typeBiasActionVerb for an action whose verb
// starts the query, plus providerBoostWeight × the provider's boost setting (−2 … +2).
function typeBias(provider, verbHit, providerBoost, w) {
    invariant(typeof provider === "string" && provider !== "", "no provider")
    invariant(typeof providerBoost === "number", "providerBoost is not a number")
    var b = 0
    switch (provider) {
    case "apps": b = w.typeBiasApps; break
    case "actions": b = w.typeBiasActions + (verbHit ? w.typeBiasActionVerb : 0); break
    case "windows": b = w.typeBiasWindows; break
    case "settings": b = w.typeBiasSettings; break
    case "clipboard": b = w.typeBiasClipboard; break
    case "web": b = w.typeBiasWeb; break
    }
    return b + w.providerBoostWeight * Math.max(-2, Math.min(2, providerBoost))
}

// context of §6: windows on the current workspace, files used in the last 24 h, the focused
// window's app. ctx: providers.js Context.
function context(row, ctx, w) {
    invariant(row && typeof row.provider === "string", "row without provider")
    invariant(ctx && typeof ctx.now === "number", "ctx.now missing")
    var d = row.data || {}
    if (row.provider === "windows" && d.workspace === ctx.workspace) return w.contextWindowCurrentWs
    if (row.provider === "files" && d.visited > 0 && ctx.now - d.visited < w.contextRecentFileHours * 3600000) return w.contextRecentFile
    if (row.provider === "apps" && ctx.focusedApp && d.id === ctx.focusedApp) return w.contextFocusedApp
    return 0
}

// Fill row.score and row.parts from its match, bias, frecency (the Frecency boosts, given) and
// context; returns the row.
function score(row, match, bias, frecency, contextPart, w) {
    invariant(row && typeof row.id === "string" && row.id !== "", "a row without id")
    invariant(Number.isFinite(bias) && Number.isFinite(frecency) && Number.isFinite(contextPart), "a score part is not finite")
    invariant(frecency >= 0, "frecency is negative")
    var m = row.topHit ? 1 : (match ? match.score : 0)
    row.parts = { match: w.matchWeight * m, typeBias: bias, frecency: frecency, context: contextPart }
    row.score = row.parts.match + bias + frecency + contextPart
    return row
}

// The tie rank of a provider.
function typeRank(provider) {
    var i = TYPE_ORDER.indexOf(provider)
    return i < 0 ? TYPE_ORDER.length : i
}

// Sort comparator: score descending, then TYPE_ORDER, then title (locale compare).
function compare(a, b) {
    if (!!a.topHit !== !!b.topHit) return a.topHit ? -1 : 1
    if (b.score !== a.score) return b.score - a.score
    var t = typeRank(a.provider) - typeRank(b.provider)
    if (t !== 0) return t
    return String(a.title).localeCompare(String(b.title))
}

// Rank rows and cap them at `max` (one row per id); the web search row and "no results" rows
// stay last.
function sortRows(rows, max) {
    invariant(Array.isArray(rows), "rows is not a list")
    invariant(max > 0, "max must be positive")
    var head = [], none = [], web = []
    for (var i = 0; i < rows.length; i++) {
        var r = rows[i]
        if (r.provider === "none") none.push(r)
        else if (r.id.indexOf("web:") === 0) web.push(r)          // the web search row; a URL row ranks
        else head.push(r)
    }
    head.sort(compare)
    // one row per id (the best-ranked one), O(n)
    var seen = Object.create(null), unique = []
    for (var k = 0; k < head.length; k++) if (!seen[head[k].id]) { seen[head[k].id] = true; unique.push(head[k]) }
    var tail = none.concat(web)
    return unique.slice(0, Math.max(0, max - tail.length)).concat(tail)
}

// The stability merge of §6: put a slow provider's new rows into `current` (ranked rows on screen
// whose slow rows from that provider are replaced). late: the answer came more than
// slowResultStaleMs after the keystroke; selectedId / moved: the selection and whether it was
// moved by hand. Returns { rows, selected } (the selection's new index; it keeps its result).
function mergeSlow(current, provider, slowRows, selectedId, moved, late, max) {
    invariant(Array.isArray(current) && Array.isArray(slowRows), "rows are not lists")
    invariant(slowRows.every(function (r) { return r.provider === provider }), "a slow row of another provider")
    invariant(max > 0, "max must be positive")
    var ids = {}
    for (var s = 0; s < slowRows.length; s++) ids[slowRows[s].id] = true
    var base = current.filter(function (r) { return !(r.provider === provider && r.slow) && !ids[r.id] })
    var rows
    if (!late) {
        rows = sortRows(base.concat(slowRows), max)
    } else {
        // the first row and every row up to the selection stay; new rows go below them
        var sel = -1
        for (var i = 0; i < base.length; i++) if (base[i].id === selectedId) { sel = i; break }
        var keep = base.length === 0 ? 0 : Math.max(sel, 0) + 1
        var head = base.slice(0, keep)
        rows = head.concat(sortRows(base.slice(keep).concat(slowRows), Math.max(1, max - head.length)))
        rows = rows.slice(0, max)
    }
    var selected = -1
    for (var k = 0; k < rows.length; k++) if (rows[k].id === selectedId) { selected = k; break }
    if (!moved && !late) selected = -1          // the caller selects the first row again
    return { rows: rows, selected: selected }
}

// Invariants (phase 6): they throw "rank invariant: …".
function invariant(cond, message) { if (!cond) throw new Error("rank invariant: " + message) }
