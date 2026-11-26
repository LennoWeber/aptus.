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
import Quickshell.Io
import qs.core
import "../../services/js/fold.js" as Fold
import "js/rank.js" as Rank

Singleton {
    id: root

    // The file was read and parsed.
    property bool loaded: false
    // The items in file order (CLDR order: smileys first).
    property var items: []
    // Folded search keys per item (name and keywords, from emoji.json's `s`) and folded names.
    property var _keys: []
    property var _names: []

    // Read emoji.json once (synchronously: the first `:` keystroke needs it at once).
    function load(): void {
        if (loaded) return;
        const t0 = Date.now();
        file.path = Paths.emojiFile;
        let data = null;
        try {
            data = JSON.parse(file.text());
        } catch (e) {
            Log.warn("spotlight.emoji", "emoji.json is not readable: " + e);
        }
        file.path = "";                                 // the parsed items are kept, not the text
        const list = data && Array.isArray(data.items) ? data.items : [];
        items = list;
        _keys = list.map(i => String(i.s || ""));
        _names = list.map(i => Fold.fold(String(i.n || "")));
        loaded = true;
        Log.debug("spotlight.emoji", list.length + " items loaded in " + (Date.now() - t0) + " ms");
    }
    // The items whose folded name or keywords match a folded query, best first, at most `max`:
    // [{ item, match }] (js/rank.js Match on the name; keywords × matchKeywordFactor). No fuzzy
    // matching (phase 5: prefix, word start and substring stay under 2 ms over every key).
    function search(query: string, max: int, w: var): var {
        if (!loaded) load();
        const q = query.trim();
        const out = [];
        if (q === "") {
            for (let i = 0; i < items.length && out.length < max; i++) out.push({ item: items[i], match: null });
            return out;
        }
        const sc = w.matchScores, kf = w.matchKeywordFactor;
        const hits = [];
        for (let i = 0; i < _keys.length; i++) {
            const name = _names[i];
            let score = 0;
            if (name === q) score = sc.exact;
            else if (name.indexOf(q) === 0) score = sc.prefix;
            else if (name.indexOf(" " + q) >= 0) score = sc.wordStart;
            else if (name.indexOf(q) >= 0) score = sc.substring;
            else if (_keys[i].indexOf(" " + q) >= 0) score = sc.wordStart * kf;
            else if (_keys[i].indexOf(q) >= 0) score = sc.substring * kf;
            if (score > 0) hits.push({ i: i, score: score });
        }
        hits.sort((a, b) => b.score - a.score || a.i - b.i);
        for (let k = 0; k < hits.length && k < max; k++) {
            const item = items[hits[k].i];
            const m = Rank.matchText(q, String(item.n), sc);
            out.push({ item: item, match: { score: hits[k].score, kind: m ? m.kind : "substring", field: m ? "name" : "keyword",
                                             ranges: m ? m.ranges : [] } });
        }
        return out;
    }

    FileView {
        id: file
        blockLoading: true
    }
}
