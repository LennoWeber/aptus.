// services/js/power.js (profiles, battery details, the daemon check) and services/js/ddc.js
// (ddcutil's arguments and output).
import QtQuick
import QtTest
import "../../shell/services/js/power.js" as PW
import "../../shell/services/js/ddc.js" as DDC

TestCase {
    name: "s5power"

    readonly property var enums: ({ state: { Unknown: 0, Charging: 1, Discharging: 2, Empty: 3, FullyCharged: 4,
                                             PendingCharge: 5, PendingDischarge: 6 } })

    function test_profile_cycle() {
        compare(PW.next("power-saver", true), "balanced")
        compare(PW.next("balanced", true), "performance")
        compare(PW.next("performance", true), "power-saver")
        compare(PW.next("balanced", false), "power-saver")
        compare(PW.next("performance", false), "power-saver", "an unoffered current profile cycles to the start")
        compare(PW.profileIds(false), ["power-saver", "balanced"])
        compare(PW.entry("performance").label, "Performance")
    }
    function test_details() {
        const d = PW.detailsOf({ changeRate: -8.43, healthPercentage: 93.4, healthSupported: true, state: 2 }, enums, 112)
        compare(d, { energyRate: 8.4, health: 93, cycleCount: 112, state: "discharging" })
        compare(PW.detailsOf({ changeRate: 0, healthSupported: false, state: 4 }, enums, -1),
                { energyRate: 0, health: -1, cycleCount: -1, state: "full" })
        compare(PW.detailsOf(null, enums, 5).state, "unknown")
        compare(PW.stateOf(6, enums), "pending")
    }
    function test_daemon_check_and_cycles() {
        compare(PW.ownerArgs("org.freedesktop.UPower.PowerProfiles"),
                ["--system", "call", "org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus",
                 "NameHasOwner", "s", "org.freedesktop.UPower.PowerProfiles"])
        verify(PW.parseOwner("b true\n"))
        verify(!PW.parseOwner("b false\n"))
        verify(!PW.parseOwner(""))
        compare(PW.parseCycles("112\n"), 112)
        compare(PW.parseCycles("0\n"), -1)
        compare(PW.parseCycles(""), -1)
    }
    function test_ddc_detect_and_values() {
        const out = "Invalid display\n   I2C bus:  /dev/i2c-5\n   DRM connector: card1-eDP-1\n   EDID synopsis:\n\n"
                  + "Display 1\n   I2C bus:  /dev/i2c-7\n   DRM connector: card1-DP-1\n   Monitor: DEL:DELL U2720Q:ABC\n\n"
                  + "Phantom display\n   I2C bus:  /dev/i2c-8\n"
        compare(DDC.parseDetect(out), [{ bus: 7, connector: "DP-1", model: "DEL:DELL U2720Q:ABC", brightness: -1, max: 100 }])
        compare(DDC.parseGet("VCP 10 C 50 100\n"), { current: 50, max: 100 })
        compare(DDC.parseGet("VCP 10 ERR\n"), null)
        compare(DDC.getArgs(7), ["--bus", "7", "getvcp", "10", "--brief"])
        compare(DDC.setArgs(7, 40), ["--bus", "7", "setvcp", "10", "40"])
        compare(DDC.percentOf(60, 120), 50)
        compare(DDC.valueOf(50, 120), 60)
    }
}
