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
// first). One writer: aptus-clip-store, under an flock on the pins file — it rewrites an id when
// it re-stores a trimmed pinned entry, and the shell pins and unpins through
// `aptus-clip-store pin|unpin <id>`; the shell only reads the file.
//
// Code heuristic (§7, the mono preview): at least previewCodeIndicatorMin of { a line ending in
// one of `{};=()`, a line with leading indentation }.

// TODO(phase): split lines, 'id\tpreview' (skip malformed), image via parseImage; pinned = ids
//   in pins; order pinned (pin order) then the rest as listed.
// The Clip entries of `cliphist list` output with the pinned ids: pinned first (pin order), then
// newest first.
function parseList(text, pins) { throw new Error("not implemented") }
// TODO(phase): /^\[\[ binary data (.+?) (\w+) (\d+)x(\d+) \]\]$/ → { size, format, width, height
//   }.
// An image preview line's { format, size, width, height }, or null for text.
function parseImage(preview) { throw new Error("not implemented") }
// TODO(phase): JSON.parse; v 1 and ids array of strings else [].
// The pinned ids of clip-pins.json's text ([] for junk).
function parsePins(text) { throw new Error("not implemented") }
// TODO(phase): JSON.stringify({ v: 1, ids }).
// clip-pins.json's text for ids.
function pinsText(ids) { throw new Error("not implemented") }
// TODO(phase): count lines ending in one of {};=() and lines starting with 2+ spaces or a tab; ≥
//   min indicators (each kind counts once).
// The text looks like code (§7).
function looksLikeCode(text, min) { throw new Error("not implemented") }
// TODO(phase): image → 'Image · w × h'; text → first non-empty line, whitespace collapsed, ≤ 200
//   chars.
// The row title of a clip entry (first line, whitespace collapsed; images: "Image · 640 × 480").
function title(entry) { throw new Error("not implemented") }
