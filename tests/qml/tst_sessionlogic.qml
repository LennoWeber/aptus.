// The session's logic (services/js/session.js, surfaces/session.md): the lock's phases, PAM lines,
// the idle timers, logind lines, the session sheet and the graceful end.
import QtQuick
import QtTest
import "../../shell/services/js/session.js" as S

TestCase {
    name: "sessionlogic"

    // A lock state in `phase` with the defaults of the header (fallback: one hyprlock start).
    function lock(phase, extra) {
        return Object.assign({ phase: phase, instant: false, contentGone: false, veilReady: false, veilFade: true,
                               fallbackTries: phase === "fallback" ? 1 : 0 }, extra || {})
    }
    function tile(action, key, risk) {
        return { action: action, label: action, glyph: "lock", key: key, risk: risk,
                 counting: risk ? "Restarting in" : "", verb: risk ? "restart" : "" }
    }
    readonly property var tileList: [tile("lock", "L", false), tile("logout", "O", true), tile("reboot", "R", true),
                                     tile("poweroff", "S", true)]
    function win(a, name) { return { address: a, "class": "kitty", title: "t" + a, name: name || "Kitty" } }
    function end(phase, extra) {
        return Object.assign({ phase: phase, action: phase === "idle" ? "" : "logout", asked: [], remaining: [] },
                             extra || {})
    }
    readonly property var timers: ({ dim: 270, lock: 300, screenOff: 600, lockedScreenOff: 60 })

    // The call is refused by an invariant ("session invariant: …").
    function refuses(f) {
        try { f() } catch (e) { return String(e.message).indexOf("session invariant:") === 0 }
        return false
    }
    // No invariant refuses the call (it may still throw for another reason, e.g. a stub).
    function accepts(f) {
        try { f() } catch (e) { return String(e.message).indexOf("session invariant:") !== 0 }
        return true
    }

    function test_invariants_accept_good_input() {
        verify(accepts(() => S.lockStep(lock("unlocked"), { kind: "request" })))
        verify(accepts(() => S.lockStep(lock("unlocking", { contentGone: true }), { kind: "veilReady" })))
        verify(accepts(() => S.lockStep(lock("veil", { veilFade: false }), { kind: "veilDone" })))
        verify(accepts(() => S.lockStep(lock("fallback", { fallbackTries: 3 }), { kind: "fallbackExit", code: 1 })))
        verify(accepts(() => S.isLocked("veil")))
        verify(accepts(() => S.pamLine("Passwort: ", false, true, false)))
        verify(accepts(() => S.pamSummary([{ text: "a", error: false }])))
        verify(accepts(() => S.resultLine("maxTries")))
        verify(accepts(() => S.idleTimers(timers, { lock: 5 }, false, false)))
        verify(accepts(() => S.idleTimers(timers, null, true, true)))
        verify(accepts(() => S.dimTarget(0.8, 0.3, 0.01)))
        verify(accepts(() => S.logindEvent("")))
        verify(accepts(() => S.tiles(true)))
        verify(accepts(() => S.sheetStep({ selected: 1, armed: "reboot" }, tileList, { kind: "key", key: "r" })))
        verify(accepts(() => S.sheetStep({ selected: 0, armed: "" }, tileList, { kind: "click", index: 3 })))
        verify(accepts(() => S.countdownText(tileList[2], 0)))
        verify(accepts(() => S.sheetLine("Up 3 min", 0)))
        verify(accepts(() => S.endStep(end("idle"), { kind: "start", action: "reboot", windows: [win("0x1")],
                                                      surfacesOpen: false })))
        verify(accepts(() => S.endStep(end("blocked", { asked: ["0x1"], remaining: [win("0x1")] }), { kind: "cancel" })))
        verify(accepts(() => S.endStep(end("releasing"), { kind: "released", ok: false })))
        verify(accepts(() => S.stillOpenText([win("0x1", "Zen")])))
    }

    function test_invariants_reject_broken_state() {
        // lock states
        verify(refuses(() => S.lockStep(lock("asleep"), { kind: "request" })))
        verify(refuses(() => S.lockStep(lock("locked", { instant: "yes" }), { kind: "request" })))
        verify(refuses(() => S.lockStep(lock("locked", { contentGone: true }), { kind: "authOk" })))
        verify(refuses(() => S.lockStep(lock("unlocked", { veilFade: false }), { kind: "request" })))
        verify(refuses(() => S.lockStep(lock("locked", { fallbackTries: 1 }), { kind: "authOk" })))
        verify(refuses(() => S.lockStep(lock("fallback", { fallbackTries: 0 }), { kind: "fallbackExit", code: 0 })))
        verify(refuses(() => S.lockStep(lock("fallback", { fallbackTries: 4 }), { kind: "fallbackExit", code: 0 })))
        verify(refuses(() => S.lockStep(lock("unlocked", { instant: true }), { kind: "request" })))
        // lock events
        verify(refuses(() => S.lockStep(lock("locked"), { kind: "unlock" })))
        verify(refuses(() => S.lockStep(lock("unlocked"), { kind: "request", instant: 1 })))
        verify(refuses(() => S.lockStep(lock("fallback"), { kind: "fallbackExit" })))
        verify(refuses(() => S.isLocked("open")))
        verify(refuses(() => S.holdsLock(undefined)))
        // PAM
        verify(refuses(() => S.pamLine(null, false, false, false)))
        verify(refuses(() => S.pamLine("x", 0, false, false)))
        verify(refuses(() => S.pamSummary([{ text: "x" }])))
        verify(refuses(() => S.resultLine("wrong")))
        // idle
        verify(refuses(() => S.idleTimers({ dim: 270, lock: 300, screenOff: 600 }, null, false, false)))
        verify(refuses(() => S.idleTimers(timers, { lock: 0 }, false, false)))
        verify(refuses(() => S.idleTimers(timers, null, "no", false)))
        verify(refuses(() => S.dimTarget(1.5, 0.3, 0.01)))
        verify(refuses(() => S.dimTarget(0.5, 0, 0.01)))
        // logind
        verify(refuses(() => S.logindEvent(undefined)))
        verify(refuses(() => S.lidFromGet(null)))
        // sheet
        verify(refuses(() => S.tiles("yes")))
        verify(refuses(() => S.sheetStep({ selected: 4, armed: "" }, tileList, { kind: "elapsed" })))
        verify(refuses(() => S.sheetStep({ selected: 0, armed: "lock" }, tileList, { kind: "elapsed" })))
        verify(refuses(() => S.sheetStep({ selected: 0, armed: "suspend" }, tileList, { kind: "elapsed" })))
        verify(refuses(() => S.sheetStep({ selected: 0, armed: "" }, tileList, { kind: "click", index: 4 })))
        verify(refuses(() => S.sheetStep({ selected: 0, armed: "" }, tileList, { kind: "key", key: "" })))
        verify(refuses(() => S.sheetStep({ selected: 0, armed: "" }, tileList, { kind: "hover" })))
        verify(refuses(() => S.sheetStep({ selected: 0, armed: "" }, [tile("lock", "L", false), tile("lock", "K", false)],
                                         { kind: "elapsed" })))
        verify(refuses(() => S.sheetStep({ selected: 0, armed: "" }, [tile("lock", "l", false)], { kind: "elapsed" })))
        verify(refuses(() => S.sheetStep({ selected: 0, armed: "" }, [], { kind: "elapsed" })))
        verify(refuses(() => S.countdownText(tileList[0], 3)))
        verify(refuses(() => S.countdownText(tileList[1], NaN)))
        verify(refuses(() => S.countdownLine(Object.assign({}, tileList[1], { verb: "" }))))
        verify(refuses(() => S.uptimeText(-1)))
        verify(refuses(() => S.sheetLine("Up", 1.5)))
        // end states
        verify(refuses(() => S.endStep(end("leaving"), { kind: "cancel" })))
        verify(refuses(() => S.endStep(end("idle", { action: "logout" }), { kind: "cancel" })))
        verify(refuses(() => S.endStep(end("closing", { action: "suspend" }), { kind: "cancel" })))
        verify(refuses(() => S.endStep(end("blocked"), { kind: "cancel" })))
        verify(refuses(() => S.endStep(end("acting", { remaining: [win("0x1")] }), { kind: "acted", ok: true })))
        verify(refuses(() => S.endStep(end("closing", { remaining: [win("0x1"), win("0x1")] }), { kind: "timeout" })))
        verify(refuses(() => S.endStep(end("closing", { asked: [""] }), { kind: "timeout" })))
        verify(refuses(() => S.endStep(end("closing", { remaining: [{ address: "0x1" }] }), { kind: "timeout" })))
        // end events
        verify(refuses(() => S.endStep(end("idle"), { kind: "quit" })))
        verify(refuses(() => S.endStep(end("idle"), { kind: "start", action: "suspend", windows: [], surfacesOpen: false })))
        verify(refuses(() => S.endStep(end("idle"), { kind: "start", action: "logout", windows: [] })))
        verify(refuses(() => S.endStep(end("closing"), { kind: "windows" })))
        verify(refuses(() => S.endStep(end("releasing"), { kind: "released" })))
        verify(refuses(() => S.closingText(0)))
        verify(refuses(() => S.stillOpenText([])))
    }
}
