pragma ComponentBehavior: Bound
// One switcher card (surfaces/overview.md §1, 176 × 140): the window's thumbnail (160 × 96, r 8)
// captured once when the card is created (`ScreencopyView`, not live, P-09), or the app icon on
// `raised` when the window is hidden or nothing could be captured; the app icon (20) and name
// (bodyStrong); the title (micro, ink.meta); a workspace number badge (micro) at the thumbnail's
// top-left when the windows span workspaces, a `terminal` badge for the scratch workspace.
// Owner: S7.
import QtQuick
import Quickshell.Wayland
import Quickshell.Widgets
import qs.core
import qs.components
import qs.services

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
    readonly property bool hovered: mouse.containsMouse

    // A left click: select and commit. A middle click: close the window (05 §4).
    signal clicked()
    signal middleClicked()
    // The leaving exit ended.
    signal exited()

    // 0 → 1 entrance (staggered), 1 → 0 exit while leaving.
    property real _appear: 0
    // The thumbnail has a captured frame (else the app icon shows).
    readonly property bool _hasThumb: !item.hidden && view.hasContent
    // Phase 5: the capture is held off (captureSource null) for a moment to start it again, and
    // how often it was restarted since the last frame (the first restart is immediate, the next
    // ones wait surfaces.overview.thumbRetryMs).
    property bool _paused: false
    property int _retries: 0
    // The window's live size (Hypr.windows): a resize ends a capture without `stopped`, so a
    // change starts it again.
    readonly property string _sizeKey: {
        const w = Hypr.windows.find(x => x.address === root.item.address);
        return w ? w.width + "x" + w.height : "";
    }
    readonly property var _t: Tokens.surfaces.switcher

    // Start the capture again (a resize ended it).
    function _restartCapture(): void {
        _paused = true;
        if (_retries++ < 1) Qt.callLater(() => root._paused = false);
        else retry.restart();
    }

    width: _t.cardWidth
    height: _t.cardHeight
    opacity: _appear
    transform: Translate { x: root.leaving && !Motion.reduced ? Motion.catalogueValue("dismiss.slide") * (1 - root._appear) : 0 }

    on_SizeKeyChanged: {
        _retries = 0;
        _restartCapture();
    }
    Component.onCompleted: {
        if (Motion.reduced) {
            appearAnim.duration = Motion.reducedCrossfade;
            appearDelay.duration = 0;
        } else {
            appearDelay.duration = position * _t.staggerMs;
        }
        enter.start();
    }
    onLeavingChanged: if (leaving) {
        enter.stop();
        leave.start();
    }

    Timer {
        id: retry
        interval: Tokens.surfaces.overview.thumbRetryMs
        onTriggered: root._paused = false
    }
    SequentialAnimation {
        id: enter
        PauseAnimation { id: appearDelay }
        NumberAnimation {
            id: appearAnim
            target: root
            property: "_appear"
            to: 1
            duration: Motion.ms("fade", false)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Motion.enter
        }
    }
    SequentialAnimation {
        id: leave
        NumberAnimation {
            target: root
            property: "_appear"
            to: 0
            duration: Motion.catalogueMs("dismiss.fade", true)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Motion.exit
        }
        ScriptAction { script: root.exited() }
    }

    Wash {
        anchors.fill: parent
        hovered: root.hovered && !root.selected
        radius: Tokens.cardRadius
    }
    ClippingRectangle {
        id: thumb
        x: (root.width - root._t.thumbWidth) / 2
        y: Tokens.s3 - (root.selected ? root._t.selectedLift : 0)
        width: root._t.thumbWidth
        height: root._t.thumbHeight
        radius: root._t.thumbRadius
        color: Tokens.raised
        Behavior on y { SnappySpring {} }

        ScreencopyView {
            id: view
            // The view paints aspect-fit inside its own size: sized from the source to cover
            // the thumbnail, centred, clipped by it.
            readonly property real _cover: sourceSize.width > 0 && sourceSize.height > 0
                ? Math.max(parent.width / sourceSize.width, parent.height / sourceSize.height) : 1
            width: sourceSize.width > 0 ? sourceSize.width * _cover : parent.width
            height: sourceSize.height > 0 ? sourceSize.height * _cover : parent.height
            anchors.centerIn: parent
            captureSource: root._paused || root.item.hidden ? null : (Hypr.toplevel(root.item.address) || { wayland: null }).wayland
            live: false
            visible: root._hasThumb
            onStopped: root._restartCapture()
            onHasContentChanged: if (hasContent) root._retries = 0
        }
        AppIcon {
            anchors.centerIn: parent
            visible: !root._hasThumb
            size: Tokens.appIconSwitcher
            icon: Apps.iconFor(root.item["class"] || "")
            name: Apps.nameFor(root.item["class"] || "")
        }
        // the workspace number (the windows span workspaces), the scratch terminal's glyph
        Rectangle {
            visible: !!root.item.scratch || root.workspaceBadge
            x: Tokens.s2
            y: Tokens.s2
            width: Math.max(height, badgeRow.implicitWidth + 2 * Tokens.s2)
            height: Tokens.badge.pillHeight
            radius: height / 2
            color: Tokens.raised
            Row {
                id: badgeRow
                anchors.centerIn: parent
                Glyph {
                    visible: !!root.item.scratch
                    name: "terminal"
                    size: Tokens.font("micro").lineHeight
                    colour: Tokens.inkSec
                }
                Label {
                    visible: !root.item.scratch
                    type: "micro"
                    ink: "sec"
                    text: String(root.item.workspace)
                }
            }
        }
    }
    Row {
        id: nameRow
        x: thumb.x
        y: Tokens.s3 + root._t.thumbHeight + Tokens.s2
        width: thumb.width
        spacing: Tokens.s3
        AppIcon {
            anchors.verticalCenter: parent.verticalCenter
            size: root._t.iconSize
            icon: Apps.iconFor(root.item["class"] || "")
            name: Apps.nameFor(root.item["class"] || "")
        }
        Label {
            anchors.verticalCenter: parent.verticalCenter
            width: nameRow.width - root._t.iconSize - nameRow.spacing
            type: "bodyStrong"
            text: Apps.nameFor(root.item["class"] || "") || root.item["class"] || ""
        }
    }
    Label {
        x: thumb.x
        anchors.top: nameRow.bottom
        width: thumb.width
        type: "micro"
        ink: "meta"
        text: root.item.title || ""
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        onClicked: m => {
            if (m.button === Qt.MiddleButton) root.middleClicked();
            else root.clicked();
        }
    }
}
