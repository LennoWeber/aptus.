// The unlock veil (M-25 160 → 440): an input-less overlay layer `aptus-veil` per monitor, created
// under the lock while it fades its content out, showing the identical blurred, dimmed wallpaper.
// When the lock is released it takes over in the same frame, then fades 1 → 0 on the exit curve
// while its blur drops 48 → 0. Dropped without a fade when it was not ready in time.
// Owner: S6.
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.core
import qs.services

PanelWindow {
    id: root

    // The screen this veil covers (Variants' model data).
    required property ShellScreen modelData
    // Session.lockPhase is "veil" and the veil fades (Session.veilFade); false: it holds at full.
    property bool fading: false
    // The first frame was swapped (reported once; the window's frameSwapped through an item's
    // Window.window, probe phase 5).
    property bool _ready: false
    // The fade's progress 0 → 1 (opacity 1 → 0, blur 48 → 0).
    property real _progress: 0

    // Its first frame is on screen (under the lock): it can take over.
    signal ready(string monitor)
    // The fade ended.
    signal faded(string monitor)

    screen: modelData
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "aptus-veil"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    mask: Region {}
    color: "transparent"

    onFadingChanged: if (fading) fade.restart()
    Component.onCompleted: if (fading) fade.restart()

    LockBackground {
        id: background
        anchors.fill: parent
        opacity: 1 - root._progress
        wallpaper: Wallpaper.pathFor(root.modelData.name)
        frozenShare: 0
        blurRadius: (1 - root._progress) * Motion.catalogueValue("lock.blur")
        dim: 1
    }
    Connections {
        target: background.Window.window
        enabled: !root._ready
        function onFrameSwapped(): void {
            root._ready = true;
            root.ready(root.modelData.name);
        }
    }
    NumberAnimation {
        id: fade
        target: root
        property: "_progress"
        from: 0
        to: 1
        duration: Motion.reduced ? Motion.reducedCrossfade : Motion.catalogueMs("lock.veilFade", false)
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Motion.exit
        onFinished: root.faded(root.modelData.name)
    }
}
