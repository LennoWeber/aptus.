pragma ComponentBehavior: Bound
// The Alt+Tab switcher strip, a notch mode (surfaces/overview.md §1): one card per window of the
// Switcher service's snapshot, the selection as a `current` wash moving on spring.snappy (M-13),
// the strip scrolling past surfaces.switcher.maxWidth with the selection centred. It holds the
// keyboard while shown: Tab / Shift+Tab / ← →, the key above Tab (Alt+`, Alt+^), Q, Enter; Esc
// comes through back() (the Esc ladder) and cancels.
// Owner: S7.
import QtQuick
import qs.components

NotchMode {
    id: root

    // TODO(phase): items, index bind Switcher.items / Switcher.index; badges binds
    // spansWorkspaces(items).
    // The cards: Switcher.items (switcher.js items) and the selection Switcher.index.
    readonly property var items: []
    readonly property int index: -1
    // Whether the cards carry a workspace badge (the windows span workspaces, switcher.js).
    readonly property bool badges: false

    // The strip's geometry (switcher.js geometry): bulge size, content width and the scroll that
    // keeps the selection centred.
    // TODO(phase): geometry(_rows.length, index): leaving cards keep their room until their row
    // goes, so the bulge does not shrink under a card still fading. Phase 5: maxWidth lowered to
    // the monitor's room inside the frame (5 cards overflowed a 931 px monitor), but at least
    // cardPitch + padding (a monitor not yet sized gives 0).
    readonly property var _geometry: ({ width: 0, height: 0, contentWidth: 0, scroll: 0 })
    // The selection wash's x in content coordinates (follows the selected card on spring.snappy).
    // TODO(phase): binds cardX(max(0, index)) with a SnappySpring Behavior (M-13); index is −1
    // while the strip leaves after a commit or cancel.
    property real _highlightX: 0
    // The content's scroll offset (animated toward _geometry.scroll).
    // TODO(phase): binds _geometry.scroll with a Behavior (standard, surfaces.switcher.selectMs).
    property real _scroll: 0
    // The strip's rows (switcher.js rows: the items plus the cards still leaving) and the
    // ListModel the cards are made from, synced by address (rows { address, leaving }), so a
    // card keeps its delegate while it moves or leaves.
    property var _rows: []
    readonly property ListModel _model: ListModel {}

    // TODO(phase): bulgeWidth / bulgeHeight bind _geometry's width / height.
    // TODO(phase): keys: the "?" rows (Tab, Shift+Tab, `, Q, Enter, Esc).
    // TODO(phase): onItemsChanged and Component.onCompleted (the items are set before the strip
    // exists) → _syncRows; Component.onCompleted also gives the key handler the focus.

    // Esc: cancel the switcher (focus stays). True: the switcher closes itself.
    function back(): bool { throw new Error("not implemented"); }
    // A key while shown: Tab / Shift+Tab / ← → move, the key above Tab cycles the app, Q closes
    // the selected window, Enter commits. True when taken.
    function _onKey(event: var): bool { throw new Error("not implemented"); }
    // Switcher.items changed: rows and model (switcher.js rowsFor).
    function _syncRows(): void { throw new Error("not implemented"); }
    // A leaving card's exit ended: its row goes (switcher.js dropRow).
    function _dropRow(address: string): void { throw new Error("not implemented"); }

    // TODO(phase): a MouseArea over the whole strip eats clicks on its padding (they would reach
    // the away catcher below and close the switcher).
    // TODO(phase): the content: inset padding / 2, clipped, shifted by −_scroll.
    // TODO(phase): in it, the selection wash (`current`, cardWidth × cardHeight) at _highlightX.
    // TODO(phase): in it, a Repeater over _model of SwitcherCard at cardX(its item index); a
    // leaving card keeps its x; the others close its gap after dismiss.fade (dismiss.closeGap).
    // TODO(phase): each card: item, selected (its item index = index), workspaceBadge = badges,
    // leaving from the row; position set once at creation (not bound).
    // TODO(phase): card signals: clicked → Switcher.pick(its index), middleClicked →
    // Switcher.closeWindow(its index), exited → _dropRow(address).
    // TODO(phase): an Item with the focus whose Keys.onPressed asks _onKey (accepted when true).
}
