pragma ComponentBehavior: Bound
// One window inside an overview card (surfaces/overview.md §2): a live `ScreencopyView` of the
// toplevel at the window's position × the card scale, radius 10 × scale (min 4); the app icon
// centred on `raised` when nothing can be captured; a `fullscreen` badge for a fullscreen window.
// Rings: the focused window 1.5 px accent, a filter match 1.5 px ink.sec, the keyboard selection
// the focus-ring geometry in accent; a non-match dims to 25 %. Pressing and moving it past the
// drag threshold starts a drag (M-15).
// Owner: S7.
import QtQuick
import Quickshell.Wayland
import Quickshell.Widgets
import qs.core
import qs.components
import qs.services

Item {
    id: root

    // The window record (Hypr.windows) and its rectangle inside the card (overview.js window rect).
    property var window: ({})
    property var rect: ({ address: "", x: 0, y: 0, width: 0, height: 0, radius: 0, floating: false, fullscreen: false })
    // Capture live (P-09: live while the overview is open; with more than liveThumbMax windows
    // only the selected one, the others once on open and again after a resize).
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
    // The overview closes this window: no capture any more (Overview._closeWindow).
    property bool closing: false

    // A click: go to the window. A middle click: close it (05 §4).
    signal clicked()
    signal middleClicked()
    // A drag past Tokens.dragThreshold: started, moved, released (the pointer in scene
    // coordinates, which are the overview's: its layer covers the monitor).
    signal dragStarted(real x, real y)
    signal dragMoved(real x, real y)
    signal dragEnded(real x, real y)

    // The thumbnail has a captured frame (else the app icon shows).
    readonly property bool _hasThumb: view.hasContent
    // Where the press started (scene coordinates) and whether it went past the threshold.
    property real _pressX: 0
    property real _pressY: 0
    property bool _pastThreshold: false

    // The capture is held off (captureSource null) for a moment to start it again, and how
    // often it was restarted since the last frame (the first restart is immediate, the next
    // ones wait thumbRetryMs).
    property bool _paused: false
    property int _retries: 0
    // The window's size: a resize ends a capture without `stopped` (Quickshell only logs
    // "Ending recording due to screencopy failure"), so a change starts it again.
    readonly property string _sizeKey: (window.width || 0) + "x" + (window.height || 0)

    readonly property var _t: Tokens.surfaces.overview

    // Start the capture again (a resize ended it).
    function _restartCapture(): void {
        _paused = true;
        if (_retries++ < 1) Qt.callLater(() => root._paused = false);
        else retry.restart();
    }

    // The press handling: the threshold, then dragStarted / dragMoved / dragEnded, else a click.
    function _pressed(x: real, y: real): void {
        _pressX = x;
        _pressY = y;
        _pastThreshold = false;
    }
    function _moved(x: real, y: real): void {
        if (!_pastThreshold) {
            if (Math.hypot(x - _pressX, y - _pressY) < Tokens.dragThreshold) return;
            _pastThreshold = true;
            dragStarted(_pressX, _pressY);
        }
        dragMoved(x, y);
    }
    function _released(x: real, y: real): void {
        if (_pastThreshold) dragEnded(x, y);
        else clicked();
        _pastThreshold = false;
    }

    x: rect.x
    y: rect.y
    width: rect.width
    height: rect.height
    opacity: (thumbShown ? 1 : 0) * (dimmed || dragging ? _t.filterDimAlpha : 1)
    Behavior on opacity { StandardAnimation { duration: Motion.ms("fade", false) } }

    on_SizeKeyChanged: {
        _retries = 0;
        _restartCapture();
    }

    Timer {
        id: retry
        interval: root._t.thumbRetryMs
        onTriggered: root._paused = false
    }

    ClippingRectangle {
        id: clip
        anchors.fill: parent
        radius: root.rect.radius
        color: Tokens.raised

        ScreencopyView {
            id: view
            anchors.fill: parent
            captureSource: root._paused || root.closing || root.window.hidden ? null : (Hypr.toplevel(root.rect.address) || { wayland: null }).wayland
            live: root.live
            visible: root._hasThumb
            onStopped: root._restartCapture()
            onHasContentChanged: if (hasContent) root._retries = 0
        }
        AppIcon {
            anchors.centerIn: parent
            visible: !root._hasThumb
            size: Math.max(1, Math.min(Tokens.appIconOverview, root.width - Tokens.s2, root.height - Tokens.s2))
            icon: Apps.iconFor(root.window["class"] || "")
            name: Apps.nameFor(root.window["class"] || "")
        }
        Rectangle {
            visible: root.rect.fullscreen
            x: parent.width - width - Tokens.s2
            y: Tokens.s2
            width: Tokens.badge.pillHeight
            height: Tokens.badge.pillHeight
            radius: height / 2
            color: Tokens.raised
            Glyph {
                anchors.centerIn: parent
                name: "fullscreen"
                size: Tokens.font("micro").lineHeight
                colour: Tokens.inkSec
            }
        }
    }
    // The focused window's accent ring, a filter match's ink.sec ring.
    Rectangle {
        anchors.fill: parent
        visible: root.focused || root.matched
        color: "transparent"
        radius: root.rect.radius
        border.width: root._t.focusedWindowRingWidth
        border.color: root.focused ? Tokens.accent : Tokens.inkSec
    }
    FocusRing {
        target: clip
        targetRadius: root.rect.radius
        shown: root.selected
    }
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        preventStealing: true
        onPressed: m => {
            if (m.button !== Qt.LeftButton) return;
            const p = mapToItem(null, m.x, m.y);
            root._pressed(p.x, p.y);
        }
        onPositionChanged: m => {
            if (!(m.buttons & Qt.LeftButton)) return;
            const p = mapToItem(null, m.x, m.y);
            root._moved(p.x, p.y);
        }
        onReleased: m => {
            if (m.button !== Qt.LeftButton) return;
            const p = mapToItem(null, m.x, m.y);
            root._released(p.x, p.y);
        }
        onClicked: m => {
            if (m.button === Qt.MiddleButton) root.middleClicked();
        }
    }
}
