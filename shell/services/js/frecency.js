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
function empty() { return { v: 1, results: {}, prefixes: {}, hidden: [] } }
// A list of finite timestamps (anything else dropped).
function times(list) {
    if (!Array.isArray(list)) return []
    return list.filter(function (t) { return typeof t === "number" && isFinite(t) && t > 0 })
}
// A store from parsed JSON (anything malformed dropped, old entries pruned); `empty()` for junk.
function normalise(obj, now, w) {
    var s = empty()
    if (!obj || typeof obj !== "object" || obj.v !== 1) return s
    var k
    if (obj.results && typeof obj.results === "object")
        for (k in obj.results) if (k.indexOf(":") > 0) s.results[k] = times(obj.results[k])
    if (obj.prefixes && typeof obj.prefixes === "object")
        for (var p in obj.prefixes) {
            var m = obj.prefixes[p]
            if (!m || typeof m !== "object" || Array.isArray(m)) continue
            s.prefixes[p] = {}
            for (k in m) if (k.indexOf(":") > 0) s.prefixes[p][k] = times(m[k])
        }
    if (Array.isArray(obj.hidden))
        s.hidden = obj.hidden.filter(function (h, i, a) { return typeof h === "string" && h !== "" && a.indexOf(h) === i })
    return prune(s, now, w)
}
// One timestamp list pruned: newer than `oldest`, sorted ascending, the last `keep`.
function pruneList(list, oldest, keep) {
    var out = list.filter(function (t) { return t >= oldest })
    out.sort(function (a, b) { return a - b })
    return out.length > keep ? out.slice(out.length - keep) : out
}
// Drop timestamps older than frecencyDropDays and empty entries; cap each list.
function prune(store, now, w) {
    invariant(store && store.v === 1, "not a store")
    invariant(w.frecencyDropDays > 0 && w.frecencyKeepTimestamps > 0, "frecency tokens missing")
    var oldest = now - w.frecencyDropDays * DAY_MS
    var keep = w.frecencyKeepTimestamps
    var k
    for (k in store.results) {
        store.results[k] = pruneList(store.results[k], oldest, keep)
        if (store.results[k].length === 0) delete store.results[k]
    }
    for (var p in store.prefixes) {
        var m = store.prefixes[p]
        for (k in m) {
            m[k] = pruneList(m[k], oldest, keep)
            if (m[k].length === 0) delete m[k]
        }
        if (Object.keys(m).length === 0) delete store.prefixes[p]
    }
    return store
}
// Merge `from` into `into` (Frecency.qml: the choices and hides made before frecency.json was
// read join the file's store): every timestamp of results and prefixes, the hidden ids; pruned.
function merge(into, from, now, w) {
    invariant(into && into.v === 1 && from && from.v === 1, "not a store")
    var k
    for (k in from.results) into.results[k] = (into.results[k] || []).concat(from.results[k])
    for (var p in from.prefixes) {
        var m = into.prefixes[p] = into.prefixes[p] || {}
        for (k in from.prefixes[p]) m[k] = (m[k] || []).concat(from.prefixes[p][k])
    }
    for (var i = 0; i < from.hidden.length; i++) if (into.hidden.indexOf(from.hidden[i]) < 0) into.hidden.push(from.hidden[i])
    return prune(into, now, w)
}
// The frecency prefix of a query (its first frecencyPrefixChars folded characters; "" when
// shorter).
function prefixKey(query, w) {
    var f = Fold.fold(String(query || "").trim())
    return f.length < w.frecencyPrefixChars ? "" : f.substring(0, w.frecencyPrefixChars)
}
// Record a choice of `id` after typing `query` (also with an empty query: global only).
function record(store, id, query, now, w) {
    invariant(store && store.v === 1, "not a store")
    invariant(typeof id === "string" && id.indexOf(":") > 0, "not a row id")
    invariant(typeof now === "number" && now > 0, "now missing")
    var keep = w.frecencyKeepTimestamps, oldest = now - w.frecencyDropDays * DAY_MS
    store.results[id] = pruneList((store.results[id] || []).concat([now]), oldest, keep)
    var key = prefixKey(query, w)
    if (key !== "") {
        var m = store.prefixes[key] = store.prefixes[key] || {}
        m[id] = pruneList((m[id] || []).concat([now]), oldest, keep)
    }
    return store
}
// Σ 0.5^(age_days / halfLife) over timestamps.
function weightSum(list, now, w) {
    invariant(Array.isArray(list), "times is not a list")
    invariant(w.frecencyHalfLifeDays > 0, "half-life missing")
    var s = 0
    for (var i = 0; i < list.length; i++) s += Math.pow(0.5, Math.max(0, now - list[i]) / DAY_MS / w.frecencyHalfLifeDays)
    return s
}
// The prefix boost of `id` for `query` (0 … frecencyBoostMax).
function boost(store, id, query, now, w) {
    invariant(store && store.v === 1, "not a store")
    var key = prefixKey(query, w)
    if (key === "" || !store.prefixes[key] || !store.prefixes[key][id]) return 0
    return w.frecencyBoostMax * (1 - Math.exp(-weightSum(store.prefixes[key][id], now, w)))
}
// The global boost of `id` (0 … frecencyGlobalMax).
function globalBoost(store, id, now, w) {
    invariant(store && store.v === 1, "not a store")
    var list = store.results[id]
    if (!list) return 0
    return w.frecencyGlobalMax * (1 - Math.exp(-weightSum(list, now, w)))
}
// The ids chosen most recently (newest first), optionally only those starting with `prefix`.
function recentIds(store, n, prefix) {
    invariant(n >= 0, "n is negative")
    var ids = []
    for (var k in store.results)
        if ((!prefix || k.indexOf(prefix) === 0) && store.hidden.indexOf(k) < 0) ids.push(k)
    var last = function (k) { var l = store.results[k]; return l.length ? l[l.length - 1] : 0 }
    ids.sort(function (a, b) { return last(b) - last(a) })
    return ids.slice(0, n)
}
// The ids by global weight (heaviest first), only those starting with `prefix` ("app:").
function topIds(store, n, prefix, now, w) {
    invariant(n >= 0, "n is negative")
    var ids = [], weight = {}
    for (var k in store.results) {
        if ((prefix && k.indexOf(prefix) !== 0) || store.hidden.indexOf(k) >= 0) continue
        ids.push(k)
        weight[k] = weightSum(store.results[k], now, w)
    }
    ids.sort(function (a, b) { return weight[b] - weight[a] || (a < b ? -1 : 1) })
    return ids.slice(0, n)
}
// Hide / show a result; whether it is hidden.
function hide(store, id) {
    invariant(typeof id === "string" && id !== "", "no id")
    if (store.hidden.indexOf(id) < 0) store.hidden.push(id)
    return store
}
function unhide(store, id) {
    store.hidden = store.hidden.filter(function (h) { return h !== id })
    return store
}
function isHidden(store, id) { return store.hidden.indexOf(id) >= 0 }

// Invariants (phase 6): they throw "frecency invariant: …".
function invariant(cond, message) { if (!cond) throw new Error("frecency invariant: " + message) }
