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
// one of `{};=()`, a line with leading indentation, a brace or a line starting with a keyword }.

// The Clip entries of `cliphist list` output with the pinned ids: pinned first (pin order), then
// newest first.
function parseList(text, pins) {
    invariant(typeof text === "string", "text is not a string")
    invariant(Array.isArray(pins), "pins is not a list")
    var lines = text.split("\n")
    var byId = {}, order = []
    for (var i = 0; i < lines.length; i++) {
        var tab = lines[i].indexOf("\t")
        if (tab <= 0) continue
        var id = lines[i].substring(0, tab)
        if (!/^[0-9]+$/.test(id) || byId[id]) continue
        var preview = lines[i].substring(tab + 1)
        var img = parseImage(preview)
        byId[id] = { id: id, text: img ? "" : preview, image: !!img, format: img ? img.format : "", size: img ? img.size : "",
                     width: img ? img.width : 0, height: img ? img.height : 0, pinned: false }
        order.push(id)
    }
    var out = []
    for (var p = 0; p < pins.length; p++) {
        var e = byId[pins[p]]
        if (e && !e.pinned) { e.pinned = true; out.push(e) }
    }
    for (var k = 0; k < order.length; k++) if (!byId[order[k]].pinned) out.push(byId[order[k]])
    return out
}
// An image preview line's { format, size, width, height }, or null for text.
function parseImage(preview) {
    var m = /^\[\[ binary data (.+?) (\w+) (\d+)x(\d+) \]\]$/.exec(String(preview))
    return m ? { size: m[1], format: m[2].toLowerCase(), width: +m[3], height: +m[4] } : null
}
// The pinned ids of clip-pins.json's text ([] for junk).
function parsePins(text) {
    try {
        var o = JSON.parse(text)
        if (o && o.v === 1 && Array.isArray(o.ids))
            return o.ids.filter(function (i, k, a) { return typeof i === "string" && /^[0-9]+$/.test(i) && a.indexOf(i) === k })
    } catch (e) {}
    return []
}
// clip-pins.json's text for ids.
function pinsText(ids) {
    invariant(Array.isArray(ids) && ids.every(function (i) { return /^[0-9]+$/.test(i) }), "pin ids are cliphist numbers")
    return JSON.stringify({ v: 1, ids: ids })
}
// The text looks like code (§7).
function looksLikeCode(text, min) {
    invariant(min > 0, "min must be positive")
    var lines = String(text).split("\n")
    var ends = false, indent = false, braces = false
    for (var i = 0; i < lines.length; i++) {
        var l = lines[i].replace(/\s+$/, "")
        if (l === "") continue
        if (/[{};=()]$/.test(l)) ends = true
        if (/^(\t| {2,})\S/.test(lines[i])) indent = true
        if (/[{}]/.test(l) || /^\s*(def|function|class|import|#include|fn|let|const|var|return)\b/.test(l)) braces = true
    }
    return (ends ? 1 : 0) + (indent ? 1 : 0) + (braces ? 1 : 0) >= min
}
// The row title of a clip entry (first line, whitespace collapsed; images: "Image · 640 × 480").
function title(entry) {
    if (entry.image) return "Image · " + entry.width + " × " + entry.height
    var lines = String(entry.text).split("\n")
    for (var i = 0; i < lines.length; i++) {
        var t = lines[i].replace(/\s+/g, " ").trim()
        if (t !== "") return t.length > 200 ? t.substring(0, 200) + "…" : t
    }
    return "(blank)"
}

// Invariants (phase 6): they throw "clip invariant: …".
function invariant(cond, message) { if (!cond) throw new Error("clip invariant: " + message) }
