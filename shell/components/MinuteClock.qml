pragma ComponentBehavior: Bound
// The time for minute texts (04 §8: one timer aligned to the minute boundary, no polling): `now`
// is set when created and again just after every full minute. The notch's clock and the lock's
// clock bind their texts to it.
// Owner: S3 (shared).
import QtQuick

QtObject {
    id: root

    // The time of the last refresh (at most a minute old, 20 ms past the boundary).
    property date now: new Date()

    function _tick(): void {
        const n = new Date();
        now = n;
        _timer.interval = (60 - n.getSeconds()) * 1000 - n.getMilliseconds() + 20;
        _timer.restart();
    }

    readonly property Timer _timer: Timer { onTriggered: root._tick() }
    Component.onCompleted: _tick()
}
