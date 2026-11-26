pragma Singleton
pragma ComponentBehavior: Bound
// Idle: dim, lock, screen off, keep awake (surfaces/session.md §2).
// Owner: S6. The timers come from services/js/session.js (idle timers); Quickshell's IdleMonitors
// (ext-idle-notify, respecting Wayland idle inhibitors: video players, the idle_inhibit
// fullscreen rule) fire them. No UI: the external monitors' dim overlay lives in
// shell/surfaces/lock and follows `dimmed`.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.core
import qs.components
import "js/session.js" as S

Singleton {
    id: root

    // Keep awake (Deck tile, Spotlight Caffeine): no idle timer runs, and a logind `idle`
    // inhibitor (`systemd-inhibit --what=idle`) is held. (Hyprland 0.57.1 ignores a Wayland idle
    // inhibitor on a layer surface, probe in S6 phase 5, so the timers stop themselves.)
    property bool keepAwake: false
    // tokens surfaces.lock ({} until tokens.json has loaded)
    readonly property var _lockTokens: Tokens.surfaces.lock || ({})
    // The dim stage is active: eDP-1 at idleDimFraction of `_dimFrom`, the external monitors under
    // the dim overlay.
    property bool dimmed: false
    // The idle screen-off stage turned the monitors off (dpms); input turns them on again.
    property bool screenOff: false
    // The timers in seconds (session.js idle timers; 0 = off).
    property var timers: ({ dim: 0, lock: 0, screenOff: 0, lockedScreenOff: 0 })
    onTimersChanged: _apply()
    // The backlight value (0..1) before the dim, restored on input; -1 when nothing was dimmed.
    property real _dimFrom: -1
    // The backlight while the dim and the restore run (animated; written through Brightness).
    property real _level: 0
    // Only a changed raw step is written: the animation runs every frame, brightnessctl only needs
    // the whole-number steps.
    on_LevelChanged: {
        if (!dimAnim.running && !restoreAnim.running) return;
        const step = Math.round(_level * Brightness.max);
        if (step === _lastStep) return;
        _lastStep = step;
        Brightness.set(_level);
    }
    property int _lastStep: -1

    // Keep awake (Deck tile, Spotlight Caffeine).
    function setKeepAwake(on: bool): void {
        if (keepAwake === on) return;
        keepAwake = on;
        Log.info("service.idle", "keep awake " + (on ? "on" : "off"));
        _retime();
    }

    // Recompute `timers` (settings, the test override, locked, Keep awake). A throwing
    // idleTimers is logged and the timers come from the settings alone.
    function _retime(): void {
        if (!Config.loaded) return;
        // Under APTUS_TEST the timers run only when session.json sets them (an S6 test): another
        // stage's long e2e module must never dim or lock in the middle of its screenshots.
        if (Paths.test && !Session.testConfig.idle) {
            timers = { dim: 0, lock: 0, screenOff: 0, lockedScreenOff: 0 };
            return;
        }
        const settings = { dim: Number(Config.get("idle.dimAfter")), lock: Number(Config.get("idle.lockAfter")),
                           screenOff: Number(Config.get("idle.screenOffAfter")),
                           lockedScreenOff: Number(Config.get("idle.lockedScreenOffAfter")) };
        try {
            timers = S.idleTimers(settings, Paths.test ? (Session.testConfig.idle || null) : null, Session.locked, keepAwake);
        } catch (e) {
            Log.error("service.idle", "idle timers: " + e);
            try { timers = S.idleTimers(settings, null, Session.locked, keepAwake); } catch (e2) { Log.error("service.idle", String(e2)); }
        }
    }
    // The timers to the IdleMonitors: a monitor whose timer changed is switched off, given the new
    // timeout while off, and switched on again (Quickshell 0.3.2 IdleMonitor: a timeout changed
    // while enabled, or enabled with timeout 0 and set later, never fires; probe in S6 phase 7).
    function _apply(): void {
        const pairs = [[dimMonitor, timers.dim], [lockMonitor, timers.lock], [screenOffMonitor, timers.screenOff],
                       [lockedScreenOffMonitor, timers.lockedScreenOff]];
        for (const [m, v] of pairs) {
            if (m.enabled === (v > 0) && (v === 0 || m.timeout === v)) continue;
            m.enabled = false;
            if (v > 0) {
                m.timeout = v;
                m.enabled = true;
            }
        }
    }
    // The dim stage: eDP-1's backlight to dimTarget over idleDimMs (externals: `dimmed` drives the
    // overlay); back over idleRestoreMs on input.
    function _dim(): void {
        if (dimmed || Session.locked) return;
        dimmed = true;
        if (!Brightness.hasBacklight) return;
        restoreAnim.stop();
        _dimFrom = Brightness.brightness;
        _level = _dimFrom;
        _lastStep = -1;
        dimAnim.to = S.dimTarget(_dimFrom, root._lockTokens.idleDimFraction, Tokens.surfaces.osd.brightnessMin / 100);
        dimAnim.restart();
    }
    function _undim(): void {
        if (!dimmed) return;
        dimmed = false;
        dimAnim.stop();
        if (_dimFrom < 0 || !Brightness.hasBacklight) return;
        _lastStep = -1;
        restoreAnim.to = _dimFrom;
        _dimFrom = -1;
        restoreAnim.restart();
    }
    // The screen-off stage (also the locked one): dpms off for every monitor; on at input for every
    // monitor except the internal one while the lid is closed (Session owns that one).
    function _screenOff(): void {
        if (screenOff) return;
        screenOff = true;
        Log.info("service.idle", "screen off");
        Session.dpms(false, "");
    }
    function _screenOn(): void {
        if (!screenOff) return;
        screenOff = false;
        if (!Session.lidClosed) { Session.dpms(true, ""); return; }
        const internal = Session.internalMonitor();
        for (const m of Hypr.monitors) if (m.name !== internal) Session.dpms(true, m.name);
    }
    // A screen-off monitor changed. Idle: screens off. Not idle while enabled: input, screens on.
    // Not idle because _apply disabled it (the lock switches to the locked stage while the screens
    // are already off): only the flag clears, the screens stay off; Hyprland turns them on at the
    // next input itself (key_press_enables_dpms, mouse_move_enables_dpms), and the locked stage
    // can turn them off again.
    function _screenOffChanged(m: IdleMonitor): void {
        if (m.isIdle) _screenOff();
        else if (m.enabled) _screenOn();
        else screenOff = false;
    }
    // `aptus msg shell state`'s idle part.
    function summary(): var {
        return { keepAwake: keepAwake, dimmed: dimmed, screenOff: screenOff, timers: timers,
                 inhibitor: inhibitor.running };
    }

    // The four stages (0 = off: the monitor is disabled). Not bound to `timers`: _apply sets them
    // (Quickshell 0.3.2 ignores a timeout changed while a monitor is enabled, probe in S6 phase 7).
    IdleMonitor {
        id: dimMonitor
        enabled: false
        timeout: 1
        respectInhibitors: true
        onIsIdleChanged: isIdle ? root._dim() : root._undim()
    }
    IdleMonitor {
        id: lockMonitor
        enabled: false
        timeout: 1
        respectInhibitors: true
        onIsIdleChanged: if (isIdle) { Log.info("service.idle", "idle: locking"); Session.lock(); }
    }
    IdleMonitor {
        id: screenOffMonitor
        enabled: false
        timeout: 1
        respectInhibitors: true
        onIsIdleChanged: root._screenOffChanged(screenOffMonitor)
    }
    IdleMonitor {
        id: lockedScreenOffMonitor
        enabled: false
        timeout: 1
        respectInhibitors: true
        onIsIdleChanged: root._screenOffChanged(lockedScreenOffMonitor)
    }
    StandardAnimation {
        id: dimAnim
        target: root
        property: "_level"
        duration: root._lockTokens.idleDimMs || 0
    }
    StandardAnimation {
        id: restoreAnim
        target: root
        property: "_level"
        duration: root._lockTokens.idleRestoreMs || 0
    }

    // The logind idle inhibitor while Keep awake is on.
    Process {
        id: inhibitor
        running: root.keepAwake
        command: [Apps.toolPath("systemd-inhibit"), "--what=idle", "--mode=block", "--who=aptus", "--why=Keep awake",
                  "sleep", "infinity"]
    }

    Connections {
        target: Session
        function onLockedChanged(): void {
            if (Session.locked) root._undim();
            root._retime();
        }
        function onTestConfigChanged(): void { root._retime(); }
    }
    Connections {
        target: Config
        function onLoadedChanged(): void { root._retime(); }
        function onSettingChanged(key: string): void { if (key.indexOf("idle.") === 0) root._retime(); }
    }
    Component.onCompleted: _retime()
}
