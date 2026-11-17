pragma Singleton
// Session: lock state, PAM, fingerprint, logout path, polkit agent, lid (logind inhibitors).
// Owner: S6. The decisions are services/js/session.js's; this file feeds it and runs its effects.
// No UI: the lock surface, the veil and the windows of shell/surfaces/lock draw from `lockState`
// and report back through lockEvent().
import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.core

Singleton {
    id: root

    // ── The lock (session.js lock state) ──
    // { phase, instant, contentGone, veilReady, veilFade, fallbackTries }
    property var lockState: ({ phase: "unlocked", instant: false, contentGone: false, veilReady: false, veilFade: true,
                               fallbackTries: 0 })
    // lockState's fields Lock draws from.
    // TODO(phase): bind lockPhase, lockInstant and veilFade to lockState.
    property string lockPhase: "unlocked"
    property bool lockInstant: false
    property bool veilFade: true
    // The session is locked or about to be (from the request until the lock is released): the
    // surface manager refuses opens, the idle timers switch to lockedScreenOff.
    // TODO(phase): bind to S.isLocked(lockPhase) (shell.qml binds SurfaceManager.locked to it).
    property bool locked: false
    // The locked marker existed when the shell started (Session's own FileView, blockLoading: known
    // before shell.qml's start check calls lock()): the first lock is instant.
    property bool _markerAtStart: false
    // A lock happened since the start (only the first one can be the instant restore).
    property bool _lockedOnce: false
    // The lock screen exists: `session lock` answers "ok" (Ipc), not the error that makes the
    // bind fall back to hyprlock (also in "fallback": hyprlock holds the session already).
    // TODO(phase): true.
    readonly property bool canLock: false
    // Reboot and power off arrive with S6; until then Ipc answers "error: … is not available yet".
    // TODO(phase): true; the comment goes.
    readonly property bool canPower: false

    // ── Authentication ──
    // PAM is checking an answer (the pill shows its busy state; Enter waits).
    property bool authBusy: false
    // The line under the pill (session.js pamSummary / resultLine).
    property string authMessage: ""
    property bool authError: false
    // Bumped on every wrong password: the pill shakes and "Wrong password" shows.
    property int wrongCount: 0
    // This attempt's PAM lines (session.js PAM line), summarised into authMessage.
    property var _pamLines: []
    // A password typed before PAM asked, sent when it asks. Cleared when it is sent, by stopAuth
    // and at every unlock; summary() never shows it.
    property string _pending: ""
    // Fingerprint: "off" (setting off and no pam_fprintd prompt, nothing enrolled, no reader) |
    // "verify" (lock.fingerprint on, a finger enrolled, no pam_fprintd in the stack:
    // fprintd-verify runs beside PAM) | "pam" (a finger enrolled and pam_fprintd in the stack:
    // PAM asks for the finger itself, whatever the setting, and the password waits until it
    // gives up; probe P-22).
    property string fingerprint: "off"
    // fprintd-verify runs that ended without a match during this lock.
    property int _fingerTries: 0

    // ── Lid and sleep ──
    property bool lidClosed: false
    // The aptus-lid unit holds logind's handle-lid-switch block inhibitor (`aptus lid status`).
    property bool lidInhibitor: false
    // eDP-1 was disabled because the lid closed while docked (re-enabled when it opens or the last
    // external monitor goes).
    property bool internalDisabled: false
    // The sleep delay inhibitor child runs (lock on PrepareForSleep before letting it go).
    property bool sleepInhibitor: false
    // PrepareForSleep(true) came: the delay inhibitor goes once the lock is secure (or hyprlock
    // took over).
    property bool _sleepPending: false

    // ── The graceful end (session.js end state) ──
    property var end: ({ phase: "idle", action: "", asked: [], remaining: [] })
    // The end is running (from the start until the action or Cancel).
    // TODO(phase): bind to end.phase !== "idle".
    property bool loggingOut: false

    // ── Polkit ──
    // The authentication flow on screen (Quickshell AuthFlow, or the test double's flow), null when
    // none. Its selectedIdentity is the prompt's identity choice.
    property var polkitFlow: null
    // The agent is registered with polkitd (the double's answer under APTUS_TEST).
    property bool polkitRegistered: false
    // Bumped on every failed polkit attempt: the prompt shakes.
    property int polkitWrongCount: 0
    // A request arrived while locked: the prompt opens on unlock.
    property bool _polkitWaiting: false

    // ── Test overrides (APTUS_TEST only: $HOME/.aptus-test/session.json) ──
    // { internal: "WAYLAND-1" (the monitor that plays eDP-1), idle: { dim, lock, screenOff,
    //   lockedScreenOff } (seconds), captureMaxWaitMs?, brokenContent?: bool (the lock surface's
    //   content fails to load: the built-in pill must take over), polkitRegisterFails?: bool }
    property var testConfig: ({})

    // Lock now (Super+L, IPC, idle, lid, the start check).
    // TODO(phase): _applyLock({ kind: "request", instant: _markerAtStart && !_lockedOnce }).
    function lock(): void { Log.info("service.session", "lock: not available yet"); }
    // The graceful logout of surfaces/session.md §5, without the countdown when called from a key.
    // Until S6: a plain Hyprland exit (what Super+M did before install.sh took the chord); the
    // guard releases the lease at exit either way (§5 step 4).
    // TODO(phase): _startEnd("logout"); the comment's "until S6" part goes.
    function logout(): void {
        Log.info("service.session", "logout: plain Hyprland exit (the graceful logout arrives with S6)");
        Hyprland.dispatch("hl.dsp.exit()");
    }
    // TODO(phase): reboot and poweroff → _startEnd.
    function reboot(): void { Log.info("service.session", "reboot: not available yet"); }
    function poweroff(): void { Log.info("service.session", "poweroff: not available yet"); }
    // Only while power.allowSuspend.
    // TODO(phase): lock (instant), then systemctl suspend once secure; no window closing.
    function suspend(): void { Log.info("service.session", "suspend: not available yet"); }

    // ── The lock ──
    // Lock reports what happened: "captured", "secure", "refused", "contentGone", "veilReady",
    // "veilDone" (each once for all monitors); the timers and PAM go through _applyLock directly.
    function lockEvent(event: var): void { throw new Error("not implemented"); }
    // The pill's Enter: answer PAM's password prompt (kept until PAM asks when it has not yet).
    function submit(password: string): void { throw new Error("not implemented"); }
    // One lock event through session.js; the new state is written before the effects run.
    // TODO(phase): a throwing step is logged (Log.error) and the state stays: fail closed, a
    // broken step never unlocks; an event Lock reports for another phase is ignored there.
    function _applyLock(event: var): void { throw new Error("not implemented"); }
    // TODO(phase): an unknown effect is logged; Lock's WlSessionLock follows lockState alone.
    function _runLockEffect(effect: var): void { throw new Error("not implemented"); }
    // Write (on) or remove the locked marker.
    function _marker(on: bool): void { throw new Error("not implemented"); }
    // Start PAM (and fprintd-verify when `fingerprint` is "verify"); stop both.
    function _startAuth(): void { throw new Error("not implemented"); }
    function _stopAuth(): void { throw new Error("not implemented"); }
    // PamContext's completed(PamResult), error(PamError) and pamMessage().
    function _pamCompleted(result: int): void { throw new Error("not implemented"); }
    function _pamError(error: int): void { throw new Error("not implemented"); }
    function _pamMessage(): void { throw new Error("not implemented"); }
    // fprintd-list's answer (a finger enrolled?) and whether the stack has pam_fprintd: which
    // fingerprint path applies.
    function _fingersListed(stdout: string, code: int): void { throw new Error("not implemented"); }
    // fprintd-verify ended: code 0 is a match (unlock), anything else retries up to
    // surfaces.lock.fingerprintTries.
    function _fingerVerified(code: int): void { throw new Error("not implemented"); }
    // Start hyprlock (aptus's hyprlock.conf when it exists, else plain) for a refused lock, after
    // `pgrep -x hyprlock` said none runs (one that runs, e.g. the supervisor's, is waited for).
    function _startFallback(): void { throw new Error("not implemented"); }
    function _fallbackCheck(stdout: string, code: int): void { throw new Error("not implemented"); }

    // ── Lid and sleep ──
    // One line of the logind monitor.
    function _logindLine(line: string): void { throw new Error("not implemented"); }
    // The lid closed (true) or opened.
    function _lid(closed: bool): void { throw new Error("not implemented"); }
    // PrepareForSleep(start): lock (instant), let the delay inhibitor go once secure; on resume
    // take it again.
    function _sleep(start: bool): void { throw new Error("not implemented"); }
    // `aptus lid status` answered; `aptus lid start|stop` for power.lidAction.
    function _lidStatus(stdout: string, code: int): void { throw new Error("not implemented"); }
    function _applyLidAction(): void { throw new Error("not implemented"); }
    // A monitor came or went while the lid is closed: docking disables eDP-1, undocking enables it
    // again (dpms off: the lid is still closed).
    function _monitorsChanged(): void { throw new Error("not implemented"); }
    // dpms on/off for one monitor ("" all) through Hyprland (`hl.dsp.dpms({ action, monitor })`).
    function dpms(on: bool, monitor: string): void { throw new Error("not implemented"); }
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
    // TODO(phase): a throwing step is logged, the end goes idle and a critical toast says the
    // logout stopped (never half-closed in silence; no release, no action after it).
    function _applyEnd(event: var): void { throw new Error("not implemented"); }
    function _runEndEffect(effect: var): void { throw new Error("not implemented"); }
    // The windows to close: Hypr's windows in focus order without the shell's own, as end windows.
    function _endWindows(): var { throw new Error("not implemented"); }
    // Tell the guard to release the lease now (`aptus-session stop`); its answer is the end
    // event "released".
    function _release(): void { throw new Error("not implemented"); }
    // Run an action: "logout" (Hyprland exit), "reboot" / "poweroff" / "suspend" (systemctl).
    function _act(action: string): void { throw new Error("not implemented"); }
    // An external tool's path: under APTUS_TEST only $HOME/.aptus-test/bin/<name> (Idle uses it too).
    function tool(name: string): string { throw new Error("not implemented"); }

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
    // The prompt closed (click outside, its key, no monitor left): cancel the flow unless the
    // prompt only moved to another monitor.
    function _polkitClosed(): void { throw new Error("not implemented"); }
    // The agent's registration settled: a toast when another agent holds the session.
    function _polkitRegistration(): void { throw new Error("not implemented"); }

    // $HOME/.aptus-test/session.json's text (APTUS_TEST only).
    // TODO(phase): ignored outside APTUS_TEST; a broken file is logged and leaves {}.
    function _loadTestConfig(text: string): void { throw new Error("not implemented"); }
    // `aptus msg shell state`'s session part.
    function summary(): var { throw new Error("not implemented"); }

    // TODO(phase): children: PamContext (hyprlock in /etc/pam.d; APTUS_TEST: the test stack), the
    // Runs, the logind monitor Process, FileViews (marker, session.json), the timers.
    // TODO(phase): children: the PolkitAgent (LazyLoader, never under APTUS_TEST) or the double;
    // Connections (Hypr.windows, Hypr.monitors, Config power.*, SurfaceManager surfaceClosed).
}
