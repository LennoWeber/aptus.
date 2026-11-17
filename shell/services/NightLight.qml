pragma Singleton
// NightLight: temperature, schedule, sun times (07 §6, surfaces/deck.md §3, §8 Display).
// hyprsunset through its IPC (`hyprctl -i <this session's signature> hyprsunset …`; aptus-sunset
// runs `hyprsunset -i`, 02 §7 step 6); sunrise and sunset from weather.location (core/js/sun.js);
// a minute tick only while a schedule is on. Schedule logic: services/js/nightlight.js.
// Owner: S5.
import QtQuick
import Quickshell
import qs.core

Singleton {
    id: root

    property bool active: false
    // K, 0 = identity
    property int temperature: 0
    // Date of today's sunrise (NOAA, from weather.location)
    property var sunrise: null
    // Date of today's sunset
    property var sunset: null
    // On or off now: an override until the next scheduled change (nightlight.js overrideFor).
    // TODO(phase): set the override, _update(); Spotlight's nightlight-on/off and the tile.
    function setActive(on: bool): void { Log.info("service.nightlight", "setActive: not available yet"); }
    // Store nightLight.temperature (clamped) and turn the light on with it (Spotlight's
    // "Night light 3500"; the Display page's slider, throttled).
    // TODO(phase): Config.set("nightLight.temperature"), the override on, the throttled send.
    function setTemperature(kelvin: int): void { Log.info("service.nightlight", "setTemperature: not available yet"); }
    // nightLight.schedule; the custom schedule's times ("HH:mm").
    function setSchedule(schedule: string): void { throw new Error("not implemented"); }
    function setTimes(from: string, to: string): void { throw new Error("not implemented"); }
    // Ask hyprsunset whether it answers (available).
    function refresh(): void { throw new Error("not implemented"); }
    // The plan, the sun times and the light brought up to date (the minute tick, a setting).
    function _update(): void { throw new Error("not implemented"); }
    // Send a temperature (0 identity) when it differs from the last one sent.
    function _send(kelvin: int): void { throw new Error("not implemented"); }
    // Invariant (phase 6): a test must never reach the real session's hyprsunset. True (logged)
    // when this one would: no signature, or under APTUS_TEST the real one or none to compare.
    // _send and refresh start with it.
    function _refused(): bool {
        const bad = _signature === "" || (Paths.test && (_realSignature === "" || _signature === _realSignature));
        if (bad) Log.error("service.nightlight", "hyprsunset refused: not this test's own Hyprland");
        return bad;
    }

    // hyprsunset answers its IPC (false: the tile is disabled, "Night light needs hyprsunset").
    property bool available: false
    // nightLight.schedule: "off" | "sunset" | "custom"
    readonly property string schedule: "off"
    // The schedule's plan now (nightlight.js plan): on now, the next change, the next start.
    property var plan: ({ scheduled: false, next: null, nextStart: null })
    // The manual override (nightlight.js override), or null.
    property var override: null
    // The signature this shell's Hyprland has (the IPC target), and the real session's under the
    // e2e harness (a test never talks to it).
    readonly property string _signature: String(Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") || "")
    readonly property string _realSignature: String(Quickshell.env("APTUS_REAL_HYPRLAND_SIGNATURE") || "")
    // The temperature last sent (0 identity, -1 nothing sent yet): a write only on a change.
    property int _sent: -1
    // A slider drag's latest temperature, sent at most every deck.writeThrottleMs.
    property int _pending: -1
    // TODO(phase): the minute tick (running only while schedule !== "off" or an override holds),
    // the throttle timer, Config's settingChanged (nightLight.*, weather.location) → _update,
    // refresh() and _update() at start (shell.qml starts NightLight eagerly: S5 shared).
}
