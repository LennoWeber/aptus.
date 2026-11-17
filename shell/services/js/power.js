.pragma library
// The Power service's profiles and battery details (surfaces/deck.md §3, §6, §8 Power, §11).
// Profiles come from UPower's PowerProfiles API (tuned-ppd on this machine); whether the daemon
// runs is asked of the system bus (`busctl --system call org.freedesktop.DBus /org/freedesktop/DBus
// org.freedesktop.DBus NameHasOwner s <name>` for both of its names). Tested by
// tests/qml/tst_s5_power.qml.
//
// Profile ids: "power-saver" | "balanced" | "performance" (Spotlight passes these).
// A profile entry (PROFILES): { id, label ("Power saver", "Balanced", "Performance"), glyph }.
// Battery details (Power.details): { energyRate: W (≥ 0, 0 unknown), health: 0..100 | -1,
//   cycleCount: int | -1, state: "charging" | "discharging" | "full" | "pending" | "empty" |
//   "unknown" }.
// The bus names of the profiles daemon (PROFILE_BUS_NAMES).
//
// The test double's files ($APTUS_SYSFS, tests/e2e/fakehw.py and s5env.py):
//   aptus-test-battery.json: { present, percentage, charging, onBattery } (S3) plus { timeToEmpty,
//     timeToFull (s), energyRate (W), health (%), cycleCount, state };
//   aptus-test-power.json: { daemon: bool (tuned-ppd runs), profile, performance: bool (offered) }.

var PROFILES = [{ id: "power-saver", label: "Power saver", glyph: "energy_savings_leaf" },
                { id: "balanced", label: "Balanced", glyph: "balance" },
                { id: "performance", label: "Performance", glyph: "speed" }]
var PROFILE_BUS_NAMES = ["org.freedesktop.UPower.PowerProfiles", "net.hadess.PowerProfiles"]
// UPowerDeviceState names → state.
var STATE_OF = { Charging: "charging", Discharging: "discharging", FullyCharged: "full",
                 PendingCharge: "pending", PendingDischarge: "pending", Empty: "empty", Unknown: "unknown" }

// The profile ids offered (performance only when the daemon offers it).
function profileIds(hasPerformance) {
    return hasPerformance ? ["power-saver", "balanced", "performance"] : ["power-saver", "balanced"]
}
// The profile after `current` in the cycle saver → balanced → performance (→ saver).
function next(current, hasPerformance) {
    invariant(PROFILES.some(function (p) { return p.id === current }), "unknown profile " + current)
    var ids = profileIds(hasPerformance), at = ids.indexOf(current)
    return ids[(at + 1) % ids.length]
}
// A profile entry, or null.
function entry(id) {
    invariant(PROFILES.some(function (p) { return p.id === id }), "unknown profile " + id)
    for (var i = 0; i < PROFILES.length; i++) if (PROFILES[i].id === id) return PROFILES[i]
    return null
}
// The state of a UPowerDeviceState value.
function stateOf(value, enums) {
    var map = enums && enums.state ? enums.state : {}
    for (var k in map) if (map[k] === value) return STATE_OF[k] || "unknown"
    return "unknown"
}
// The details of a module-shaped battery ({ changeRate, healthPercentage, healthSupported, state }).
function detailsOf(device, enums, cycleCount) {
    if (!device) return { energyRate: 0, health: -1, cycleCount: -1, state: "unknown" }
    var rate = Math.abs(Number(device.changeRate) || 0)
    var health = device.healthSupported === true && Number(device.healthPercentage) > 0
        ? Math.max(0, Math.min(100, Math.round(Number(device.healthPercentage)))) : -1
    return { energyRate: Math.round(rate * 10) / 10, health: health, cycleCount: cycleCount > 0 ? cycleCount : -1,
             state: stateOf(device.state, enums) }
}
// busctl's arguments for one bus name, and whether its output says the name has an owner.
function ownerArgs(name) {
    invariant(PROFILE_BUS_NAMES.indexOf(name) >= 0, "not a profiles daemon name: " + name)
    return ["--system", "call", "org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus", "NameHasOwner", "s", name]
}
function parseOwner(text) { return /^\s*b\s+true\b/.test(String(text)) }
// A cycle_count file's text → int (-1 unreadable or 0).
function parseCycles(text) {
    var n = parseInt(String(text).trim(), 10)
    return isFinite(n) && n > 0 ? n : -1
}

// Invariants (phase 6): they throw "power invariant: …".
function invariant(cond, message) { if (!cond) throw new Error("power invariant: " + message) }
