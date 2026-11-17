.pragma library
// The NightLight service's schedule (07 §6, surfaces/deck.md §3, §8 Display): when the night
// light is on, the next change, a manual override until that change, and the hyprsunset IPC
// commands (`hyprctl -i <signature> hyprsunset temperature N` / `identity`). Sun times come from
// core/js/sun.js. Tested by tests/qml/tst_s5_nightlight.qml.
//
// The settings (nightLight.*): { schedule: "off" | "sunset" | "custom", temperature: 2500..6000 K,
//   from: "HH:mm", to: "HH:mm" }.
// The sun (sun.js times): { sunrise: Date, sunset: Date } of a day, or null (no location).
// A plan (planAt): { scheduled: bool (the schedule says on now), next: Date | null (the next
//   change of the schedule; null when the schedule is off), from: Date | null (the next start) }.
// An override: { on: bool, until: ms (the next scheduled change; 0 = until changed again) }, or
//   null; the tile's toggle and setActive set one, a scheduled change clears it.
// The state (the service's): { active: bool, temperature: K applied (0 = identity),
//   override, plan }.
