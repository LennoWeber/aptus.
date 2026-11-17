pragma ComponentBehavior: Bound
// The Deck (surfaces/deck.md): everything about the machine in one drawer docked into the
// top-right corner. Its bulge (dock `topRight`) grows down from the bar with the frame (M-16);
// the main view (tiles, sliders, media, power row, footer) and one page at a time (M-17) show
// inside it. Pages come from MonitorState.deckPages (SurfaceManager pushes and pops them); an
// expanded row inside a page takes Esc first. Loaded only while open or closing (DrawerSlot).
// Its own choreography replaces Choreographed's (the content rises deck.contentRise, 12 px).
// Owner: S5.
import QtQuick
import qs.core
import qs.components
import qs.services
import "js/deck.js" as D
import "js/pages.js" as P

Drawer {
    id: root

    choreographed: false
    opacity: 1
    transform: []

    // This monitor's state (deckPages) and the view on top: "main" or a page id (pages.js).
    readonly property MonitorState monitorState: SurfaceManager.monitors[monitorName] || null
    readonly property var pages: monitorState ? monitorState.deckPages : ["main"]
    readonly property string view: "main"
    // Geometry (deck.js geometry) and the height the shown view asks for (clamped).
    readonly property var geometry: ({ x: 0, y: 0, width: 0, maxHeight: 0 })
    readonly property real targetHeight: 0
    // The main view's data (deck.js): tiles, sliders, the power row, the rows of the keyboard model.
    readonly property var tiles: []
    readonly property var sliders: []
    readonly property var powerRow: ({ hasBattery: false, glyph: "", ink: "main", text: "", profile: "" })
    readonly property var rows: []
    // The main view's keyboard focus (deck.js focus) and whether its ring shows (after a key).
    property var focusAt: ({ row: "", item: "" })
    property bool keyboardNav: false
    // The item pulsing after an open from a status item (a deck.js section target { row, item };
    // both "" none, §9).
    property var pulse: ({ row: "", item: "" })
    // The media card's player index (several players: the pager, [ ]).
    property int mediaIndex: 0

    // M-16: 0 → 1 while opening (the height grows with it, the coves too), 1 → 0 while closing.
    property real _progress: 0
    // The content's fade and rise (from deck.contentDelayMs; out first on close).
    property real _contentOpacity: 0
    property real _contentRise: 0
    // The height the body follows (spring.gentle towards targetHeight once open).
    property real _height: 0
    // M-17: the page leaving ("" none), the push direction (+1 push, -1 pop), progress 0 → 1.
    property string _leavingView: ""
    property int _direction: 1
    property real _pageProgress: 1
    // The section target waiting for the content to settle (deck.js section target), or null.
    property var _pendingSection: null
    // This close is not the hero's (another surface took over, or MonitorState.instant): the
    // content goes at once and only the geometry runs its exit (04 §3 rule 8). Set in _end.
    property bool _plainExit: false
    // The perf log (07 §12): when the Deck opened and was created, whether the first frame is logged.
    property real _openedAt: 0
    readonly property real _createdAt: Date.now()
    property bool _frameLogged: true
    // The monitor the DeckState entry was published under.
    property string _publishedAs: ""
    readonly property var _t: Tokens.surfaces.deck

    bulge.dock: "topRight"
    bulge.shown: _height > 0
    bulge.height: _height
    bulge.width: _t.width
    bulge.cove: Tokens.cove * _progress
    bulge.radius: Tokens.surfaceRadius
    busy: _progress > 0

    keys: [{ keys: "↑ ↓", does: "Move between rows" }, { keys: "← →", does: "Tiles, or change a slider" },
           { keys: "Home / End", does: "Slider to its minimum / maximum" },
           { keys: "Space / Enter", does: "Toggle or activate" }, { keys: "Shift+Enter", does: "Open its page or menu" },
           { keys: "M", does: "Mute the focused slider" }, { keys: "[ ]", does: "Previous / next player" },
           { keys: "Tab / Shift+Tab", does: "Next / previous section" }, { keys: "Esc", does: "Back, then close" }]

    // The keys (the Deck holds the keyboard while open): the page on top first (an expanded
    // row's Esc), then the main view's model. True when taken; an Esc not taken reaches the
    // shell's ladder (SurfaceManager.back: pop the page, then close).
    function _onKey(event: var): bool { throw new Error("not implemented"); }
    // The main view's actions: a tile's toggle and its alternative (page, menu, settings).
    function _toggleTile(id: string): void { throw new Error("not implemented"); }
    function _tileAlternate(id: string, x: real, y: real): void { throw new Error("not implemented"); }
    function _sliderMoved(id: string, value: real): void { throw new Error("not implemented"); }
    function _sliderGlyph(id: string): void { throw new Error("not implemented"); }
    // Push a page (SurfaceManager.open("deck", { page, … })).
    function _openPage(id: string, args: var): void { throw new Error("not implemented"); }
    function _media(action: string): void { throw new Error("not implemented"); }
    function _footer(id: string, x: real, y: real): void { throw new Error("not implemented"); }
    // A menu row chosen (deck.js menu action ids).
    function _menuAction(row: var): void { throw new Error("not implemented"); }
    // Enter / Space (alternate: Shift+Enter) on the focused item of the main view.
    function _activateFocused(alternate: bool): void { throw new Error("not implemented"); }
    // The open (M-16 in, the focus, the section target) and the close (M-16 out; no content fade
    // when another surface is the hero, 04 §3 rule 8).
    function _begin(): void { throw new Error("not implemented"); }
    function _end(): void { throw new Error("not implemented"); }
    // The pages changed (push / pop): M-17 from the view that leaves.
    function _pagesChanged(previousView: string): void { throw new Error("not implemented"); }
    // Scroll the main view so a row shows, then pulse an item (§9).
    function _applySection(): void { throw new Error("not implemented"); }
    // Write the DeckState entry.
    function _publish(): void { throw new Error("not implemented"); }
    // The tile and slider inputs read from the services (deck.js shapes).
    function _tileInput(): var { throw new Error("not implemented"); }
    function _sliderInput(): var { throw new Error("not implemented"); }
}
