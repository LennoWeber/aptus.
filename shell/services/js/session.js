.pragma library
// The session of surfaces/session.md as pure functions: the lock's phases (M-25 and the
// fallbacks of §1), the idle timers (§2), logind's lid and sleep lines (§3), the session sheet's
// keys and countdown (§4), the graceful end (§5) and the PAM lines under the pill. Session.qml
// feeds it what happened (Lock's reports, PamContext, timers, Hyprland, logind) and runs the
// effects; the lock surface, the sheet, the card and the polkit prompt draw what comes out.
//
// ── The lock ──────────────────────────────────────────────────────────────────────────────────
// The state (Session.qml keeps it as `lock`; Lock.qml draws from `phase`):
//   { phase: "unlocked"     no lock request; no lock surface exists (the WlSessionLock object
//                           itself always exists: destroying it while locked would leave the
//                           session locked for good, and Quickshell refuses a second one),
//            "capturing"    the request came: Lock captures every output (FreezeWindow, a
//                           ScreencopyView then grabToImage); nothing is locked yet, at most
//                           surfaces.lock.captureMaxWaitMs long,
//            "locking"      the session lock is requested (WlSessionLock.locked = true), its
//                           surfaces show the frozen desktop crossfading into the blurred
//                           wallpaper; waiting for the compositor's `secure`, at most
//                           surfaces.lock.secureTimeoutMs,
//            "locked"       secure; PAM (and the fingerprint) runs,
//            "unlocking"    PAM said yes: clock and pill fade out (0 → 160), the veil windows are
//                           created under the lock (still locked),
//            "veil"         the lock is released; the veil fades 1 → 0 (160 → 440) or, when it
//                           was not ready in time, is dropped without a fade,
//            "fallback"     the session lock was refused or never confirmed: hyprlock (aptus's
//                           hyprlock.conf, else plain) holds the session until it exits 0; our
//                           own lock request stays as it is until then (never released before
//                           hyprlock unlocked: a slow compositor must not leave a gap),
//     instant: bool         no capture and no intro: the restart after a crash while locked (the
//                           marker existed when the shell started), a PrepareForSleep (logind's
//                           delay is short), and a request with no screen to capture,
//     contentGone: bool     unlocking: every lock surface finished its fade,
//     veilReady: bool       unlocking: every veil window swapped its first frame,
//     veilFade: bool        veil only: fade (true) or drop at once (the handover took too long),
//     fallbackTries: int    hyprlock starts in this fallback (it is restarted at once while it
//                           crashes, up to FALLBACK_TRIES; after that it is restarted after a
//                           delay, for as long as the fallback lasts: never given up) }
// Outside the phase a flag belongs to it rests (lockIdle's values): contentGone and veilReady
// false outside "unlocking", veilFade true outside "veil", fallbackTries 0 outside "fallback",
// instant false while "unlocked" or "capturing"; every step leaves the flags it does not use at rest.
//
// An event (what happened; Session.qml translates without looking at the state):
//   { kind: "request"          lock now (Super+L, IPC, idle, lid, PrepareForSleep, the start
//                              check); instant?: bool,
//           "captured"         Lock has every screen's frozen image,
//           "captureTimeout"   captureMaxWaitMs passed while capturing,
//           "secure"           WlSessionLock.secure turned true,
//           "secureTimeout"    secureTimeoutMs passed while locking without `secure`,
//           "refused"          WlSessionLock.locked turned false while the phase wanted it locked
//                              (Quickshell or the compositor refused the lock),
//           "authOk"           PAM's Success, or fprintd-verify matched,
//           "contentGone"      the unlock fade (0 → 160) ended on every lock surface,
//           "veilReady"        every veil window swapped its first frame,
//           "handoverTimeout"  surfaces.lock.veilHandoverMaxMs passed after contentGone without
//                              veilReady,
//           "veilDone"         the veil's fade ended (or it was dropped),
//           "fallbackExit"     hyprlock exited: code (0: it unlocked; anything else: it crashed or
//                              could not start, the session may still be locked by it), held
//                              (our own WlSessionLock still holds or requests the lock: then
//                              hyprlock never held it, and its exit unlocks nothing),
//     instant?: bool, code?: int, held?: bool }
// A request while already capturing, locking, locked, unlocking or in fallback changes nothing (a
// request in "veil" starts a new lock); "authOk" counts only while "locked" (a late PAM answer
// after the unlock is ignored); "refused" in "veil" is the release we asked for, in "unlocking"
// (PAM already said yes) it skips to the veil, in "fallback" it changes nothing. "secure" in
// "fallback" (our lock was confirmed after all) goes to "locked": our pill authenticates. A
// fallbackExit with `held` goes to "locked" too (our lock is up; hyprlock was refused), whatever
// its code; without `held`, code 0 unlocks.
//
// A step's result: { state, effects: [effect] }, an effect being
//   { kind: "stopRecording" }   a running recording stops before the lock surface appears
//                               (session.md §1 Robustness; Capture saves it, S9),
//   { kind: "marker", on }      write the locked marker at the request / remove it at the release
//                               (veil) or when hyprlock unlocked,
//   { kind: "armCapture" }      start the capture timer (captureMaxWaitMs),
//   { kind: "armSecure" }       start the secure timer (secureTimeoutMs),
//   { kind: "startAuth" }       start PAM (and fprintd-verify when it applies),
//   { kind: "stopAuth" }        abort PAM, stop fprintd-verify, forget a typed password,
//   { kind: "armHandover" }     start the handover timer (veilHandoverMaxMs),
//   { kind: "fallback", delayed? } start hyprlock (unless one already runs: then wait for its
//                               exit); delayed: after a pause (FALLBACK_TRIES are used up)
// Lock.qml follows `phase` itself (freeze windows while capturing; WlSessionLock.locked from
// locking through unlocking; veils in unlocking and veil), aggregates its per-monitor reports
// (captured, contentGone, veilReady, veilDone) into one event each, and drops the frozen images
// once the lock surfaces finished their crossfade or the phase is unlocked again.
//
// ── PAM ───────────────────────────────────────────────────────────────────────────────────────
// A PAM line: { text: string, error: bool } (text "" shows nothing). One attempt's lines are
// collected (PamContext clears its `message` before `completed`), and the line under the pill is
// their summary: PAM's own password prompt is never shown (the pill has its placeholder; with
// pam_fprintd's finger prompt the message shows); info and error messages are relayed as PAM
// sends them (German on this machine: they are the system's words); faillock's "The account is
// locked due to N failed logins." + "(N minute(s) left to unlock)" reads "Account locked for N
// min". A result: "success" | "failed" | "error" | "maxTries" (PamResult Success, Failed, Error,
// MaxTries; PamError StartFailed / TryAuthFailed / InternalError count as "error"): "failed" and
// "maxTries" read "Wrong password" (crit), "error" "Authentication failed" (crit).
//
// ── Idle ──────────────────────────────────────────────────────────────────────────────────────
// The timers (seconds, 0 = off; Idle.qml's IdleMonitors take them):
//   { dim, lock, screenOff, lockedScreenOff }
// from the settings idle.dimAfter, idle.lockAfter, idle.screenOffAfter, idle.lockedScreenOffAfter
// (0 means never for the first three), or under APTUS_TEST from $HOME/.aptus-test/session.json
// `idle` (same keys, any positive number). While locked only lockedScreenOff runs; while Keep
// awake is on none does (Hyprland 0.57.1 ignores a Wayland idle inhibitor on a layer surface,
// probe phase 5, so Keep awake switches the timers off itself). A dim timer at or after the lock
// timer never dims. The dimmed backlight is idleDimFraction of the current value and never below
// the backlight floor (1 %, 05 §6: brightness never goes below it).
//
// ── logind ────────────────────────────────────────────────────────────────────────────────────
// A line of `gdbus monitor --system --dest org.freedesktop.login1 --object-path
// /org/freedesktop/login1` as an event: { kind: "lid", closed: bool } | { kind: "sleep", start:
// bool } | null (anything else); the first LidClosed from `gdbus call … Properties.Get`
// ("(<true>,)").
//
// ── The session sheet ─────────────────────────────────────────────────────────────────────────
// A tile: { action: "lock" | "logout" | "reboot" | "poweroff" | "suspend", label, glyph,
//           key: "L" | "O" | "R" | "S" | "U", risk: bool, counting: "Logging out in" |
//           "Restarting in" | "Shutting down in" | "", verb: "log out" | "restart" | "shut down" |
//           "" }
// The tiles: Lock, Log out, Restart, Shut down, plus Suspend when power.allowSuspend.
// The sheet's state: { selected: int (tile index), armed: "" | action (a risk tile counting
//   down; the selection is on it) }
// An input: { kind: "key", key: "Left" | "Right" | "Return" | "Escape" | a letter (upper or lower
//   case) | any other key's name (it cancels a countdown; modifier-only keys never reach it) } |
//   { kind: "click", index } | { kind: "elapsed" } (the countdown ran out)
// The result: { state, act: "" | action | "close" }. Esc reaches the sheet only through back()
// (SurfaceManager's Esc ladder): while armed it cancels the countdown (back() answers true),
// otherwise the act is "close" and back() answers false, so SurfaceManager closes the sheet.
//
// ── The graceful end ─────────────────────────────────────────────────────────────────────────
// A window: { address, class, title, name } (name: the app's display name, Apps.nameFor).
// The state (Session.qml keeps it as `end`):
//   { phase: "idle"         nothing running,
//            "surfaces"     the shell's own surfaces (notch modes, Deck, overview, settings) are
//                           closing; the windows are asked only once they are gone (the
//                           overview's live captures stop before any window closes, P-09),
//            "closing"      closewindow was sent to every window, topmost first; waiting until
//                           they unmap or session.closeTimeout passes,
//            "blocked"      windows remain: the stillOpen card shows (Show, Close anyway, Cancel),
//            "killing"      Close anyway: their processes were killed; waiting for the unmaps
//                           (the same timeout; still open after it: blocked again),
//            "releasing"    every window is gone: the guard is told to release the lease,
//            "acting"       exit / systemctl reboot / systemctl poweroff was run,
//     action: "logout" | "reboot" | "poweroff",
//     asked: [address]      the windows asked to close,
//     remaining: [window]   what is still open (every window Hyprland lists, also one that
//                           opened meanwhile, e.g. a "save changes?" dialog; it is not asked) }
// An event:
//   { kind: "start", action, windows: [window] (focus order, most recent first), surfacesOpen }
//   { kind: "surfacesClosed" }   the shell's surfaces have finished closing,
//   { kind: "windows", windows: [window] }   Hypr's list changed,
//   { kind: "timeout" }          session.closeTimeout passed,
//   { kind: "show" } | { kind: "closeAnyway" } | { kind: "cancel" }   the card's buttons (Esc on
//                                the card is Cancel),
//   { kind: "released", ok: bool }   the release step ended,
//   { kind: "acted", ok: bool }  the action's command ended (ok false: it failed; Hyprland's exit
//                                ends the shell, so it never answers)
// After "show" (focus the first remaining window) and "cancel" the end is idle again; a start
// while not idle changes nothing. When the last window goes while closing, killing or blocked
// (the user closed the dialog under the card), the end goes on to "releasing"; a timeout with
// nothing left does the same. "windows" in "idle", "releasing" and "acting" changes nothing
// (releasing and acting keep remaining empty: from there on no window is waited for), nor does
// "cancel" (too late).
// Effects:
//   { kind: "closeSurfaces" }    close every open shell surface,
//   { kind: "closeWindow", address } | { kind: "killWindow", address },
//   { kind: "armTimeout" } | { kind: "disarm" },
//   { kind: "progress", count }  the notch's "Closing N windows…" toast (keyed, updated),
//   { kind: "card", remaining }  the stillOpen card (keyed; replaces the progress toast),
//   { kind: "dismiss" }          the toast or card goes,
//   { kind: "focus", address }   Show: focus the first remaining window (Hypr.focusWindow),
//   { kind: "release" }          aptus-session stop (the guard releases; bound units stop),
//   { kind: "act", action }      Hyprland exit / systemctl reboot / systemctl poweroff,
//   { kind: "failed", action }   the action failed: a toast says so
// The stillOpen card's payload: { card: "stillOpen", text: "Zen and 1 other window are still
//   open", remaining: [window], action, critical: true, timeout: 0 }
// Suspend is not an end: it locks (instant), then runs systemctl suspend once secure.

