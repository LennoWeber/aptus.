pragma Singleton
pragma ComponentBehavior: Bound
// Session: lock state, PAM, fingerprint, logout path, polkit agent, lid (logind inhibitors).
// Owner: S6. The decisions are services/js/session.js's; this file feeds it and runs its effects.
// No UI: the lock surface, the veil and the windows of shell/surfaces/lock draw from `lockState`
// and report back through lockEvent().
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pam
import Quickshell.Services.Polkit
import qs.core
import "js/session.js" as S
import "js/notifications.js" as N
import "js/hypr.js" as H

Singleton {
    id: root

    // ── The lock (session.js lock state) ──
    // { phase, instant, contentGone, veilReady, veilFade, fallbackTries }
    property var lockState: S.lockIdle()
    // tokens surfaces.lock ({} until tokens.json has loaded)
    readonly property var _lockTokens: Tokens.surfaces.lock || ({})
    // lockState's fields Lock draws from.
    readonly property string lockPhase: lockState.phase
    readonly property bool lockInstant: lockState.instant
    readonly property bool veilFade: lockState.veilFade
    // The session is locked or about to be (from the request until the lock is released): the
    // surface manager refuses opens, the idle timers switch to lockedScreenOff.
    readonly property bool locked: S.isLocked(lockPhase)
    // The locked marker existed when the shell started (Session's own FileView, blockLoading: known
    // before shell.qml's start check calls lock()): the first lock is instant.
    property bool _markerAtStart: false
    property bool _markerChecked: false
    // A lock happened since the start (only the first one can be the instant restore).
    property bool _lockedOnce: false
    // The lock screen exists: `session lock` answers "ok" (Ipc), not the error that makes the
    // bind fall back to hyprlock (also in "fallback": hyprlock holds the session already).
    readonly property bool canLock: true
    // Reboot and power off go through the graceful end.
    readonly property bool canPower: true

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
    // PAM errors (PamError) in a row during this lock: PAM restarts after up to three, then only
    // on the next Enter.
    property int _pamErrors: 0
    // Fingerprint: "off" (setting off and no pam_fprintd prompt, nothing enrolled, no reader) |
    // "verify" (lock.fingerprint on, a finger enrolled, no pam_fprintd in the stack:
    // fprintd-verify runs beside PAM) | "pam" (a finger enrolled and pam_fprintd in the stack:
    // PAM asks for the finger itself, whatever the setting, and the password waits until it
    // gives up; probe P-22).
    property string fingerprint: "off"
    // fprintd-verify runs that ended without a match during this lock.
    property int _fingerTries: 0
    // The PAM stack has pam_fprintd (its auth lines).
    property bool _stackHasFprintd: false
    // Suspend asked for (the sheet's Suspend): systemctl suspend once the lock is secure.
    property bool _suspendAfterLock: false
    // An external hyprlock (the supervisor's) holds the fallback: polled until it is gone.
    property bool _externalHyprlock: false
    // Our own WlSessionLock holds or requests the lock (Lock keeps it): a hyprlock exit then
    // unlocks nothing (hyprlock was refused; our pill authenticates).
    property bool ownLockHeld: false
    // When our hyprlock started (ms): one that exits 0 sooner than secureTimeoutMs never held
    // the session (refused, or it could not lock): it counts as a crash.
    property real _hyprlockStarted: 0
    // A request came while unlocking (lid, PrepareForSleep, idle, Super+L): it is made once the
    // lock is released, instant (never dropped).
    property bool _requestPending: false

    // ── Lid and sleep ──
    property bool lidClosed: false
    // The aptus-lid unit holds logind's handle-lid-switch block inhibitor (`aptus lid status`).
    property bool lidInhibitor: false
    // eDP-1 was disabled because the lid closed while docked (re-enabled when it opens or the last
    // external monitor goes).
    property bool internalDisabled: false
    // Its layout position and scale before it was disabled ({ x, y, scale }).
    property var _internalSaved: null
    // The internal monitor came back while the lid is closed: dpms off once Hyprland lists it.
    property bool _internalDark: false
    // The sleep delay inhibitor child runs (lock on PrepareForSleep before letting it go).
    property bool sleepInhibitor: true
    // PrepareForSleep(true) came: the delay inhibitor goes once the lock is secure (or hyprlock
    // took over).
    property bool _sleepPending: false

    // ── The graceful end (session.js end state) ──
    property var end: S.endIdle()
    // The passive id of the end's toast or card (0 none).
    property int _endToast: 0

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
    // What the flows ended with (tests read it through summary()).
    property var _polkitLog: ({ attempts: 0, cancelled: 0, succeeded: 0 })

    // ── Test overrides (APTUS_TEST only: $HOME/.aptus-test/session.json) ──
    // { internal: "WAYLAND-1" (the monitor that plays eDP-1), idle: { dim, lock, screenOff,
    //   lockedScreenOff } (seconds), captureMaxWaitMs?, brokenContent?: bool (the lock surface's
    //   content fails to load: the built-in pill must take over), refuseLock?: bool (Lock
    //   reports a refused session lock instead of asking), polkitRegisterFails?: bool, fakes?:
    //   bool (the S6 fakes are in the test bin) }
    property var testConfig: ({})
    // The outside tools run: always for real; under APTUS_TEST only when session.json says the S6
    // fakes are in place (`fakes: true`), so other stages' tests never start a missing tool.
    readonly property bool _external: !Paths.test || !!testConfig.fakes
    property bool _watching: false
    readonly property string _testDir: Paths.home + "/.aptus-test"
    readonly property string _user: String(Quickshell.env("USER") || Quickshell.env("LOGNAME") || "")
    // The user PAM checks (the pill's placeholder "Password for <user>").
    readonly property string userName: _user

    // Lock now (Super+L, IPC, idle, lid, the start check).
    function lock(): void {
        // the marker as the shell found it (read synchronously: shell.qml's start check may call
        // this before the FileView's loaded signal ran)
        const instant = (!_lockedOnce && (_markerAtStart || markerFile.text() !== "")) || Quickshell.screens.length === 0;
        _lockedOnce = true;
        _applyLock({ kind: "request", instant: instant });
    }
    // The graceful end of surfaces/session.md §5 (a key or IPC skips the sheet's countdown).
    function logout(): void { _startEnd("logout"); }
    function reboot(): void { _startEnd("reboot"); }
    function poweroff(): void { _startEnd("poweroff"); }
    // Only while power.allowSuspend: lock (instant), then systemctl suspend once secure; no window
    // closing.
    function suspend(): void {
        if (!Config.get("power.allowSuspend")) { Log.info("service.session", "suspend: power.allowSuspend is off"); return; }
        _suspendAfterLock = true;
        _applyLock({ kind: "request", instant: true });
        _suspendWhenLocked();
    }

    // ── The lock ──
    // Lock reports what happened: "captured", "secure", "refused", "contentGone", "veilReady",
    // "veilDone" (each once for all monitors); the timers and PAM go through _applyLock directly.
    function lockEvent(event: var): void { _applyLock(event); }
    // The pill's Enter: answer PAM's password prompt (kept until PAM asks when it has not yet).
    function submit(password: string): void {
        if (lockPhase !== "locked" || authBusy) return;
        _pamLines = [];
        authMessage = "";
        authError = false;
        authBusy = true;
        if (pam.active && pam.responseRequired) pam.respond(password);
        else {
            _pending = password;
            if (!pam.active) _pamStart();
        }
    }
    // One lock event through session.js; the new state is written before the effects run.
    // A throwing step is logged and the state stays (fail closed: a broken step never unlocks);
    // a throwing request while not locked starts the hyprlock fallback directly.
    function _applyLock(event: var): void {
        if (event.kind === "request" && lockPhase === "unlocking") {
            Log.info("service.session", "lock requested while unlocking: it follows the release");
            _requestPending = true;
            return;
        }
        let r;
        try {
            r = S.lockStep(lockState, event);
        } catch (e) {
            Log.error("service.session", "lock step " + event.kind + " in " + lockPhase + ": " + e);
            if (event.kind === "request" && !locked) {
                lockState = { phase: "fallback", instant: true, contentGone: false, veilReady: false, veilFade: true,
                              fallbackTries: 1 };
                _marker(true);
                _startFallback();
            }
            return;
        }
        const before = lockPhase;
        lockState = r.state;
        // each effect on its own: one that throws (a recording that will not stop) must not skip
        // the marker or the timers after it
        for (const f of r.effects) {
            try { _runLockEffect(f); } catch (e) { Log.error("service.session", "lock effect " + f.kind + ": " + e); }
        }
        if (before !== lockPhase) _lockPhaseChanged(before);
    }
    function _runLockEffect(effect: var): void {
        switch (effect.kind) {
        case "stopRecording": if (Capture.recording) Capture.stop(); break;
        case "marker": _marker(effect.on); break;
        case "armCapture":
            captureTimer.interval = testConfig.captureMaxWaitMs || root._lockTokens.captureMaxWaitMs;
            captureTimer.restart();
            break;
        case "armSecure": secureTimer.restart(); break;
        case "startAuth": _startAuth(); break;
        case "stopAuth": _stopAuth(); break;
        case "armHandover": handoverTimer.restart(); break;
        case "fallback":
            if (effect.delayed) fallbackRetry.restart();
            else _startFallback();
            break;
        default: Log.error("service.session", "unknown lock effect " + effect.kind);
        }
    }
    // What follows a phase change outside session.js: the sleep inhibitor, a pending suspend, a
    // waiting polkit prompt, the leftovers of the unlock.
    function _lockPhaseChanged(before: string): void {
        Log.info("service.session", "lock: " + before + " → " + lockPhase);
        // only a confirmed lock lets sleep go: in fallback, once hyprlock has run a moment
        if (lockPhase === "locked") _confirmedLocked();
        if (lockPhase !== "fallback") { fallbackSettle.stop(); fallbackRetry.stop(); }
        // the unlock never waits for a report that does not come: the watchdogs
        if (lockPhase === "unlocking") {
            unlockWatchdog.interval = (_lockTokens.unlockContentFadeMs || 0) + (_lockTokens.veilHandoverMaxMs || 0)
                                      + (_lockTokens.secureTimeoutMs || 3000);
            unlockWatchdog.restart();
        } else unlockWatchdog.stop();
        if (lockPhase === "veil") {
            veilWatchdog.interval = (_lockTokens.veilEndMs || 0) - (_lockTokens.veilStartMs || 0) + (_lockTokens.secureTimeoutMs || 3000);
            veilWatchdog.restart();
        } else veilWatchdog.stop();
        if (_requestPending && (lockPhase === "veil" || lockPhase === "unlocked")) {
            _requestPending = false;
            Qt.callLater(() => root._applyLock({ kind: "request", instant: true }));
        }
        // a lock in the middle of an end cancels it (the card cannot show while locked); from the
        // release on it goes ahead
        if (locked && end.phase !== "idle" && end.phase !== "releasing" && end.phase !== "acting") {
            Log.info("service.session", "end: cancelled by the lock");
            _applyEnd({ kind: "cancel" });
        }
        if (!locked) {
            _pending = "";
            authBusy = false;
            authMessage = "";
            authError = false;
            _externalHyprlock = false;
            hyprlockPoll.stop();
            if (_polkitWaiting) Qt.callLater(_openPolkit);
        }
    }
    // The lock is confirmed (secure, or hyprlock has held the fallback for a moment): a pending
    // PrepareForSleep lets its delay inhibitor go, a pending suspend runs.
    function _confirmedLocked(): void {
        if (_sleepPending) { _sleepPending = false; sleepInhibitor = false; }
        _suspendWhenLocked();
    }
    function _suspendWhenLocked(): void {
        if (!_suspendAfterLock || (lockPhase !== "locked" && !(lockPhase === "fallback" && _fallbackHeld()))) return;
        _suspendAfterLock = false;
        _act("suspend");
    }
    // Write (on) or remove the locked marker.
    function _marker(on: bool): void {
        // a new text each time: FileView skips a write of the text it already holds (the marker
        // was removed by rm meanwhile)
        if (on) markerFile.setText("locked " + Date.now() + "\n");
        else {
            markerRemove.command = ["rm", "-f", Paths.lockedMarker];
            markerRemove.start();
        }
    }
    // Start PAM (and fprintd-verify when `fingerprint` is "verify"); stop both.
    function _startAuth(): void {
        _pamLines = [];
        authMessage = "";
        authError = false;
        authBusy = false;
        _pending = "";
        _pamErrors = 0;
        _fingerTries = 0;
        if (!pam.active) _pamStart();
        fingerprint = "off";
        if (!_external) return;
        fingersRun.command = [tool("fprintd-list"), _user];
        fingersRun.start();
    }
    function _stopAuth(): void {
        if (pam.active) pam.abort();
        verifyRun.stop();
        _pending = "";
        authBusy = false;
    }
    function _pamStart(): void {
        if (!pam.start()) {
            Log.warn("service.session", "PAM did not start (" + pam.configDirectory + "/" + pam.config + ")");
            authMessage = "Authentication failed";
            authError = true;
            authBusy = false;
        }
    }
    // PamContext's completed(PamResult), error(PamError) and pamMessage().
    function _pamCompleted(result: int): void {
        authBusy = false;
        if (result === PamResult.Success) {
            _pending = "";
            _applyLock({ kind: "authOk" });
            return;
        }
        const kind = result === PamResult.Failed ? "failed" : result === PamResult.MaxTries ? "maxTries" : "error";
        const s = S.pamSummary(_pamLines);
        const line = s.error ? s : S.resultLine(kind);
        authMessage = line.text;
        authError = line.error;
        _pamLines = [];
        _pending = "";
        if (kind !== "error") wrongCount++;
        Log.info("service.session", "PAM: " + kind);
        if (lockPhase === "locked") Qt.callLater(() => { if (root.lockPhase === "locked" && !pam.active) root._pamStart(); });
    }
    function _pamError(error: int): void {
        authBusy = false;
        _pending = "";
        authMessage = "Authentication failed";
        authError = true;
        _pamErrors++;
        Log.warn("service.session", "PAM error " + PamError.toString(error));
        if (lockPhase === "locked" && _pamErrors <= 3)
            Qt.callLater(() => { if (root.lockPhase === "locked" && !pam.active) root._pamStart(); });
    }
    function _pamMessage(): void {
        const line = S.pamLine(pam.message, pam.messageIsError, pam.responseRequired, pam.responseVisible);
        if (line.text !== "") {
            _pamLines = _pamLines.concat([line]);
            const s = S.pamSummary(_pamLines);
            authMessage = s.text;
            authError = s.error;
        }
        if (pam.responseRequired && pam.responseVisible) {
            // a visible prompt asks for something else than the password (a login name): never
            // answer it with the password; this attempt fails (fail closed)
            Log.warn("service.session", "PAM asked for a visible answer: the attempt is stopped");
            _pending = "";
            pam.abort();
            authBusy = false;
            authMessage = "Authentication failed";
            authError = true;
            return;
        }
        if (pam.responseRequired) {
            if (_pending !== "") {
                const p = _pending;
                _pending = "";
                authBusy = true;
                pam.respond(p);
            } else authBusy = false;
        }
    }
    // fprintd-list's answer (a finger enrolled?) and whether the stack has pam_fprintd: which
    // fingerprint path applies.
    function _fingersListed(stdout: string, code: int): void {
        const enrolled = code === 0 && /-\s*#\d+:/.test(stdout);
        fingerprint = !enrolled ? "off" : _stackHasFprintd ? "pam" : Config.get("lock.fingerprint") ? "verify" : "off";
        if (fingerprint === "verify" && lockPhase === "locked") {
            verifyRun.command = [tool("fprintd-verify"), _user];
            verifyRun.start();
        }
    }
    // fprintd-verify ended: code 0 with fprintd's "verify-match" is a match (unlock), anything
    // else retries up to surfaces.lock.fingerprintTries.
    function _fingerVerified(stdout: string, code: int): void {
        if (lockPhase !== "locked" || code === -1) return;
        if (code === 0 && /verify-match/.test(stdout)) { _applyLock({ kind: "authOk" }); return; }
        _fingerTries++;
        if (_fingerTries < root._lockTokens.fingerprintTries) verifyRun.start();
    }
    // Start hyprlock (aptus's hyprlock.conf when it exists, else plain) for a refused lock, after
    // `pgrep -u <user> -x hyprlock` said none of ours runs (one that runs, e.g. the supervisor's,
    // is waited for).
    function _startFallback(): void {
        Log.warn("service.session", "the session lock failed: hyprlock takes over");
        pgrepRun.command = [tool("pgrep"), "-u", _user, "-x", "hyprlock"];
        pgrepRun.start();
    }
    function _fallbackCheck(stdout: string, code: int): void {
        if (lockPhase !== "fallback") return;
        if (code === 0) {
            if (!_externalHyprlock) {
                Log.info("service.session", "a hyprlock runs already: waiting for it");
                fallbackSettle.restart();
            }
            _externalHyprlock = true;
            hyprlockPoll.restart();
            return;
        }
        if (_externalHyprlock) {
            // it is gone, unlocked or not: unknown, so our own hyprlock asks again (fail closed)
            _externalHyprlock = false;
            _applyLock({ kind: "fallbackExit", code: 1, held: ownLockHeld });
            return;
        }
        // --grace 0: never a grace period, even from the user's own hyprlock.conf
        hyprlockRun.command = ["sh", "-c", 'if [ -f "$1" ]; then exec "$0" --grace 0 -c "$1"; else exec "$0" --grace 0; fi',
                               tool("hyprlock"), Paths.hyprlockConf];
        _hyprlockStarted = Date.now();
        hyprlockRun.start();
        fallbackSettle.restart();
    }
    // hyprlock holds the fallback: the supervisor's runs, or ours has run fallbackSettleMs.
    function _fallbackHeld(): bool {
        if (lockPhase !== "fallback") return false;
        return _externalHyprlock || (hyprlockRun.running && Date.now() - _hyprlockStarted >= (_lockTokens.fallbackSettleMs || 0));
    }
    // Our hyprlock ended. An exit 0 sooner than fallbackSettleMs never held the session (it was
    // refused, or could not lock): a crash, so it is started again.
    function _hyprlockExited(code: int): void {
        const ran = Date.now() - _hyprlockStarted;
        Log.info("service.session", "hyprlock exited " + code + " after " + ran + " ms");
        const c = code === 0 && ran < (_lockTokens.fallbackSettleMs || 0) ? 1 : code;
        _applyLock({ kind: "fallbackExit", code: c, held: ownLockHeld });
    }

    // ── Lid and sleep ──
    // One line of the logind monitor.
    function _logindLine(line: string): void {
        let e = null;
        try { e = S.logindEvent(line); } catch (err) { Log.warn("service.session", "logind line: " + err); }
        if (!e) return;
        if (e.kind === "lid") _lid(e.closed, false);
        else _sleep(e.start);
    }
    // The lid closed (true) or opened. Docked (an external monitor) the session goes on on the
    // external one: no lock, eDP-1 disabled (power.lidDocked: disable-internal) or left as it is
    // (keep-on). `initial`: the value logind had at the shell's start (never a lock: a restart
    // while locked relocks through the marker).
    function _lid(closed: bool, initial: bool): void {
        if (closed === lidClosed) return;
        lidClosed = closed;
        Log.info("service.session", "lid " + (closed ? "closed" : "opened") + (initial ? " (at the start)" : ""));
        if (closed) {
            if (Config.get("power.lidAction") !== "lock") return;     // logind suspends; PrepareForSleep locks
            const docked = Hypr.monitors.some(m => m.name !== root.internalMonitor());
            if (docked) {
                if (Config.get("power.lidDocked") === "disable-internal") _internal(false);
                return;
            }
            if (!initial) lock();
            dpms(false, internalMonitor());
        } else {
            _internalDark = false;
            if (internalDisabled) _internal(true);
            else dpms(true, internalMonitor());
        }
    }
    // PrepareForSleep(start): lock (instant), let the delay inhibitor go once secure; on resume
    // take it again.
    function _sleep(start: bool): void {
        Log.info("service.session", start ? "PrepareForSleep: locking" : "resumed");
        if (start) {
            _sleepPending = true;
            _applyLock({ kind: "request", instant: true });
            if (lockPhase === "locked" || _fallbackHeld()) { _sleepPending = false; sleepInhibitor = false; }
        } else {
            _sleepPending = false;
            sleepInhibitor = true;
        }
    }
    // `aptus lid status` answered; `aptus lid start|stop` for power.lidAction.
    function _lidStatus(stdout: string, code: int): void {
        lidInhibitor = code === 0;
        if (code !== 0 && code !== 1) Log.info("service.session", "aptus lid: unavailable (exit " + code + ")");
    }
    function _applyLidAction(): void {
        if (!_external) return;
        const want = Config.get("power.lidAction") === "lock" ? "start" : "stop";
        lidRun.command = [_aptusTool("aptus"), "lid", want];
        lidRun.start();
    }
    // A monitor came or went while the lid is closed: docking disables eDP-1, undocking enables it
    // again (dpms off: the lid is still closed) and locks, as a lid closed with no external
    // monitor does (a closed laptop is never left unlocked).
    function _monitorsChanged(): void {
        const name = internalMonitor();
        const internal = Hypr.monitors.some(m => m.name === name);
        if (internal && _internalDark) { _internalDark = false; dpms(false, name); }
        if (!lidClosed || Config.get("power.lidAction") !== "lock") return;
        const others = Hypr.monitors.some(m => m.name !== name);
        if (others && !internalDisabled && internal && Config.get("power.lidDocked") === "disable-internal") _internal(false);
        else if (!others) {
            if (!locked) { Log.info("service.session", "undocked with the lid closed: locking"); lock(); }
            if (internalDisabled) { _internalDark = true; _internal(true); }
            else if (internal) dpms(false, name);
        }
    }
    // dpms on/off for one monitor ("" all) through Hyprland (`hl.dsp.dpms({ action, monitor })`).
    function dpms(on: bool, monitor: string): void {
        Hypr.dispatch(`hl.dsp.dpms({ action = "${on ? "on" : "off"}"${monitor ? `, monitor = "${monitor}"` : ""} })`);
    }
    // Disable (or re-enable) the internal monitor while the lid is closed and docked.
    function _internal(enabled: bool): void {
        const name = internalMonitor();
        if (!enabled) {
            const m = Hypr.monitor(name);
            if (!m) return;
            _internalSaved = { x: m.x, y: m.y, scale: m.scale };
            internalDisabled = true;
            // hl.monitor is no dispatcher: hl.dispatch takes it inside a function (S6 phase 7)
            Hypr.dispatch(`function() hl.monitor({ output = "${name}", disabled = true }) end`);
        } else {
            const s = _internalSaved || { x: 0, y: 0, scale: 1 };
            internalDisabled = false;
            // `disabled = false` is needed: without it the output stays off (S6 phase 7)
            Hypr.dispatch(`function() hl.monitor({ output = "${name}", disabled = false, mode = "preferred", position = "${s.x}x${s.y}", scale = ${s.scale} }) end`);
        }
    }
    // The monitor that plays eDP-1 (testConfig.internal under APTUS_TEST).
    function internalMonitor(): string { return Paths.test && testConfig.internal ? String(testConfig.internal) : H.INTERNAL; }

    // ── The graceful end ──
    // Start the end for "logout" | "reboot" | "poweroff" (the sheet's countdown already ran, or a
    // key skipped it). Never while locked.
    function _startEnd(action: string): void {
        if (locked) { Log.info("service.session", action + ": refused while locked"); return; }
        Log.info("service.session", "end: " + action);
        _applyEnd({ kind: "start", action: action, windows: _endWindows(), surfacesOpen: _anySurfaceOpen() });
    }
    // The stillOpen card's buttons.
    function showStillOpen(): void { _applyEnd({ kind: "show" }); }
    function closeAnyway(): void { _applyEnd({ kind: "closeAnyway" }); }
    function cancelEnd(): void { _applyEnd({ kind: "cancel" }); }
    // A throwing step stops the end with a critical toast, unless the release already ran: then
    // it still acts (the lease is gone).
    function _applyEnd(event: var): void {
        let r;
        try {
            r = S.endStep(end, event);
        } catch (e) {
            Log.error("service.session", "end step " + event.kind + " in " + end.phase + ": " + e);
            if (end.phase === "releasing" || end.phase === "acting") { _act(end.action); return; }
            endTimer.stop();
            end = S.endIdle();
            _endToast = SurfaceManager.post("toast", N.systemToast("Log out stopped", "Something went wrong; nothing was closed by force",
                                                                    "error", true, 0), 2, "", "session-end");
            return;
        }
        if (r.state.phase !== end.phase) Log.info("service.session", "end: " + end.phase + " → " + r.state.phase);
        end = r.state;
        for (const f of r.effects) _runEndEffect(f);
    }
    function _runEndEffect(effect: var): void {
        switch (effect.kind) {
        case "closeSurfaces": _closeSurfaces(); break;
        case "closeWindow": Hypr.closeWindow(effect.address); break;
        case "killWindow": Hypr.killWindow(effect.address); break;
        case "armTimeout":
            endTimer.interval = Math.max(1, Number(Config.get("session.closeTimeout")) || 6) * 1000;
            endTimer.restart();
            break;
        case "disarm": endTimer.stop(); break;
        case "progress":
            _endToast = SurfaceManager.post("toast", N.systemToast(S.closingText(effect.count), "", "logout", true, 0), 2, "",
                                            "session-end");
            break;
        case "card": {
            const text = S.stillOpenText(effect.remaining);
            const p = Object.assign(N.systemToast(text, "", "warning", true, 0),
                                    { card: "stillOpen", text: text, remaining: effect.remaining, action: end.action });
            // a new entry, not the progress toast changed in place: that toast's leaving layer
            // would clear the shared entry's `replying` (the card's keyboard) when it is gone
            if (_endToast) SurfaceManager.dismiss(_endToast);
            _endToast = SurfaceManager.post("toast", p, 2, "", "session-end-card");
            break;
        }
        case "dismiss":
            if (_endToast) SurfaceManager.dismiss(_endToast);
            _endToast = 0;
            break;
        case "focus": Hypr.focusWindow(effect.address); break;
        case "release": _release(); break;
        case "act": _act(effect.action); break;
        case "failed": {
            const what = { logout: "Log out", reboot: "Restart", poweroff: "Shut down" }[effect.action] || effect.action;
            // the lease is still held (the release before the action is held back): the guard releases at exit
            _endToast = SurfaceManager.post("toast", N.systemToast(what + " failed",
                                                                    "systemctl refused · aptus logs",
                                                                    "error", true, 0), 2, "", "session-end");
            break;
        }
        default: Log.error("service.session", "unknown end effect " + effect.kind);
        }
    }
    // The windows an end would close (the sheet's "7 windows open").
    function openWindows(): var { return _endWindows(); }
    // The windows to close: Hypr's windows, most recently focused first, without the shell's own,
    // as end windows.
    function _endWindows(): var {
        // Hyprland's own utility windows (hyprland-donate-screen, -update-screen, -dialog …) hold
        // no work, ignore a close request and end with Hyprland: they never block the end.
        return Hypr.windows.filter(w => w.address && w["class"] !== "aptus-settings" && !String(w["class"] || "").startsWith("hyprland-"))
            .sort((a, b) => (a.focusHistoryId ?? 1e9) - (b.focusHistoryId ?? 1e9))
            .map(w => ({ address: w.address, "class": String(w["class"] || ""), title: String(w.title || ""),
                         name: Apps.nameFor(String(w["class"] || "")) || String(w["class"] || w.title || "A window") }));
    }
    function _anySurfaceOpen(): bool {
        if (SurfaceManager.settingsOpen) return true;
        for (const n in SurfaceManager.monitors) {
            const m = SurfaceManager.monitorState(n);
            if (m && (m.notch !== "rest" || m.deck || m.overview || m.capture || m.menu)) return true;
        }
        return false;
    }
    function _closeSurfaces(): void {
        for (const n in SurfaceManager.monitors) {
            const m = SurfaceManager.monitorState(n);
            if (!m) continue;
            if (m.menu) SurfaceManager.closeMenu(n);
            if (m.notch !== "rest") SurfaceManager.close(m.notch, n);
            if (m.deck) SurfaceManager.close("deck", n);
            if (m.overview) SurfaceManager.close("overview", n);
            if (m.capture) SurfaceManager.close("capture", n);
        }
        if (SurfaceManager.settingsOpen) SurfaceManager.close("settings");
        _surfacesCheck();
    }
    // The surfaces are closed: wait for their exit animations (the overview's captures stop when
    // it unloads, P-09), then the windows are asked.
    function _surfacesCheck(): void {
        if (end.phase !== "surfaces") return;
        if (_anySurfaceOpen()) surfacesSettle.stop();
        else surfacesSettle.restart();
    }
    // Tell the guard to release the lease now; its answer is the end event "released". Without
    // the guard step (held back at merge) the guard releases at Hyprland's exit, as it always would.
    function _release(): void {
        Log.info("service.session", "end: the guard releases the lease at exit");
        Qt.callLater(() => root._applyEnd({ kind: "released", ok: true }));
    }
    // Run an action: "logout" (Hyprland exit), "reboot" / "poweroff" / "suspend" (systemctl).
    function _act(action: string): void {
        Log.info("service.session", "act: " + action);
        if (action === "logout") { Hypr.dispatch("hl.dsp.exit()"); return; }
        actRun.action = action;
        actRun.command = [tool("systemctl"), action];
        actRun.start();
    }
    // An external tool's path: under APTUS_TEST only $HOME/.aptus-test/bin/<name> (Idle uses it too).
    function tool(name: string): string { return Paths.test ? _testDir + "/bin/" + name : name; }
    // aptus's own tools: the repo's bin, the fake under APTUS_TEST.
    function _aptusTool(name: string): string { return Paths.test ? _testDir + "/bin/" + name : Paths.bin + "/" + name; }

    // ── Polkit ──
    // A new authentication flow from the agent (or the double).
    function _polkitRequest(flow: var): void {
        if (!flow) return;
        Log.info("service.session", "polkit: " + (flow.actionId || "request"));
        polkitFlow = flow;
        polkitWrongCount = 0;
        if (locked) _polkitWaiting = true;
        else _openPolkit();
    }
    // Open the prompt on the active monitor (on unlock when the request came while locked). A
    // refusal while unlocked (no monitor yet: a request right at the shell's start) is retried;
    // when it never opens, the flow is cancelled (the asking program gets its answer, it does not
    // wait for polkitd's timeout).
    function _openPolkit(): void {
        _polkitWaiting = false;
        if (!polkitFlow || polkitFlow.isCompleted) return;
        if (SurfaceManager.open("polkit", {})) { polkitRetry.tries = 0; return; }
        if (locked) { _polkitWaiting = true; return; }
        if (polkitRetry.tries < polkitRetry.maxTries) { polkitRetry.tries++; polkitRetry.restart(); return; }
        polkitRetry.tries = 0;
        Log.warn("service.session", "polkit: the prompt did not open: the request is cancelled");
        polkitCancel();
    }
    // The prompt's Authenticate / Enter, Cancel / Esc, and the identity choice.
    function polkitSubmit(password: string): void {
        if (!polkitFlow || polkitFlow.isCompleted) return;
        const l = Object.assign({}, _polkitLog); l.attempts++; _polkitLog = l;
        polkitFlow.submit(password);
    }
    function polkitCancel(): void {
        if (polkitFlow && !polkitFlow.isCompleted) polkitFlow.cancelAuthenticationRequest();
    }
    function polkitIdentity(index: int): void {
        if (!polkitFlow) return;
        const ids = polkitFlow.identities || [];
        if (index >= 0 && index < ids.length) polkitFlow.selectedIdentity = ids[index];
    }
    // The flow ended (succeeded, cancelled, or the agent dropped it): the prompt closes.
    function _polkitDone(): void {
        const f = polkitFlow;
        if (!f) return;
        const l = Object.assign({}, _polkitLog);
        if (f.isSuccessful) l.succeeded++;
        else l.cancelled++;
        _polkitLog = l;
        polkitFlow = null;
        _polkitWaiting = false;
        if (SurfaceManager.polkitMonitor !== "") SurfaceManager.close("polkit", SurfaceManager.polkitMonitor);
    }
    // The prompt closed (click outside, its key, no monitor left): cancel the flow unless the
    // prompt only moved to another monitor.
    function _polkitClosed(): void {
        Qt.callLater(() => {
            if (root.polkitFlow && SurfaceManager.polkitMonitor === "" && !root._polkitWaiting) root.polkitCancel();
        });
    }
    // The agent's registration settled: a toast when another agent holds the session.
    function _polkitRegistration(): void {
        if (polkitRegistered) return;
        Log.warn("service.session", "polkit: not registered (another agent holds the session)");
        SurfaceManager.post("toast", N.systemToast("aptus cannot answer admin prompts", "Another polkit agent is running · aptus doctor",
                                                   "shield", false, Tokens.surfaces.toast.maxTimeoutMs), 0, "", "polkit-agent");
    }

    // $HOME/.aptus-test/session.json's text (APTUS_TEST only); a broken file leaves {}.
    function _loadTestConfig(text: string): void {
        if (!Paths.test) return;
        try { testConfig = JSON.parse(text) || {}; } catch (e) { Log.warn("service.session", "session.json: " + e); testConfig = {}; }
        if (!polkitRegisteredTest.done) { polkitRegisteredTest.done = true; polkitRegisteredTest.restart(); }
        Qt.callLater(_startWatchers);
    }
    // logind's monitor, the lid's state and inhibitor (once; when the outside tools may run).
    function _startWatchers(): void {
        if (_watching || !_external) return;
        _watching = true;
        logindMon.running = true;
        lidGet.start();
        _applyLidAction();
    }
    // The double's request file (APTUS_TEST only): { serial, message, actionId, identities: [name],
    // password } (password: what the double accepts).
    function _loadPolkitRequest(text: string): void {
        let r;
        try { r = JSON.parse(text); } catch (e) { return; }
        if (!r || r.serial === polkitDoubleFlow.serial) return;
        polkitDoubleFlow.reset(r);
        _polkitRequest(polkitDoubleFlow);
    }
    // `aptus msg shell state`'s session part.
    function summary(): var {
        return {
            phase: lockPhase, locked: locked, canLock: canLock, instant: lockInstant, fallbackTries: lockState.fallbackTries,
            authBusy: authBusy, authMessage: authMessage, authError: authError, wrongCount: wrongCount,
            fingerprint: fingerprint, lidClosed: lidClosed, lidInhibitor: lidInhibitor, internalDisabled: internalDisabled,
            sleepInhibitor: sleepInhibit.running,
            end: { phase: end.phase, action: end.action, remaining: end.remaining.map(w => w.address) },
            polkit: { registered: polkitRegistered, open: SurfaceManager.polkitMonitor !== "", waiting: _polkitWaiting,
                      actionId: polkitFlow ? String(polkitFlow.actionId || "") : "", wrongCount: polkitWrongCount,
                      log: _polkitLog }
        };
    }

    // ── Children ──
    PamContext {
        id: pam
        config: Paths.test ? "aptus-test" : "hyprlock"
        configDirectory: Paths.test ? root._testDir + "/pam" : "/etc/pam.d"
        user: root._user
        onPamMessage: root._pamMessage()
        onCompleted: result => root._pamCompleted(result)
        onError: error => root._pamError(error)
    }
    // The PAM stack's auth lines (does it ask for the finger itself?).
    FileView {
        path: Paths.test ? root._testDir + "/pam/aptus-test" : "/etc/pam.d/system-auth"
        printErrors: false
        onLoaded: root._stackHasFprintd = /^\s*auth\s+(\[[^\]]*\]|\S+)\s+pam_fprintd\.so/m.test(text())
    }
    Run { id: fingersRun; onFinished: (stdout, stderr, code) => root._fingersListed(stdout, code) }
    Run { id: verifyRun; onFinished: (stdout, stderr, code) => root._fingerVerified(stdout, code) }
    Run { id: pgrepRun; onFinished: (stdout, stderr, code) => root._fallbackCheck(stdout, code) }
    Run {
        id: hyprlockRun
        onFinished: (stdout, stderr, code) => root._hyprlockExited(code)
    }
    Timer { id: hyprlockPoll; interval: 1000; onTriggered: pgrepRun.start() }
    // hyprlock has had fallbackSettleMs: the fallback counts as confirmed (sleep may go).
    Timer {
        id: fallbackSettle
        interval: root._lockTokens.fallbackSettleMs || 0
        onTriggered: if (root._fallbackHeld()) root._confirmedLocked()
    }
    // FALLBACK_TRIES are used up: hyprlock is tried again after fallbackRetryMs, for as long as
    // the fallback lasts.
    Timer {
        id: fallbackRetry
        interval: root._lockTokens.fallbackRetryMs || 2000
        onTriggered: if (root.lockPhase === "fallback") root._startFallback()
    }
    // The unlock never hangs on a report that does not come: contentGone, then veilDone, forced
    // (PAM or the finger already said yes).
    Timer {
        id: unlockWatchdog
        onTriggered: if (root.lockPhase === "unlocking") {
            Log.warn("service.session", "unlock: a lock surface never finished its fade");
            root._applyLock({ kind: "contentGone" });
        }
    }
    Timer {
        id: veilWatchdog
        onTriggered: if (root.lockPhase === "veil") {
            Log.warn("service.session", "unlock: the veil never finished its fade");
            root._applyLock({ kind: "veilDone" });
        }
    }
    Timer { id: captureTimer; onTriggered: root._applyLock({ kind: "captureTimeout" }) }
    Timer { id: secureTimer; interval: root._lockTokens.secureTimeoutMs || 3000; onTriggered: root._applyLock({ kind: "secureTimeout" }) }
    Timer { id: handoverTimer; interval: root._lockTokens.veilHandoverMaxMs || 0; onTriggered: root._applyLock({ kind: "handoverTimeout" }) }

    // The locked marker: read once at the start (blockLoading), written at every lock.
    FileView {
        id: markerFile
        path: Paths.lockedMarker
        blockLoading: true
        printErrors: false
        onLoaded: if (!root._markerChecked) { root._markerChecked = true; root._markerAtStart = true; }
        onLoadFailed: root._markerChecked = true
    }
    // A lock that came while rm ran gets its marker again (the removal must not win the race).
    Run { id: markerRemove; onFinished: if (root.locked) root._marker(true) }

    // logind: the lid and PrepareForSleep (gdbus monitor, restarted when it ends), LidClosed at start.
    Process {
        id: logindMon
        command: [root.tool("gdbus"), "monitor", "--system", "--dest", "org.freedesktop.login1", "--object-path", "/org/freedesktop/login1"]
        stdout: SplitParser { onRead: line => root._logindLine(line) }
        onRunningChanged: if (!running && root._watching) logindRestart.restart()
    }
    Timer { id: logindRestart; interval: 5000; onTriggered: logindMon.running = true }
    Run {
        id: lidGet
        command: [root.tool("gdbus"), "call", "--system", "--dest", "org.freedesktop.login1", "--object-path", "/org/freedesktop/login1",
                  "--method", "org.freedesktop.DBus.Properties.Get", "org.freedesktop.login1.Manager", "LidClosed"]
        onFinished: (stdout, stderr, code) => {
            const closed = code === 0 ? S.lidFromGet(stdout) : null;
            if (closed === true) root._lid(true, true);
        }
    }
    // The sleep delay inhibitor: held while `sleepInhibitor`.
    Process {
        id: sleepInhibit
        running: root.sleepInhibitor && root._watching
        command: [root.tool("systemd-inhibit"), "--what=sleep", "--mode=delay", "--who=aptus",
                  "--why=Lock the session before sleep", "sleep", "infinity"]
    }
    Run {
        id: lidRun
        onFinished: (stdout, stderr, code) => {
            if (code !== 0) Log.info("service.session", "aptus lid: exit " + code + " " + stderr.trim());
            lidStatusRun.command = [root._aptusTool("aptus"), "lid", "status"];
            lidStatusRun.start();
        }
    }
    Run { id: lidStatusRun; onFinished: (stdout, stderr, code) => root._lidStatus(stdout, code) }

    // The graceful end.
    Timer { id: endTimer; onTriggered: root._applyEnd({ kind: "timeout" }) }
    Timer { id: surfacesSettle; interval: Tokens.raw.motion ? Tokens.raw.motion.maxShellMs : 420
            onTriggered: if (root.end.phase === "surfaces" && !root._anySurfaceOpen()) root._applyEnd({ kind: "surfacesClosed" }) }
    Run {
        id: actRun
        property string action: ""
        onFinished: (stdout, stderr, code) => {
            Log.info("service.session", "systemctl " + action + ": exit " + code);
            if (action !== "suspend") root._applyEnd({ kind: "acted", ok: code === 0 });
        }
    }
    Connections {
        target: Hypr
        function onWindowsChanged(): void {
            if (root.end.phase !== "idle") root._applyEnd({ kind: "windows", windows: root._endWindows() });
        }
        function onMonitorsChanged(): void { root._monitorsChanged(); }
    }
    Connections {
        target: SurfaceManager
        function onSurfaceClosed(monitor: string, surface: string): void {
            if (surface === "polkit") root._polkitClosed();
            root._surfacesCheck();
        }
        function onSettingsOpenChanged(): void { root._surfacesCheck(); }
    }
    Connections {
        target: Config
        function onSettingChanged(key: string): void { if (key === "power.lidAction") root._applyLidAction(); }
    }

    // Polkit: the agent outside tests (never under APTUS_TEST: a test must not take the real
    // session's prompts), the double inside.
    LazyLoader {
        active: !Paths.test
        PolkitAgent {
            id: agent
            // qmllint disable unresolved-type
            // (AuthFlow is not exposed in the Polkit qmltypes)
            onAuthenticationRequestStarted: root._polkitRequest(agent.flow)
            // qmllint enable unresolved-type
            onIsRegisteredChanged: root.polkitRegistered = agent.isRegistered
            Component.onCompleted: polkitRegisteredCheck.restart()
        }
    }
    Timer { id: polkitRegisteredCheck; interval: 3000; onTriggered: root._polkitRegistration() }
    // _openPolkit's retries (every 250 ms, 5 s in all).
    Timer {
        id: polkitRetry
        property int tries: 0
        readonly property int maxTries: 20
        interval: 250
        onTriggered: root._openPolkit()
    }
    Timer {
        id: polkitRegisteredTest
        property bool done: false
        interval: 1
        onTriggered: {
            root.polkitRegistered = !root.testConfig.polkitRegisterFails;
            root._polkitRegistration();
        }
    }
    Connections {
        target: root.polkitFlow
        ignoreUnknownSignals: true
        function onAuthenticationFailed(): void { root.polkitWrongCount++; }
        function onIsCompletedChanged(): void { if (root.polkitFlow && root.polkitFlow.isCompleted) root._polkitDone(); }
    }
    // The test double of an AuthFlow (APTUS_TEST): the same members the prompt and Session use.
    component PolkitDouble: QtObject {
        property var serial: null
        property string message: ""
        property string iconName: ""
        property string actionId: ""
        property var identities: []
        property var selectedIdentity: null
        property bool isResponseRequired: true
        property string inputPrompt: "Password:"
        property bool responseVisible: false
        property string supplementaryMessage: ""
        property bool supplementaryIsError: false
        property bool isCompleted: false
        property bool isSuccessful: false
        property bool isCancelled: false
        property bool failed: false
        property string _password: ""
        signal authenticationSucceeded()
        signal authenticationFailed()
        signal authenticationRequestCancelled()
        function reset(r: var): void {
            serial = r.serial; message = String(r.message || ""); actionId = String(r.actionId || ""); iconName = String(r.iconName || "");
            identities = (r.identities || []).map(n => ({ displayName: String(n) }));
            selectedIdentity = identities.length ? identities[0] : null;
            supplementaryMessage = ""; supplementaryIsError = false; failed = false;
            isSuccessful = false; isCancelled = false; isCompleted = false;
            _password = String(r.password || "");
        }
        function submit(value: string): void {
            if (value === _password) { isSuccessful = true; isCompleted = true; authenticationSucceeded(); return; }
            failed = true;
            supplementaryMessage = "Sorry, that didn't work. Please try again.";
            supplementaryIsError = true;
            authenticationFailed();
        }
        function cancelAuthenticationRequest(): void { isCancelled = true; isCompleted = true; authenticationRequestCancelled(); }
    }
    PolkitDouble { id: polkitDoubleFlow }
    FileView {
        path: Paths.test ? root._testDir + "/polkit-request.json" : ""
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root._loadPolkitRequest(text())
    }
    FileView {
        path: Paths.test ? root._testDir + "/session.json" : ""
        watchChanges: true
        printErrors: false
        blockLoading: true
        onFileChanged: reload()
        onLoaded: root._loadTestConfig(text())
    }

    Component.onCompleted: {
        if (Paths.test && !polkitRegisteredTest.done) { polkitRegisteredTest.done = true; polkitRegisteredTest.restart(); }
        _startWatchers();
    }
}
