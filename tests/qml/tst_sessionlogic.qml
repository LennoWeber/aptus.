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
    // The call goes through without any throw (phase-6 review: also no TypeError inside a check).
    function accepts(f) {
        try { f() } catch (e) { return false }
        return true
    }

    // Feed lock events in turn: the last state and every effect's kind (marker as "marker+"/"marker-").
    function lockRun(state, events) {
        let fx = [];
        for (const e of events) {
            const r = S.lockStep(state, typeof e === "string" ? { kind: e } : e);
            state = r.state;
            fx = fx.concat(r.effects.map(f => f.kind === "marker" ? (f.on ? "marker+" : "marker-") : f.kind));
        }
        return { state: state, fx: fx };
    }
    function endRun(state, events) {
        let fx = [];
        for (const e of events) {
            const r = S.endStep(state, e);
            state = r.state;
            fx = fx.concat(r.effects);
        }
        return { state: state, fx: fx };
    }
    function kinds(fx) { return fx.map(f => f.kind) }

    function test_lock_full_cycle() {
        const r = lockRun(S.lockIdle(), ["request", "captured", "secure", "authOk", "contentGone", "veilReady", "veilDone"]);
        compare(r.state.phase, "unlocked");
        compare(r.fx, ["stopRecording", "marker+", "armCapture", "armSecure", "startAuth", "stopAuth", "armHandover", "marker-"]);
        compare(JSON.stringify(r.state), JSON.stringify(S.lockIdle()));
    }
    function test_lock_phases_on_the_way() {
        let s = S.lockIdle();
        const seen = [];
        for (const e of ["request", "captureTimeout", "secure", "authOk", "veilReady", "contentGone"]) {
            s = S.lockStep(s, { kind: e }).state;
            seen.push(s.phase);
        }
        compare(seen, ["capturing", "locking", "locked", "unlocking", "unlocking", "veil"]);
        verify(s.veilFade);
    }
    function test_lock_instant_skips_the_capture() {
        const r = lockRun(S.lockIdle(), [{ kind: "request", instant: true }]);
        compare(r.state.phase, "locking");
        verify(r.state.instant);
        compare(r.fx, ["stopRecording", "marker+", "armSecure"]);
    }
    function test_lock_requests_while_locked_change_nothing() {
        for (const p of ["capturing", "locking", "locked", "unlocking", "fallback"]) {
            const r = S.lockStep(lock(p), { kind: "request" });
            compare(r.state.phase, p, p);
            compare(r.effects.length, 0, p);
        }
        // in the veil a request starts a new lock
        const v = S.lockStep(lock("veil"), { kind: "request" });
        compare(v.state.phase, "capturing");
    }
    function test_lock_late_or_foreign_events_are_ignored() {
        compare(S.lockStep(lock("unlocking"), { kind: "authOk" }).state.phase, "unlocking");
        compare(S.lockStep(lock("veil"), { kind: "authOk" }).state.phase, "veil");
        compare(S.lockStep(lock("unlocked"), { kind: "secure" }).state.phase, "unlocked");
        compare(S.lockStep(lock("locked"), { kind: "captured" }).state.phase, "locked");
        compare(S.lockStep(lock("locked"), { kind: "veilDone" }).state.phase, "locked");
        compare(S.lockStep(lock("veil"), { kind: "refused" }).effects.length, 0);
        compare(S.lockStep(lock("unlocked"), { kind: "fallbackExit", code: 0 }).state.phase, "unlocked");
        compare(S.lockStep(lock("locked"), { kind: "handoverTimeout" }).state.phase, "locked");
    }
    function test_lock_never_unlocks_on_failure() {
        // refused while locking or locked: hyprlock takes over
        let r = lockRun(lock("locking"), ["refused"]);
        compare(r.state.phase, "fallback");
        compare(r.fx, ["fallback"]);
        r = lockRun(lock("locked"), ["refused"]);
        compare(r.state.phase, "fallback");
        compare(r.fx, ["stopAuth", "fallback"]);
        // no `secure` in time
        r = lockRun(lock("locking"), ["secureTimeout"]);
        compare(r.state.phase, "fallback");
        // hyprlock crashes: restarted at once up to three times, then after a pause, never given up
        r = lockRun(lock("fallback"), [{ kind: "fallbackExit", code: 1 }, { kind: "fallbackExit", code: -1 },
                                       { kind: "fallbackExit", code: 2 }]);
        compare(r.state.phase, "fallback");
        compare(r.state.fallbackTries, 3);
        compare(r.fx, ["fallback", "fallback", "fallback"]);
        const late = S.lockStep(r.state, { kind: "fallbackExit", code: 127 });
        compare(late.state.phase, "fallback");
        compare(late.effects, [{ kind: "fallback", delayed: true }]);
        // only an exit 0 unlocks (and removes the marker)
        r = lockRun(r.state, [{ kind: "fallbackExit", code: 0 }]);
        compare(r.state.phase, "unlocked");
        compare(r.fx, ["marker-"]);
        for (const p of ["unlocked", "capturing", "locking", "locked", "unlocking", "veil", "fallback"])
            compare(S.isLocked(p), p !== "unlocked" && p !== "veil", p);
        verify(S.holdsLock("fallback"));
        verify(!S.holdsLock("capturing"));
        verify(!S.holdsLock("veil"));
    }
    function test_lock_fallback_with_our_lock_held() {
        // review (phase 7): the secure timeout leaves our request in place; hyprlock is refused
        // and exits 0 or not: it unlocks nothing, our pill authenticates
        for (const code of [0, 1, 127]) {
            const r = lockRun(lock("locking"), ["secureTimeout", { kind: "fallbackExit", code: code, held: true }]);
            compare(r.state.phase, "locked", "exit " + code);
            compare(r.state.fallbackTries, 0);
            compare(r.fx, ["fallback", "startAuth"], "exit " + code);
        }
        // our lock is confirmed after the timeout: locked, PAM starts
        const late = lockRun(lock("locking"), ["secureTimeout", "secure"]);
        compare(late.state.phase, "locked");
        compare(late.fx, ["fallback", "startAuth"]);
        // a later hyprlock exit in "locked" changes nothing
        compare(S.lockStep(late.state, { kind: "fallbackExit", code: 0 }).state.phase, "locked");
        // without our lock an exit 0 unlocks; `held` must be a boolean
        compare(S.lockStep(lock("fallback"), { kind: "fallbackExit", code: 0, held: false }).state.phase, "unlocked");
        verify(refuses(() => S.lockStep(lock("fallback"), { kind: "fallbackExit", code: 0, held: 1 })));
    }
    function test_lock_handover() {
        // the veil is late: dropped without a fade after the handover timer
        let r = lockRun(lock("unlocking"), ["contentGone", "handoverTimeout"]);
        compare(r.state.phase, "veil");
        verify(!r.state.veilFade);
        compare(r.fx, ["armHandover", "marker-"]);
        // the timer after the veil came changes nothing
        r = lockRun(lock("unlocking"), ["contentGone", "veilReady", "handoverTimeout"]);
        compare(r.state.phase, "veil");
        verify(r.state.veilFade);
        // the compositor drops the lock while unlocking: straight to the veil
        r = lockRun(lock("unlocking", { veilReady: true }), ["refused"]);
        compare(r.state.phase, "veil");
        verify(r.state.veilFade);
    }

    function test_pam_lines() {
        compare(S.pamLine("Passwort: ", false, true, false).text, "");
        compare(JSON.stringify(S.pamLine(" Place your finger \n", false, false, false)), JSON.stringify({ text: "Place your finger", error: false }));
        verify(S.pamLine("Kaputt", true, false, false).error);
        const lockout = [{ text: "The account is locked due to 3 failed logins.", error: true },
                         { text: "(1 minute left to unlock)", error: false }];
        compare(S.pamSummary(lockout).text, "Account locked for 1 min");
        verify(S.pamSummary(lockout).error);
        compare(S.pamSummary([{ text: "(10 minutes left to unlock)", error: false }]).text, "Account locked for 10 min");
        compare(S.pamSummary([{ text: "", error: false }]).text, "");
        compare(S.pamSummary([{ text: "a", error: false }, { text: "b", error: false }]).text, "a b");
        compare(S.resultLine("failed").text, "Wrong password");
        compare(S.resultLine("maxTries").text, "Wrong password");
        compare(S.resultLine("error").text, "Authentication failed");
        compare(S.resultLine("success").text, "");
    }

    function test_idle_timers() {
        compare(JSON.stringify(S.idleTimers(timers, null, false, false)),
                JSON.stringify({ dim: 270, lock: 300, screenOff: 600, lockedScreenOff: 0 }));
        compare(JSON.stringify(S.idleTimers(timers, null, true, false)),
                JSON.stringify({ dim: 0, lock: 0, screenOff: 0, lockedScreenOff: 60 }));
        compare(JSON.stringify(S.idleTimers(timers, null, false, true)),
                JSON.stringify({ dim: 0, lock: 0, screenOff: 0, lockedScreenOff: 0 }));
        compare(JSON.stringify(S.idleTimers(timers, null, true, true)),
                JSON.stringify({ dim: 0, lock: 0, screenOff: 0, lockedScreenOff: 0 }));
        // a dim at or after the lock never dims; with no lock it does
        compare(S.idleTimers({ dim: 300, lock: 300, screenOff: 600, lockedScreenOff: 60 }, null, false, false).dim, 0);
        compare(S.idleTimers({ dim: 270, lock: 0, screenOff: 0, lockedScreenOff: 60 }, null, false, false).dim, 270);
        // the test override replaces the keys it names
        const t = S.idleTimers(timers, { dim: 1, lock: 2.5 }, false, false);
        compare(t.dim, 1);
        compare(t.lock, 2.5);
        compare(t.screenOff, 600);
        compare(S.dimTarget(0.8, 0.3, 0.01), 0.24);
        compare(S.dimTarget(0.02, 0.3, 0.01), 0.01);
        compare(S.dimTarget(0.005, 0.3, 0.01), 0.005);
    }

    function test_logind_lines() {
        compare(JSON.stringify(S.logindEvent("/org/freedesktop/login1: org.freedesktop.login1.Manager.PrepareForSleep (true,)")),
                JSON.stringify({ kind: "sleep", start: true }));
        compare(S.logindEvent("/org/freedesktop/login1: org.freedesktop.login1.Manager.PrepareForSleep (false,)").start, false);
        const lid = "/org/freedesktop/login1: org.freedesktop.DBus.Properties.PropertiesChanged ('org.freedesktop.login1.Manager', "
                  + "{'LidClosed': <true>}, @as [])";
        compare(JSON.stringify(S.logindEvent(lid)), JSON.stringify({ kind: "lid", closed: true }));
        compare(S.logindEvent("/org/freedesktop/login1: org.freedesktop.DBus.Properties.PropertiesChanged ('org.freedesktop.login1.Manager', {'IdleHint': <true>}, @as [])"), null);
        compare(S.logindEvent("Monitoring signals from all objects owned by org.freedesktop.login1"), null);
        compare(S.lidFromGet("(<true>,)\n"), true);
        compare(S.lidFromGet("(<false>,)"), false);
        compare(S.lidFromGet("Error: GDBus.Error"), null);
    }

    function test_sheet_tiles() {
        compare(S.tiles(false).map(t => t.action), ["lock", "logout", "reboot", "poweroff"]);
        compare(S.tiles(true).map(t => t.key), ["L", "O", "R", "S", "U"]);
        compare(S.tiles(false).filter(t => t.risk).map(t => t.action), ["logout", "reboot", "poweroff"]);
    }
    function test_sheet_keys() {
        const list = S.tiles(true);
        const key = k => ({ kind: "key", key: k });
        // a safe tile acts at once
        compare(S.sheetStep(S.sheetIdle(), list, key("l")).act, "lock");
        compare(S.sheetStep(S.sheetIdle(), list, key("U")).act, "suspend");
        // a risk tile arms; the same key or Enter acts now; another key or Esc cancels
        let r = S.sheetStep(S.sheetIdle(), list, key("r"));
        compare(r.act, "");
        compare(r.state.armed, "reboot");
        compare(r.state.selected, 2);
        compare(S.sheetStep(r.state, list, key("R")).act, "reboot");
        compare(S.sheetStep(r.state, list, key("Return")).act, "reboot");
        compare(S.sheetStep(r.state, list, { kind: "elapsed" }).act, "reboot");
        let c = S.sheetStep(r.state, list, key("Escape"));
        compare(c.act, "");
        compare(c.state.armed, "");
        c = S.sheetStep(r.state, list, key("S"));
        compare(c.act, "");
        compare(c.state.armed, "");
        compare(S.sheetStep(r.state, list, key("Left")).state.armed, "");
        // Esc with nothing armed closes; arrows move and Enter activates the selection
        compare(S.sheetStep(S.sheetIdle(), list, key("Escape")).act, "close");
        let m = S.sheetStep(S.sheetIdle(), list, key("Right"));
        m = S.sheetStep(m.state, list, key("Right"));
        m = S.sheetStep(m.state, list, key("Right"));
        compare(m.state.selected, 3);
        compare(S.sheetStep(m.state, list, key("Enter")).state.armed, "poweroff");
        m = S.sheetStep({ selected: 4, armed: "" }, list, key("Right"));
        compare(m.state.selected, 4);
        compare(S.sheetStep(S.sheetIdle(), list, key("Left")).state.selected, 0);
        // unknown keys and a late elapse change nothing
        compare(S.sheetStep(S.sheetIdle(), list, key("x")).act, "");
        compare(S.sheetStep(S.sheetIdle(), list, { kind: "elapsed" }).act, "");
    }
    function test_sheet_clicks() {
        const list = S.tiles(false);
        compare(S.sheetStep(S.sheetIdle(), list, { kind: "click", index: 0 }).act, "lock");
        const r = S.sheetStep(S.sheetIdle(), list, { kind: "click", index: 1 });
        compare(r.state.armed, "logout");
        compare(S.sheetStep(r.state, list, { kind: "click", index: 1 }).act, "logout");
        const other = S.sheetStep(r.state, list, { kind: "click", index: 3 });
        compare(other.act, "");
        compare(other.state.armed, "");
    }
    function test_sheet_texts() {
        const list = S.tiles(false);
        compare(S.countdownText(list[2], 2.2), "Restarting in 3…");
        compare(S.countdownText(list[1], 0), "Logging out in 1…");
        compare(S.countdownLine(list[3]), "Enter to shut down now · Esc to cancel");
        compare(S.uptimeText(59), "Up 0 min");
        compare(S.uptimeText(3 * 3600 + 12 * 60 + 5), "Up 3 h 12 min");
        compare(S.uptimeText(2 * 86400 + 5 * 3600), "Up 2 d 5 h");
        compare(S.sheetLine("Up 3 h 12 min", 7), "Up 3 h 12 min · 7 windows open");
        compare(S.sheetLine("Up 1 min", 1), "Up 1 min · 1 window open");
        compare(S.sheetLine("Up 1 min", 0), "Up 1 min");
    }

    function test_end_happy_path() {
        const w = [win("0x1", "Zen"), win("0x2", "Kitty")];
        let r = endRun(S.endIdle(), [{ kind: "start", action: "reboot", windows: w, surfacesOpen: true }]);
        compare(r.state.phase, "surfaces");
        compare(kinds(r.fx), ["closeSurfaces", "armTimeout"]);
        r = endRun(r.state, [{ kind: "surfacesClosed" }]);
        compare(r.state.phase, "closing");
        compare(kinds(r.fx), ["closeWindow", "closeWindow", "progress", "armTimeout"]);
        compare(r.fx[0].address, "0x1");
        compare(r.fx[2].count, 2);
        r = endRun(r.state, [{ kind: "windows", windows: [w[1]] }]);
        compare(r.fx[0].count, 1);
        r = endRun(r.state, [{ kind: "windows", windows: [] }]);
        compare(r.state.phase, "releasing");
        compare(kinds(r.fx), ["disarm", "dismiss", "release"]);
        r = endRun(r.state, [{ kind: "released", ok: true }]);
        compare(r.state.phase, "acting");
        compare(JSON.stringify(r.fx), JSON.stringify([{ kind: "act", action: "reboot" }]));
        // success stays acting (the session ends); cancel is too late now
        compare(endRun(r.state, [{ kind: "acted", ok: true }]).state.phase, "acting");
        compare(endRun(r.state, [{ kind: "cancel" }]).state.phase, "acting");
        // a failed action: idle again with a toast
        const f = endRun(r.state, [{ kind: "acted", ok: false }]);
        compare(f.state.phase, "idle");
        compare(JSON.stringify(f.fx), JSON.stringify([{ kind: "failed", action: "reboot" }]));
    }
    function test_end_without_windows_releases_at_once() {
        const r = endRun(S.endIdle(), [{ kind: "start", action: "logout", windows: [], surfacesOpen: false }]);
        compare(r.state.phase, "releasing");
        compare(kinds(r.fx), ["release"]);
        // a failed release still acts: the guard releases at exit anyway
        compare(endRun(r.state, [{ kind: "released", ok: false }]).state.phase, "acting");
    }
    function test_end_blocked_card() {
        const w = [win("0x1", "Zen"), win("0x2", "Kitty")];
        let r = endRun(S.endIdle(), [{ kind: "start", action: "logout", windows: w, surfacesOpen: false },
                                     { kind: "windows", windows: [w[0]] }, { kind: "timeout" }]);
        compare(r.state.phase, "blocked");
        compare(r.fx[r.fx.length - 1].kind, "card");
        compare(r.fx[r.fx.length - 1].remaining.length, 1);
        // a dialog opens meanwhile: it is listed, not asked
        const dialog = win("0x3", "Zen");
        const d = endRun(r.state, [{ kind: "windows", windows: [w[0], dialog] }]);
        compare(d.state.remaining.length, 2);
        compare(d.state.asked, ["0x1", "0x2"]);
        compare(kinds(d.fx), ["card"]);
        // the same windows again (a title changed): the card stays as it is (review, phase 7)
        const t = endRun(d.state, [{ kind: "windows", windows: [Object.assign({}, dialog, { title: "new" }), w[0]] }]);
        compare(t.fx.length, 0);
        // Show: idle, focus the first
        const s = endRun(r.state, [{ kind: "show" }]);
        compare(s.state.phase, "idle");
        compare(JSON.stringify(s.fx), JSON.stringify([{ kind: "dismiss" }, { kind: "focus", address: "0x1" }]));
        // Cancel
        const c = endRun(r.state, [{ kind: "cancel" }]);
        compare(c.state.phase, "idle");
        compare(kinds(c.fx), ["disarm", "dismiss"]);
        // Close anyway: kill, then release once they are gone
        let k = endRun(r.state, [{ kind: "closeAnyway" }]);
        compare(k.state.phase, "killing");
        compare(kinds(k.fx), ["killWindow", "progress", "armTimeout"]);
        const again = endRun(k.state, [{ kind: "timeout" }]);
        compare(again.state.phase, "blocked");
        k = endRun(k.state, [{ kind: "windows", windows: [] }]);
        compare(k.state.phase, "releasing");
        // the user closes the last one while the card shows
        const gone = endRun(r.state, [{ kind: "windows", windows: [] }]);
        compare(gone.state.phase, "releasing");
        compare(kinds(gone.fx), ["dismiss", "release"]);
    }
    function test_end_ignores_out_of_phase_events() {
        compare(endRun(S.endIdle(), [{ kind: "timeout" }, { kind: "show" }, { kind: "closeAnyway" }, { kind: "cancel" },
                                     { kind: "released", ok: true }, { kind: "surfacesClosed" }]).state.phase, "idle");
        const busy = endRun(S.endIdle(), [{ kind: "start", action: "logout", windows: [win("0x1")], surfacesOpen: false }]).state;
        const r = endRun(busy, [{ kind: "start", action: "reboot", windows: [], surfacesOpen: false }]);
        compare(r.state.action, "logout");
        compare(r.fx.length, 0);
        // windows while the surfaces close only update the list
        const sf = endRun(S.endIdle(), [{ kind: "start", action: "poweroff", windows: [win("0x1")], surfacesOpen: true },
                                        { kind: "windows", windows: [] }, { kind: "surfacesClosed" }]);
        compare(sf.state.phase, "releasing");
        // a surface that never reports closed: the close timeout asks the windows anyway
        const stuck = endRun(S.endIdle(), [{ kind: "start", action: "logout", windows: [win("0x1")], surfacesOpen: true },
                                           { kind: "timeout" }]);
        compare(stuck.state.phase, "closing");
        compare(kinds(stuck.fx), ["closeSurfaces", "armTimeout", "closeWindow", "progress", "armTimeout"]);
    }
    function test_end_texts() {
        compare(S.closingText(1), "Closing 1 window…");
        compare(S.closingText(7), "Closing 7 windows…");
        compare(S.stillOpenText([win("0x1", "Zen")]), "Zen is still open");
        compare(S.stillOpenText([win("0x1", "Zen"), win("0x2")]), "Zen and 1 other window are still open");
        compare(S.stillOpenText([win("0x1", "Zen"), win("0x2"), win("0x3")]), "Zen and 2 other windows are still open");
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
        verify(accepts(() => S.sheetStep({ selected: 2, armed: "reboot" }, tileList, { kind: "key", key: "r" })))
        verify(accepts(() => S.idleTimers(timers, undefined, false, false)))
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
        // phase-6 review: effects, the resting flags, tiles' words, the armed selection
        verify(refuses(() => S.checkEffects([{ kind: "closeWindow", address: "0x1" }], S.LOCK_EFFECTS)))
        verify(refuses(() => S.checkEffects([{ kind: "marker" }], S.LOCK_EFFECTS)))
        verify(refuses(() => S.checkEffects([{ kind: "progress", count: 0 }], S.END_EFFECTS)))
        verify(refuses(() => S.checkEffects([{ kind: "card", remaining: [] }], S.END_EFFECTS)))
        verify(refuses(() => S.checkEffects([{ kind: "act", action: "suspend" }], S.END_EFFECTS)))
        verify(refuses(() => S.checkEffects([{ kind: "focus" }], S.END_EFFECTS)))
        verify(refuses(() => S.lockStep(lock("locked", { veilReady: true }), { kind: "authOk" })))
        verify(refuses(() => S.lockStep(lock("capturing", { instant: true }), { kind: "captured" })))
        verify(refuses(() => S.endStep(end("releasing", { remaining: [win("0x1")] }), { kind: "released", ok: true })))
        verify(refuses(() => S.endStep(end("surfaces", { asked: ["0x1"] }), { kind: "surfacesClosed" })))
        verify(refuses(() => S.endStep(end("closing", { asked: ["0x1", "0x1"] }), { kind: "timeout" })))
        verify(refuses(() => S.countdownLine(tileList[0])))
        verify(refuses(() => S.countdownText(tileList[1], "3")))
        verify(refuses(() => S.sheetStep({ selected: 0, armed: "" }, [Object.assign(tile("logout", "O", true), { verb: undefined })],
                                         { kind: "elapsed" })))
        verify(refuses(() => S.sheetStep({ selected: 0, armed: "" }, [Object.assign(tile("lock", "L", false), { counting: "x" })],
                                         { kind: "elapsed" })))
        verify(refuses(() => S.sheetStep({ selected: 1, armed: "reboot" }, tileList, { kind: "elapsed" })))
        verify(refuses(() => S.stillOpenText([])))
    }
}
