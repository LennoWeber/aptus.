// One pinned app in Spotlight's empty view (surfaces/spotlight.md §2): 64 × 72, the app icon 32,
// its name in `micro` below, the `current` wash when selected; staggered in (M-09).
import QtQuick
import qs.core
import qs.components

Item {
    id: root

    // TODO(phase): AppIcon (pinnedIconSize) centred, Label micro (elided, ink.sec) below; Wash
    //   'current' when selected, 'hover' on hover; MouseArea: left → clicked(modifiers), right →
    //   rightClicked; opacity/rise stagger via a PauseAnimation then StandardAnimation
    //   (Motion.ms('fade')).
    // The app's Row record (provider "apps").
    property var row: null
    property bool selected: false
    // Its place in the stagger (0 = first; delay = emptyStagger start + index × step).
    property int staggerIndex: 0
    // TODO(phase): the delay comes from the EmptyView (staggerIndex).
    // Run the M-09 stagger (false: shown at once).
    property bool stagger: false

    signal clicked(int modifiers)
    signal rightClicked(real x, real y)
    signal hovered()

    implicitWidth: Tokens.surfaces.spotlight.pinnedTileWidth
    implicitHeight: Tokens.surfaces.spotlight.pinnedTileHeight
}
