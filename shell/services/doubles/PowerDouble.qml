// The Power service's test double (APTUS_TEST only): PowerBackend's interface over two files of
// $APTUS_SYSFS (services/js/power.js describes them): S3's battery (aptus-test-battery.json,
// fakehw.py; no file: no battery, on AC) and S5's profiles (aptus-test-power.json). The profiles
// daemon's presence is asked of the bus through the fake busctl, which reads the same file.
// Nothing reaches UPower or tuned-ppd.
// Owner: S3 (the battery double, moved here from Power.qml), S5 (details, profiles).
import QtQuick

QtObject {
    id: root

    // ── PowerBackend's interface ──
    readonly property bool isDouble: true
    readonly property var _bat: battery.data
    readonly property var _pow: power.data
    readonly property bool hasBattery: _bat.present === true
    readonly property real percentage: Number(_bat.percentage) || 0
    readonly property bool charging: _bat.charging === true
    readonly property int timeToEmpty: Number(_bat.timeToEmpty) || 0
    readonly property int timeToFull: Number(_bat.timeToFull) || 0
    readonly property bool pluggedIn: _bat.onBattery !== true
    readonly property var details: ({
        energyRate: Number(_bat.energyRate) || 0,
        health: _bat.health === undefined ? -1 : Number(_bat.health),
        cycleCount: _bat.cycleCount === undefined ? -1 : Number(_bat.cycleCount),
        state: String(_bat.state || (charging ? "charging" : pluggedIn ? "full" : "discharging"))
    })
    readonly property string profile: String(_pow.profile || "balanced")
    readonly property bool hasPerformance: _pow.performance !== false
    function setProfile(name: string): void { power.update(d => { d.profile = name; }); }
    function refresh(): void {}

    // ── The double ──
    readonly property HardwareFile battery: HardwareFile { name: "aptus-test-battery.json" }
    readonly property HardwareFile power: HardwareFile { name: "aptus-test-power.json" }
}
