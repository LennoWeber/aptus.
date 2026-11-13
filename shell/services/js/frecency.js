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

// TODO(phase): { v: 1, results: {}, prefixes: {}, hidden: [] }.
// An empty store.
function empty() { throw new Error("not implemented") }
// TODO(phase): obj.v === 1 else empty(); keep string-keyed arrays of finite numbers; hidden only
//   strings; then prune.
// A store from parsed JSON (anything malformed dropped, old entries pruned); `empty()` for junk.
function normalise(obj, now, w) { throw new Error("not implemented") }
// TODO(phase): drop t < now − frecencyDropDays · DAY_MS, keep the last frecencyKeepTimestamps
//   sorted ascending, remove empty lists and empty prefix maps.
// Drop timestamps older than frecencyDropDays and empty entries; cap each list.
function prune(store, now, w) { throw new Error("not implemented") }
// TODO(phase): Fold.fold(query.trim()).slice(0, frecencyPrefixChars); "" when shorter than that.
// The frecency prefix of a query (its first frecencyPrefixChars folded characters; "" when
// shorter).
function prefixKey(query, w) { throw new Error("not implemented") }
// TODO(phase): push now to results[id]; prefixKey non-empty → prefixes[key][id]; prune that id's
//   lists; return store.
// Record a choice of `id` after typing `query` (also with an empty query: global only).
function record(store, id, query, now, w) {
    invariant(store && store.v === 1, "not a store")
    invariant(typeof id === "string" && id.indexOf(":") > 0, "not a row id")
    invariant(typeof now === "number" && now > 0, "now missing")
    throw new Error("not implemented")
}
// TODO(phase): Σ Math.pow(0.5, (now − t) / DAY_MS / frecencyHalfLifeDays).
// Σ 0.5^(age_days / halfLife) over timestamps.
function weightSum(times, now, w) {
    invariant(Array.isArray(times), "times is not a list")
    invariant(w.frecencyHalfLifeDays > 0, "half-life missing")
    throw new Error("not implemented")
}
// TODO(phase): times = prefixes[prefixKey(query)][id] || []; frecencyBoostMax · (1 −
//   exp(−weightSum)).
// The prefix boost of `id` for `query` (0 … frecencyBoostMax).
function boost(store, id, query, now, w) {
    invariant(store && store.v === 1, "not a store")
    throw new Error("not implemented")
}
// TODO(phase): frecencyGlobalMax · (1 − exp(−weightSum(results[id]))).
// The global boost of `id` (0 … frecencyGlobalMax).
function globalBoost(store, id, now, w) {
    invariant(store && store.v === 1, "not a store")
    throw new Error("not implemented")
}
// TODO(phase): ids by their newest timestamp descending, filtered by prefix, first n (hidden
//   excluded).
// The ids chosen most recently (newest first), optionally only those starting with `prefix`.
function recentIds(store, n, prefix) {
    invariant(n >= 0, "n is negative")
    throw new Error("not implemented")
}
// TODO(phase): ids by weightSum descending, filtered by prefix, first n (hidden excluded).
// The ids by global weight (heaviest first), only those starting with `prefix` ("app:").
function topIds(store, n, prefix, now, w) {
    invariant(n >= 0, "n is negative")
    throw new Error("not implemented")
}
// TODO(phase): add to hidden once.
// Hide / show a result; whether it is hidden.
function hide(store, id) {
    invariant(typeof id === "string" && id !== "", "no id")
    throw new Error("not implemented")
}
// TODO(phase): remove from hidden.
function unhide(store, id) { throw new Error("not implemented") }
// TODO(phase): hidden.indexOf(id) >= 0 (a small list).
function isHidden(store, id) { throw new Error("not implemented") }

// Invariants (phase 6): they throw "frecency invariant: …".
function invariant(cond, message) { if (!cond) throw new Error("frecency invariant: " + message) }
