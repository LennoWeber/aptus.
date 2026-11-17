// One monitor's lock surface (session.md §1 Look, M-25): the background, and over it the content
// (LockContent: the clock at 38 % of the height with the date, and on the active monitor the
// password pill at 62 %, the PAM line, "Caps Lock is on", the bottom row and the OSD). The content
// is loaded from its own file: if it fails to load, a plain built-in pill takes over (fail closed:
// a broken file never leaves a lock nobody can answer).
// Owner: S6.
import QtQuick
import qs.core
import qs.services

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
    // M-25's progress values, read by the content: the background (0 → 1 over lockFadeMs), the
    // clock (from clockDelay to clockFadeEndMs), the field (from fieldDelay), and the unlock
    // fade (0 → 1 over unlockContentFadeMs).
    property real background: 0
    property real clockIn: 0
    property real fieldIn: 0
    property real out: 0
    // The content file did not load (or APTUS_TEST's brokenContent), or tokens.json has not
    // loaded yet (an instant lock right at the shell's start): the built-in pill shows.
    readonly property bool contentBroken: !_tokens || content.status !== Loader.Ready

    // The intro crossfade (0 → lockFadeMs) ended here: the frozen image is no longer shown.
    signal settled(string monitor)
    // The unlock fade (0 → 160) ended here.
    signal contentGone(string monitor)
    // focusPill(): the content gives its pill the keyboard.
    signal focusRequested()

    // Give the pill the keyboard (the primary surface, at once and whenever it becomes primary).
    function focusPill(): void {
        if (!primary) return;
        if (contentBroken) fallbackInput.forceActiveFocus();
        else focusRequested();
    }

    readonly property bool _tokens: Tokens.surfaces.lock !== undefined
    readonly property var _lock: Tokens.surfaces.lock || ({})
    readonly property real _blurMax: Motion.catalogueValue("lock.blur")

    onPrimaryChanged: focusPill()
    onContentBrokenChanged: focusPill()
    onPhaseChanged: if ((phase === "unlocking" || phase === "veil") && out < 1) unlockFade.start()
    Component.onCompleted: {
        if (instant || phase === "unlocking" || phase === "veil") {
            background = 1;
            clockIn = 1;
            fieldIn = 1;
            settled(monitorName);
        } else intro.start();
        if (phase === "unlocking" || phase === "veil") unlockFade.start();
        Qt.callLater(focusPill);
    }

    LockBackground {
        anchors.fill: parent
        wallpaper: Wallpaper.pathFor(root.monitorName)
        frozen: root.frozen
        frozenShare: 1 - root.background
        // reduced motion: the blur at full value at once, only the dim fades (04 §7)
        blurRadius: (Motion.reduced ? 1 : root.background) * root._blurMax
        dim: root.background
    }
    Loader {
        id: content
        anchors.fill: parent
        focus: !root.contentBroken
        // the content waits for the tokens (its components read them when created)
        active: root._tokens
        source: Paths.test && Session.testConfig.brokenContent ? "" : Qt.resolvedUrl("LockContent.qml")
        onStatusChanged: if (status === Loader.Error) Log.error("surface.lock", "the lock content did not load: the built-in pill takes over")
    }
    Binding {
        target: content.item
        when: content.status === Loader.Ready
        property: "surface"
        value: root
    }

    // The built-in pill (only when the content is broken): no shared component, plain QtQuick.
    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        // without tokens (they have not loaded) Tokens' built-in spacing sizes it
        y: root._tokens ? root.height * root._lock.pillTopFraction - height / 2 : (root.height - height) / 2
        width: root._lock.pillWidth || Tokens.s10 * 6
        height: root._lock.pillHeight || Tokens.hitMin + Tokens.s6
        radius: height / 2
        visible: root.contentBroken && root.primary
        color: Tokens.sunken
        opacity: 1 - root.out
        TextInput {
            id: fallbackInput
            anchors.fill: parent
            anchors.leftMargin: Tokens.s7
            anchors.rightMargin: Tokens.s7
            verticalAlignment: TextInput.AlignVCenter
            focus: root.contentBroken
            echoMode: TextInput.Password
            passwordMaskDelay: 0
            color: Tokens.inkMain
            font.pixelSize: Tokens.font("field").pixelSize
            onAccepted: {
                Session.submit(text);
                clear();
            }
        }
        Text {
            anchors.top: parent.bottom
            anchors.topMargin: Tokens.s5
            anchors.horizontalCenter: parent.horizontalCenter
            text: Session.authMessage !== "" ? Session.authMessage : "Password for " + Session.userName
            color: Session.authError ? Tokens.crit : Tokens.inkSec
            font.pixelSize: Tokens.font("body").pixelSize
        }
    }

    // M-25's intro: the background, then the clock, then the field.
    ParallelAnimation {
        id: intro
        NumberAnimation {
            target: root; property: "background"; from: 0; to: 1
            duration: Motion.reduced ? Motion.reducedCrossfade : (root._lock.lockFadeMs || 0)
            easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.enter
        }
        SequentialAnimation {
            PauseAnimation { duration: Motion.reduced ? 0 : Motion.catalogueMs("lock.clockDelay", false) }
            NumberAnimation {
                target: root; property: "clockIn"; from: 0; to: 1
                duration: Motion.reduced ? Motion.reducedCrossfade : Math.max(0, (root._lock.clockFadeEndMs || 0) - Motion.catalogueMs("lock.clockDelay", false))
                easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.enter
            }
        }
        SequentialAnimation {
            PauseAnimation { duration: Motion.reduced ? 0 : Motion.catalogueMs("lock.fieldDelay", false) }
            NumberAnimation {
                target: root; property: "fieldIn"; from: 0; to: 1
                duration: Motion.reduced ? Motion.reducedCrossfade : Math.max(0, (root._lock.clockFadeEndMs || 0) - Motion.catalogueMs("lock.fieldDelay", false))
                easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.enter
            }
        }
        onFinished: root.settled(root.monitorName)
    }
    // The unlock: the content fades (0 → 160); only the blurred, dimmed wallpaper remains.
    NumberAnimation {
        id: unlockFade
        target: root
        property: "out"
        to: 1
        duration: Motion.reduced ? Motion.reducedCrossfade : (root._lock.unlockContentFadeMs || 0)
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Motion.exit
        onFinished: root.contentGone(root.monitorName)
    }
}
