.pragma library
// The frecency store of surfaces/spotlight.md §6 and §9. Pure: Frecency.qml keeps the store,
// writes it, and calls these. `w` is Tokens.surfaces.spotlight (the frecency* tokens).
//
// The store (~/.local/state/aptus/frecency.json):
//   { v: 1,
//     results: { "<row id>": [t1, t2, …] },                 every choice of a result (ms, ≤ 20)
//     prefixes: { "<first 2 folded chars>": { "<row id>": [t…] } },   choices after that prefix
//     hidden: ["<row id>", …] }                              "Hide from results" (§5.2)
// Entries older than frecencyDropDays are dropped on load and on write; each list keeps the last
// frecencyKeepTimestamps. Only rows with Row.frecency are recorded (js/providers.js: no typed
// text of jot, web, calculator or clipboard rows ends up here). Commands (`> cmd`) are results
// with the id "cmd:<text>": their history is the results list filtered by that prefix, most
// recent first.
//
// Weights: each timestamp weighs 0.5^(age_days / halfLife); the prefix boost is
// boostMax · (1 − e^(−Σ weights)); the global boost globalMax · (1 − e^(−Σ weights)) over all
// choices of the result.
.import "fold.js" as Fold

var DAY_MS = 86400000

// An empty store.
function empty() { throw new Error("not implemented") }
// A store from parsed JSON (anything malformed dropped, old entries pruned); `empty()` for junk.
function normalise(obj, now, w) { throw new Error("not implemented") }
// Drop timestamps older than frecencyDropDays and empty entries; cap each list.
function prune(store, now, w) { throw new Error("not implemented") }
// The frecency prefix of a query (its first frecencyPrefixChars folded characters; "" when
// shorter).
function prefixKey(query, w) { throw new Error("not implemented") }
// Record a choice of `id` after typing `query` (also with an empty query: global only).
function record(store, id, query, now, w) { throw new Error("not implemented") }
// Σ 0.5^(age_days / halfLife) over timestamps.
function weightSum(times, now, w) { throw new Error("not implemented") }
// The prefix boost of `id` for `query` (0 … frecencyBoostMax).
function boost(store, id, query, now, w) { throw new Error("not implemented") }
// The global boost of `id` (0 … frecencyGlobalMax).
function globalBoost(store, id, now, w) { throw new Error("not implemented") }
// The ids chosen most recently (newest first), optionally only those starting with `prefix`.
function recentIds(store, n, prefix) { throw new Error("not implemented") }
// The ids by global weight (heaviest first), only those starting with `prefix` ("app:").
function topIds(store, n, prefix, now, w) { throw new Error("not implemented") }
// Hide / show a result; whether it is hidden.
function hide(store, id) { throw new Error("not implemented") }
function unhide(store, id) { throw new Error("not implemented") }
function isHidden(store, id) { throw new Error("not implemented") }
