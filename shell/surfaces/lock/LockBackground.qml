// The lock's background on one monitor (session.md §1): the wallpaper blurred and dimmed with the
// scrim (45 % Ember, 28 % Linen), and over it the frozen desktop fading out while the blur grows
// (M-25 0 → 420). The veil draws the same item, so the handover changes nothing visibly.
// Owner: S6.
import QtQuick
import QtQuick.Effects
import qs.core

Item {
    id: root

    // The wallpaper's path for this monitor (Wallpaper.pathFor).
    property string wallpaper: ""
    // The frozen desktop ("" none: an instant lock, or the capture took too long).
    property url frozen: ""
    // 0 → 1: the frozen desktop's share (1 at the lock request, 0 from lockFadeMs on).
    property real frozenShare: 0
    // The blur radius in px (0 → catalogue lock.blur on lock; the veil animates it back to 0).
    property real blurRadius: 0
    // The scrim's share (0 → 1 with the blur).
    property real dim: 1

    // The largest blur (catalogue lock.blur): also the margin the scene reaches past the edges, so
    // the blur never pulls transparent pixels in at the screen's border.
    readonly property real _blurMax: Math.max(1, Motion.catalogueValue("lock.blur"))

    clip: true

    Rectangle {
        anchors.fill: parent
        color: Tokens.ground
    }
    // The scene the blur reads: the wallpaper (reaching _blurMax past every edge) and the frozen
    // desktop at the monitor's own rectangle.
    Item {
        id: scene
        x: -root._blurMax
        y: -root._blurMax
        width: root.width + 2 * root._blurMax
        height: root.height + 2 * root._blurMax
        visible: false
        Rectangle {
            anchors.fill: parent
            color: Tokens.ground
        }
        Image {
            anchors.fill: parent
            source: root.wallpaper !== "" ? Paths.url(root.wallpaper) : ""
            fillMode: Image.PreserveAspectCrop
            sourceSize: Qt.size(Math.max(1, root.width), Math.max(1, root.height))
            asynchronous: false
            cache: true
            smooth: true
        }
        Image {
            x: root._blurMax
            y: root._blurMax
            width: root.width
            height: root.height
            visible: root.frozenShare > 0 && root.frozen.toString() !== ""
            opacity: root.frozenShare
            source: root.frozen
            fillMode: Image.Stretch
            cache: false
            smooth: true
        }
    }
    MultiEffect {
        source: scene
        x: scene.x
        y: scene.y
        width: scene.width
        height: scene.height
        autoPaddingEnabled: false
        blurEnabled: true
        blurMax: root._blurMax
        blur: Math.max(0, Math.min(1, root.blurRadius / root._blurMax))
    }
    Rectangle {
        anchors.fill: parent
        color: Tokens.scrim
        opacity: root.dim
    }
}
