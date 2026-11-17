.pragma library
.import "../../core/js/sun.js" as Sun
// The NightLight service's schedule (07 §6, surfaces/deck.md §3, §8 Display): when the night
// light is on, the next change, a manual override until that change, and the hyprsunset IPC
// commands (`hyprctl -i <signature> hyprsunset temperature N` / `identity`). Sun times come from
// core/js/sun.js. Tested by tests/qml/tst_s5_nightlight.qml.
//
// The settings (nightLight.*): { schedule: "off" | "sunset" | "custom", temperature: 2500..6000 K,
//   from: "HH:mm", to: "HH:mm" }.
// The sun (sun.js times): { sunrise: Date, sunset: Date } of a day, or null (no location).
// A plan (planAt): { scheduled: bool (the schedule says on now), next: Date | null (the next
//   change of the schedule; null when the schedule is off), nextStart: Date | null (the next
//   start; not `from`, which is the setting's "HH:mm") }.
// An override: { on: bool, until: ms (the next scheduled change; 0 = until changed again) }, or
//   null; the tile's toggle and setActive set one, a scheduled change clears it.
// The state (the service's): { active: bool, temperature: K applied (0 = identity),
//   override, plan }. The applied temperature is what hyprsunset has now; the Display page's
//   slider shows the setting nightLight.temperature (what the light uses when on).

var MIN_K = 2500
var MAX_K = 6000

// Minutes after midnight of "HH:mm" (-1 when malformed).
function parseTime(text) { throw new Error("not implemented") }
// The plan at `now` (Date) for the settings, the location (weather.location or null).
function planAt(now, settings, location) {
    invariant(now instanceof Date, "now is not a Date")
    invariant(["off", "sunset", "custom"].indexOf(settings.schedule) >= 0, "unknown schedule " + settings.schedule)
    throw new Error("not implemented")
}
// Whether the light is on now: the override while it holds, else the plan.
function activeAt(plan, override, nowMs) { throw new Error("not implemented") }
// The override a manual switch to `on` makes under `plan`.
function overrideFor(on, plan) {
    invariant(typeof on === "boolean", "on is not a bool")
    throw new Error("not implemented")
}
// The override still holds at `nowMs`.
function holds(override, nowMs) { throw new Error("not implemented") }
// A temperature clamped to MIN_K..MAX_K and rounded to `step`.
function clampTemperature(kelvin, step) {
    invariant(step > 0, "no temperature step")
    throw new Error("not implemented")
}
// hyprctl's arguments for a temperature (0: identity) on the instance `signature`.
function hyprctlArgs(signature, kelvin) {
    invariant(typeof signature === "string" && /^[A-Za-z0-9_]+$/.test(signature), "not an instance signature: " + signature)
    invariant(kelvin === 0 || (kelvin >= MIN_K && kelvin <= MAX_K && Math.floor(kelvin) === kelvin), "temperature out of range: " + kelvin)
    throw new Error("not implemented")
}
// hyprctl's arguments asking hyprsunset for its temperature (the availability check).
function probeArgs(signature) {
    invariant(typeof signature === "string" && /^[A-Za-z0-9_]+$/.test(signature), "not an instance signature: " + signature)
    throw new Error("not implemented")
}

// Invariants (phase 6): they throw "nightlight invariant: …".
function invariant(cond, message) { if (!cond) throw new Error("nightlight invariant: " + message) }