// The lock's phases and the events lockStep() takes.
var LOCK_PHASES = ["unlocked", "capturing", "locking", "locked", "unlocking", "veil", "fallback"]
var LOCK_EVENTS = ["request", "captured", "captureTimeout", "secure", "secureTimeout", "refused", "authOk",
                   "contentGone", "veilReady", "handoverTimeout", "veilDone", "fallbackExit"]
// How often hyprlock is started in one fallback.
var FALLBACK_TRIES = 3
// The graceful end's phases, events and actions.
var END_PHASES = ["idle", "surfaces", "closing", "blocked", "killing", "releasing", "acting"]
var END_EVENTS = ["start", "surfacesClosed", "windows", "timeout", "show", "closeAnyway", "cancel", "released",
                  "acted"]
var END_ACTIONS = ["logout", "reboot", "poweroff"]
// The sheet's actions in tile order (suspend only with power.allowSuspend).
var SHEET_ACTIONS = ["lock", "logout", "reboot", "poweroff", "suspend"]
// PAM results as pamResult strings.
var PAM_RESULTS = ["success", "failed", "error", "maxTries"]
// The effects lockStep() and endStep() return.
var LOCK_EFFECTS = ["stopRecording", "marker", "armCapture", "armSecure", "startAuth", "stopAuth", "armHandover",
                    "fallback"]
