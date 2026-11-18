// services/js/nightlight.js: schedules (sunset, custom across midnight), the override until the
// next change, temperatures, and the hyprsunset IPC arguments.
import QtQuick
import QtTest
import "../../shell/services/js/nightlight.js" as NL

TestCase {
    name: "s5nightlight"

    function at(h, m) { return new Date(2026, 10, 17, h, m, 0, 0) }
    function custom(from, to) { return { schedule: "custom", temperature: 4000, from: from, to: to } }

    function test_a_test_shell_never_sends_to_the_real_session() {
        verify(NL.refused("", "real", true))
        verify(NL.refused("", "real", false))
        verify(NL.refused("real", "real", true), "its own signature is the real one")
        verify(NL.refused("nested", "", true), "the real one unknown")
        verify(!NL.refused("nested", "real", true))
        verify(!NL.refused("real", "", false), "the real session itself")
    }
    function test_parse_time() {
        compare(NL.parseTime("20:00"), 1200)
        compare(NL.parseTime("7:05"), 425)
        compare(NL.parseTime("24:00"), -1)
        compare(NL.parseTime("ab"), -1)
    }
    function test_custom_across_midnight() {
        let p = NL.planAt(at(21, 0), custom("20:00", "07:00"), null)
        verify(p.scheduled)
        compare(p.next.getTime(), new Date(2026, 10, 18, 7, 0).getTime())
        compare(p.nextStart.getTime(), new Date(2026, 10, 18, 20, 0).getTime())
        p = NL.planAt(at(6, 0), custom("20:00", "07:00"), null)
        verify(p.scheduled)
        compare(p.next.getTime(), at(7, 0).getTime())
        p = NL.planAt(at(12, 0), custom("20:00", "07:00"), null)
        verify(!p.scheduled)
        compare(p.next.getTime(), at(20, 0).getTime())
        compare(p.nextStart.getTime(), at(20, 0).getTime())
    }
    function test_custom_within_a_day_and_equal_times() {
        verify(NL.planAt(at(14, 0), custom("13:00", "15:00"), null).scheduled)
        verify(!NL.planAt(at(16, 0), custom("13:00", "15:00"), null).scheduled)
        compare(NL.planAt(at(16, 0), custom("13:00", "13:00"), null).next, null)
        compare(NL.planAt(at(16, 0), { schedule: "off" }, null), { scheduled: false, next: null, nextStart: null })
    }
    function test_sunset_without_location_uses_7_and_19() {
        const p = NL.planAt(at(12, 0), { schedule: "sunset" }, null)
        verify(!p.scheduled)
        compare(p.next.getTime(), at(19, 0).getTime())
        verify(NL.planAt(at(20, 0), { schedule: "sunset" }, null).scheduled)
        verify(NL.planAt(at(5, 0), { schedule: "sunset" }, null).scheduled)
    }
    function test_sunset_with_a_location() {
        const p = NL.planAt(at(12, 0), { schedule: "sunset" }, { lat: 52.52, lon: 13.40 })
        verify(!p.scheduled)
        verify(p.next.getHours() >= 15 && p.next.getHours() <= 17, "Berlin sunset in November: " + p.next)
    }
    function test_override_until_the_next_change() {
        const plan = NL.planAt(at(12, 0), custom("20:00", "07:00"), null)
        const o = NL.overrideFor(true, plan)
        compare(o, { on: true, until: at(20, 0).getTime() })
        verify(NL.activeAt(plan, o, at(13, 0).getTime()))
        verify(!NL.activeAt(plan, o, at(20, 0).getTime()), "the override ends at the scheduled change")
        compare(NL.overrideFor(false, plan), null, "the plan says off already")
        const off = NL.planAt(at(12, 0), { schedule: "off" }, null)
        compare(NL.overrideFor(true, off), { on: true, until: 0 })
        verify(NL.holds({ on: true, until: 0 }, 1e15))
        verify(!NL.holds(null, 0))
    }
    function test_temperature_and_ipc() {
        compare(NL.clampTemperature(3949, 100), 3900)
        compare(NL.clampTemperature(1000, 100), 2500)
        compare(NL.clampTemperature(9000, 100), 6000)
        compare(NL.hyprctlArgs("abc_1", 4000), ["-i", "abc_1", "hyprsunset", "temperature", "4000"])
        compare(NL.hyprctlArgs("abc_1", 0), ["-i", "abc_1", "hyprsunset", "identity"])
        compare(NL.probeArgs("abc_1"), ["-i", "abc_1", "hyprsunset", "temperature"])
        verify(NL.answers("6000\n"))
        verify(!NL.answers("Couldn't connect to /run/user/1000/hypr/x/.hyprsunset.sock. (3)"))
    }
}
