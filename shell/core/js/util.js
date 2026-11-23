.pragma library
// Small shared helpers of the JS libraries (no QML, no state): an id-keyed ListModel kept in
// order, the name of an enum value, an integer check, a row's index by id. Tested by
// tests/qml/tst_workspacestrip.qml (syncIds through bar.js) and tests/qml/tst_components.qml.

// A ListModel brought to `ids` in order, keyed by `role` (one role per row): rows of ids that left
// are removed, new ids inserted, the rest moved, so the delegates of rows that stay keep their
// state (components/IdModel.qml does this on every change of its ids).
function syncIds(model, ids, role) {
    invariant(model && Array.isArray(ids) && typeof role === "string" && role !== "", "syncIds without a model, ids or role")
    for (var i = model.count - 1; i >= 0; i--) if (ids.indexOf(model.get(i)[role]) < 0) model.remove(i, 1)
    for (var j = 0; j < ids.length; j++) {
        var at = -1
        for (var k = j; k < model.count && at < 0; k++) if (model.get(k)[role] === ids[j]) at = k
        var row = {}
        row[role] = ids[j]
        if (at < 0) model.insert(j, row)
        else if (at !== j) model.move(at, j, 1)
    }
    if (model.count > ids.length) model.remove(ids.length, model.count - ids.length)
    invariant(model.count === ids.length, "synced " + model.count + " rows for " + ids.length + " ids")
}
// The name of a value in an enum map ({ Name: value }; "" when not found or no map).
function enumName(map, value) {
    if (!map) return ""
    for (var k in map) if (map[k] === value) return k
    return ""
}
function isInt(n) { return typeof n === "number" && isFinite(n) && Math.floor(n) === n }
// The index of the row with this id in a list of { id, … } (-1 none).
function indexOfRow(rows, id) {
    for (var i = 0; i < rows.length; i++) if (rows[i].id === id) return i
    return -1
}

// Invariants (phase 6): they throw "util invariant: …".
function invariant(cond, message) { if (!cond) throw new Error("util invariant: " + message) }
