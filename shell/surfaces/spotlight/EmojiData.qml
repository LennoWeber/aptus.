pragma Singleton
// The bundled emoji, symbol and kaomoji list (shell/assets/emoji.json, built by
// lib/aptus/emoji_data.py from CLDR), loaded on the first use of the emoji scope and kept for the
// session (Spotlight itself is created per open).
//
// emoji.json: { "v": 1, "cldr": "<version>", "items": [Item, …] }
// An Item: { c: string (the character sequence), n: string (CLDR short name), k: [keywords],
//            g: "emoji" | "symbol" | "kaomoji" (group), t: bool (takes a skin tone; optional),
//            s: string (the folded search key: name and keywords) }
import QtQuick
import Quickshell

Singleton {
    id: root

    // The file was read and parsed.
    property bool loaded: false
    // The items in file order (CLDR order: smileys first).
    property var items: []
    // Folded search keys per item (name and keywords, services/js/fold.js), built once on load.
    property var _keys: []

    // TODO(phase): FileView (blockLoading true) of Paths.emojiFile once; JSON.parse; items;
    //   _keys = items.map(i => i.s) (emoji.json carries the folded search key: folding at load
    //   cost 25 ms in phase 5); Spotlight calls load() 400 ms after it opened (after M-09) or at
    //   once on the first `:`; parse ≈ 31 ms one-time (2 307 items, 216 KB); Log perf.
    // Read emoji.json once (synchronously: the first `:` keystroke needs it at once).
    function load(): void { throw new Error("not implemented"); }
    // TODO(phase): empty query → the first max items; else prefix/word-start/substring on the
    //   folded keys only (no fuzzy: 1.4 ms per query over 2 307 keys in phase 5), name matches
    //   before keyword matches, CLDR order on ties; ranges via rank.matchText on the name of the
    //   kept items only; first max.
    // The items whose folded name or keywords match a folded query, best first, at most `max`:
    // [{ item, match }] (js/rank.js Match on the name; keywords × matchKeywordFactor).
    function search(query: string, max: int, w: var): var { throw new Error("not implemented"); }
}