var END_EFFECTS = ["closeSurfaces", "closeWindow", "killWindow", "armTimeout", "disarm", "progress", "card", "dismiss",
                   "focus", "release", "act", "failed"]
// The idle timers' keys.
var TIMER_KEYS = ["dim", "lock", "screenOff", "lockedScreenOff"]

// ── The lock ──

// The state with no lock.
function lockIdle() {
    return { phase: "unlocked", instant: false, contentGone: false, veilReady: false, veilFade: true, fallbackTries: 0 }
}
// One event: { state, effects } (see the header).
function lockStep(state, event) {
    checkLockState(state)
    checkLockEvent(event)
    var r = _lockStep(state, event)
    checkLockState(r.state)
    checkEffects(r.effects, LOCK_EFFECTS)
    return r
}
function _lockStep(s, e) {
    var k = e.kind, p = s.phase
    function to(phase, extra, effects) {
        var n = copy(s)
        n.phase = phase
        for (var f in extra) n[f] = extra[f]
        return { state: n, effects: effects || [] }
    }
    var same = { state: copy(s), effects: [] }
    if (k === "request") {
        if (p !== "unlocked" && p !== "veil") return same
        var instant = !!e.instant, base = lockIdle()
        base.instant = instant
        base.phase = instant ? "locking" : "capturing"
        return { state: base, effects: [{ kind: "stopRecording" }, { kind: "marker", on: true },
                                          { kind: instant ? "armSecure" : "armCapture" }] }
    }
    if (k === "captured" || k === "captureTimeout")
        return p === "capturing" ? to("locking", {}, [{ kind: "armSecure" }]) : same
    if (k === "secure") {
        if (p === "locking") return to("locked", {}, [{ kind: "startAuth" }])
        if (p === "fallback") return to("locked", { fallbackTries: 0 }, [{ kind: "startAuth" }])
        return same
    }
    if (k === "secureTimeout")
        return p === "locking" ? to("fallback", { fallbackTries: 1 }, [{ kind: "fallback" }]) : same
    if (k === "refused") {
        if (p === "locking") return to("fallback", { fallbackTries: 1 }, [{ kind: "fallback" }])
        if (p === "locked") return to("fallback", { fallbackTries: 1 }, [{ kind: "stopAuth" }, { kind: "fallback" }])
        if (p === "unlocking")
            return to("veil", { veilFade: s.veilReady, contentGone: false, veilReady: false }, [{ kind: "marker", on: false }])
        return same
    }
    if (k === "authOk") return p === "locked" ? to("unlocking", {}, [{ kind: "stopAuth" }]) : same
    if (k === "contentGone" || k === "veilReady") {
        if (p !== "unlocking") return same
        var gone = s.contentGone || k === "contentGone", ready = s.veilReady || k === "veilReady"
        if (gone && ready)
            return to("veil", { veilFade: true, contentGone: false, veilReady: false }, [{ kind: "marker", on: false }])
        return to("unlocking", { contentGone: gone, veilReady: ready }, k === "contentGone" ? [{ kind: "armHandover" }] : [])
    }
    if (k === "handoverTimeout") {
        if (p !== "unlocking" || !s.contentGone || s.veilReady) return same
        return to("veil", { veilFade: false, contentGone: false }, [{ kind: "marker", on: false }])
    }
    if (k === "veilDone") return p === "veil" ? { state: lockIdle(), effects: [] } : same
    if (k === "fallbackExit") {
        if (p !== "fallback") return same
        if (e.held) return to("locked", { fallbackTries: 0 }, [{ kind: "startAuth" }])
        if (e.code === 0) return { state: lockIdle(), effects: [{ kind: "marker", on: false }] }
        if (s.fallbackTries < FALLBACK_TRIES) return to("fallback", { fallbackTries: s.fallbackTries + 1 }, [{ kind: "fallback" }])
        return to("fallback", {}, [{ kind: "fallback", delayed: true }])
    }
    return same
}
// The session counts as locked in this phase (from the request until the release, and while
// hyprlock holds it): Session.locked, SurfaceManager.locked, the locked idle timer.
function isLocked(phase) { checkPhase(phase); return phase !== "unlocked" && phase !== "veil" }
// The WlSessionLock is (or must be) locked in this phase: locking, locked, unlocking, and in
// fallback whatever it holds stays held (released only after hyprlock unlocked).
function holdsLock(phase) {
    checkPhase(phase)
    return phase === "locking" || phase === "locked" || phase === "unlocking" || phase === "fallback"
}

