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

// Match a folded query against one text: the best of exact, prefix, word start or acronym,
// substring and fuzzy subsequence (fewer gaps score higher, between fuzzyMin and fuzzyMax).
// `scores` is w.matchScores. Returns { score, kind, ranges } (ranges in `text`) or null.
function matchText(query, text, scores) { throw new Error("not implemented") }

// The best Match of a folded query over a Candidate's name, keywords and paths, with the field
// factors of w. Null when nothing matches.
function matchCandidate(query, candidate, w) { throw new Error("not implemented") }

// typeBias of §6 for a provider: the type's bias, +typeBiasActionVerb for an action whose verb
// starts the query, plus providerBoostWeight × the provider's boost setting (−2 … +2).
function typeBias(provider, verbHit, providerBoost, w) { throw new Error("not implemented") }

// context of §6: windows on the current workspace, files used in the last 24 h, the focused
// window's app. ctx: providers.js Context.
function context(row, ctx, w) { throw new Error("not implemented") }

// Fill row.score and row.parts from its match, bias, frecency (the Frecency boosts, given) and
// context; returns the row.
function score(row, match, bias, frecency, contextPart, w) { throw new Error("not implemented") }

// Sort comparator: score descending, then TYPE_ORDER, then title (locale compare).
function compare(a, b) { throw new Error("not implemented") }

// Rank rows in place and cap them at `max`; the web row and "no results" rows stay last.
function sortRows(rows, max) { throw new Error("not implemented") }

// The stability merge of §6: put a slow provider's new rows into `current` (ranked rows on screen
// whose slow rows from that provider are replaced). late: the answer came more than
// slowResultStaleMs after the keystroke; selectedId / moved: the selection and whether it was
// moved by hand. Returns { rows, selected } (the selection's new index; it keeps its result).
function mergeSlow(current, provider, slowRows, selectedId, moved, late, max) { throw new Error("not implemented") }
