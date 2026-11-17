// The idle dim on an external monitor (session.md §2): an input-less overlay window with the
// shadow role at idleExternalDimAlpha, faded in over idleDimMs and out over idleRestoreMs. eDP-1
// dims its backlight instead (Idle).
// Owner: S6.
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.core

PanelWindow {
    id: root

    // The screen this overlay covers (Variants' model data).
    required property ShellScreen modelData
    // Idle.dimmed.
    property bool shown: false

    screen: modelData
    // mapped only while dimmed or fading back (an unmapped layer costs nothing at rest)
    visible: shown || shade.opacity > 0
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "aptus-dim"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    mask: Region {}
    color: "transparent"

    Rectangle {
        id: shade
        anchors.fill: parent
        color: Qt.alpha(Tokens.shadow, Tokens.surfaces.lock.idleExternalDimAlpha)
        opacity: root.shown ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: root.shown ? Tokens.surfaces.lock.idleDimMs : Tokens.surfaces.lock.idleRestoreMs
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Motion.standard
            }
        }
    }
}
