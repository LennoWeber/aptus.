// One monitor's lock surface content (session.md §1 Look, M-25): the background, the clock at
// 38 % of the height with the date, and on the active monitor the password pill at 62 %, the PAM
// line, "Caps Lock is on", and the bottom row (notification count, media, battery and network).
// The OSD of the surface manager's passive top renders here while locked (media keys). If the
// content fails to load, a plain built-in pill takes over (fail closed).
// Owner: S6.
import QtQuick

Item {
    id: root

    // The monitor this surface covers.
    property string monitorName: ""
    // The password pill shows here (the active monitor); the others show only the clock and date.
    property bool primary: false
    // Session.lockPhase.
    property string phase: "unlocked"
    // No intro: the content is at rest at once (the restart after a crash).
    property bool instant: false
    // The frozen desktop's url ("" none).
    property string frozen: ""
    // The intro's clock (ms since the surface appeared; drives M-25's offsets).
    property real _t: 0
    // The unlock fade's progress (0 → 1 over unlockContentFadeMs).
    property real _out: 0

    // The unlock fade (0 → 160) ended here.
    signal contentGone(string monitor)

    // Give the pill the keyboard (the primary surface, at once and whenever it becomes primary).
    function focusPill(): void { throw new Error("not implemented"); }

    // TODO(phase): content: LockBackground (frozen → wallpaper 0 → lockFadeMs), the clock and date
    // (display size by monitor height, rising clockRise from clockDelay to clockFadeEndMs), on
    // primary: LockPill at pillTopFraction (from fieldDelay), the PAM line, "Caps Lock is on"
    // (Hypr.capsLock), LockStatus, the OSD (SurfaceManager.monitorState passiveTop kind osd);
    // the unlock fade (_out) and contentGone; the content in a Loader with a built-in fallback
    // pill when it fails (testConfig.brokenContent forces it under APTUS_TEST).
}
