// The Power service's backend: UPower's display device, the laptop battery and PowerProfiles
// (Quickshell.Services.UPower), read here, the profile written here. Never loaded under APTUS_TEST:
// PowerDouble (services/doubles) has the same interface. Whether the profiles daemon runs is asked
// of the bus by the service (busctl through Apps._tool, in tests too: the fake busctl answers from
// the power double's file).
// Owner: S3 (the battery, moved here from Power.qml unchanged), S5 (details, profiles).
import QtQuick
import Quickshell.Services.UPower

QtObject {
    id: root

    // ── The interface (PowerDouble has the same) ──
    readonly property bool hasBattery: false
    // 0..100
    readonly property real percentage: 0
    readonly property bool charging: false
    // s
    readonly property int timeToEmpty: 0
    readonly property int timeToFull: 0
    // On AC.
    readonly property bool pluggedIn: true
    // Battery details (power.js details).
    readonly property var details: ({ energyRate: 0, health: -1, cycleCount: -1, state: "unknown" })
    // "power-saver" | "balanced" | "performance"
    readonly property string profile: "balanced"
    // The performance profile is offered.
    readonly property bool hasPerformance: false
    function setProfile(name: string): void { throw new Error("not implemented"); }

    // ── The module side ──
    // The composite display device (S3's percentage, state and times) has no nativePath, energy
    // capacity or cycles: the details come from the laptop battery itself, the first of
    // UPower.devices with isLaptopBattery (null without one).
    readonly property var _battery: null
    // That battery's sysfs name (its nativePath, "BAT0"): cycle_count is read from sysfs.
    readonly property string _nativePath: ""
    property int _cycleCount: -1
}
