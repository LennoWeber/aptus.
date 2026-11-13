pragma Singleton
// The bundled emoji, symbol and kaomoji list (shell/assets/emoji.json, built by
// lib/aptus/emoji_data.py from CLDR), loaded on the first use of the emoji scope and kept for the
// session (Spotlight itself is created per open).
//
// emoji.json: { "v": 1, "cldr": "<version>", "items": [Item, …] }
// An Item: { c: string (the character sequence), n: string (CLDR short name), k: [keywords],
//            g: "emoji" | "symbol" | "kaomoji" (group), t: bool (takes a skin tone; optional) }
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
    //   _keys = items.map(i => Fold.fold(i.n + ' ' + i.k.join(' '))); loaded; measure the load
    //   (Log perf) and the RSS cost in phase 5.
    // Read emoji.json once (synchronously: the first `:` keystroke needs it at once).
    function load(): void { throw new Error("not implemented"); }
    // TODO(phase): empty query → the first max items; else rank.matchText on the folded name
    //   (ranges for the title) and keywords (× matchKeywordFactor); sort by score, CLDR order on
    //   ties; first max.
    // The items whose folded name or keywords match a folded query, best first, at most `max`:
    // [{ item, match }] (js/rank.js Match on the name; keywords × matchKeywordFactor).
    function search(query: string, max: int, w: var): var { throw new Error("not implemented"); }
}
