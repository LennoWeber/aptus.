pragma ComponentBehavior: Bound
// One switcher card (surfaces/overview.md §1, 176 × 140): the window's thumbnail (160 × 96, r 8)
// captured once when the card is created (`ScreencopyView`, not live, P-09), or the app icon on
// `raised` when the window is hidden or nothing could be captured; the app icon (20) and name
// (bodyStrong); the title (micro, ink.meta); a workspace number badge (micro) at the thumbnail's
// top-left when the windows span workspaces, a `terminal` badge for the scratch workspace.
// Owner: S7.
import QtQuick

Item {
    id: root

    // The card's window (switcher.js item).
    property var item: ({})
    // The card is the selection (the thumbnail lifts surfaces.switcher.selectedLift).
    property bool selected: false
    // Show the workspace number badge (the windows span workspaces).
    property bool workspaceBadge: false
    // The card's row in the strip when it was made (leaving rows included): the entrance stagger
    // is position × surfaces.switcher.staggerMs.
    property int position: 0
    // The window closed: the card fades and slides out (M-21 style), then `exited` asks the strip
    // to drop its row.
    property bool leaving: false
    // The pointer is over the card (hover wash).
    readonly property bool hovered: false

    // A left click: select and commit. A middle click: close the window (05 §4).
    signal clicked()
    signal middleClicked()
    // The leaving exit ended.
    signal exited()

    // 0 → 1 entrance (staggered), 1 → 0 exit while leaving.
    property real _appear: 0
    // TODO(phase): _hasThumb: !item.hidden && the ScreencopyView has content; hovered: the
    // MouseArea's containsMouse.
    // The thumbnail has a captured frame (else the app icon shows).
    readonly property bool _hasThumb: false
    // Phase 5: the capture is held off (captureSource null) for a moment to start it again, and
    // how often it was restarted since the last frame (the first restart is immediate, the next
    // ones wait surfaces.overview.thumbRetryMs).
    property bool _paused: false
    property int _retries: 0

    // Start the capture again (a resize ended it).
    function _restartCapture(): void { throw new Error("not implemented"); }

    // TODO(phase): size surfaces.switcher cardWidth × cardHeight; the hover wash.
    // TODO(phase): the thumbnail: thumbWidth × thumbHeight, thumbRadius, clipped, on `raised`;
    // it lifts selectedLift when selected (SnappySpring).
    // TODO(phase): in it a ScreencopyView of Hypr.toplevel(item.address) (live false: captured
    // once, P-09), or the app icon (Apps.iconFor, appIcon.switcher) when !_hasThumb.
    // TODO(phase): phase 5: the view paints aspect-fit inside its own size: size it from
    // sourceSize to cover the thumbnail (centred, clipped).
    // TODO(phase): phase 5: a capture ends when the window resizes meanwhile (Quickshell logs
    // "Ending recording due to screencopy failure"; `stopped` does not come): _restartCapture()
    // when the window's live size (Hypr.windows) changes and on `stopped`.
    // TODO(phase): the badge at the thumbnail's top-left: the workspace number (when
    // workspaceBadge), the `terminal` glyph for scratch (always).
    // TODO(phase): below: the app icon (surfaces.switcher.iconSize) + app name (bodyStrong) and
    // the title (micro, ink.meta), both elided.
    // TODO(phase): the entrance: _appear 0 → 1 after position × staggerMs (`enter`); reduced
    // motion (04 §7): no stagger, a crossfade.
    // TODO(phase): the leave: fade dismiss.fade and slide dismiss.slide right (`exit`), then
    // exited(); reduced motion: the fade only.
    // TODO(phase): a MouseArea (left → clicked, middle → middleClicked, hover).
}
