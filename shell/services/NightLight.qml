pragma Singleton
// NightLight: temperature, schedule, sun times (07 §6, surfaces/deck.md §3, §8 Display).
// hyprsunset through its IPC (`hyprctl -i <this session's signature> hyprsunset …`; aptus-sunset
// runs `hyprsunset -i`, 02 §7 step 6); sunrise and sunset from weather.location (core/js/sun.js);
// a tick only while a schedule is on or an override holds. Schedule logic:
// services/js/nightlight.js. Started at shell start (shell.qml), so a schedule runs without the
// Deck.
// Owner: S5.
import QtQuick
import Quickshell
import qs.core
import "../core/js/sun.js" as Sun
import "js/nightlight.js" as NL

Singleton {
    id: root

    // The light is on now (the plan, or the override while it holds).
    property bool active: false
    // K applied now, 0 = identity
    property int temperature: 0
    // Date of today's sunrise (NOAA, from weather.location)
    property var sunrise: null
    // Date of today's sunset
    property var sunset: null
    // On or off now: an override until the next scheduled change (nightlight.js overrideFor).
    function setActive(on: bool): void {
        override = NL.overrideFor(on, plan);
        _update();
    }
    // Store nightLight.temperature (clamped) and turn the light on with it (Spotlight's
    // "Night light 3500"; the Display page's slider: the sends are throttled).
    function setTemperature(kelvin: int): void {
        if (!_t) return;
        const k = NL.clampTemperature(kelvin, _t.temperatureStep);
        if (Config.get("nightLight.temperature") !== k) Config.set("nightLight.temperature", k);
        if (!active) override = NL.overrideFor(true, plan);
        _update();
    }
    // nightLight.schedule; the custom schedule's times ("HH:mm"). Config's change runs _update.
    function setSchedule(schedule: string): void { Config.set("nightLight.schedule", schedule); }
    function setTimes(from: string, to: string): void {
        if (NL.parseTime(from) >= 0) Config.set("nightLight.from", from);
        if (NL.parseTime(to) >= 0) Config.set("nightLight.to", to);
    }
    // Ask hyprsunset whether it answers (available); a fresh answer resends the light.
    function refresh(): void {
        if (_refused()) { available = false; return; }
        Apps.tool("hyprctl", NL.probeArgs(_signature), (out, err, code) => {
            const was = available;
            available = code === 0 && NL.answers(out);
            if (!available && was) Log.info("service.nightlight", "hyprsunset does not answer");
            if (available && !was) { _sent = -1; _update(); }
        });
    }
    // The plan, the sun times and the light brought up to date (the tick, a setting).
    function _update(): void {
        if (!_t) return;
        const now = new Date();
        const loc = Config.loaded ? Config.get("weather.location") : null;
        const t = Sun.times(now, loc);
        sunrise = t.sunrise;
        sunset = t.sunset;
        plan = NL.planAt(now, _settings(), loc);
        if (override && !NL.holds(override, now.getTime())) override = null;
        active = NL.activeAt(plan, override, now.getTime());
        _send(active ? _setting() : 0);
        // the next look: the plan's next change, at most a minute away (a sleep or a clock change)
        const next = plan.next ? plan.next.getTime() - now.getTime() + 500 : 60000;
        tick.interval = Math.max(1000, Math.min(60000, next));
        tick.running = schedule !== "off" || (override !== null && override.until > 0);   // "until changed again" needs no tick
    }
    // Send a temperature (0 identity) when it differs from the last one sent; while a slider
    // drags at most every deck.writeThrottleMs, one hyprctl at a time, the latest value last.
    function _send(kelvin: int): void {
        if (!available) return;
        _pending = kelvin;
        if (!throttle.running && !_busy) _flush();
    }
    function _flush(): void {
        if (_pending < 0 || _refused()) return;
        const k = _pending;
        _pending = -1;
        if (k === _sent) return;
        _sent = k;
        _busy = true;
        throttle.restart();
        Apps.tool("hyprctl", NL.hyprctlArgs(_signature, k), (out, err, code) => {
            _busy = false;
            if (code === 0 && out.trim() === "ok") temperature = k;
            else { Log.info("service.nightlight", "hyprsunset did not take " + k + " K (" + (out + err).trim() + ")"); _sent = -1; }
            if (_pending >= 0 && !throttle.running) _flush();
        });
    }
    // Invariant (phase 6): a test must never reach the real session's hyprsunset. True (logged)
    // when this one would: no signature, or under APTUS_TEST the real one or none to compare.
    // _flush and refresh start with it.
    function _refused(): bool {
        const bad = NL.refused(_signature, _realSignature, Paths.test);
        if (bad) Log.error("service.nightlight", "hyprsunset refused: not this test's own Hyprland");
        return bad;
    }

    // hyprsunset answers its IPC (false: the tile is disabled, "hyprsunset is not running").
    property bool available: false
    // nightLight.schedule: "off" | "sunset" | "custom"
    readonly property string schedule: _schedule
    property string _schedule: "off"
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
    // The latest temperature waiting for the throttle or the running hyprctl (-1 none).
    property int _pending: -1
    property bool _busy: false
    // The Deck's tokens (null until Tokens has read tokens.json: NightLight starts with the shell).
    readonly property var _t: Tokens.surfaces.deck || null
    on_TChanged: _update()
    function _settings(): var {
        return { schedule: _schedule, temperature: _setting(), from: String(Config.get("nightLight.from") || "20:00"),
                 to: String(Config.get("nightLight.to") || "07:00") };
    }
    function _setting(): int { return NL.clampTemperature(Config.get("nightLight.temperature"), _t.temperatureStep); }
    function _readSchedule(): void {
        const s = String(Config.get("nightLight.schedule") || "off");
        _schedule = ["off", "sunset", "custom"].indexOf(s) >= 0 ? s : "off";
    }

    Timer { id: tick; onTriggered: root._update() }
    Timer { id: throttle; interval: root._t ? root._t.writeThrottleMs : 1; onTriggered: if (root._pending >= 0 && !root._busy) root._flush() }
    // hyprsunset can start after the shell (aptus-sunset) or restart: asked again every minute
    // until it answers.
    Timer { interval: 60000; repeat: true; running: !root.available; onTriggered: root.refresh() }
    Connections {
        target: Config
        function onLoadedChanged(): void { root._readSchedule(); root._update(); }
        function onSettingChanged(key: string): void {
            if (key === "nightLight.schedule") { root._readSchedule(); root.override = null; }
            if (key.indexOf("nightLight.") === 0 || key === "weather.location") root._update();
        }
    }
    Component.onCompleted: {
        if (Config.loaded) _readSchedule();
        _update();
        refresh();
    }
}