// ── PAM ──

// faillock: "(1 minute left to unlock)", "(10 minutes left to unlock)".
var FAILLOCK = /\((\d+) minutes? left to unlock\)/

// One PAM message as a line (see the header).
function pamLine(message, isError, responseRequired, responseVisible) {
    invariant(typeof message === "string", "PAM message is not a string")
    invariant(isBool(isError) && isBool(responseRequired) && isBool(responseVisible), "PAM flags are not booleans")
    if (responseRequired && !responseVisible) return { text: "", error: false }     // the password prompt
    return { text: message.trim(), error: isError }
}
// The line under the pill for one attempt's lines.
function pamSummary(lines) {
    checkLines(lines)
    var texts = [], error = false
    for (var i = 0; i < lines.length; i++) {
        if (lines[i].text === "") continue
        texts.push(lines[i].text)
        error = error || lines[i].error
    }
    var all = texts.join(" ")
    var m = FAILLOCK.exec(all)
    if (m) return { text: "Account locked for " + m[1] + " min", error: true }
    return { text: all, error: error }
}
// The line after PAM's result (see the header).
function resultLine(result) {
    invariant(PAM_RESULTS.indexOf(result) >= 0, "unknown PAM result " + result)
    if (result === "success") return { text: "", error: false }
    if (result === "error") return { text: "Authentication failed", error: true }
    return { text: "Wrong password", error: true }
}

// ── Idle ──

