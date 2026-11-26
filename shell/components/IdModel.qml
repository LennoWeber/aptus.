// A ListModel of one id role kept in step with a list of ids (core/js/util.js syncIds): on every
// change of `ids` and once complete, rows of ids that left are removed, new ids inserted and the
// rest moved, so a Repeater's delegates of rows that stay keep their state (a typed password, a
// drag, a live record). Delegates read `required property string <role>`.
// Owner: S3 (shared).
import QtQuick
import "../core/js/util.js" as U

ListModel {
    id: model

    // The ids in order (strings or numbers, each once).
    property var ids: []
    // The role holding a row's id.
    property string role: "rid"

    // Set once complete: before that `role` may still be unset (the bindings' order is free).
    property bool _ready: false

    // (Array.from: a list passed in from outside, createObject's for one, is not a JS array.)
    function _sync(): void { U.syncIds(model, Array.from(ids || []), role); }

    onIdsChanged: if (_ready) _sync()
    Component.onCompleted: {
        _ready = true;
        _sync();
    }
}
