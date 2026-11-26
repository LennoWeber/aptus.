pragma ComponentBehavior: Bound
// The wrong-password shake (session.md §1, catalogue lock.shake*): ±lock.shake px, lock.shakeCount
// oscillations dying out over lock.shakeMs, never with reduced motion. The shaken item binds its x
// to `offset` (the lock's pill, the polkit prompt's field).
// Owner: S3 (shared).
import QtQuick
import qs.core

QtObject {
    id: root

    // The offset to show in px (0 at rest).
    readonly property real offset: {
        const a = Motion.catalogueValue("lock.shake"), n = Motion.catalogueValue("lock.shakeCount");
        return a * Math.sin(_t * 2 * Math.PI * n) * (1 - _t);
    }
    // The shake's progress 0..1.
    property real _t: 0

    // One shake (from the start again while one runs), unless motion is reduced.
    function fire(): void {
        if (!Motion.reduced) _anim.restart();
    }

    readonly property NumberAnimation _anim: NumberAnimation {
        target: root
        property: "_t"
        from: 0
        to: 1
        duration: Motion.catalogueMs("lock.shakeMs", false)
    }
}
