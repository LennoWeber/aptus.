pragma ComponentBehavior: Bound
// The Alt+Tab switcher strip, a notch mode (surfaces/overview.md §1): one card per window of the
// Switcher service's snapshot, the selection as a `current` wash moving on spring.snappy (M-13),
// the strip scrolling past surfaces.switcher.maxWidth with the selection centred. It holds the
// keyboard while shown: Tab / Shift+Tab / ← →, the key above Tab (Alt+`, Alt+^), Q, Enter; Esc
// comes through back() (the Esc ladder) and cancels.
// Owner: S7.
import QtQuick
import qs.core
import qs.components
import qs.services
import "../../services/js/switcher.js" as S
import "../bar/js/bar.js" as B

NotchMode {
    id: root

    // The cards: Switcher.items (switcher.js items) and the selection Switcher.index. A commit
    // or cancel writes the idle state before the strip closes: the strip keeps the last
    // snapshot while it leaves (its cards would otherwise all leave and the wash vanish).
    property var items: []
    property int index: -1
    // Whether the cards carry a workspace badge (the windows span workspaces, switcher.js).
    readonly property bool badges: S.spansWorkspaces(items)

    // Tokens.surfaces.switcher with maxWidth lowered to the monitor's room inside the frame
    // (phase 5: 5 cards overflowed a 931 px monitor), but at least one card.
    readonly property var _tokens: {
        const t = Tokens.surfaces.switcher;
        const w = root.Window.window ? root.Window.window.width : 0;
        const room = w - 2 * (Tokens.frameEdge + Tokens.padDrawer);
        return Object.assign({}, t, { maxWidth: Math.max(t.cardPitch + t.padding, Math.min(t.maxWidth, room)) });
    }
    // The strip's geometry (switcher.js geometry): bulge size, content width and the scroll that
    // keeps the selection centred. Leaving cards keep their room until their row goes, so the
    // bulge does not shrink under a card still fading.
    readonly property var _geometry: S.geometry(Math.max(1, _rows.length), index, _tokens)
    // The selection wash's x in content coordinates (follows the selected card on spring.snappy);
    // index is −1 while the strip leaves after a commit or cancel.
    property real _highlightX: S.cardX(Math.max(0, index), _tokens)
    Behavior on _highlightX { SnappySpring {} }
    // The content's scroll offset (animated toward _geometry.scroll).
    property real _scroll: _geometry.scroll
    Behavior on _scroll { StandardAnimation { duration: Tokens.surfaces.switcher.selectMs } }
    // The strip's rows (switcher.js rows: the items plus the cards still leaving) and the
    // ListModel the cards are made from, synced by address (rows { address, leaving }), so a
    // card keeps its delegate while it moves or leaves.
    property var _rows: []
    readonly property ListModel _model: ListModel {}

    bulgeWidth: _geometry.width
    bulgeHeight: _geometry.height
    keys: [{ keys: "Tab", does: "Next window" }, { keys: "Shift+Tab", does: "Previous window" },
           { keys: "Alt+`", does: "Next window of this app" }, { keys: "Q", does: "Close window" },
           { keys: "Enter", does: "Switch" }, { keys: "Esc", does: "Cancel" }]

    // The items are set before the strip exists: the first sync runs on completion.
    Binding {
        target: root
        property: "items"
        value: Switcher.items
        when: Switcher.phase !== "idle"
        restoreMode: Binding.RestoreNone
    }
    Binding {
        target: root
        property: "index"
        value: Switcher.index
        when: Switcher.phase !== "idle"
        restoreMode: Binding.RestoreNone
    }
    onItemsChanged: _syncRows()
    Component.onCompleted: {
        _syncRows();
        keyItem.forceActiveFocus();
    }

    // Esc: cancel the switcher (focus stays). True: the switcher closes itself.
    function back(): bool {
        Switcher.cancel();
        return true;
    }
    // A key while shown: Tab / Shift+Tab / ← → move, the key above Tab cycles the app, Q closes
    // the selected window, Enter commits. True when taken.
    function _onKey(event: var): bool {
        const k = event.key;
        // Shift+Tab arrives as Backtab, or as Tab with Shift held
        const back = k === Qt.Key_Backtab || (k === Qt.Key_Tab && (event.modifiers & Qt.ShiftModifier));
        if (back || k === Qt.Key_Left) {
            Switcher.previous();
            return true;
        }
        if (k === Qt.Key_Tab || k === Qt.Key_Right) {
            Switcher.next();
            return true;
        }
        // the key above Tab whatever the layout says (` on US, ^ on German): its scan code
        if (event.nativeScanCode === 49 || k === Qt.Key_QuoteLeft || k === Qt.Key_AsciiCircum || k === Qt.Key_Dead_Circumflex) {
            Switcher.cycleApp();
            return true;
        }
        if (k === Qt.Key_Q) {
            Switcher.closeSelected();
            return true;
        }
        if (k === Qt.Key_Return || k === Qt.Key_Enter) {
            Switcher.commit();
            return true;
        }
        return false;
    }
    // Switcher.items changed: rows and model (switcher.js rowsFor).
    function _syncRows(): void {
        _rows = S.rowsFor(_rows, items);
        B.syncIds(_model, _rows.map(r => r.address), "address");
    }
    // A leaving card's exit ended: its row goes (switcher.js dropRow).
    function _dropRow(address: string): void {
        _rows = S.dropRow(_rows, address);
        B.syncIds(_model, _rows.map(r => r.address), "address");
    }
    function _row(address: string): var {
        for (const r of _rows)
            if (r.address === address)
                return r;
        return null;
    }

    // Clicks on the strip's padding stay here (the away catcher below would close the switcher).
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
    }
    Item {
        x: Tokens.surfaces.switcher.padding / 2
        y: Tokens.surfaces.switcher.padding / 2
        width: root._geometry.width - Tokens.surfaces.switcher.padding
        height: Tokens.surfaces.switcher.cardHeight
        clip: true

        Item {
            x: -root._scroll
            width: root._geometry.contentWidth
            height: parent.height
            Wash {
                x: root._highlightX
                width: Tokens.surfaces.switcher.cardWidth
                height: Tokens.surfaces.switcher.cardHeight
                radius: Tokens.cardRadius
                current: true
                visible: root.index >= 0
            }
            Repeater {
                model: root._model
                delegate: SwitcherCard {
                    id: card
                    required property string address
                    readonly property var _r: root._row(address)
                    readonly property int _itemIndex: root.items.findIndex(i => i.address === address)
                    // a leaving card keeps its x; the others close its gap after its fade
                    property real _x: S.cardX(Math.max(0, _itemIndex), root._tokens)
                    item: _r ? _r.item : ({})
                    leaving: !!_r && _r.leaving
                    selected: _itemIndex >= 0 && _itemIndex === root.index
                    workspaceBadge: root.badges
                    // read once by the card's entrance (its onCompleted)
                    position: Math.max(0, _itemIndex)
                    x: _x
                    Behavior on x {
                        enabled: !card.leaving
                        SequentialAnimation {
                            PauseAnimation { duration: Motion.reduced ? 0 : Motion.catalogueMs("dismiss.fade", true) }
                            StandardAnimation { duration: Motion.catalogueMs("dismiss.closeGap", false) }
                        }
                    }
                    onLeavingChanged: if (leaving) _x = x
                    onClicked: if (_itemIndex >= 0) Switcher.pick(_itemIndex)
                    onMiddleClicked: if (_itemIndex >= 0) Switcher.closeWindow(_itemIndex)
                    onExited: root._dropRow(address)
                }
            }
        }
    }
    Item {
        id: keyItem
        focus: true
        Keys.onPressed: event => {
            if (root._onKey(event)) event.accepted = true;
        }
    }
}
