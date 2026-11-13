.pragma library
// Text folding for matching (surfaces/spotlight.md §6: case- and diacritic-insensitive), shared by
// the services (the frecency prefix) and Spotlight (matching, emoji keys). Pure.

// TODO(phase): s.normalize('NFD'), drop \u0300-\u036f, toLowerCase; ß → ss; ‘’ → ', “” → ", – — → -; via
//   foldMap(s).text.
// Lower case, diacritics removed (NFD, combining marks dropped), ß → ss, typographic quotes and
// dashes to ASCII. The result has one character per input character except for ß (so match
// ranges map back through `foldMap`).
function fold(s) {
    invariant(typeof s === "string", "fold of a non-string")
    throw new Error("not implemented")
}

// TODO(phase): walk the input char by char (surrogate pairs as one), fold each, push its index for every
//   output char; cache nothing (inputs are short).
// fold(s) plus the index in `s` of each character of the folded string: { text, map: [int] }.
function foldMap(s) {
    invariant(typeof s === "string", "foldMap of a non-string")
    throw new Error("not implemented")
}

// Invariants (phase 6): they throw "fold invariant: …".
function invariant(cond, message) { if (!cond) throw new Error("fold invariant: " + message) }
