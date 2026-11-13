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

    // TODO(phase): items, index: Switcher.items / Switcher.index; badges: switcher.js
    // spansWorkspaces(items); _geometry: switcher.js geometry(items.length, index, tokens).
    // The cards: Switcher.items (switcher.js items) and the selection Switcher.index.
    readonly property var items: []
    readonly property int index: -1
    // Whether the cards carry a workspace badge (the windows span workspaces, switcher.js).
    readonly property bool badges: false

    // The strip's geometry (switcher.js geometry): bulge size, content width and the scroll that
    // keeps the selection centred.
    readonly property var _geometry: ({ width: 0, height: 0, contentWidth: 0, scroll: 0 })
    // The selection wash's x in content coordinates (follows the selected card on spring.snappy).
    property real _highlightX: 0
    // The content's scroll offset (animated toward _geometry.scroll).
    property real _scroll: 0
    // The strip's rows (switcher.js rows: the items plus the cards still leaving) and the
    // ListModel the cards are made from, synced by address (rows { address, leaving }), so a
    // card keeps its delegate while it moves or leaves.
    property var _rows: []
    readonly property ListModel _model: ListModel {}

    // TODO(phase): bulgeWidth / bulgeHeight from _geometry; keys (the "?" rows: Tab, ` , Q,
    // Enter, Esc); onItemsChanged → _syncRows; Component.onCompleted takes the keyboard focus.

    // Esc: cancel the switcher (focus stays). True: the switcher closes itself.
    function back(): bool { throw new Error("not implemented"); }
    // A key while shown: Tab / Shift+Tab / ← → move, the key above Tab cycles the app, Q closes
    // the selected window, Enter commits. True when taken.
    function _onKey(event: var): bool { throw new Error("not implemented"); }
    // Switcher.items changed: rows and model (switcher.js rowsFor).
    function _syncRows(): void { throw new Error("not implemented"); }
    // A leaving card's exit ended: its row goes (switcher.js dropRow).
    function _dropRow(address: string): void { throw new Error("not implemented"); }
    // The x of the card of row `row` in the content (leaving rows before it whose gap closed
    // take no place).
    function _rowX(row: int): real { throw new Error("not implemented"); }

    // TODO(phase): the content: a clipped Item (padding / 2 inset) holding the selection wash
    // (`current`, x = _highlightX on SnappySpring, M-13) and a Repeater over _model of
    // SwitcherCard at _rowX(row) − _scroll (x animated: the gap closes after a leaving card's
    // fade, dismiss.closeGap); clicks → Switcher.pick, middle clicks → Switcher.closeWindow.
    // TODO(phase): Keys.onPressed → _onKey (focus item inside the mode).
}
