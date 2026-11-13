// Spotlight's footer (surfaces/spotlight.md §2): 28 high. With results: the count on the left
// ("3 results") and the selection's actions as keycaps on the right (`↵ Open`, `⇧↵ …`,
// `⌃K Actions`). Empty view: the scope prefixes as keycaps with their names in `ink.meta`
// (`/ files`, `: emoji`, `v clipboard`, `> run`, `+ jot`, `? keys`).
import QtQuick
import qs.core
import qs.components

Item {
    id: root

    // TODO(phase): Label micro ink.meta left.
    // "3 results", "No results", "" (empty view).
    property string countText: ""
    // TODO(phase): a Row of Keycap + Label micro pairs right-aligned.
    // The selection's actions: [{ keys: "↵", label: "Open" }, …] (js/providers.js footerActions).
    property var actions: []
    // TODO(phase): Q.SCOPES as Keycap(prefix) + Label(hint) pairs, wrapped in two rows if needed
    //   (§2 sketch).
    // Show the scope hints instead (the empty view).
    property bool hints: false

    implicitHeight: Tokens.surfaces.spotlight.footerHeight
}
