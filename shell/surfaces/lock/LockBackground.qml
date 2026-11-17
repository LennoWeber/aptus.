// The lock's background on one monitor (session.md §1): the wallpaper blurred and dimmed with the
// scrim (45 % Ember, 28 % Linen), and over it the frozen desktop fading out while the blur grows
// (M-25 0 → 420). The veil draws the same item, so the handover changes nothing visibly.
// Owner: S6.
import QtQuick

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

    // TODO(phase): the wallpaper under a MultiEffect blur, the frozen image at frozenShare and the
    // scrim (Tokens.scrim) at `dim` on top.
}
