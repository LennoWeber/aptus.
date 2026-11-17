// S5's invariants (phase 6): broken input is refused before anything runs; the QR tables agree
// with themselves. The functions behind the checks come in phase 7; these tests hold already.
import QtQuick
import QtTest
import "../../shell/surfaces/deck/js/deck.js" as D
import "../../shell/surfaces/deck/js/pages.js" as P
import "../../shell/surfaces/deck/js/qr.js" as Q
import "../../shell/services/js/network.js" as N
import "../../shell/services/js/bluetooth.js" as B
import "../../shell/services/js/nightlight.js" as NL
import "../../shell/services/js/power.js" as PW
import "../../shell/services/js/ddc.js" as DDC
import "../../shell/services/js/sound.js" as S

TestCase {
    name: "s5invariants"

    // fn() throws an error whose message starts with `prefix`.
    function refuses(fn, prefix) {
        try { fn() } catch (e) {
            verify(String(e.message).indexOf(prefix) === 0, "expected '" + prefix + "…', got: " + e.message)
            return
        }
        fail("no error, expected " + prefix)
    }

    function test_bluetooth_lines_take_only_addresses_and_valid_pins() {
        refuses(() => B.pairLine("AA:BB:CC:DD:EE:FF\nremove AA:BB:CC:DD:EE:00"), "bluetooth invariant: not a BlueZ address")
        refuses(() => B.pairLine("AA:BB:CC:DD:EE"), "bluetooth invariant: not a BlueZ address")
        refuses(() => B.afterPairLines(""), "bluetooth invariant: not a BlueZ address")
        refuses(() => B.pinLine("12\n34", "pin"), "bluetooth invariant: not a valid pin")
        refuses(() => B.pinLine("1234567", "passkey"), "bluetooth invariant: not a valid passkey")
        refuses(() => B.pinLine("abc", "passkey"), "bluetooth invariant: not a valid passkey")
        refuses(() => B.pinLine("0000", "confirm"), "bluetooth invariant: not a PIN prompt")
        refuses(() => B.answerLine("yes"), "bluetooth invariant: the answer is not a bool")
        refuses(() => B.step({ phase: "dancing" }, null), "bluetooth invariant: unknown pairing phase")
        verify(B.ADDRESS.test("aa:bb:cc:dd:ee:ff") && !B.ADDRESS.test("aa:bb:cc:dd:ee:ff "))
    }
    function test_nightlight_never_builds_a_call_for_a_bad_signature_or_temperature() {
        refuses(() => NL.hyprctlArgs("", 4000), "nightlight invariant: not an instance signature")
        refuses(() => NL.hyprctlArgs("abc;rm", 4000), "nightlight invariant: not an instance signature")
        refuses(() => NL.hyprctlArgs("abc_1", 1000), "nightlight invariant: temperature out of range")
        refuses(() => NL.hyprctlArgs("abc_1", 4000.5), "nightlight invariant: temperature out of range")
        refuses(() => NL.probeArgs("a b"), "nightlight invariant: not an instance signature")
        refuses(() => NL.planAt(new Date(), { schedule: "always" }, null), "nightlight invariant: unknown schedule")
    }
    function test_network_refuses_bad_names_and_reasons() {
        refuses(() => N.attempt("", false, false, 1), "network invariant: not an SSID")
        refuses(() => N.attempt("x".repeat(33), false, false, 1), "network invariant: not an SSID")
        refuses(() => N.failed({ ssid: "a" }, "cosmic-rays"), "network invariant: unknown failure reason")
        refuses(() => N.failureText("nope"), "network invariant: unknown failure reason")
        refuses(() => N.secretLine("a\nb"), "network invariant: a password with a newline")
        refuses(() => N.vpnUpArgs(""), "network invariant: no VPN name")
        refuses(() => N.shareArgs(""), "network invariant: no connection name")
    }
    function test_small_libraries_refuse_out_of_range_values() {
        refuses(() => DDC.setArgs(-1, 50), "ddc invariant: not an I2C bus")
        refuses(() => DDC.setArgs(7, 1.5), "ddc invariant: not a VCP value")
        refuses(() => PW.ownerArgs("org.example.Evil"), "power invariant: not a profiles daemon name")
        refuses(() => PW.next("turbo", true), "power invariant: unknown profile")
        refuses(() => S.profileArgs(33, -1), "sound invariant: not a profile index")
    }
    function test_deck_rows_and_focus() {
        const rows = [{ id: "tiles0", kind: "tiles", section: "tiles", items: ["wifi", "power"] },
                      { id: "volume", kind: "slider", section: "sliders", items: ["volume"] },
                      { id: "power", kind: "power", section: "power", items: ["power"] },
                      { id: "footer", kind: "footer", section: "footer", items: ["settings", "lock"] }]
        D.checkRows(rows)                                       // "power" as a tile and the power row is fine
        D.checkFocus(rows, D.NO_FOCUS)
        D.checkFocus(rows, { row: "footer", item: "lock" })
        refuses(() => D.checkFocus(rows, { row: "footer", item: "wifi" }), "deck invariant: focus on nothing")
        refuses(() => D.checkRows([rows[1], rows[0]]), "deck invariant: sections out of order")
        refuses(() => D.checkRows([rows[0], rows[0]]), "deck invariant: row id missing or twice")
        refuses(() => D.checkRows([rows[0], { id: "tiles1", kind: "tiles", section: "tiles", items: ["wifi"] }]),
                "deck invariant: item in two rows")
        refuses(() => D.move(rows, D.NO_FOCUS, "sideways"), "deck invariant: unknown move")
        refuses(() => D.geometry(1920, 1080, 32, 6, { width: 2000 }), "deck invariant: the Deck is wider than the monitor")
        refuses(() => D.tiles({}, "wifi"), "deck invariant: the tile order is not a list of ids")
    }
    function test_page_sections_and_steppers() {
        const order = ["current", "known", "other", "more"]
        P.checkSections([{ id: "current", rows: [{ id: "wifi:Home", current: true }] },
                         { id: "more", rows: [{ id: "hidden" }] }], order)
        refuses(() => P.checkSections([{ id: "known", rows: [{ id: "wifi:a" }] }, { id: "current", rows: [{ id: "wifi:b" }] }], order),
                "pages invariant: section unknown or out of order")
        refuses(() => P.checkSections([{ id: "known", rows: [] }], order), "pages invariant: an empty section")
        refuses(() => P.checkSections([{ id: "current", rows: [{ id: "wifi:a", current: true }, { id: "wifi:b", current: true }] }], order),
                "pages invariant: two current networks")
        refuses(() => P.checkSections([{ id: "other", rows: [{ id: "hidden" }] }], order), "pages invariant: the hidden row outside")
        refuses(() => P.idleStepper("idle.dimAfter", "Dim", 270, {}), "pages invariant: not an idle stepper")
        refuses(() => P.idleStepper("idle.lockAfter", "Lock", 90.5, {}), "pages invariant: idle seconds not a whole number")
        refuses(() => P.stepIdle([5, 10], 5, 2), "pages invariant: a step is ±1")
    }
    function test_qr_tables_and_payload() {
        Q.checkTables()
        compare(Q.M_BLOCKS[10][2] * Q.M_BLOCKS[10][3] + Q.M_BLOCKS[10][4] * Q.M_BLOCKS[10][5], 216)   // 213 bytes + header
        refuses(() => Q.wifiPayload("Home", "WPA", "", false), "qr invariant: a secured network without its password")
        refuses(() => Q.wifiPayload("Home", "SAE", "pw", false), "qr invariant: unknown QR security")
        refuses(() => Q.interleave([1, 2, 3], 1), "qr invariant: wrong data length")
        refuses(() => Q.maskBit(8, 0, 0), "qr invariant: mask out of range")
        refuses(() => Q.versionBits(6), "qr invariant: no version bits below 7")
        refuses(() => Q.reedSolomon([], 31), "qr invariant: EC length out of range")
        refuses(() => Q.gfMul(256, 1), "qr invariant: not GF(256) elements")
    }
    function test_qr_matrix_check() {
        const m = Q.encode("WIFI:T:nopass;S:Cafe;;")
        Q.checkMatrix(m)
        const broken = (patch) => Object.assign({}, m, patch)
        refuses(() => Q.checkMatrix(broken({ size: 22 })), "qr invariant: matrix size")
        refuses(() => Q.checkMatrix(broken({ mask: 8 })), "qr invariant: matrix mask")
        const centre = m.modules.slice(); centre[3 * m.size + 3] = false
        refuses(() => Q.checkMatrix(broken({ modules: centre })), "qr invariant: finder centres")
        const separator = m.modules.slice(); separator[7 * m.size + 7] = true
        refuses(() => Q.checkMatrix(broken({ modules: separator })), "qr invariant: finder separators")
        const notBool = m.modules.slice(); notBool[100] = 1
        refuses(() => Q.checkMatrix(broken({ modules: notBool })), "qr invariant: a module that is not a bool")
    }
    // Valid input passes the checks (the review of phase 6: a check must never refuse it).
    function test_valid_input_passes() {
        compare(NL.hyprctlArgs("4a5b6c_1731850000_123456789", 0).slice(-1), ["identity"])
        compare(NL.hyprctlArgs("abc_1", 2500).slice(-1), ["2500"])
        compare(NL.hyprctlArgs("abc_1", 6000).slice(-1), ["6000"])
        compare(N.attempt("Café ☕", false, false, 1).ssid, "Café ☕")
        compare(B.pinLine("0000", "pin"), "0000")
        compare(B.pinLine("000000", "passkey"), "000000")
        compare(B.pairLine("AA:BB:CC:DD:EE:FF"), "pair AA:BB:CC:DD:EE:FF")
        compare(D.geometry(1920, 1080, 32, 6, { width: 400, maxHeightReserve: 48 }).x, 1514)
        compare(P.idleStepper("idle.lockAfter", "Lock", 0, { dimAfter: 0, lockAfter: 0, screenOffAfter: 0 }).text, "Never")
        compare(Q.wifiPayload("x", "nopass", "", false), "WIFI:T:nopass;S:x;;")
        compare(P.page(5), null)
        compare(D.sectionTarget("", []), null)
        compare(D.sectionTarget("toString", []), null)
        compare(N.securityClass("open"), "none")
    }
    function test_more_refusals() {
        refuses(() => N.attempt("ä".repeat(17), false, false, 1), "network invariant: not an SSID")   // 34 bytes
        refuses(() => N.securityClass("toString"), "network invariant: unknown security")
        refuses(() => D.checkRows([{ id: "x", kind: "tiles", section: "bogus", items: ["wifi"] }]), "deck invariant: unknown section")
        refuses(() => D.checkRows([{ id: "x", kind: "slider", section: "tiles", items: ["volume"] }]), "deck invariant: a slider row in section tiles")
        D.checkRows([{ id: "constructor", kind: "tiles", section: "tiles", items: ["toString"] }])      // no prototype keys
        refuses(() => B.step({ phase: "confirm" }, { kind: "dance" }), "bluetooth invariant: unknown agent event")
        refuses(() => DDC.getArgs(1.5), "ddc invariant: not an I2C bus")
        refuses(() => S.profilesOf(null, 1), "sound invariant: pw-dump output is not text")
        refuses(() => D.powerRow({}, { warn: 7, crit: 15 }), "deck invariant: battery thresholds out of order")
        refuses(() => D.focusMenu({ running: false }, []), "deck invariant: no focus durations")
        refuses(() => P.moveFocus([], "", 0), "pages invariant: a step is ±1")
        refuses(() => P.minutesText(-1), "pages invariant: negative minutes")
        compare(PW.ownerArgs("net.hadess.PowerProfiles").slice(-1), ["net.hadess.PowerProfiles"])
    }
}
