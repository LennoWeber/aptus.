// surfaces/deck/js/qr.js: the encoder against ISO/IEC 18004 vectors (format and version BCH
// codes, a Reed–Solomon block of the standard's "HELLO WORLD" example) and decoded back: format
// bits read and checked, the mask removed, codewords read in zig-zag order, every block's
// Reed–Solomon syndromes zero, byte mode read back to the same text.
import QtQuick
import QtTest
import "../../shell/surfaces/deck/js/qr.js" as Q

TestCase {
    name: "deckqr"

    // ── a small decoder ─────────────────────────────────────────────────────────────────────────
    function formatOf(m) {
        const s = m.size, bit = (r, c) => m.modules[r * s + c] ? 1 : 0
        let bits = 0
        const pos = []
        for (let i = 0; i <= 5; i++) pos.push([i, 8])
        pos.push([7, 8], [8, 8], [8, 7])
        for (let i = 9; i < 15; i++) pos.push([8, 14 - i])
        for (let i = 0; i < 15; i++) bits |= bit(pos[i][0], pos[i][1]) << i
        let second = 0
        for (let i = 0; i < 8; i++) second |= bit(8, s - 1 - i) << i
        for (let i = 8; i < 15; i++) second |= bit(s - 15 + i, 8) << i
        compare(second, bits, "both format copies agree")
        const data = (bits ^ 0x5412) >> 10
        compare(Q.formatBits(data & 7), bits, "a valid BCH format word")
        compare(data >> 3, 0, "level M")
        return data & 7
    }
    function decode(m) {
        const mask = formatOf(m), b = Q.base(m.version), s = m.size
        let free = 0
        for (let i = 0; i < s * s; i++) if (!b.reserved[i]) free++
        const total = Q.M_BLOCKS[m.version][0], remainder = m.version === 1 || m.version >= 7 ? 0 : 7
        compare(free, total * 8 + remainder, "data modules of version " + m.version)
        const bits = []
        for (let right = s - 1; right >= 1; right -= 2) {
            if (right === 6) right = 5
            const upward = ((right + 1) & 2) === 0
            for (let v = 0; v < s; v++)
                for (let j = 0; j < 2; j++) {
                    const c = right - j, r = upward ? s - 1 - v : v, at = r * s + c
                    if (b.reserved[at]) continue
                    bits.push((m.modules[at] !== Q.maskBit(mask, r, c)) ? 1 : 0)
                }
        }
        const words = []
        for (let i = 0; i < total; i++) {
            let w = 0
            for (let k = 0; k < 8; k++) w = (w << 1) | bits[i * 8 + k]
            words.push(w)
        }
        // de-interleave and check every block's syndromes
        const t = Q.M_BLOCKS[m.version], n = t[2] + t[4], blocks = []
        for (let i = 0; i < n; i++) blocks.push({ data: [], ec: [] })
        let at = 0
        for (let k = 0; k < Math.max(t[3], t[5]); k++)
            for (let i = 0; i < n; i++) if (k < (i < t[2] ? t[3] : t[5])) blocks[i].data.push(words[at++])
        for (let k = 0; k < t[1]; k++) for (let i = 0; i < n; i++) blocks[i].ec.push(words[at++])
        let data = []
        for (const blk of blocks) {
            const all = blk.data.concat(blk.ec)
            let alpha = 1
            for (let i = 0; i < t[1]; i++) {
                let sum = 0
                for (const c of all) sum = Q.gfMul(sum, alpha) ^ c
                compare(sum, 0, "syndrome " + i)
                alpha = Q.gfMul(alpha, 2)
            }
            data = data.concat(blk.data)
        }
        // byte mode
        const dbits = []
        for (const w of data) for (let k = 7; k >= 0; k--) dbits.push((w >> k) & 1)
        let p = 0
        const read = n => { let v = 0; for (let i = 0; i < n; i++) v = (v << 1) | dbits[p++]; return v }
        compare(read(4), 4, "byte mode")
        const count = read(m.version < 10 ? 8 : 16)
        let pct = ""
        for (let i = 0; i < count; i++) pct += "%" + (0x100 + read(8)).toString(16).slice(1)
        return decodeURIComponent(pct)
    }

    // ── tests ───────────────────────────────────────────────────────────────────────────────────
    function test_standard_vectors() {
        compare(Q.formatBits(0).toString(2), "101010000010010")               // M, mask 0
        compare(Q.formatBits(5).toString(2), "100000011001110")
        compare(Q.formatBits(7).toString(2), "100101010100000")
        compare(Q.versionBits(7), 0x07c94)
        compare(Q.versionBits(10), 0x0a4d3)
        compare(Q.reedSolomon([32, 91, 11, 120, 209, 114, 220, 77, 67, 64, 236, 17, 236, 17, 236, 17], 10),
                [196, 35, 39, 119, 235, 215, 231, 226, 93, 23])
        compare(Q.capacity(1), 14)
        compare(Q.capacity(10), 213)
    }
    function test_round_trips_across_versions() {
        const texts = ["WIFI:T:nopass;S:Cafe;;", "WIFI:T:WPA;S:Home;P:correct horse battery staple;;",
                       "WIFI:T:WPA;S:Café ☕ \\;net;P:" + "x".repeat(60) + ";H:true;;", "y".repeat(150), "z".repeat(213)]
        const versions = []
        for (const t of texts) {
            const m = Q.encode(t)
            Q.checkMatrix(m)
            versions.push(m.version)
            compare(decode(m), t)
        }
        verify(versions.indexOf(10) >= 0 && versions[0] <= 2, "versions " + versions)
    }
    function test_limits() {
        compare(Q.encode(""), null)
        compare(Q.encode("z".repeat(214)), null)
        compare(Q.encode("ä".repeat(107)), null, "214 bytes")
        compare(Q.utf8("€😀"), [0xe2, 0x82, 0xac, 0xf0, 0x9f, 0x98, 0x80])
    }
    function test_wifi_payload() {
        compare(Q.wifiPayload("My;Net", "WPA", "p\\w:\"x", false), "WIFI:T:WPA;S:My\\;Net;P:p\\\\w\\:\\\"x;;")
        compare(Q.wifiPayload("Attic", "WEP", "abcde", true), "WIFI:T:WEP;S:Attic;P:abcde;H:true;;")
        compare(Q.wifiPayload("Cafe", "nopass", "", false), "WIFI:T:nopass;S:Cafe;;")
    }
    function test_mask_choice_is_the_lowest_penalty() {
        const text = "WIFI:T:WPA;S:Home;P:secret;;", m = Q.encode(text)
        const scores = []
        for (let k = 0; k <= 7; k++) {
            const b = Q.base(m.version)
            Q.placeData(b, Q.interleave(Q.dataCodewords(Q.utf8(text), m.version), m.version))
            Q.applyMask(b, k)
            Q.drawFormat(b, k)
            scores.push(Q.penalty(b.modules, b.size))
        }
        compare(scores[m.mask], Math.min.apply(null, scores))
    }
}
