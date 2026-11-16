pragma Singleton
// Session: lock state, PAM, fingerprint, logout path, polkit agent, lid (logind inhibitors).
// Owner: S6. The decisions are services/js/session.js's; this file feeds it and runs its effects.
// No UI: the lock surface, the veil and the windows of shell/surfaces/lock draw from `lockPhase`
// and report back through lockEvent().
import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.core

Singleton {
    id: root

    // ── The lock (session.js lock state) ──
    // "unlocked" | "capturing" | "locking" | "locked" | "unlocking" | "veil" | "fallback"
    property string lockPhase: "unlocked"
    // No capture and no intro for this lock (the restart after a crash while locked).
    property bool lockInstant: false
    // The monitors to capture (capturing) and those whose frozen image is ready.
    property var lockScreens: []
    property var lockCaptured: []
    // veil: fade the veil (true) or drop it at once (the handover took too long).
    property bool veilFade: true
    // The session is locked or about to be (from the request until the lock is released): the
    // surface manager refuses opens, the idle timers switch to lockedScreenOff.
    // TODO(phase): bind to S.isLocked(lockPhase) (shell.qml binds SurfaceManager.locked to it).
    property bool locked: false
    // The compositor confirmed the lock (WlSessionLock.secure, reported by Lock).
    property bool secure: false
    // The locked marker existed when the shell started: the first lock is instant.
    property bool _markerAtStart: false
    // The lock screen exists: `session lock` answers "ok" (Ipc), not the error that makes the
    // bind fall back to hyprlock.
    // TODO(phase): true (false only while the phase is "fallback": hyprlock holds the session).
    readonly property bool canLock: false
    // Reboot and power off arrive with S6; until then Ipc answers "error: … is not available yet".
    // TODO(phase): true; the comment goes.
    readonly property bool canPower: false

    // ── Authentication ──
    // PAM is checking an answer (the pill shows its busy state; Enter waits).
    property bool authBusy: false
    // The line under the pill (session.js PAM line).
    property string authMessage: ""
    property bool authError: false
    // Bumped on every wrong password: the pill shakes and "Wrong password" shows.
    property int wrongCount: 0
    // PAM asked for a password and waits for it.
    property bool _pamWaiting: false
    // A password typed before PAM asked (sent when it asks).
    property string _pending: ""
    // Fingerprint: "off" (setting off, nothing enrolled, no reader) | "verify" (fprintd-verify
    // runs beside PAM) | "pam" (pam_fprintd in the stack asks for the finger itself).
    property string fingerprint: "off"
    // fprintd-verify runs that ended without a match during this lock.
    property int _fingerTries: 0

    // ── Lid and sleep ──
    property bool lidClosed: false
    // The aptus-lid unit holds logind's handle-lid-switch block inhibitor (`aptus lid status`).
    property bool lidInhibitor: false
    // eDP-1 was disabled because the lid closed while docked (re-enabled when it opens).
    property bool internalDisabled: false
    // The sleep delay inhibitor child runs (lock on PrepareForSleep before letting it go).
    property bool sleepInhibitor: false

    // ── The graceful end (session.js end state) ──
    property var end: ({ phase: "idle", action: "", asked: [], remaining: [] })
    // The end is running (from the start until the action or Cancel).
    property bool loggingOut: false

    // ── Polkit ──
    // The authentication flow on screen (Quickshell AuthFlow, or the test double's flow), null when
    // none.
    property var polkitFlow: null
    // The agent is registered with polkitd (false under APTUS_TEST: the double needs none).
    property bool polkitRegistered: false
    // Bumped on every failed polkit attempt: the prompt shakes.
    property int polkitWrongCount: 0
    // A request arrived while locked: the prompt opens on unlock.
    property bool _polkitWaiting: false

    // ── Test overrides (APTUS_TEST only: $HOME/.aptus-test/session.json) ──
    // { internal: "WL-1" (the monitor that plays eDP-1), idle: { dim, lock, screenOff,
    //   lockedScreenOff } (seconds), captureMaxWaitMs?, brokenContent?: bool (the lock surface's
    //   content fails to load: the built-in pill must take over) }
    property var testConfig: ({})

    // Lock now (Super+L, IPC, idle, lid).
    // TODO(phase): _applyLock({ kind: "request", instant: _markerAtStart && first lock, screens }).
    function lock(): void { Log.info("service.session", "lock: not available yet"); }
    // The graceful logout of surfaces/session.md §3, without the countdown when called from a key.
    // Until S6: a plain Hyprland exit (what Super+M did before install.sh took the chord); the
    // guard releases the lease at exit either way (§3 step 4).
    // TODO(phase): _startEnd("logout"); the comment's "until S6" part goes.
    function logout(): void {
        Log.info("service.session", "logout: plain Hyprland exit (the graceful logout arrives with S6)");
        Hyprland.dispatch("hl.dsp.exit()");
    }
    // TODO(phase): reboot/poweroff → _startEnd; suspend → only with power.allowSuspend: lock, then
    // systemctl suspend once secure (no window closing).
    function reboot(): void { Log.info("service.session", "reboot: not available yet"); }
    function poweroff(): void { Log.info("service.session", "poweroff: not available yet"); }
    // Only while power.allowSuspend.
    function suspend(): void { Log.info("service.session", "suspend: not available yet"); }

    // TODO(phase): children: PamContext (production service hyprlock in /etc/pam.d; APTUS_TEST:
    // the test stack), Runs (fprintd-list, fprintd-verify, hyprlock, aptus lid, aptus-session
    // stop, systemctl, the sleep delay inhibitor), the logind monitor Process, FileViews (marker at
    // start, session.json under test), timers (capture, handover, close timeout), the PolkitAgent
    // (LazyLoader, never under APTUS_TEST) or the double, Connections (Hypr.windows during the end,
    // Config power.lidAction, SurfaceManager surfaceClosed during "surfaces").

    // ── The lock ──
    // Lock reports what happened (session.js lock event: captured, captureTimeout is Session's own,
    // secure, refused, contentGone, veilReady, veilDone).
    function lockEvent(event: var): void { throw new Error("not implemented"); }
    // The pill's Enter: answer PAM's password prompt (kept until PAM asks when it has not yet).
    function submit(password: string): void { throw new Error("not implemented"); }
    // One lock event through session.js; the new state is written before the effects run.
    function _applyLock(event: var): void { throw new Error("not implemented"); }
    function _runLockEffect(effect: var): void { throw new Error("not implemented"); }
    // Write (on) or remove the locked marker.
    function _marker(on: bool): void { throw new Error("not implemented"); }
    // Start PAM (and fprintd-verify when `fingerprint` is "verify"); stop both.
    function _startAuth(): void { throw new Error("not implemented"); }
    function _stopAuth(): void { throw new Error("not implemented"); }
    // PamContext's completed(result) and its message changes.
    function _pamCompleted(result: int): void { throw new Error("not implemented"); }
    function _pamMessage(): void { throw new Error("not implemented"); }
    // fprintd-list's answer: whether a finger is enrolled; then which fingerprint path applies.
    function _fingersListed(stdout: string, code: int): void { throw new Error("not implemented"); }
    // fprintd-verify ended: code 0 is a match (unlock), anything else retries up to the token's limit.
    function _fingerVerified(code: int): void { throw new Error("not implemented"); }
    // Start hyprlock (aptus's hyprlock.conf when it exists, else plain) for a refused lock.
    function _startFallback(): void { throw new Error("not implemented"); }

    // ── Lid and sleep ──
    // One line of the logind monitor.
    function _logindLine(line: string): void { throw new Error("not implemented"); }
    // The lid closed (true) or opened.
    function _lid(closed: bool): void { throw new Error("not implemented"); }
    // PrepareForSleep(start): lock, then let the delay inhibitor go; on resume take it again.
    function _sleep(start: bool): void { throw new Error("not implemented"); }
    // `aptus lid status` answered; `aptus lid start|stop` for power.lidAction.
    function _lidStatus(stdout: string, code: int): void { throw new Error("not implemented"); }
    function _applyLidAction(): void { throw new Error("not implemented"); }
    // dpms on/off for one monitor ("" all) through Hyprland.
    function _dpms(on: bool, monitor: string): void { throw new Error("not implemented"); }
    // Disable (or re-enable) the internal monitor while the lid is closed and docked.
    function _internal(enabled: bool): void { throw new Error("not implemented"); }
    // The monitor that plays eDP-1 (testConfig.internal under APTUS_TEST).
    function internalMonitor(): string { throw new Error("not implemented"); }

    // ── The graceful end ──
    // Start the end for "logout" | "reboot" | "poweroff" (the sheet's countdown already ran, or a
    // key skipped it).
    function _startEnd(action: string): void { throw new Error("not implemented"); }
    // The stillOpen card's buttons.
    function showStillOpen(): void { throw new Error("not implemented"); }
    function closeAnyway(): void { throw new Error("not implemented"); }
    function cancelEnd(): void { throw new Error("not implemented"); }
    function _applyEnd(event: var): void { throw new Error("not implemented"); }
    function _runEndEffect(effect: var): void { throw new Error("not implemented"); }
    // Tell the guard to release the lease now (`aptus-session stop`); its answer is the end
    // event "released".
    function _release(): void { throw new Error("not implemented"); }
    // Hyprland exit, or systemctl reboot / poweroff / suspend.
    function _act(action: string): void { throw new Error("not implemented"); }
    // An external tool: under APTUS_TEST only $HOME/.aptus-test/bin/<name>.
    function _tool(name: string): string { throw new Error("not implemented"); }

    // ── Polkit ──
    // A new authentication flow from the agent (or the double).
    function _polkitRequest(flow: var): void { throw new Error("not implemented"); }
    // Open the prompt on the active monitor (on unlock when the request came while locked).
    function _openPolkit(): void { throw new Error("not implemented"); }
    // The prompt's Authenticate / Enter, Cancel / Esc, and the identity choice.
    function polkitSubmit(password: string): void { throw new Error("not implemented"); }
    function polkitCancel(): void { throw new Error("not implemented"); }
    function polkitIdentity(index: int): void { throw new Error("not implemented"); }
    // The flow ended (succeeded, cancelled, or the agent dropped it): the prompt closes.
    function _polkitDone(): void { throw new Error("not implemented"); }

    // $HOME/.aptus-test/session.json's text (APTUS_TEST only).
    function _loadTestConfig(text: string): void { throw new Error("not implemented"); }
    // `aptus msg shell state`'s session part.
    function summary(): var { throw new Error("not implemented"); }
}