// The idle timers (seconds, 0 = off) from the settings (idle.* values as { dim, lock,
// screenOff, lockedScreenOff }), the test override (session.json's `idle`; null or undefined:
// none), whether the session is locked and whether Keep awake is on.
function idleTimers(settings, test, locked, keepAwake) {
    checkTimers(settings, false)
    if (test === undefined) test = null
    if (test !== null) checkTimers(test, true)
    invariant(isBool(locked) && isBool(keepAwake), "locked or keepAwake is not a boolean")
    var src = copy(settings)
    if (test !== null) for (var i = 0; i < TIMER_KEYS.length; i++) if (test[TIMER_KEYS[i]] !== undefined) src[TIMER_KEYS[i]] = test[TIMER_KEYS[i]]
    var out = { dim: 0, lock: 0, screenOff: 0, lockedScreenOff: 0 }
    if (!keepAwake) {
        if (locked) out.lockedScreenOff = src.lockedScreenOff
        else {
            out.lock = src.lock
            out.screenOff = src.screenOff
            out.dim = src.dim > 0 && (src.lock === 0 || src.dim < src.lock) ? src.dim : 0
        }
    }
    checkTimers(out, false)
    return out
}
// The dimmed backlight value (0..1) for the current one, never below `minimum` (and never
// brighter than now).
function dimTarget(current, fraction, minimum) {
    invariant(isUnit(current) && isUnit(minimum), "backlight values outside 0..1")
    invariant(isUnit(fraction) && fraction > 0, "dim fraction outside (0, 1]")
    return Math.min(current, Math.max(minimum, current * fraction))
}

// ── logind ──

// One line of `gdbus monitor` as a logind event, null otherwise.
function logindEvent(line) {
    invariant(typeof line === "string", "logind line is not a string")
    var m = /\.PrepareForSleep \((true|false),?\)/.exec(line)
    if (m) return { kind: "sleep", start: m[1] === "true" }
    m = /PropertiesChanged .*'LidClosed': <(true|false)>/.exec(line)
    if (m) return { kind: "lid", closed: m[1] === "true" }
    return null
}
// The LidClosed value from `gdbus call … Properties.Get` ("(<true>,)"): true, false, or null when
// the answer is not one.
function lidFromGet(text) {
    invariant(typeof text === "string", "Get answer is not a string")
    var m = /^\s*\(<(true|false)>,?\)\s*$/.exec(text)
    return m ? m[1] === "true" : null
}

// ── The session sheet ──

var TILES = [
    { action: "lock", label: "Lock", glyph: "lock", key: "L", risk: false, counting: "", verb: "" },
    { action: "logout", label: "Log out", glyph: "logout", key: "O", risk: true, counting: "Logging out in", verb: "log out" },
    { action: "reboot", label: "Restart", glyph: "restart_alt", key: "R", risk: true, counting: "Restarting in", verb: "restart" },
    { action: "poweroff", label: "Shut down", glyph: "power_settings_new", key: "S", risk: true, counting: "Shutting down in",
      verb: "shut down" },
    { action: "suspend", label: "Suspend", glyph: "bedtime", key: "U", risk: false, counting: "", verb: "" }]

// The tiles in order for power.allowSuspend.
function tiles(allowSuspend) {
    invariant(isBool(allowSuspend), "allowSuspend is not a boolean")
    var out = []
    for (var i = 0; i < TILES.length; i++) if (allowSuspend || TILES[i].action !== "suspend") out.push(copy(TILES[i]))
    checkTiles(out)
    return out
}
// The sheet's state when it opens.
function sheetIdle() { return { selected: 0, armed: "" } }
// One key, click or the countdown's end: { state, act } (see the header).
function sheetStep(state, tileList, input) {
    checkTiles(tileList)
    checkSheetState(state, tileList)
    checkSheetInput(input, tileList)
    var r = _sheetStep(state, tileList, input)
    checkSheetState(r.state, tileList)
    invariant(r.act === "" || r.act === "close" || _tileIndex(tileList, r.act) >= 0, "act " + r.act)
    return r
}
function _tileIndex(list, action) {
    for (var i = 0; i < list.length; i++) if (list[i].action === action) return i
    return -1
}
function _keyIndex(list, key) {
    var k = String(key).toUpperCase()
    for (var i = 0; i < list.length; i++) if (list[i].key === k) return i
    return -1
}
// A tile is chosen: a risk tile arms, any other acts at once.
function _activate(list, i) {
    var t = list[i]
    if (t.risk) return { state: { selected: i, armed: t.action }, act: "" }
    return { state: { selected: i, armed: "" }, act: t.action }
}
function _sheetStep(s, list, input) {
    var enter = input.kind === "key" && (input.key === "Return" || input.key === "Enter")
    if (s.armed !== "") {
        var armedAt = _tileIndex(list, s.armed)
        var now = input.kind === "elapsed" || enter
                  || (input.kind === "key" && _keyIndex(list, input.key) === armedAt)
                  || (input.kind === "click" && input.index === armedAt)
        return { state: { selected: s.selected, armed: "" }, act: now ? s.armed : "" }   // anything else cancels
    }
    if (input.kind === "elapsed") return { state: copy(s), act: "" }
    if (input.kind === "click") return _activate(list, input.index)
    var k = input.key
    if (k === "Escape") return { state: copy(s), act: "close" }
    if (k === "Left") return { state: { selected: Math.max(0, s.selected - 1), armed: "" }, act: "" }
    if (k === "Right") return { state: { selected: Math.min(list.length - 1, s.selected + 1), armed: "" }, act: "" }
    if (enter) return _activate(list, s.selected)
    var i = _keyIndex(list, k)
    return i >= 0 ? _activate(list, i) : { state: copy(s), act: "" }
}
// An armed tile's label: "Restarting in 3…" (seconds left, rounded up, at least 1).
function countdownText(tile, secondsLeft) {
    checkTile(tile)
    invariant(tile.risk, "countdown for " + tile.action + ", which has none")
    invariant(typeof secondsLeft === "number" && isFinite(secondsLeft) && secondsLeft >= 0, "seconds left " + secondsLeft)
    return tile.counting + " " + Math.max(1, Math.ceil(secondsLeft)) + "…"
}
// The line under the tiles while armed: "Enter to restart now · Esc to cancel".
function countdownLine(tile) {
    checkTile(tile)
    invariant(tile.risk, "countdown line for " + tile.action + ", which has none")
    return "Enter to " + tile.verb + " now · Esc to cancel"
}
// "Up 3 h 12 min" from /proc/uptime's first number (seconds).
function uptimeText(seconds) {
    invariant(typeof seconds === "number" && isFinite(seconds) && seconds >= 0, "uptime " + seconds)
    var min = Math.floor(seconds / 60), h = Math.floor(min / 60), d = Math.floor(h / 24)
    if (d > 0) return "Up " + d + " d " + (h % 24) + " h"
    if (h > 0) return "Up " + h + " h " + (min % 60) + " min"
    return "Up " + min + " min"
}
// "Up 3 h 12 min · 7 windows open" (the window part "1 window open", left out at 0).
function sheetLine(uptime, windows) {
    invariant(typeof uptime === "string" && isInt(windows) && windows >= 0, "sheet line from " + uptime + ", " + windows)
    if (windows === 0) return uptime
    return uptime + " · " + windows + (windows === 1 ? " window open" : " windows open")
}

