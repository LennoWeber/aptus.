.pragma library
// Clipboard history records of surfaces/spotlight.md §5 Clipboard, §7 and §9. Pure: Clipboard.qml
// runs cliphist and hands its output here.
//
// `cliphist list` prints one line per entry, newest first: "<id>\t<preview>"; an image entry's
// preview reads "[[ binary data <size> <format> <w>x<h> ]]".
//
// A Clip entry (Clipboard.entries, newest first, pinned ones first):
//   { id: string (cliphist id), text: string (the preview line; the full text is decoded on
//       demand), image: bool, format: string ("png", "jpeg", …; "" for text), size: string
//       ("12 KiB"), width: int, height: int, pinned: bool }
//
// Pins (~/.local/state/aptus/clip-pins.json): { v: 1, ids: ["<cliphist id>", …] } (newest pin
// first); aptus-clip-store rewrites an id when it re-stores a trimmed pinned entry.
//
// Code heuristic (§7, the mono preview): at least previewCodeIndicatorMin of { a line ending in
// one of `{};=()`, a line with leading indentation }.
