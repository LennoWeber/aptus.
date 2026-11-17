// The Power service's test double (APTUS_TEST only): PowerBackend's interface over S3's battery
// file aptus-test-battery.json (tests/e2e/fakehw.py; no file: no battery, on AC) and S5's
// aptus-test-power.json (the profiles daemon and its profile; services/js/power.js). Nothing
// reaches UPower or tuned-ppd.
// Owner: S3 (the battery file, moved here from Power.qml), S5 (details, profiles).
import QtQuick
import qs.core

QtObject {
    id: root

    // ── PowerBackend's interface ──
    readonly property bool hasBattery: false
    readonly property real percentage: 0
    readonly property bool charging: false
    readonly property int timeToEmpty: 0
    readonly property int timeToFull: 0
    readonly property bool pluggedIn: true
    readonly property var details: ({ energyRate: 0, health: -1, cycleCount: -1, state: "unknown" })
    readonly property string profile: "balanced"
    readonly property bool hasPerformance: false
    function setProfile(name: string): void { throw new Error("not implemented"); }

    // ── The double ──
    // Whether the profiles daemon "runs" is the power file's `daemon` alone: the service asks the
    // bus through the fake busctl, which reads it there, and the double's setProfile refuses while
    // it is false (one source of truth, no member here).
    readonly property HardwareFile battery: HardwareFile { name: "aptus-test-battery.json" }
    readonly property HardwareFile power: HardwareFile { name: "aptus-test-power.json" }
}