// ── The graceful end ──

// The state with no end running.
function endIdle() { return { phase: "idle", action: "", asked: [], remaining: [] } }
// One event: { state, effects } (see the header).
function endStep(state, event) {
    checkEndState(state)
    checkEndEvent(event)
    var r = _endStep(state, event)
    checkEndState(r.state)
    checkEffects(r.effects, END_EFFECTS)
    return r
}
// Ask every window to close (topmost first), or release at once when there is none.
function _closeAll(action, windows) {
    if (windows.length === 0)
        return { state: { phase: "releasing", action: action, asked: [], remaining: [] }, effects: [{ kind: "release" }] }
    var fx = []
    for (var i = 0; i < windows.length; i++) fx.push({ kind: "closeWindow", address: windows[i].address })
    fx.push({ kind: "progress", count: windows.length }, { kind: "armTimeout" })
    return { state: { phase: "closing", action: action, asked: windows.map(function (w) { return w.address }),
                      remaining: windows.slice() }, effects: fx }
}
function _endStep(s, e) {
    var k = e.kind, p = s.phase, same = { state: copyEnd(s), effects: [] }
    if (k === "start") {
        if (p !== "idle") return same
        if (e.surfacesOpen)
            return { state: { phase: "surfaces", action: e.action, asked: [], remaining: e.windows.slice() },
                     effects: [{ kind: "closeSurfaces" }, { kind: "armTimeout" }] }
        return _closeAll(e.action, e.windows)
    }
    if (k === "surfacesClosed") return p === "surfaces" ? _closeAll(s.action, s.remaining) : same
    // a surface that never reports closed holds the end no longer than the close timeout
    if (k === "timeout" && p === "surfaces") return _closeAll(s.action, s.remaining)
    if (k === "windows") {
        var n = copyEnd(s)
        n.remaining = e.windows.slice()
        if (p === "surfaces") return { state: n, effects: [] }
        if (p !== "closing" && p !== "killing" && p !== "blocked") return same
        if (n.remaining.length === 0) {
            n.phase = "releasing"
            var fx = p === "blocked" ? [] : [{ kind: "disarm" }]
            return { state: n, effects: fx.concat([{ kind: "dismiss" }, { kind: "release" }]) }
        }
        // the card again only when the set of windows changed (a title change keeps it as it is)
        if (p === "blocked")
            return { state: n, effects: sameAddresses(s.remaining, n.remaining) ? [] : [{ kind: "card", remaining: n.remaining }] }
        return { state: n, effects: [{ kind: "progress", count: n.remaining.length }] }
    }
    if (k === "timeout") {
        if (p !== "closing" && p !== "killing") return same
        var b = copyEnd(s)
        if (b.remaining.length === 0) { b.phase = "releasing"; return { state: b, effects: [{ kind: "dismiss" }, { kind: "release" }] } }
        b.phase = "blocked"
        return { state: b, effects: [{ kind: "card", remaining: b.remaining }] }
    }
    if (k === "show") {
        if (p !== "blocked") return same
        return { state: endIdle(), effects: [{ kind: "dismiss" }, { kind: "focus", address: s.remaining[0].address }] }
    }
    if (k === "closeAnyway") {
        if (p !== "blocked") return same
        var kill = copyEnd(s), kfx = []
        kill.phase = "killing"
        for (var i = 0; i < s.remaining.length; i++) kfx.push({ kind: "killWindow", address: s.remaining[i].address })
        kfx.push({ kind: "progress", count: s.remaining.length }, { kind: "armTimeout" })
        return { state: kill, effects: kfx }
    }
    if (k === "cancel") {
        if (p === "idle" || p === "releasing" || p === "acting") return same
        return { state: endIdle(), effects: [{ kind: "disarm" }, { kind: "dismiss" }] }
    }
    if (k === "released") {
        if (p !== "releasing") return same
        var a = copyEnd(s)
        a.phase = "acting"
        return { state: a, effects: [{ kind: "act", action: s.action }] }
    }
    if (k === "acted") {
        if (p !== "acting" || e.ok) return same
        return { state: endIdle(), effects: [{ kind: "failed", action: s.action }] }
    }
    return same
}
// The two window lists hold the same addresses (in any order).
function sameAddresses(a, b) {
    if (a.length !== b.length) return false
    var set = {}
    for (var i = 0; i < a.length; i++) set[a[i].address] = true
    for (var j = 0; j < b.length; j++) if (!set[b[j].address]) return false
    return true
}
// "Closing 7 windows…" ("Closing 1 window…").
function closingText(count) {
    invariant(isInt(count) && count >= 1, "closing " + count + " windows")
    return "Closing " + count + (count === 1 ? " window…" : " windows…")
}
// "Zen and 1 other window are still open" ("Zen is still open"; "Zen and 2 other windows are still
// open"), from the remaining windows' names.
function stillOpenText(remaining) {
    checkWindows(remaining)
    invariant(remaining.length > 0, "nothing is still open")
    var first = remaining[0].name || remaining[0].title || remaining[0]["class"], others = remaining.length - 1
    if (others === 0) return first + " is still open"
    return first + " and " + others + (others === 1 ? " other window are" : " other windows are") + " still open"
}

