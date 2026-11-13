.pragma library
// The frecency store of surfaces/spotlight.md §6 and §9. Pure: Frecency.qml keeps the store,
// writes it, and calls these.
//
// The store (~/.local/state/aptus/frecency.json):
//   { v: 1,
//     results: { "<row id>": [t1, t2, …] },                 every choice of a result (ms, ≤ 20)
//     prefixes: { "<first 2 folded chars>": { "<row id>": [t…] } },   choices after that prefix
//     hidden: ["<row id>", …] }                              "Hide from results" (§5.2)
// Entries older than frecencyDropDays are dropped on load and on write; each list keeps the last
// frecencyKeepTimestamps. Commands (`> cmd`) are results with the id "cmd:<text>": their history
// is the results list filtered by that prefix, most recent first.
//
// Weights: each timestamp weighs 0.5^(age_days / halfLife); the prefix boost is
// boostMax · (1 − e^(−Σ weights)); the global boost globalMax · (1 − e^(−Σ weights)) over all
// choices of the result.
