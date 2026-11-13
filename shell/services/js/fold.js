.pragma library
// Text folding for matching (surfaces/spotlight.md §6: case- and diacritic-insensitive), shared by
// the services (the frecency prefix) and Spotlight (matching, emoji keys). Pure.

// Lower case, diacritics removed (NFD, combining marks dropped), ß → ss, typographic quotes and
// dashes to ASCII. The result has one character per input character except for ß (so match
// ranges map back through `foldMap`).
function fold(s) { throw new Error("not implemented") }

// fold(s) plus the index in `s` of each character of the folded string: { text, map: [int] }.
function foldMap(s) { throw new Error("not implemented") }
