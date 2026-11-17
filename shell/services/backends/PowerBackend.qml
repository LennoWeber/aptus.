// The Power service's backend: Quickshell.Services.UPower (S3's display device, S5's battery
// details and PowerProfiles), read here; the profile is the only write. Never loaded under
// APTUS_TEST: PowerDouble (services/doubles) has the same interface.
// Owner: S3 (the battery, moved here from Power.qml unchanged), S5 (details, profiles).
import QtQuick
import Quickshell.Io
import Quickshell.Services.UPower
import "../js/power.js" as P

QtObject {
    id: root

    // ── The interface (PowerDouble has the same) ──
    readonly property bool isDouble: false
    readonly property var dev: UPower.displayDevice
    readonly property bool hasBattery: !!dev && dev.isLaptopBattery && dev.isPresent
    // UPower gives 0..1
    readonly property real percentage: dev ? dev.percentage * 100 : 0
    readonly property bool charging: !!dev && (dev.state === UPowerDeviceState.Charging || dev.state === UPowerDeviceState.PendingCharge)
    readonly property int timeToEmpty: dev ? Math.round(dev.timeToEmpty) : 0
    readonly property int timeToFull: dev ? Math.round(dev.timeToFull) : 0
    readonly property bool pluggedIn: !UPower.onBattery
    // Battery details (power.js details) of the laptop battery itself (the display device has no
    // health); the cycle count from sysfs (UPower has none).
    readonly property var details: P.detailsOf(_battery, _enums, _cycleCount)
    readonly property string profile: PowerProfiles.profile === PowerProfile.PowerSaver ? "power-saver"
        : PowerProfiles.profile === PowerProfile.Performance ? "performance" : "balanced"
    readonly property bool hasPerformance: PowerProfiles.hasPerformanceProfile
    function setProfile(name: string): void {
        PowerProfiles.profile = name === "power-saver" ? PowerProfile.PowerSaver
                              : name === "performance" ? PowerProfile.Performance : PowerProfile.Balanced;
    }
    // Read the cycle count again (the Power page opens; sysfs sends no change).
    function refresh(): void { if (_cycles.path !== "") _cycles.reload(); }

    // ── The module side ──
    readonly property var _battery: UPower.devices.values.find(d => d.isLaptopBattery && d.isPresent) || null
    readonly property string _nativePath: _battery ? String(_battery.nativePath) : ""
    readonly property int _cycleCount: _cycleText === "" ? -1 : P.parseCycles(_cycleText)
    property string _cycleText: ""
    readonly property var _enums: ({ state: { Unknown: UPowerDeviceState.Unknown, Charging: UPowerDeviceState.Charging,
                                              Discharging: UPowerDeviceState.Discharging, Empty: UPowerDeviceState.Empty,
                                              FullyCharged: UPowerDeviceState.FullyCharged,
                                              PendingCharge: UPowerDeviceState.PendingCharge,
                                              PendingDischarge: UPowerDeviceState.PendingDischarge } })
    readonly property FileView _cycles: FileView {
        path: /^[A-Za-z0-9_-]+$/.test(root._nativePath) ? "/sys/class/power_supply/" + root._nativePath + "/cycle_count" : ""
        printErrors: false
        onLoaded: root._cycleText = text()
        onLoadFailed: root._cycleText = ""
    }
}
