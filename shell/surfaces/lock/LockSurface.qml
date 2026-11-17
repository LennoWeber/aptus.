// One monitor's lock surface content (session.md §1 Look, M-25): the background, the clock at
// 38 % of the height with the date, and on the active monitor the password pill at 62 %, the PAM
// line, "Caps Lock is on", and the bottom row (notification count, media, battery and network).
// The OSD of the surface manager's passive top renders here while locked (media keys). If the
// content fails to load, a plain built-in pill takes over (fail closed).
// Owner: S6.
import QtQuick

Item {
    id: root

    // The monitor this surface covers (WlSessionLockSurface.screen arrives after creation: bound).
    property string monitorName: ""
    // The password pill shows here (the active monitor); the others show only the clock and date.
    property bool primary: false
    // Session.lockPhase.
    property string phase: "unlocked"
    // No intro: the content is at rest at once (the restart after a crash, a sleep).
    property bool instant: false
    // The frozen desktop ("" none).
    property url frozen: ""
    // The intro's clock (ms since the surface appeared; drives M-25's offsets).
    property real _t: 0
    // The unlock fade's progress (0 → 1 over unlockContentFadeMs).
    property real _out: 0

    // The intro crossfade (0 → lockFadeMs) ended here: the frozen image is no longer shown.
    signal settled(string monitor)
    // The unlock fade (0 → 160) ended here.
    signal contentGone(string monitor)

    // Give the pill the keyboard (the primary surface, at once and whenever it becomes primary).
    function focusPill(): void { throw new Error("not implemented"); }

    // TODO(phase): background, clock and date, and on primary the pill, PAM line, Caps Lock line,
    // LockStatus and the OSD, with M-25's intro and the unlock fade.
    // TODO(phase): the content in a Loader; a built-in fallback pill when it fails to load
    // (testConfig.brokenContent forces it under APTUS_TEST).
}
