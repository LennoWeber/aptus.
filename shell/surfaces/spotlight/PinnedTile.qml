// One pinned app in Spotlight's empty view (surfaces/spotlight.md §2): 64 × 72, the app icon 32,
// its name in `micro` below, the `current` wash when selected; staggered in (M-09).
import QtQuick
import qs.core
import qs.components

Item {
    id: root

    // The app's Row record (provider "apps").
    property var row: null
    property bool selected: false
    // Its place in the stagger (0 = first; delay = emptyStagger start + index × step).
    property int staggerIndex: 0
    // Run the M-09 stagger (false: shown at once).
    property bool stagger: false

    signal clicked(int modifiers)
    signal rightClicked(real x, real y)
    signal hovered()

    readonly property var _t: Tokens.surfaces.spotlight

    implicitWidth: _t.pinnedTileWidth
    implicitHeight: _t.pinnedTileHeight
    opacity: stagger && !Motion.reduced ? 0 : 1
    Accessible.role: Accessible.Button
    Accessible.name: row ? row.title : ""

    SequentialAnimation {
        running: root.stagger && !Motion.reduced
        PauseAnimation { duration: root._t.emptyStaggerStartMs + root.staggerIndex * root._t.pinnedStaggerMs }
        StandardAnimation {
            target: root
            property: "opacity"
            to: 1
            duration: Math.max(0, root._t.emptyStaggerEndMs - root._t.emptyStaggerStartMs - root.staggerIndex * root._t.pinnedStaggerMs)
        }
    }
    Wash {
        anchors.fill: parent
        radius: Tokens.rowRadius
        hovered: mouse.containsMouse
        current: root.selected
        pressed: mouse.pressed && mouse.pressedButtons === Qt.LeftButton
    }
    AppIcon {
        id: icon
        anchors.horizontalCenter: parent.horizontalCenter
        y: Tokens.s4
        icon: root.row ? root.row.icon : ""
        name: root.row ? root.row.title : ""
        size: root._t.pinnedIconSize
    }
    Label {
        anchors.top: icon.bottom
        anchors.topMargin: Tokens.s3
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: Tokens.s1
        anchors.rightMargin: Tokens.s1
        horizontalAlignment: Text.AlignHCenter
        text: root.row ? root.row.title : ""
        type: "micro"
        ink: root.selected ? "main" : "sec"
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onPositionChanged: event => {
            const p = root.mapToItem(null, event.x, event.y);
            if (SpotlightState.pointerMoved(p.x, p.y)) root.hovered();
        }
        onClicked: event => {
            if (event.button === Qt.RightButton) {
                const p = root.mapToItem(null, event.x, event.y);
                root.rightClicked(p.x, p.y);
            } else {
                root.clicked(event.modifiers);
            }
        }
    }
}
