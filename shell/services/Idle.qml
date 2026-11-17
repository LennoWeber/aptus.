pragma Singleton
// Idle: dim, lock, screen off, keep awake (surfaces/session.md §2).
// Owner: S6. The timers come from services/js/session.js (idle timers); Quickshell's IdleMonitors
// (ext-idle-notify, respecting Wayland idle inhibitors: video players, the idle_inhibit
// fullscreen rule) fire them. No UI: the external monitors' dim overlay lives in
// shell/surfaces/lock and follows `dimmed`.
import QtQuick
import Quickshell
import qs.core

Singleton {
    id: root

    // Keep awake (Deck tile, Spotlight Caffeine): no idle timer runs, and a logind `idle`
    // inhibitor (`systemd-inhibit --what=idle`) is held. (Hyprland 0.57.1 ignores a Wayland idle
    // inhibitor on a layer surface, probe in S6 phase 5, so the timers stop themselves.)
    property bool keepAwake: false
    // The dim stage is active: eDP-1 at idleDimFraction of `_dimFrom`, the external monitors under
    // the dim overlay.
    property bool dimmed: false
    // The idle screen-off stage turned the monitors off (dpms); input turns them on again.
    property bool screenOff: false
    // The timers in seconds (session.js idle timers; 0 = off).
    property var timers: ({ dim: 0, lock: 0, screenOff: 0, lockedScreenOff: 0 })
    // The backlight value (0..1) before the dim, restored on input; -1 when nothing was dimmed.
    property real _dimFrom: -1

    // Keep awake (Deck tile, Spotlight Caffeine).
    // TODO(phase): set keepAwake, start/stop the logind idle inhibitor child, _retime().
    function setKeepAwake(on: bool): void { Log.info("service.idle", "setKeepAwake: not available yet"); }

    // Recompute `timers` (settings, the test override, locked, Keep awake).
    // TODO(phase): a throwing idleTimers is logged and the timers stay as they were.
    function _retime(): void { throw new Error("not implemented"); }
    // The dim stage: eDP-1's backlight to dimTarget over idleDimMs (externals: `dimmed` drives the
    // overlay); back over idleRestoreMs on input.
    function _dim(): void { throw new Error("not implemented"); }
    function _undim(): void { throw new Error("not implemented"); }
    // The screen-off stage (also the locked one): dpms off for every monitor; on at input for every
    // monitor except the internal one while the lid is closed (Session owns that one).
    function _screenOff(): void { throw new Error("not implemented"); }
    function _screenOn(): void { throw new Error("not implemented"); }
    // `aptus msg shell state`'s idle part.
    function summary(): var { throw new Error("not implemented"); }

    // TODO(phase): children: four IdleMonitors (respectInhibitors; enabled while their timer > 0),
    // the idle inhibitor Run (Session.tool), Connections that call _retime.
}
