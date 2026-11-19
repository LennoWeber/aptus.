.pragma library
// A QR code encoder (ISO/IEC 18004:2015) for the Wi-Fi share of surfaces/deck.md §8: generated
// locally, nothing leaves the machine. Byte mode (UTF-8), error correction level M, versions
// 1–10 (up to 213 bytes), the eight masks scored by the four penalty rules. Tested by
// tests/qml/tst_deck_qr.qml, which decodes the matrices back. A payload longer than 213 bytes
// (possible only with a long SSID and password made mostly of escaped characters) gives null: the
// Share view says "Too long for a QR code" instead.
//
// A QR matrix: { version: 1..10, size: 17 + 4 × version, mask: 0..7,
//   modules: [size × size] bool, row-major (true = dark) }.
//
// The Wi-Fi payload (the ZXing convention phones read):
//   "WIFI:T:<WPA | WEP | nopass>;S:<ssid>;P:<password>;H:<true | (empty)>;;"
//   with \ ; , : " escaped by a backslash; P is left out for an open network, H:true; only for a
//   hidden one. WPA3 (SAE) networks
//   also say T:WPA: the Wi-Fi Alliance's URI format uses WPA for every personal mode, and phone
//   cameras that know no "SAE" still join.

// Level M per version 1–10: [total codewords, EC codewords per block, blocks in group 1, data
// codewords per block in group 1, blocks in group 2, data codewords per block in group 2].
var M_BLOCKS = [null,
    [26, 10, 1, 16, 0, 0], [44, 16, 1, 28, 0, 0], [70, 26, 1, 44, 0, 0], [100, 18, 2, 32, 0, 0],
    [134, 24, 2, 43, 0, 0], [172, 16, 4, 27, 0, 0], [196, 18, 4, 31, 0, 0], [242, 22, 2, 38, 2, 39],
    [292, 22, 3, 36, 2, 37], [346, 26, 4, 43, 1, 44]]
// Alignment pattern centres per version.
var ALIGNMENT = [null, [], [6, 18], [6, 22], [6, 26], [6, 30], [6, 34], [6, 22, 38], [6, 24, 42],
                 [6, 26, 46], [6, 28, 50]]
// Level M's two format bits (00).
var EC_M_BITS = 0
var MAX_VERSION = 10

