.pragma library
// A QR code encoder (ISO/IEC 18004:2015) for the Wi-Fi share of surfaces/deck.md §8: generated
// locally, nothing leaves the machine. Byte mode (UTF-8), error correction level M, versions
// 1–10 (up to 213 bytes: more than any SSID and password), the eight masks scored by the four
// penalty rules. Tested by tests/qml/tst_deck_qr.qml, which decodes the matrices back.
//
// A QR matrix: { version: 1..10, size: 17 + 4 × version, mask: 0..7,
//   modules: [size × size] bool, row-major (true = dark) }.
//
// The Wi-Fi payload (the ZXing convention phones read):
//   "WIFI:T:<WPA | WEP | nopass>;S:<ssid>;P:<password>;H:<true | (empty)>;;"
//   with \ ; , : " escaped by a backslash; P is left out for an open network.