function copy(o) { var c = {}; for (var k in o) c[k] = o[k]; return c }
function copyEnd(s) {
    return { phase: s.phase, action: s.action, asked: s.asked.slice(), remaining: s.remaining.slice() }
}

// ── Checks ──
// Every public function checks its arguments, the steps also their results: a broken state is a
// bug, so it throws ("session invariant: …"); Session.qml logs it and fails closed.

function invariant(cond, message) { if (!cond) throw new Error("session invariant: " + message) }
function isBool(b) { return typeof b === "boolean" }
function isInt(n) { return typeof n === "number" && isFinite(n) && Math.floor(n) === n }
function isUnit(x) { return typeof x === "number" && isFinite(x) && x >= 0 && x <= 1 }

function checkPhase(phase) { invariant(LOCK_PHASES.indexOf(phase) >= 0, "unknown lock phase " + phase) }

// A lock state (see the header): the flags belong to their phases.
function checkLockState(s) {
    invariant(s && typeof s === "object", "no lock state")
    checkPhase(s.phase)
    invariant(isBool(s.instant) && isBool(s.contentGone) && isBool(s.veilReady) && isBool(s.veilFade),
              "lock state flags are not booleans")
    invariant(s.phase === "unlocking" || (!s.contentGone && !s.veilReady), s.phase + " with unlock reports")
    invariant(s.phase === "veil" || s.veilFade, s.phase + " without the veil's fade")
    invariant(isInt(s.fallbackTries) && s.fallbackTries >= 0 && s.fallbackTries <= FALLBACK_TRIES,
              "fallbackTries " + s.fallbackTries)
    invariant((s.phase === "fallback") === (s.fallbackTries > 0), s.phase + " with " + s.fallbackTries + " hyprlock starts")
    invariant(s.phase !== "unlocked" || !s.instant, "unlocked but instant")
    invariant(s.phase !== "capturing" || !s.instant, "capturing but instant")
    return s
}

function checkLockEvent(e) {
    invariant(e && typeof e === "object" && LOCK_EVENTS.indexOf(e.kind) >= 0, "unknown lock event " + (e && e.kind))
    if (e.kind === "request") invariant(e.instant === undefined || isBool(e.instant), "request with instant " + e.instant)
    if (e.kind === "fallbackExit") {
        invariant(isInt(e.code), "fallbackExit without a code")
        invariant(e.held === undefined || isBool(e.held), "fallbackExit with held " + e.held)
    }
}

// A step's effects: known kinds of `kinds` with their fields.
function checkEffects(effects, kinds) {
    invariant(Array.isArray(effects), "effects is not a list")
    for (var i = 0; i < effects.length; i++) {
        var f = effects[i]
        invariant(f && kinds.indexOf(f.kind) >= 0, "unknown effect " + (f && f.kind))
        if (f.kind === "marker") invariant(isBool(f.on), "marker without on")
        if (f.kind === "fallback") invariant(f.delayed === undefined || isBool(f.delayed), "fallback with delayed " + f.delayed)
        if (f.kind === "closeWindow" || f.kind === "killWindow" || f.kind === "focus")
            invariant(typeof f.address === "string" && f.address !== "", f.kind + " without an address")
        if (f.kind === "progress") invariant(isInt(f.count) && f.count >= 1, "progress for " + f.count)
        if (f.kind === "card") { checkWindows(f.remaining); invariant(f.remaining.length > 0, "card for nothing") }
        if (f.kind === "act" || f.kind === "failed") invariant(END_ACTIONS.indexOf(f.action) >= 0, f.kind + " " + f.action)
    }
}

