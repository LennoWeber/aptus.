.pragma library
// Text folding for matching (surfaces/spotlight.md §6: case- and diacritic-insensitive), shared by
// the services (the frecency prefix) and Spotlight (matching, emoji keys). Pure.

// TODO(phase): s.normalize('NFD'), drop \u0300-\u036f, toLowerCase; ß → ss; ‘’ → ', “” → ", – — → -; via
//   foldMap(s).text.
// Lower case, diacritics removed (NFD, combining marks dropped), ß → ss, typographic quotes and
// dashes to ASCII. The result has one character per input character except for ß (so match
// ranges map back through `foldMap`).
function fold(s) { throw new Error("not implemented") }

// TODO(phase): walk the input char by char (surrogate pairs as one), fold each, push its index for every
//   output char; cache nothing (inputs are short).
// fold(s) plus the index in `s` of each character of the folded string: { text, map: [int] }.
function foldMap(s) { throw new Error("not implemented") }
