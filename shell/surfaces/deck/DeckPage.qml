pragma ComponentBehavior: Bound
// The base of the Deck's pages (surfaces/deck.md §8): the header (back chevron, `title`, a quiet
// note such as "Scanning", the page's main switch on the right), a hairline, and the page's
// content below it, which scrolls when the Deck reaches its maximum height. The Deck forwards
// keys to handleKey (phase 3); a page with an expanded row takes Esc there first.
// Owner: S5.
import QtQuick
import qs.core
import qs.components
import "js/pages.js" as P

Item {
    id: root

    // The page's content (the rows), placed below the header.
    default property alias content: column.data

    // Set by the Deck.
    property string monitorName: ""
    // This page is on top (not leaving); a page that is leaving takes no keys and stops its scans.
    property bool active: false
    property bool keyboardNav: false
    // The height the Deck may give the content (its maximum minus the header).
    property real maxContentHeight: 0
    // The Deck's open args (a page's own scroll target: { startAt }).
    property var pageArgs: ({})

    // Set by the page.
    property string title: ""
    // The header's quiet note ("Scanning", "" none).
    property string note: ""
    property bool hasSwitch: false
    property bool switchOn: false
    property string switchName: ""
    // Disabled with a reason ("Blocked by hardware switch").
    property string switchReason: ""
    // The page's keyboard rows (pages.js) and the focused row id ("" none; "switch": the header's).
    property var rows: []
    property string focusId: ""
    // What DeckState shows of the page (its own summary).
    property var summary: ({})
    // The page's own height: the header and all of its content (the Deck clamps it).
    readonly property real naturalHeight: Tokens.surfaces.deck.pageHeaderHeight + column.implicitHeight

    signal switchToggled(bool on)
    // The header's back chevron (the Deck pops the page, as Esc does).
    signal backRequested()

    property var _previousRows: []
    onRowsChanged: {
        focusId = P.reconcileFocus(rows, focusId, _previousRows);
        _previousRows = rows;
    }

    // The header: back chevron, title, the quiet note, the page's switch; a hairline below.
    Item {
        id: header
        width: root.width
        height: Tokens.surfaces.deck.pageHeaderHeight
        IconButton {
            id: back
            anchors.verticalCenter: parent.verticalCenter
            glyph: "chevron_left"
            tooltip: "Back · Esc"
            onClicked: root.backRequested()
        }
        Label {
            anchors.left: back.right
            anchors.leftMargin: Tokens.s3
            anchors.verticalCenter: parent.verticalCenter
            type: "title"
            text: root.title
        }
        Label {
            anchors.right: toggle.visible ? toggle.left : parent.right
            anchors.rightMargin: Tokens.s5
            anchors.verticalCenter: parent.verticalCenter
            visible: root.note !== ""
            ink: "meta"
            text: root.note
        }
        Item {
            id: toggle
            anchors.right: parent.right
            anchors.rightMargin: Tokens.padRowH
            anchors.verticalCenter: parent.verticalCenter
            width: theSwitch.width
            height: theSwitch.height
            visible: root.hasSwitch
            Switch {
                id: theSwitch
                checked: root.switchOn
                enabled: root.switchReason === ""
                accessibleName: root.switchName
                keyboardFocus: root.keyboardNav && root.focusId === "switch"
                onToggled: on => root.switchToggled(on)
            }
            // the reason a disabled switch is disabled (03 §8)
            MouseArea {
                id: reasonHover
                anchors.fill: parent
                hoverEnabled: true
                visible: root.switchReason !== ""
            }
            Tooltip {
                target: toggle
                text: root.switchReason
                active: reasonHover.containsMouse
            }
        }
        Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width
            height: Tokens.menu.separatorWidth
            color: Tokens.line
        }
    }
    // The page's content: a column in a Flickable below the header (deck.pageHeaderHeight),
    // scrolling once it is taller than maxContentHeight; a slider keeps its drag (preventStealing).
    Flickable {
        id: scroller
        y: Tokens.surfaces.deck.pageHeaderHeight
        width: root.width
        height: Math.min(column.implicitHeight, root.maxContentHeight)
        contentHeight: column.implicitHeight
        interactive: contentHeight > height
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: column
            width: scroller.width
            topPadding: Tokens.s4
            spacing: Tokens.s1
        }
    }

    // A key from the Deck (this page on top): ↑ ↓ over `rows`, Space the header switch; a page
    // adds its own in pageKey. True when taken (an Esc taken collapses an expanded row).
    function handleKey(event: var): bool {
        if (!active) return false;
        if (pageKey(event)) return true;
        const k = event.key;
        if (k === Qt.Key_Up || k === Qt.Key_Down) {
            focusId = P.moveFocus(rows, focusId, k === Qt.Key_Down ? 1 : -1);
            if (focusId !== "") ensureVisible(focusId);
            return true;
        }
        if ((k === Qt.Key_Space || k === Qt.Key_Return || k === Qt.Key_Enter) && focusId === "switch") {
            if (hasSwitch && switchReason === "") switchToggled(!switchOn);
            return true;
        }
        return false;
    }
    // The page's own keys (Enter on a row, Shift+Enter, ← → on a slider…); false: not taken.
    function pageKey(event: var): bool { return false; }
    // Scroll the content so a row shows.
    function ensureVisible(id: string): void {
        const r = rowRect(id);
        if (!r) return;
        if (r.y < scroller.contentY) scroller.contentY = Math.max(0, r.y - column.topPadding);
        else if (r.y + r.height > scroller.contentY + scroller.height)
            scroller.contentY = Math.min(scroller.contentHeight - scroller.height, r.y + r.height - scroller.height);
    }
    // The item of a row id (a delegate whose objectName is "row:<id>"), or null.
    function rowItem(id: string): Item { return _find(column, "row:" + id, 0); }
    function _find(item: Item, name: string, depth: int): Item {
        const kids = item.children;
        for (let i = 0; i < kids.length; i++) {
            const c = kids[i];
            if (c.objectName === name) return c;
            if (depth < 2) {
                const f = _find(c, name, depth + 1);
                if (f) return f;
            }
        }
        return null;
    }
    // A row's rect in the content (ensureVisible, menu anchors), or null.
    function rowRect(id: string): var {
        const it = rowItem(id);
        if (!it || !it.visible) return null;
        const p = it.mapToItem(column, 0, 0);
        return { x: p.x, y: p.y, width: it.width, height: it.height };
    }
    // A menu anchored at a point of this page (monitor-local through mapToItem).
    function openMenu(model: var, x: real, y: real, onTriggered: var): void {
        const p = root.mapToItem(null, x, y);
        SurfaceManager.openMenu(monitorName, { anchorX: p.x, anchorY: p.y, owner: "deck", model: model, onTriggered: onTriggered });
    }
    // A menu anchored below a row (Shift+Enter, a row's chevron).
    function openMenuAt(item: Item, x: real, y: real, model: var, onTriggered: var): void {
        const p = item.mapToItem(root, x, y);
        openMenu(model, p.x, p.y, onTriggered);
    }
    // The next value of a Segmented's options in a direction (← → on a segmented row).
    function stepOption(options: var, value: var, direction: int): var {
        const at = options.findIndex(o => o.value === value);
        const next = Math.max(0, Math.min(options.length - 1, (at < 0 ? 0 : at) + direction));
        return options.length > 0 ? options[next].value : value;
    }
    function isEnter(event: var): bool { return event.key === Qt.Key_Return || event.key === Qt.Key_Enter; }
    function isShift(event: var): bool { return (event.modifiers & Qt.ShiftModifier) !== 0; }
}
