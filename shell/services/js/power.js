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
function profileIds(hasPerformance) { throw new Error("not implemented") }
// The profile after `current` in the cycle saver → balanced → performance (→ saver).
function next(current, hasPerformance) {
    invariant(PROFILES.some(function (p) { return p.id === current }), "unknown profile " + current)
    throw new Error("not implemented")
}
// A profile entry, or null.
function entry(id) {
    invariant(PROFILES.some(function (p) { return p.id === id }), "unknown profile " + id)
    throw new Error("not implemented")
}
// The state of a UPowerDeviceState value.
function stateOf(value, enums) { throw new Error("not implemented") }
// The details of a module-shaped battery ({ changeRate, healthPercentage, healthSupported, state }).
function detailsOf(device, enums, cycleCount) { throw new Error("not implemented") }
// busctl's arguments for one bus name, and whether its output says the name has an owner.
function ownerArgs(name) {
    invariant(PROFILE_BUS_NAMES.indexOf(name) >= 0, "not a profiles daemon name: " + name)
    throw new Error("not implemented")
}
function parseOwner(text) { throw new Error("not implemented") }
// A cycle_count file's text → int (-1 unreadable or 0).
function parseCycles(text) { throw new Error("not implemented") }

// Invariants (phase 6): they throw "power invariant: …".
function invariant(cond, message) { if (!cond) throw new Error("power invariant: " + message) }
