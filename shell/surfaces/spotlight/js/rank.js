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

// TODO(phase): Fold.foldMap(text); exact (whole) → exact; startsWith → prefix; every query char starts a word
//   (acronym) or the query starts a word (after space, -, _, ., /, camelCase boundary) →
//   wordStart; indexOf → substring; else greedy subsequence: score = fuzzyMax − (gaps / length) ·
//   (fuzzyMax − fuzzyMin), null when no subsequence; ranges mapped back through the fold map.
// Match a folded query against one text: the best of exact, prefix, word start or acronym,
// substring and fuzzy subsequence (fewer gaps score higher, between fuzzyMin and fuzzyMax).
// `scores` is w.matchScores. Returns { score, kind, ranges } (ranges in `text`) or null.
function matchText(query, text, scores) {
    invariant(typeof query === "string" && typeof text === "string", "query and text must be strings")
    invariant(scores && scores.exact === 1 && scores.fuzzyMin <= scores.fuzzyMax, "matchScores malformed")
    throw new Error("not implemented")
}

// TODO(phase): matchText on name (factor 1, ranges kept), each keyword (× matchKeywordFactor, no ranges), each
//   path (× matchPathFactor); the best score wins; empty query → null.
// The best Match of a folded query over a Candidate's name, keywords and paths, with the field
// factors of w. Null when nothing matches.
function matchCandidate(query, candidate, w) {
    invariant(candidate && typeof candidate.name === "string", "a candidate without a name")
    invariant(w && w.matchKeywordFactor > 0 && w.matchPathFactor > 0, "weights missing")
    throw new Error("not implemented")
}

// TODO(phase): w.typeBiasApps / Actions (+ ActionVerb when verbHit) / Windows / Settings / Clipboard / Web, 0
//   otherwise; + providerBoostWeight × clamp(providerBoost, −2, 2).
// typeBias of §6 for a provider: the type's bias, +typeBiasActionVerb for an action whose verb
// starts the query, plus providerBoostWeight × the provider's boost setting (−2 … +2).
function typeBias(provider, verbHit, providerBoost, w) {
    invariant(typeof provider === "string" && provider !== "", "no provider")
    invariant(typeof providerBoost === "number", "providerBoost is not a number")
    throw new Error("not implemented")
}

// TODO(phase): windows on ctx.workspace: +contextWindowCurrentWs; files with visited within
//   contextRecentFileHours: +contextRecentFile; apps whose id is ctx.focusedApp:
//   +contextFocusedApp.
// context of §6: windows on the current workspace, files used in the last 24 h, the focused
// window's app. ctx: providers.js Context.
function context(row, ctx, w) {
    invariant(row && typeof row.provider === "string", "row without provider")
    invariant(ctx && typeof ctx.now === "number", "ctx.now missing")
    throw new Error("not implemented")
}

// TODO(phase): parts = { match: matchWeight · m.score (1.0 for topHit), typeBias: bias, frecency, context };
//   row.score = sum; keep row.parts.
// Fill row.score and row.parts from its match, bias, frecency (the Frecency boosts, given) and
// context; returns the row.
function score(row, match, bias, frecency, contextPart, w) {
    invariant(row && typeof row.id === "string" && row.id !== "", "a row without id")
    invariant(isFinite(bias) && isFinite(frecency) && isFinite(contextPart), "a score part is not finite")
    invariant(frecency >= 0, "frecency is negative")
    throw new Error("not implemented")
}

// TODO(phase): b.score − a.score; then TYPE_ORDER index (missing = TYPE_ORDER.length); then title
//   localeCompare.
// Sort comparator: score descending, then TYPE_ORDER, then title (locale compare).
function compare(a, b) { throw new Error("not implemented") }

// TODO(phase): split off web and none rows, sort the rest with compare (topHit first), slice to max − tail,
//   append none rows then the web row.
// Rank rows in place and cap them at `max`; the web row and "no results" rows stay last.
function sortRows(rows, max) {
    invariant(Array.isArray(rows), "rows is not a list")
    invariant(max > 0, "max must be positive")
    invariant(rows.every(function (r, i) { return rows.findIndex(function (q) { return q.id === r.id }) === i }), "a row id twice")
    throw new Error("not implemented")
}

// TODO(phase): drop current rows of `provider`, rank the new ones in; late: the first row and every row up to
//   the selection stay where they are, new rows go below the selection (in rank order); moved:
//   the selection keeps its row id; returns the selection's new index.
// The stability merge of §6: put a slow provider's new rows into `current` (ranked rows on screen
// whose slow rows from that provider are replaced). late: the answer came more than
// slowResultStaleMs after the keystroke; selectedId / moved: the selection and whether it was
// moved by hand. Returns { rows, selected } (the selection's new index; it keeps its result).
function mergeSlow(current, provider, slowRows, selectedId, moved, late, max) {
    invariant(Array.isArray(current) && Array.isArray(slowRows), "rows are not lists")
    invariant(slowRows.every(function (r) { return r.provider === provider }), "a slow row of another provider")
    invariant(max > 0, "max must be positive")
    throw new Error("not implemented")
}

// Invariants (phase 6): they throw "rank invariant: …".
function invariant(cond, message) { if (!cond) throw new Error("rank invariant: " + message) }
