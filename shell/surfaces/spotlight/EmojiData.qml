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
    // Folded search keys per item (name and keywords, js/rank.js fold), built once on load.
    property var _keys: []
}