// One attempt's PAM lines.
function checkLines(lines) {
    invariant(Array.isArray(lines), "PAM lines is not a list")
    for (var i = 0; i < lines.length; i++)
        invariant(lines[i] && typeof lines[i].text === "string" && isBool(lines[i].error), "PAM line " + i + " malformed")
}

// Idle timers: every key a number ≥ 0 (settings: all four present; a test override: any subset,
// each > 0).
function checkTimers(t, partial) {
    invariant(t && typeof t === "object", "no timers")
    for (var i = 0; i < TIMER_KEYS.length; i++) {
        var k = TIMER_KEYS[i], v = t[k]
        if (partial && v === undefined) continue
        invariant(typeof v === "number" && isFinite(v) && (partial ? v > 0 : v >= 0), "timer " + k + " is " + v)
    }
}

// A tile and a tile list: known, unique actions and keys; a risk tile has its countdown words.
function checkTile(t) {
    invariant(t && SHEET_ACTIONS.indexOf(t.action) >= 0, "unknown tile " + (t && t.action))
    invariant(typeof t.label === "string" && t.label !== "" && typeof t.glyph === "string" && t.glyph !== ""
              && /^[A-Z]$/.test(t.key) && isBool(t.risk), "tile " + t.action + " malformed")
    invariant(typeof t.counting === "string" && typeof t.verb === "string"
              && t.risk === (t.counting !== "") && t.risk === (t.verb !== ""),
              "tile " + t.action + ": countdown words without a countdown, or the other way round")
}
function checkTiles(list) {
    invariant(Array.isArray(list) && list.length > 0, "no tiles")
    var actions = {}, keys = {}
    for (var i = 0; i < list.length; i++) {
        checkTile(list[i])
        invariant(!actions[list[i].action] && !keys[list[i].key], "tile " + list[i].action + " twice")
        actions[list[i].action] = true
        keys[list[i].key] = true
    }
}
// A sheet state: the selection inside the tiles; armed is "" or a risk tile's action, and the
// selection is on the armed tile (Enter acts on it, the focus ring shows it).
function checkSheetState(s, list) {
    invariant(s && isInt(s.selected) && s.selected >= 0 && s.selected < list.length, "selection outside the tiles")
    invariant(typeof s.armed === "string", "armed is not a string")
    if (s.armed !== "") {
        var t = list[s.selected]
        invariant(t.action === s.armed && t.risk, "armed " + s.armed + " is not the selected risk tile")
    }
}
function checkSheetInput(input, list) {
    invariant(input && (input.kind === "key" || input.kind === "click" || input.kind === "elapsed"),
              "unknown sheet input " + (input && input.kind))
    if (input.kind === "key") invariant(typeof input.key === "string" && input.key !== "", "key without a name")
    if (input.kind === "click") invariant(isInt(input.index) && input.index >= 0 && input.index < list.length,
                                          "click outside the tiles")
}

// End windows: a non-empty, unique address each, the other fields strings.
function checkWindows(list) {
    invariant(Array.isArray(list), "windows is not a list")
    var seen = {}
    for (var i = 0; i < list.length; i++) {
        var w = list[i]
        invariant(w && typeof w.address === "string" && w.address !== "" && typeof w["class"] === "string"
                  && typeof w.title === "string" && typeof w.name === "string", "window " + i + " malformed")
        invariant(!seen[w.address], "window " + w.address + " twice")
        seen[w.address] = true
    }
}
// An end state: idle holds nothing; every other phase an action; blocked has windows left;
// releasing and acting none.
function checkEndState(s) {
    invariant(s && END_PHASES.indexOf(s.phase) >= 0, "unknown end phase " + (s && s.phase))
    invariant(Array.isArray(s.asked) && s.asked.every(function (a, i) {
        return typeof a === "string" && a !== "" && s.asked.indexOf(a) === i }), "asked is not a list of unique addresses")
    checkWindows(s.remaining)
    if (s.phase === "surfaces") invariant(s.asked.length === 0, "windows asked before the surfaces closed")
    if (s.phase === "idle")
        invariant(s.action === "" && s.asked.length === 0 && s.remaining.length === 0, "idle end with an action or windows")
    else
        invariant(END_ACTIONS.indexOf(s.action) >= 0, s.phase + " with action " + s.action)
    if (s.phase === "blocked") invariant(s.remaining.length > 0, "blocked with nothing open")
    if (s.phase === "releasing" || s.phase === "acting") invariant(s.remaining.length === 0, s.phase + " with windows open")
}
function checkEndEvent(e) {
    invariant(e && END_EVENTS.indexOf(e.kind) >= 0, "unknown end event " + (e && e.kind))
    if (e.kind === "start") {
        invariant(END_ACTIONS.indexOf(e.action) >= 0, "start of " + e.action)
        invariant(isBool(e.surfacesOpen), "start without surfacesOpen")
        checkWindows(e.windows)
    }
    if (e.kind === "windows") checkWindows(e.windows)
    if (e.kind === "released" || e.kind === "acted") invariant(isBool(e.ok), e.kind + " without ok")
}
