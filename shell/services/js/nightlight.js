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
function parseTime(text) {
    var m = /^(\d{1,2}):(\d{2})$/.exec(String(text))
    if (!m) return -1
    var h = Number(m[1]), min = Number(m[2])
    return h < 24 && min < 60 ? h * 60 + min : -1
}
// A Date `minutes` after the local midnight of `day` plus `addDays` days.
function dayAt(day, addDays, minutes) {
    return new Date(day.getFullYear(), day.getMonth(), day.getDate() + addDays, Math.floor(minutes / 60), minutes % 60, 0, 0)
}
// The plan at `now` (Date) for the settings, the location (weather.location or null).
function planAt(now, settings, location) {
    invariant(now instanceof Date, "now is not a Date")
    invariant(["off", "sunset", "custom"].indexOf(settings.schedule) >= 0, "unknown schedule " + settings.schedule)
    if (settings.schedule === "off") return { scheduled: false, next: null, nextStart: null }
    if (settings.schedule === "sunset") {
        var t = Sun.times(now, location)
        var tomorrow = Sun.times(new Date(now.getFullYear(), now.getMonth(), now.getDate() + 1, 12), location)
        if (t.sunrise.getTime() === t.sunset.getTime())             // polar night: on all day
            return { scheduled: true, next: dayAt(now, 1, 0), nextStart: null }
        if (now < t.sunrise) return { scheduled: true, next: t.sunrise, nextStart: t.sunset }
        if (now < t.sunset) return { scheduled: false, next: t.sunset, nextStart: t.sunset }
        return { scheduled: true, next: tomorrow.sunrise, nextStart: tomorrow.sunset }
    }
    var from = parseTime(settings.from), to = parseTime(settings.to)
    if (from < 0) from = parseTime("20:00")
    if (to < 0) to = parseTime("07:00")
    if (from === to) return { scheduled: false, next: null, nextStart: null }
    var m = now.getHours() * 60 + now.getMinutes()
    var on = from < to ? (m >= from && m < to) : (m >= from || m < to)
    var nextStart = dayAt(now, m < from ? 0 : 1, from)
    var nextEnd = dayAt(now, m < to ? 0 : 1, to)
    return { scheduled: on, next: on ? nextEnd : nextStart, nextStart: nextStart }
}
// Whether the light is on now: the override while it holds, else the plan.
function activeAt(plan, override, nowMs) { return holds(override, nowMs) ? override.on : plan.scheduled === true }
// The override a manual switch to `on` makes under `plan`: until the schedule's next change
// (0: until changed again when there is no schedule); null when the plan says the same already.
function overrideFor(on, plan) {
    invariant(typeof on === "boolean", "on is not a bool")
    if (plan.next !== null && plan.scheduled === on) return null
    return { on: on, until: plan.next ? plan.next.getTime() : 0 }
}
// The override still holds at `nowMs`.
function holds(override, nowMs) { return override !== null && override !== undefined && (override.until === 0 || nowMs < override.until) }
// A temperature clamped to MIN_K..MAX_K and rounded to `step`.
function clampTemperature(kelvin, step) {
    invariant(step > 0, "no temperature step")
    var k = Math.round((Number(kelvin) || MAX_K) / step) * step
    return Math.max(MIN_K, Math.min(MAX_K, k))
}
// hyprctl's arguments for a temperature (0: identity) on the instance `signature`.
function hyprctlArgs(signature, kelvin) {
    invariant(typeof signature === "string" && /^[A-Za-z0-9_]+$/.test(signature), "not an instance signature: " + signature)
    invariant(kelvin === 0 || (kelvin >= MIN_K && kelvin <= MAX_K && Math.floor(kelvin) === kelvin), "temperature out of range: " + kelvin)
    return kelvin === 0 ? ["-i", signature, "hyprsunset", "identity"]
                        : ["-i", signature, "hyprsunset", "temperature", String(kelvin)]
}
// hyprctl's arguments asking hyprsunset for its temperature (the availability check).
function probeArgs(signature) {
    invariant(typeof signature === "string" && /^[A-Za-z0-9_]+$/.test(signature), "not an instance signature: " + signature)
    return ["-i", signature, "hyprsunset", "temperature"]
}
// hyprsunset answers (probe): the query's answer is a number ("Couldn't connect …" otherwise).
// Whether hyprsunset may be sent to `signature` (phase 6, the hardware-safety invariant): never
// without one; under APTUS_TEST (`test`) only with the real session's signature known and
// different, so a test shell never tints Lenno's screen.
function refused(signature, realSignature, test) {
    return signature === "" || (test === true && (realSignature === "" || signature === realSignature))
}
function answers(text) { return /^\s*\d+\s*$/.test(String(text)) }

// Invariants (phase 6): they throw "nightlight invariant: …".
function invariant(cond, message) { if (!cond) throw new Error("nightlight invariant: " + message) }
