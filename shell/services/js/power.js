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
// The bus names of the profiles daemon (PROFILE_BUS_NAMES): "org.freedesktop.UPower.PowerProfiles",
//   "net.hadess.PowerProfiles".
//
// The test double's files ($APTUS_SYSFS, tests/e2e/fakehw.py and s5env.py):
//   aptus-test-battery.json: { present, percentage, charging, onBattery } (S3) plus { timeToEmpty,
//     timeToFull (s), energyRate (W), health (%), cycleCount, state };
//   aptus-test-power.json: { daemon: bool (tuned-ppd runs), profile, performance: bool (offered) }.
