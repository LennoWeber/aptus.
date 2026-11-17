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
//   with \ ; , : " escaped by a backslash; P is left out for an open network. WPA3 (SAE) networks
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
    throw new Error("not implemented")
}
// UTF-8 bytes of a string.
function utf8(text) { throw new Error("not implemented") }
// The data bytes a version holds at level M (byte mode's header taken off).
function capacity(version) {
    invariant(version >= 1 && version <= MAX_VERSION, "version out of range: " + version)
    throw new Error("not implemented")
}
// The data codewords: mode, count, bytes, terminator, padding to the version's data length.
function dataCodewords(bytes, version) {
    invariant(version >= 1 && version <= MAX_VERSION, "version out of range: " + version)
    throw new Error("not implemented")
}
// The `ecLength` Reed–Solomon codewords of `data` (GF(256), polynomial 0x11d).
function reedSolomon(data, ecLength) {
    invariant(ecLength > 0 && ecLength <= 30, "EC length out of range")
    throw new Error("not implemented")
}
// GF(256) multiplication.
function gfMul(a, b) {
    invariant(a >= 0 && a < 256 && b >= 0 && b < 256, "not GF(256) elements")
    throw new Error("not implemented")
}
// Data codewords split into blocks, their EC added, both interleaved (the final sequence).
function interleave(data, version) {
    invariant(version >= 1 && version <= MAX_VERSION, "version out of range: " + version)
    invariant(data.length === M_BLOCKS[version][2] * M_BLOCKS[version][3] + M_BLOCKS[version][4] * M_BLOCKS[version][5],
              "wrong data length for version " + version)
    throw new Error("not implemented")
}
// An empty matrix with the function patterns placed: { size, modules, reserved } (reserved:
// function, format and version modules).
function base(version) {
    invariant(version >= 1 && version <= MAX_VERSION, "version out of range: " + version)
    throw new Error("not implemented")
}
// The codeword bits placed in the zig-zag order (into `matrix.modules`, skipping `reserved`).
function placeData(matrix, codewords) { throw new Error("not implemented") }
// Whether mask `mask` flips the module at row r, column c.
function maskBit(mask, r, c) {
    invariant(mask >= 0 && mask <= 7, "mask out of range")
    throw new Error("not implemented")
}
// The 15 format bits of level M and `mask` (BCH, XOR 0x5412).
function formatBits(mask) {
    invariant(mask >= 0 && mask <= 7, "mask out of range")
    throw new Error("not implemented")
}
// The 18 version bits (BCH; versions ≥ 7).
function versionBits(version) {
    invariant(version >= 7 && version <= MAX_VERSION, "no version bits below 7")
    throw new Error("not implemented")
}
// The four penalty rules' sum of a finished matrix.
function penalty(modules, size) { throw new Error("not implemented") }
// The Wi-Fi payload of the header comment; security: network.js security.
function wifiPayload(ssid, security, password, hidden) {
    invariant(typeof ssid === "string" && ssid !== "", "no SSID")
    invariant(security === "WPA" || security === "WEP" || security === "nopass", "unknown QR security " + security)
    invariant(security === "nopass" || (typeof password === "string" && password !== ""), "a secured network without its password")
    throw new Error("not implemented")
}
// A payload field escaped (\ ; , : ").
function escape(text) { throw new Error("not implemented") }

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
    var s = m.size, at = function (r, c) { return m.modules[r * s + c] }
    invariant(at(3, 3) && at(3, s - 4) && at(s - 4, 3), "finder centres")
    invariant(!at(7, 7) && !at(7, s - 8) && !at(s - 8, 7), "finder separators")
}
