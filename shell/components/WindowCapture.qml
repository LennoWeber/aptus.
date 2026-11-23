pragma ComponentBehavior: Bound
// A window's thumbnail (P-09): a `ScreencopyView` of Hypr.captureSource(address), so nothing is
// captured while the shell closes the window, with the app icon in its place while no frame is
// there (a hidden window, a capture not started yet or ended). A capture ends without a frame to
// show when the window resizes (Quickshell only logs "Ending recording due to screencopy
// failure") or stops: it starts again, once at once and then after surfaces.overview.thumbRetryMs
// until a frame arrives. The overview's windows and the switcher's cards use it; the caller clips
// it (its radius) and draws what lies on top.
// Owner: S7.
import QtQuick
import Quickshell.Wayland
import qs.core
import qs.services

Item {
    id: root

    // The window's address, its class (the icon) and whether it is hidden (no capture).
    property string address: ""
    property string windowClass: ""
    property bool hidden: false
    // The window's size ("<w>x<h>"): a change starts the capture again (a resize ended it).
    property string sizeKey: ""
    // Capture every frame (else one frame, again after each restart).
    property bool live: false
    // Cover the item, centred and cropped by the caller's clip (the view paints aspect-fit inside
    // its own size, so it is sized from the source); else the view fills the item (aspect-fit).
    property bool cover: false
    // The fallback icon's size.
    property real iconSize: Tokens.appIconRow

    // A captured frame shows (else the app icon).
    readonly property bool hasContent: !hidden && view.hasContent

    // The capture is held off (captureSource null) for a moment to start it again, and how often
    // it was restarted since the last frame (the first restart is immediate, the next ones wait).
    property bool _paused: false
    property int _retries: 0

    // Start the capture again.
    function _restartCapture(): void {
        _paused = true;
        if (_retries++ < 1) Qt.callLater(() => root._paused = false);
        else retry.restart();
    }

    onSizeKeyChanged: {
        _retries = 0;
        _restartCapture();
    }

    Timer {
        id: retry
        interval: Tokens.surfaces.overview.thumbRetryMs
        onTriggered: root._paused = false
    }
    ScreencopyView {
        id: view
        readonly property bool _sized: root.cover && sourceSize.width > 0 && sourceSize.height > 0
        readonly property real _scale: _sized ? Math.max(root.width / sourceSize.width, root.height / sourceSize.height) : 1
        width: _sized ? sourceSize.width * _scale : root.width
        height: _sized ? sourceSize.height * _scale : root.height
        anchors.centerIn: parent
        captureSource: root._paused || root.hidden ? null : Hypr.captureSource(root.address)
        live: root.live
        visible: root.hasContent
        onStopped: root._restartCapture()
        onHasContentChanged: if (hasContent) root._retries = 0
    }
    AppIcon {
        anchors.centerIn: parent
        visible: !root.hasContent
        size: root.iconSize
        icon: Apps.iconFor(root.windowClass)
        name: Apps.nameFor(root.windowClass)
    }
}
