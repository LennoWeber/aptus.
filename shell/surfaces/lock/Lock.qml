pragma ComponentBehavior: Bound
// The session lock and the unlock veil (surfaces/session.md §1, M-25), and the idle dim overlay of
// §2 on the external monitors.
// Owner: S6. Draws from Session.lockState and reports back through Session.lockEvent(), one event
// for all monitors each: the freeze windows exist while capturing, the WlSessionLock (never
// destroyed: a destroyed lock stays locked for good and Quickshell refuses a second one) is
// locked from locking through unlocking, the veils exist in unlocking and veil. Nothing here
// unlocks: only Session's phase does.
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.core
import qs.services
import "../../services/js/session.js" as S

Scope {
    id: root

    // monitor name → the url of its frozen desktop (an ItemGrabResult's url; in memory only),
    // dropped once every lock surface finished its crossfade or the phase is unlocked again.
    property var images: ({})
    // monitor name → the ItemGrabResult behind `images` (kept alive while its url is in use).
    property var _grabs: ({})
    // The monitors that reported, per report kind, until all current screens have:
    // { captured: [name], contentGone: [name], veilReady: [name], veilDone: [name], settled: [name] }
    property var _reported: ({})
    // The phase each report kind belongs to ("settled": any locked phase).
    readonly property var _kindPhase: ({ captured: "capturing", contentGone: "unlocking", veilReady: "unlocking", veilDone: "veil" })
    // The monitor whose surface shows the pill: the focused one, else the first screen.
    readonly property string primaryMonitor: {
        const names = _screenNames();
        return names.indexOf(Hypr.focusedMonitor) >= 0 ? Hypr.focusedMonitor : (names[0] || "");
    }

    // A freeze window grabbed its output: keep the result; "captured" once all have.
    function _grabbed(monitor: string, result: var): void {
        if (Session.lockPhase !== "capturing") return;
        if (result) {
            const g = Object.assign({}, _grabs);
            g[monitor] = result;
            _grabs = g;
            const i = Object.assign({}, images);
            i[monitor] = String(result.url);
            images = i;
        }
        _report("captured", monitor);
    }
    // A per-monitor report (captured, contentGone, veilReady, veilDone, and "settled": the lock
    // surface finished its intro crossfade); reports the event to Session once every current
    // screen has. A kind foreign to the phase is dropped; a monitor that goes counts as reported
    // (a gone screen never holds the unlock or the capture back).
    function _report(kind: string, monitor: string): void {
        const phase = Session.lockPhase;
        if (kind === "settled" ? !Session.locked : _kindPhase[kind] !== phase) return;
        const r = Object.assign({}, _reported);
        const list = (r[kind] || []).slice();
        if (list.indexOf(monitor) < 0) list.push(monitor);
        r[kind] = list;
        _reported = r;
        _check(kind);
    }
    // Every current screen reported `kind`: the event (once per phase).
    function _check(kind: string): void {
        const list = _reported[kind];
        if (!list || _sent[kind]) return;
        if (_screenNames().some(n => list.indexOf(n) < 0)) return;
        const s = Object.assign({}, _sent);
        s[kind] = true;
        _sent = s;
        if (kind === "settled") _freeImages();
        else Session.lockEvent({ kind: kind });
    }
    // The kinds already sent in this phase ("settled": in this lock).
    property var _sent: ({})
    // Drop the frozen images.
    function _freeImages(): void {
        images = {};
        _grabs = {};
    }
    // The names of the current screens.
    function _screenNames(): var { return Quickshell.screens.map(s => s.name); }

    // Session's phase changed: the reports start over, the lock follows, images go at the end.
    function _phaseChanged(): void {
        const phase = Session.lockPhase;
        const keep = {}, sent = {};
        if (_reported.settled && Session.locked) { keep.settled = _reported.settled; sent.settled = !!_sent.settled; }
        _reported = keep;
        _sent = sent;
        if (phase === "unlocked") _freeImages();
        _follow();
        if (phase === "veil" && !Session.veilFade) Qt.callLater(() => { if (Session.lockPhase === "veil") Session.lockEvent({ kind: "veilDone" }); });
    }
    // WlSessionLock.locked follows the phase: requested on "locking", released on "veil" and
    // "unlocked" (in "fallback" it stays as it is: held until hyprlock unlocked, or refused).
    function _follow(): void {
        const phase = Session.lockPhase;
        if (phase === "locking" && !sessionLock.locked) {
            // APTUS_TEST's refuseLock: the compositor's refusal, the one failure a nested test
            // cannot cause (the hyprlock fallback must take over)
            if (Paths.test && Session.testConfig.refuseLock) {
                Log.warn("surface.lock", "test: the session lock is refused");
                Qt.callLater(() => Session.lockEvent({ kind: "refused" }));
                return;
            }
            _asked = true;
            sessionLock.locked = true;
        } else if ((phase === "veil" || phase === "unlocked") && sessionLock.locked) {
            _asked = false;
            sessionLock.locked = false;
        } else if (phase === "unlocked") _asked = false;
        _held();
    }
    // Session.ownLockHeld follows our request (set here: WlSessionLock signals no change when we
    // release it ourselves, S6 phase 7, so a binding would keep `true`).
    function _held(): void { Session.ownLockHeld = _asked && sessionLock.locked; }
    // We asked for the lock (and did not release it).
    property bool _asked: false
    function _lockStateChanged(): void {
        Log.info("surface.lock", "session lock " + (sessionLock.locked ? "held" : "released"));
        if (!sessionLock.locked && _asked) {
            _asked = false;
            _held();
            if (S.holdsLock(Session.lockPhase)) {
                Log.error("surface.lock", "the session lock was refused or lost in " + Session.lockPhase);
                Session.lockEvent({ kind: "refused" });
            }
        }
    }

    Connections {
        target: Session
        function onLockPhaseChanged(): void { root._phaseChanged(); }
    }
    // A phase set before this Scope existed is followed at once.
    Component.onCompleted: _phaseChanged()
    Connections {
        target: Quickshell
        function onScreensChanged(): void {
            for (const k in root._reported) root._check(k);
        }
    }

    // The capture (0 ms): a freeze window per screen while capturing.
    Variants {
        model: Session.lockPhase === "capturing" ? Quickshell.screens : []
        FreezeWindow {
            onGrabbed: (monitor, result) => root._grabbed(monitor, result)
        }
    }

    // The session lock: one object for the shell's life.
    WlSessionLock {
        id: sessionLock
        onLockStateChanged: root._lockStateChanged()
        // "secure" also in fallback: our lock was confirmed after the timeout (Session leaves the
        // fallback for its own pill)
        onSecureStateChanged: if (secure && (Session.lockPhase === "locking" || Session.lockPhase === "fallback"))
            Session.lockEvent({ kind: "secure" })
        WlSessionLockSurface {
            id: lockSurface
            color: Tokens.ground
            LockSurface {
                anchors.fill: parent
                monitorName: lockSurface.screen ? lockSurface.screen.name : ""
                primary: monitorName !== "" && monitorName === root.primaryMonitor
                phase: Session.lockPhase
                instant: Session.lockInstant
                frozen: root.images[monitorName] || ""
                onSettled: monitor => root._report("settled", monitor)
                onContentGone: monitor => root._report("contentGone", monitor)
            }
        }
    }

    // The veil (unlocking and veil).
    Variants {
        model: Session.lockPhase === "unlocking" || Session.lockPhase === "veil" ? Quickshell.screens : []
        Veil {
            fading: Session.lockPhase === "veil" && Session.veilFade
            onReady: monitor => root._report("veilReady", monitor)
            onFaded: monitor => root._report("veilDone", monitor)
        }
    }

    // The idle dim on every monitor but the internal one (it dims its backlight).
    Variants {
        model: Quickshell.screens.filter(s => s.name !== Session.internalMonitor())
        DimOverlay {
            shown: Idle.dimmed && !Session.locked
        }
    }
}
