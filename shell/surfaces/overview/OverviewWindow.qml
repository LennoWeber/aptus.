pragma ComponentBehavior: Bound
// One window inside an overview card (surfaces/overview.md §2): a live `ScreencopyView` of the
// toplevel at the window's position × the card scale, radius 10 × scale (min 4); the app icon
// centred on `raised` when nothing can be captured; a `fullscreen` badge for a fullscreen window.
// Rings: the focused window 1.5 px accent, a filter match 1.5 px ink.sec, the keyboard selection
// the focus-ring geometry in accent; a non-match dims to 25 %. Pressing and moving it past the
// drag threshold starts a drag (M-15).
// Owner: S7.
import QtQuick

Item {
    id: root

    // The window record (Hypr.windows) and its rectangle inside the card (overview.js window rect).
    property var window: ({})
    property var rect: ({ address: "", x: 0, y: 0, width: 0, height: 0, radius: 0, floating: false, fullscreen: false })
    // Capture live (P-09: live while the overview is open; the fallback captures on open and
    // refreshes every second).
    property bool live: true
    // The keyboard selection (focus-ring geometry), Hyprland's focused window (1.5 px accent),
    // a filter match (1.5 px ink.sec), a non-match while a filter is typed (25 %).
    property bool selected: false
    property bool focused: false
    property bool matched: false
    property bool dimmed: false
    // The overview drags this window (Overview._drag.address): the proxy follows the pointer,
    // this one stays faint in its card.
    property bool dragging: false
    // The thumbnails show (overview.thumbDelay after the open starts).
    property bool thumbShown: false

    // A click: go to the window. A middle click: close it (05 §4).
    signal clicked()
    signal middleClicked()
    // A drag past Tokens.dragThreshold: started, moved, released (the pointer in scene
    // coordinates, which are the overview's: its layer covers the monitor).
    signal dragStarted(real x, real y)
    signal dragMoved(real x, real y)
    signal dragEnded(real x, real y)

    // TODO(phase): _hasThumb: the ScreencopyView has content.
    // The thumbnail has a captured frame (else the app icon shows).
    readonly property bool _hasThumb: false
    // Where the press started (scene coordinates) and whether it went past the threshold.
    property real _pressX: 0
    property real _pressY: 0
    property bool _pastThreshold: false

    // The press handling: the threshold, then dragStarted / dragMoved / dragEnded, else a click.
    function _pressed(x: real, y: real): void { throw new Error("not implemented"); }
    function _moved(x: real, y: real): void { throw new Error("not implemented"); }
    function _released(x: real, y: real): void { throw new Error("not implemented"); }

    // TODO(phase): x, y, width, height from rect; a ClippingRectangle (rect.radius, `raised`)
    // with a ScreencopyView (captureSource Hypr.toplevel(window.address).wayland, live), opacity
    // thumbShown (fade, from overview.thumbDelay) × (dimmed ? filterDimAlpha : 1) × (dragging ?
    // faint : 1); the app icon centred when !_hasThumb; the `fullscreen` badge.
    // TODO(phase): the rings: focused 1.5 px accent (focusedWindowRingWidth), matched 1.5 px
    // ink.sec, selected the FocusRing geometry in accent.
    // TODO(phase): a MouseArea (left, middle): press → _pressed, position changes → _moved,
    // release → _released (mapped to scene coordinates); middle click → middleClicked.
}
