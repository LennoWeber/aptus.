pragma ComponentBehavior: Bound
// The Deck's footer (surfaces/deck.md §7), 36 high: quiet icon buttons with tooltips: Settings
// (Super+S), Capture (the capture choice), Lock (Super+L), Session (Super+X, morphs into the
// session sheet).
// Owner: S5.
import QtQuick
import qs.core
import qs.components
import "js/deck.js" as D

Item {
    id: root

    // The focused button id ("" none; deck.js footer ids) and whether its ring shows.
    property string focusItem: ""
    property bool keyboardNav: false

    // A button was clicked: its id and its centre bottom (the capture menu's anchor) in this item.
    signal clicked(string id, real x, real y)

    // The buttons: { id, glyph, tooltip }.
    readonly property var buttons: D.FOOTER

    // A button's rect in this item, or null.
    function buttonRect(id: string): var {
        for (let i = 0; i < repeater.count; i++) {
            const b = repeater.itemAt(i) as IconButton;
            if (b && root.buttons[i].id === id) {
                const p = b.mapToItem(root, 0, 0);
                return { x: p.x, y: p.y, width: b.width, height: b.height };
            }
        }
        return null;
    }

    implicitHeight: Tokens.surfaces.deck.footerHeight

    Item {
        id: row
        anchors.fill: parent
        Repeater {
            id: repeater
            model: root.buttons
            delegate: IconButton {
                required property var modelData
                required property int index
                // left to right; the session button sits at the right end
                x: modelData.id === "session" ? row.width - width : index * (width + Tokens.gapDrawerItem)
                y: (row.height - height) / 2
                glyph: modelData.glyph
                tooltip: modelData.tooltip
                keyboardFocus: root.keyboardNav && root.focusItem === modelData.id
                onClicked: root.clicked(modelData.id, x + width / 2, y + height)
            }
        }
    }
}
