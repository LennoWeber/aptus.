// One monitor's capture before the lock (M-25 at 0): an input-less overlay window holding a
// ScreencopyView of the output (live: false). Once the frame is in, it grabs it to an in-memory
// image and reports it; Lock keeps the image for the lock surface's crossfade. It shows the same
// pixels as the desktop under it, so it is invisible while it exists.
// Owner: S6.
import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: root

    // The screen this window captures (Variants' model data).
    required property ShellScreen modelData
    // The grab was asked for (once).
    property bool _grabbing: false

    // The frame is grabbed: the ItemGrabResult (its url shows it in memory).
    signal grabbed(string monitor, var result)

    // The ScreencopyView has its frame: grab it once.
    function _grab(): void {
        if (_grabbing) return;
        _grabbing = true;
        const name = modelData.name;
        if (!view.grabToImage(result => root.grabbed(name, result)))
            root.grabbed(name, null);
    }

    screen: modelData
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "aptus-freeze"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    mask: Region {}
    color: "transparent"

    ScreencopyView {
        id: view
        anchors.fill: parent
        captureSource: root.modelData
        live: false
        onHasContentChanged: if (hasContent) root._grab()
    }
}
