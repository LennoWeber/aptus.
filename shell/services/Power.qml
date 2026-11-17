pragma Singleton
// Power: battery and power profile.
// Owner: S3 (battery), S5 (profiles).
import QtQuick
import Quickshell
import qs.core
import "backends"
import "doubles"
import "js/power.js" as P
import "js/notifications.js" as N
import "js/status.js" as S

Singleton {
    id: root

    // profiles this machine offers ("power-saver", "balanced", "performance")
    readonly property var profiles: _src ? P.profileIds(_src.hasPerformance) : []

    // ── S5: the Deck's Power tile, power row and Power page (surfaces/deck.md §3, §6, §8, §11) ──
    // The profiles daemon (tuned-ppd here) answers on the system bus (power.js PROFILE_BUS_NAMES);
    // false: the Power tile shows "Unavailable" and is disabled.
    property bool profilesAvailable: false
    // Battery details (power.js details).
    readonly property var details: _src ? _src.details : ({ energyRate: 0, health: -1, cycleCount: -1, state: "unknown" })

    // Wave-2 review (the battery toasts' e2e test): under APTUS_TEST the battery is a double, read
    // from the test's file ($APTUS_SYSFS/aptus-test-battery.json, tests/e2e/fakehw.py: { present,
    // percentage, charging, onBattery }), never the laptop's UPower (a real low battery would toast
    // in a test). No file: no battery, on AC.
    readonly property bool testDouble: Paths.test
    // The source, chosen once: PowerBackend (UPower, read only but for the profile), or under
    // APTUS_TEST PowerDouble (the test's files); both have PowerBackend.qml's interface.
    readonly property var _src: testDouble ? double.item : upower.item
    // Invariant (phase 6, review: an allowlist): a test shell never changes the power profile: under
    // APTUS_TEST only the double takes setProfile; otherwise refused and logged.
    function _refused(what: string): bool {
        if (!Paths.test) return false;
        if (_src && _src.isDouble === true && !upower.item) return false;
        Log.error("service.power", what + " refused in a test (no double, or the UPower backend loaded)");
        return true;
    }
    readonly property bool hasBattery: !!_src && _src.hasBattery
    // 0..100
    readonly property real percentage: _src ? _src.percentage : 0
    readonly property bool charging: !!_src && _src.charging
    // s
    readonly property int timeToEmpty: _src ? _src.timeToEmpty : 0
    // s
    readonly property int timeToFull: _src ? _src.timeToFull : 0
    // "power-saver" | "balanced" | "performance" (the battery tooltip, the Deck)
    readonly property string profile: _src ? _src.profile : "balanced"
    // The service works (S3: battery; also on a desktop without a battery).
    readonly property bool available: true
    // On AC (charging, or full on the charger).
    readonly property bool pluggedIn: _src ? _src.pluggedIn : true
    onPercentageChanged: _checkBattery()
    onPluggedInChanged: _pluggedChanged()

    // The battery toasts (05 §8): the warn toast was shown in this discharge; the crit toast's
    // passive entry (dismissed when plugged in).
    property bool _warned: false
    property int _critToast: 0
    // A profile, when the daemon runs and offers it (Spotlight, the Power page).
    function setProfile(name: string): void {
        if (_refused("setProfile") || !_src) return;
        if (!profilesAvailable || profiles.indexOf(name) < 0) { Log.info("service.power", "setProfile " + name + ": not offered"); return; }
        _src.setProfile(name);
    }
    // The Power tile: saver → balanced → performance (power.js next).
    function cycleProfile(): void { if (_src) setProfile(P.next(profile, _src.hasPerformance)); }
    // Ask the bus whether the profiles daemon runs (at start and when the Deck opens), through
    // busctl (the fake under APTUS_TEST); both of the daemon's bus names count. Also re-reads the
    // battery's cycle count.
    function refreshDaemon(): void {
        if (_src) _src.refresh();
        const ask = i => Apps.tool("busctl", P.ownerArgs(P.PROFILE_BUS_NAMES[i]), (out, err, code) => {
            if (code === 0 && P.parseOwner(out)) { profilesAvailable = true; return; }
            if (code === 127) Log.info("service.power", "busctl is not installed");
            if (code !== 127 && i + 1 < P.PROFILE_BUS_NAMES.length) ask(i + 1);
            else profilesAvailable = false;
        });
        ask(0);
    }

    // The battery toasts of 05 §8: warn once at ≤ 15 %, crit at ≤ 7 % until plugged in.
    function _checkBattery(): void {
        if (!hasBattery || pluggedIn) return;
        const b = Tokens.surfaces.bar, p = Math.round(percentage);
        // Found in review: own keys (one key let the warn toast replace the crit one in place) and
        // no warning after the crit toast (a start or resume at ≤ 7 %).
        if (p <= b.batteryCritPercent && _critToast === 0) {
            _warned = true;
            _critToast = SurfaceManager.post("toast", N.systemToast("Battery at " + p + " %", "Plug in now", "battery_alert", true, 0),
                                             N.CRITICAL_PRIORITY, "", "battery-crit");
        } else if (p <= b.batteryWarnPercent && !_warned) {
            _warned = true;
            SurfaceManager.post("toast", N.systemToast("Battery low · " + p + " %", "", "battery_alert", false,
                                                       Tokens.surfaces.toast.maxTimeoutMs), 0, "", "battery-low");
        }
    }
    // The charger was plugged in or out: plugged in → the event "Charging" (notch.md §7) and the
    // crit toast goes; a new discharge may warn again, at once when it starts low.
    function _pluggedChanged(): void {
        if (!hasBattery) return;
        if (!pluggedIn) { _checkBattery(); return; }
        if (_critToast) { SurfaceManager.dismiss(_critToast); _critToast = 0; }
        _warned = false;
        if (charging || percentage < 100) SurfaceManager.post("event", S.chargingEvent());
    }

    // UPower, never loaded under the test; the double only there.
    LazyLoader {
        id: upower
        active: !root.testDouble
        component: PowerBackend {}
    }
    LazyLoader {
        id: double
        active: root.testDouble
        component: PowerDouble {}
    }
    Component.onCompleted: refreshDaemon()
}
