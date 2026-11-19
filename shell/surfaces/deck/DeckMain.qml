pragma ComponentBehavior: Bound
// The Deck's main view (surfaces/deck.md §2): two rows of toggle tiles, the sliders, the media
// card (only with a player), the power row, a hairline and the footer. It shows the records the
// Deck computes (deck.js) and reports what was clicked; the Deck acts and drives the keyboard.
// Owner: S5.
import QtQuick
import qs.core
import qs.components
import "../bar/js/bar.js" as BarJs

Item {
    id: root

    // deck.js records. The delegates come from the id models below (bar.js syncIds), so a
    // rebuilt record list keeps every Tile and slider alive (M-18's state roll, a drag in
    // progress); each delegate looks its record up by id.
    property var tiles: []
    property var sliders: []
    property var powerRow: ({ hasBattery: false, glyph: "", ink: "main", text: "", profile: "" })
    readonly property ListModel tileModel: ListModel {}
    readonly property ListModel sliderModel: ListModel {}
    // Media players (MprisPlayer objects) and the one shown.
    property var players: []
    property int mediaIndex: 0
    // The keyboard focus (deck.js focus), whether its ring shows, the pulsing item (a section
    // target { row, item }; both "" none: "power" is a tile and the power row).
    property var focusAt: ({ row: "", item: "" })
    property bool keyboardNav: false
    property var pulse: ({ row: "", item: "" })
    // The height the Deck may give the view (deck.js geometry); taller content scrolls.
    property real maxHeight: 0
    // The content's own height (the Deck's target height follows it).
    readonly property real naturalHeight: column.implicitHeight

    signal tileToggled(string id)
    // The chevron or a right click: the tile's page or menu (anchor in this item's coordinates).
    signal tileAlternate(string id, real x, real y)
    signal sliderMoved(string id, real value)
    signal sliderGlyphClicked(string id)
    signal sliderPage(string id)
    // "previous" | "toggle" | "next" | "raise" on the shown player; picked: the pager.
    signal mediaAction(string action)
    signal mediaPicked(int index)
    signal powerClicked()
    signal footerClicked(string id, real x, real y)

    readonly property var _t: Tokens.surfaces.deck

    // A row's rect in this item (scrolling a section into view), or null.
    function rowRect(id: string): var {
        let it = null;
        if (id.indexOf("tiles") === 0) {
            const r = Number(id.substring(5));
            const first = tileRepeater.itemAt(r * _t.tileColumns);
            if (first) {
                const p = first.mapToItem(root, 0, 0);
                return { x: 0, y: p.y, width: width, height: first.height };
            }
            return null;
        }
        if (id === "media") it = media;
        else if (id === "power") it = power;
        else if (id === "footer") it = footer;
        else {
            for (let i = 0; i < sliderRepeater.count; i++) {
                const s = sliderRepeater.itemAt(i) as DeckSlider;
                if (s && s.record.id === id) it = s;
            }
        }
        if (!it || !it.visible) return null;
        const q = it.mapToItem(root, 0, 0);
        return { x: q.x, y: q.y, width: it.width, height: it.height };
    }
    // Scroll so a row shows (a section target, the keyboard focus).
    function ensureVisible(id: string): void {
        const r = rowRect(id);
        if (!r) return;
        const y = r.y + scroller.contentY;
        if (y < scroller.contentY) scroller.contentY = y;
        else if (y + r.height > scroller.contentY + scroller.height)
            scroller.contentY = Math.min(scroller.contentHeight - scroller.height, y + r.height - scroller.height);
    }
    // An item's rect in this item (a tile's menu anchor), or null.
    function itemRect(id: string): var {
        for (let i = 0; i < tileRepeater.count; i++) {
            const t = tileRepeater.itemAt(i) as Tile;
            if (t && root.tileModel.get(i).rid === id) {
                const p = t.mapToItem(root, 0, 0);
                return { x: p.x, y: p.y, width: t.width, height: t.height };
            }
        }
        const f = footer.buttonRect(id);
        if (f) {
            const q = footer.mapToItem(root, f.x, f.y);
            return { x: q.x, y: q.y, width: f.width, height: f.height };
        }
        return null;
    }

    onTilesChanged: BarJs.syncIds(tileModel, tiles.map(t => t.id), "rid")
    onSlidersChanged: BarJs.syncIds(sliderModel, sliders.map(t => t.id), "rid")
    Component.onCompleted: {
        BarJs.syncIds(tileModel, tiles.map(t => t.id), "rid");
        BarJs.syncIds(sliderModel, sliders.map(t => t.id), "rid");
    }

    Flickable {
        id: scroller
        width: root.width
        height: Math.min(column.implicitHeight, root.maxHeight)
        contentHeight: column.implicitHeight
        interactive: contentHeight > height
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: column
            width: scroller.width
            spacing: Tokens.gapDrawerSection

            Grid {
                columns: root._t.tileColumns
                columnSpacing: Tokens.gapDrawerItem
                rowSpacing: Tokens.gapDrawerItem
                Repeater {
                    id: tileRepeater
                    model: root.tileModel
                    delegate: Tile {
                        id: tile
                        required property string rid
                        readonly property var record: root.tiles.find(t => t.id === rid) || null
                        width: root._t.tileWidth
                        glyph: record ? record.glyph : ""
                        label: record ? record.label : ""
                        stateText: record ? record.stateText : ""
                        on: !!record && record.on
                        hasPage: !!record && record.hasPage
                        disabledReason: record ? record.disabledReason : ""
                        keyboardFocus: root.keyboardNav && root.focusAt.item === rid && root.focusAt.row.indexOf("tiles") === 0
                        Accessible.name: record ? record.name : ""
                        onToggled: root.tileToggled(rid)
                        onPageRequested: root.tileAlternate(rid, tile.x + tile.width - Tokens.tile.chevronWidth / 2, tile.y + tile.height)
                        PulseWash {
                            anchors.fill: parent
                            radius: Tokens.tile.radius
                            pulsing: root.pulse.item === tile.rid && root.pulse.row.indexOf("tiles") === 0
                        }
                    }
                }
            }
            Column {
                width: parent.width
                visible: root.sliders.length > 0
                Repeater {
                    id: sliderRepeater
                    model: root.sliderModel
                    delegate: DeckSlider {
                        id: slider
                        required property string rid
                        width: parent ? parent.width : 0
                        // the record by id, kept when it leaves (no self-referencing binding: undefined on removal)
                        readonly property var found: root.sliders.find(s => s.id === rid) || null
                        onFoundChanged: if (found) record = found
                        Component.onCompleted: if (found) record = found
                        keyboardFocus: root.keyboardNav && root.focusAt.row === rid
                        pulsing: root.pulse.row === rid
                        onMoved: value => root.sliderMoved(rid, value)
                        onGlyphClicked: root.sliderGlyphClicked(rid)
                        onPageRequested: root.sliderPage(rid)
                    }
                }
            }
            DeckMedia {
                id: media
                width: parent.width
                visible: root.players.length > 0
                players: root.players
                index: root.mediaIndex
                keyboardFocus: root.keyboardNav && root.focusAt.row === "media"
                onAction: name => root.mediaAction(name)
                onPicked: index => root.mediaPicked(index)
            }
            DeckPowerRow {
                id: power
                width: parent.width
                record: root.powerRow
                keyboardFocus: root.keyboardNav && root.focusAt.row === "power"
                pulsing: root.pulse.row === "power"
                onClicked: root.powerClicked()
            }
            Rectangle {
                width: parent.width
                height: Tokens.menu.separatorWidth
                color: Tokens.line
            }
            DeckFooter {
                id: footer
                width: parent.width
                focusItem: root.focusAt.row === "footer" ? root.focusAt.item : ""
                keyboardNav: root.keyboardNav
                onClicked: (id, x, y) => {
                    const p = footer.mapToItem(root, x, y);
                    root.footerClicked(id, p.x, p.y);
                }
            }
        }
    }
}
