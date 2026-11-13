pragma ComponentBehavior: Bound
// One switcher card (surfaces/overview.md §1, 176 × 140): the window's thumbnail (160 × 96, r 8)
// captured once when the card is created (`ScreencopyView`, not live, P-09), or the app icon on
// `raised` when there is nothing to capture; the app icon (20) and name (bodyStrong); the title
// (micro, ink.meta); a workspace badge (micro) at the thumbnail's top-left when the windows span
// workspaces, a `terminal` badge for the scratch workspace.
// Owner: S7.
import QtQuick

Item {
    id: root

    // The card's window (switcher.js item).
    property var item: ({})
    // The card is the selection (the thumbnail lifts surfaces.switcher.selectedLift).
    property bool selected: false
    // Show the workspace badge (the windows span workspaces).
    property bool badge: false
    // Position in the strip (the entrance stagger: index × surfaces.switcher.staggerMs).
    property int index: 0
    // The window closed: the card fades and slides out (M-21 style), then the strip drops it.
    property bool leaving: false
    // The pointer is over the card (hover wash).
    readonly property bool hovered: false

    // A left click: select and commit. A middle click: close the window (05 §4).
    signal clicked()
    signal middleClicked()

    // 0 → 1 entrance (staggered), 1 → 0 exit while leaving.
    property real _appear: 0
    // The thumbnail has a captured frame (else the app icon shows).
    readonly property bool _hasThumb: false
}
