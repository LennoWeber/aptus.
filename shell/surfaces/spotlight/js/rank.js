.pragma library
// Matching and ranking of surfaces/spotlight.md §6. Pure; the weights come in as `w`
// (Tokens.surfaces.spotlight), so tests can pass the token values.
//
//   score = 100 · match + typeBias + frecency + context
//
// A Match (the best over a result's fields; null: no match):
//   { score: number (0–1 after the field factor), kind: "exact" | "prefix" | "word" |
//     "substring" | "fuzzy", field: "name" | "keyword" | "path",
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
// Type order for ties (§6): apps, windows, actions, settings, files, then the rest; then name.
//
// The stability merge (§6): rows answered by a slow provider (Row.slow) more than
// slowResultStaleMs after the keystroke may not take the first row and never land above the
// current selection; a selection moved by hand keeps its result.