// The matrix of `text` (UTF-8, byte mode, level M, the smallest version that holds it, the best
// mask), or null when it is empty or does not fit version 10.
function encode(text) {
    invariant(typeof text === "string", "QR text is not a string")
    var bytes = utf8(text)
    if (bytes.length === 0) return null
    var version = 0
    for (var v = 1; v <= MAX_VERSION; v++) if (capacity(v) >= bytes.length) { version = v; break }
    if (version === 0) return null
    var m = base(version)
    placeData(m, interleave(dataCodewords(bytes, version), version))
    var best = -1, bestScore = Infinity
    for (var mask = 0; mask <= 7; mask++) {
        applyMask(m, mask)
        drawFormat(m, mask)
        var score = penalty(m.modules, m.size)
        if (score < bestScore) { bestScore = score; best = mask }
        applyMask(m, mask)                                   // undo
    }
    applyMask(m, best)
    drawFormat(m, best)
    return { version: version, size: m.size, mask: best, modules: m.modules }
}
// UTF-8 bytes of a string.
function utf8(text) {
    var out = []
    for (var i = 0; i < text.length; i++) {
        var c = text.charCodeAt(i)
        if (c >= 0xd800 && c <= 0xdbff && i + 1 < text.length) {
            var d = text.charCodeAt(i + 1)
            if (d >= 0xdc00 && d <= 0xdfff) { c = 0x10000 + ((c - 0xd800) << 10) + (d - 0xdc00); i++ }
        }
        if (c < 0x80) out.push(c)
        else if (c < 0x800) out.push(0xc0 | (c >> 6), 0x80 | (c & 63))
        else if (c < 0x10000) out.push(0xe0 | (c >> 12), 0x80 | ((c >> 6) & 63), 0x80 | (c & 63))
        else out.push(0xf0 | (c >> 18), 0x80 | ((c >> 12) & 63), 0x80 | ((c >> 6) & 63), 0x80 | (c & 63))
    }
    return out
}
// The data codewords of a version at level M.
function dataLength(version) { var b = M_BLOCKS[version]; return b[2] * b[3] + b[4] * b[5] }
// The bits of byte mode's character count (8 below version 10, 16 from it).
function countBits(version) { return version < 10 ? 8 : 16 }
// The data bytes a version holds at level M (byte mode's header taken off).
function capacity(version) {
    invariant(version >= 1 && version <= MAX_VERSION, "version out of range: " + version)
    return Math.floor((dataLength(version) * 8 - 4 - countBits(version)) / 8)
}
// The data codewords: mode, count, bytes, terminator, padding to the version's data length.
function dataCodewords(bytes, version) {
    invariant(version >= 1 && version <= MAX_VERSION, "version out of range: " + version)
    invariant(bytes.length <= capacity(version), "too many bytes for version " + version)
    var bits = []
    var put = function (value, n) { for (var i = n - 1; i >= 0; i--) bits.push((value >>> i) & 1) }
    put(4, 4)                                                 // byte mode 0100
    put(bytes.length, countBits(version))
    for (var i = 0; i < bytes.length; i++) put(bytes[i], 8)
    var room = dataLength(version) * 8
    put(0, Math.min(4, room - bits.length))                   // terminator
    while (bits.length % 8 !== 0) bits.push(0)
    var out = []
    for (var j = 0; j < bits.length; j += 8) {
        var b = 0
        for (var k = 0; k < 8; k++) b = (b << 1) | bits[j + k]
        out.push(b)
    }
    for (var p = 0; out.length < dataLength(version); p++) out.push(p % 2 === 0 ? 0xec : 0x11)
    return out
}
// The `ecLength` Reed–Solomon codewords of `data` (GF(256), polynomial 0x11d).
function reedSolomon(data, ecLength) {
    invariant(ecLength > 0 && ecLength <= 30, "EC length out of range")
    var divisor = [], i, j
    for (i = 0; i < ecLength - 1; i++) divisor.push(0)
    divisor.push(1)
    var root = 1
    for (i = 0; i < ecLength; i++) {
        for (j = 0; j < ecLength; j++) {
            divisor[j] = gfMul(divisor[j], root)
            if (j + 1 < ecLength) divisor[j] ^= divisor[j + 1]
        }
        root = gfMul(root, 2)
    }
    var rest = []
    for (i = 0; i < ecLength; i++) rest.push(0)
    for (i = 0; i < data.length; i++) {
        var factor = data[i] ^ rest.shift()
        rest.push(0)
        for (j = 0; j < ecLength; j++) rest[j] ^= gfMul(divisor[j], factor)
    }
    return rest
}
// GF(256) multiplication.
function gfMul(a, b) {
    invariant(a >= 0 && a < 256 && b >= 0 && b < 256, "not GF(256) elements")
    var z = 0
    for (var i = 7; i >= 0; i--) {
        z = (z << 1) ^ ((z >>> 7) * 0x11d)
        z ^= ((b >>> i) & 1) * a
    }
    return z
}
// Data codewords split into blocks, their EC added, both interleaved (the final sequence).
function interleave(data, version) {
    invariant(version >= 1 && version <= MAX_VERSION, "version out of range: " + version)
    invariant(data.length === M_BLOCKS[version][2] * M_BLOCKS[version][3] + M_BLOCKS[version][4] * M_BLOCKS[version][5],
              "wrong data length for version " + version)
    var b = M_BLOCKS[version], blocks = [], ecs = [], at = 0, i, k
    for (i = 0; i < b[2] + b[4]; i++) {
        var len = i < b[2] ? b[3] : b[5]
        var block = data.slice(at, at + len)
        at += len
        blocks.push(block)
        ecs.push(reedSolomon(block, b[1]))
    }
    var out = [], longest = Math.max(b[3], b[5])
    for (k = 0; k < longest; k++)
        for (i = 0; i < blocks.length; i++) if (k < blocks[i].length) out.push(blocks[i][k])
    for (k = 0; k < b[1]; k++)
        for (i = 0; i < ecs.length; i++) out.push(ecs[i][k])
    return out
}
// An empty matrix with the function patterns placed: { size, modules, reserved } (reserved:
// function, format and version modules).
function base(version) {
    invariant(version >= 1 && version <= MAX_VERSION, "version out of range: " + version)
    var size = 17 + 4 * version, n = size * size, modules = [], reserved = [], i, j
    for (i = 0; i < n; i++) { modules.push(false); reserved.push(false) }
    var m = { version: version, size: size, modules: modules, reserved: reserved }
    for (i = 0; i < size; i++) { setFn(m, 6, i, i % 2 === 0); setFn(m, i, 6, i % 2 === 0) }   // timing
    finder(m, 3, 3); finder(m, 3, size - 4); finder(m, size - 4, 3)
    var a = ALIGNMENT[version], last = a.length - 1
    for (i = 0; i < a.length; i++)
        for (j = 0; j < a.length; j++) {
            if ((i === 0 && j === 0) || (i === 0 && j === last) || (i === last && j === 0)) continue
            for (var dr = -2; dr <= 2; dr++)
                for (var dc = -2; dc <= 2; dc++)
                    setFn(m, a[i] + dr, a[j] + dc, Math.max(Math.abs(dr), Math.abs(dc)) !== 1)
        }
    drawFormat(m, 0)                                          // reserves the format modules
    if (version >= 7) {
        var bits = versionBits(version)
        for (i = 0; i < 18; i++) {
            var dark = ((bits >>> i) & 1) === 1, x = size - 11 + i % 3, y = Math.floor(i / 3)
            setFn(m, y, x, dark)                              // top right
            setFn(m, x, y, dark)                              // bottom left
        }
    }
    return m
}
function setFn(m, r, c, dark) { m.modules[r * m.size + c] = dark; m.reserved[r * m.size + c] = true }
function finder(m, r, c) {
    for (var dr = -4; dr <= 4; dr++)
        for (var dc = -4; dc <= 4; dc++) {
            var rr = r + dr, cc = c + dc, d = Math.max(Math.abs(dr), Math.abs(dc))
            if (rr >= 0 && rr < m.size && cc >= 0 && cc < m.size) setFn(m, rr, cc, d !== 2 && d !== 4)
        }
}
// Both copies of the format bits, and the dark module.
function drawFormat(m, mask) {
    var bits = formatBits(mask), s = m.size, i
    var bit = function (k) { return ((bits >>> k) & 1) === 1 }
    for (i = 0; i <= 5; i++) setFn(m, i, 8, bit(i))
    setFn(m, 7, 8, bit(6)); setFn(m, 8, 8, bit(7)); setFn(m, 8, 7, bit(8))
    for (i = 9; i < 15; i++) setFn(m, 8, 14 - i, bit(i))
    for (i = 0; i < 8; i++) setFn(m, 8, s - 1 - i, bit(i))
    for (i = 8; i < 15; i++) setFn(m, s - 15 + i, 8, bit(i))
    setFn(m, s - 8, 8, true)
}
// The codeword bits placed in the zig-zag order (into `matrix.modules`, skipping `reserved`).
function placeData(matrix, codewords) {
    invariant(codewords.length === M_BLOCKS[(matrix.size - 17) / 4][0], "not the version's codeword count")
    var s = matrix.size, i = 0, total = codewords.length * 8
    for (var right = s - 1; right >= 1; right -= 2) {
        if (right === 6) right = 5
        var upward = ((right + 1) & 2) === 0
        for (var vert = 0; vert < s; vert++)
            for (var j = 0; j < 2; j++) {
                var c = right - j, r = upward ? s - 1 - vert : vert, at = r * s + c
                if (matrix.reserved[at]) continue
                matrix.modules[at] = i < total ? ((codewords[i >>> 3] >>> (7 - (i & 7))) & 1) === 1 : false
                i++
            }
    }
}
// Every data module flipped where `mask` says so (applying it twice undoes it).
function applyMask(m, mask) {
    for (var r = 0; r < m.size; r++)
        for (var c = 0; c < m.size; c++) {
            var at = r * m.size + c
            if (!m.reserved[at] && maskBit(mask, r, c)) m.modules[at] = !m.modules[at]
        }
}
// Whether mask `mask` flips the module at row r, column c.
function maskBit(mask, r, c) {
    invariant(mask >= 0 && mask <= 7, "mask out of range")
    switch (mask) {
    case 0: return (r + c) % 2 === 0
    case 1: return r % 2 === 0
    case 2: return c % 3 === 0
    case 3: return (r + c) % 3 === 0
    case 4: return (Math.floor(r / 2) + Math.floor(c / 3)) % 2 === 0
    case 5: return (r * c) % 2 + (r * c) % 3 === 0
    case 6: return ((r * c) % 2 + (r * c) % 3) % 2 === 0
    default: return ((r + c) % 2 + (r * c) % 3) % 2 === 0
    }
}
// The 15 format bits of level M and `mask` (BCH, XOR 0x5412).
function formatBits(mask) {
    invariant(mask >= 0 && mask <= 7, "mask out of range")
    var data = (EC_M_BITS << 3) | mask, rem = data
    for (var i = 0; i < 10; i++) rem = (rem << 1) ^ ((rem >>> 9) * 0x537)
    return ((data << 10) | (rem & 0x3ff)) ^ 0x5412
}
// The 18 version bits (BCH; versions ≥ 7).
function versionBits(version) {
    invariant(version >= 7 && version <= MAX_VERSION, "no version bits below 7")
    var rem = version
    for (var i = 0; i < 12; i++) rem = (rem << 1) ^ ((rem >>> 11) * 0x1f25)
    return (version << 12) | (rem & 0xfff)
}
// The four penalty rules' sum of a finished matrix.
function penalty(modules, size) {
    var score = 0, r, c, dark = 0
    var at = function (row, col, byColumn) { return byColumn ? modules[col * size + row] : modules[row * size + col] }
    for (var pass = 0; pass < 2; pass++) {
        var byColumn = pass === 1
        for (r = 0; r < size; r++) {
            var colour = false, run = 0, history = [0, 0, 0, 0, 0, 0, 0]
            for (c = 0; c < size; c++) {
                if (at(r, c, byColumn) === colour) {
                    run++
                    if (run === 5) score += 3
                    else if (run > 5) score++
                } else {
                    addHistory(history, run, size)
                    if (!colour) score += 40 * finderLike(history)
                    colour = at(r, c, byColumn)
                    run = 1
                }
            }
            if (colour) { addHistory(history, run, size); run = 0 }
            addHistory(history, run + size, size)
            score += 40 * finderLike(history)
        }
    }
    for (r = 0; r < size - 1; r++)
        for (c = 0; c < size - 1; c++) {
            var x = modules[r * size + c]
            if (x === modules[r * size + c + 1] && x === modules[(r + 1) * size + c] && x === modules[(r + 1) * size + c + 1]) score += 3
        }
    for (var i = 0; i < modules.length; i++) if (modules[i]) dark++
    var total = size * size
    score += 10 * Math.max(0, Math.ceil(Math.abs(dark * 20 - total * 10) / total) - 1)
    return score
}
function addHistory(history, run, size) {
    if (history[0] === 0) run += size                         // the light border before the first run
    history.pop()
    history.unshift(run)
}
// Count of 1:1:3:1:1 patterns with four light modules on one side in the run history.
function finderLike(h) {
    var n = h[1]
    var core = n > 0 && h[2] === n && h[3] === n * 3 && h[4] === n && h[5] === n
    return (core && h[0] >= n * 4 && h[6] >= n ? 1 : 0) + (core && h[6] >= n * 4 && h[0] >= n ? 1 : 0)
}
// The Wi-Fi payload of the header comment; security: "WPA" (network.js psk, sae) | "WEP" (wep) |
// "nopass" (open, owe); an 802.1X network is not shared (network.js parseShare gives null).
function wifiPayload(ssid, security, password, hidden) {
    invariant(typeof ssid === "string" && ssid !== "", "no SSID")
    invariant(security === "WPA" || security === "WEP" || security === "nopass", "unknown QR security " + security)
    invariant(security === "nopass" || (typeof password === "string" && password !== ""), "a secured network without its password")
    return "WIFI:T:" + security + ";S:" + escapeField(ssid) + ";" + (security === "nopass" ? "" : "P:" + escapeField(password) + ";")
        + (hidden ? "H:true;" : "") + ";"
}
// A payload field escaped (\ ; , : ").
function escapeField(text) { return String(text).replace(/([\\;,:"])/g, "\\$1") }

// Invariants (phase 6): they throw "qr invariant: …".
function invariant(cond, message) { if (!cond) throw new Error("qr invariant: " + message) }
// The tables agree with themselves: every version's blocks add up to its total, the sizes grow,
// alignment centres end at size − 7.
function checkTables() {
    for (var v = 1; v <= MAX_VERSION; v++) {
        var b = M_BLOCKS[v]
        invariant(b[2] * (b[3] + b[1]) + b[4] * (b[5] + b[1]) === b[0], "M_BLOCKS of version " + v + " do not add up")
        invariant(b[4] === 0 || b[5] === b[3] + 1, "group 2 of version " + v + " is not one longer")
        var a = ALIGNMENT[v]
        invariant(v === 1 ? a.length === 0 : a[0] === 6 && a[a.length - 1] === 17 + 4 * v - 7, "alignment of version " + v)
    }
}
// A matrix: its size fits its version, every module is a bool, the three finder patterns' centres
// are dark and their separators light.
function checkMatrix(m) {
    invariant(m && m.version >= 1 && m.version <= MAX_VERSION && m.size === 17 + 4 * m.version, "matrix size")
    invariant(m.mask >= 0 && m.mask <= 7, "matrix mask")
    invariant(Array.isArray(m.modules) && m.modules.length === m.size * m.size, "matrix modules")
    invariant(m.modules.every(function (b) { return typeof b === "boolean" }), "a module that is not a bool")
    var s = m.size, at = function (r, c) { return m.modules[r * s + c] }
    invariant(at(3, 3) && at(3, s - 4) && at(s - 4, 3), "finder centres")
    invariant(!at(7, 7) && !at(7, s - 8) && !at(s - 8, 7), "finder separators")
}
