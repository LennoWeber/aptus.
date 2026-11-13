pragma ComponentBehavior: Bound
// The preview of the selected row (surfaces/spotlight.md §7): 320 wide, a `raised` card, radius 12,
// on the right inside the bulge; or Quick Look, the same content in the 900 × 600 bulge.
//
// Kinds (Row.preview.kind):
//   "image"      an image file or a clipboard image: contained, on `sunken`
//   "text"       a text or code file: the first 40 lines, JetBrains Mono `micro`
//   "pdf"        the first page (pdftoppm), else icon + size
//   "folder"     item count and the first 12 entries
//   "file"       big file-type icon, size, type, modified, path
//   "clip-text"  the full clipboard text, wrapped, mono when it looks like code
//   "window"     a live thumbnail (ScreencopyView while selected)
//   "colour"     a large swatch and hex / rgb / hsl / oklch rows (Enter on one copies it)
//   "calc"       the expression, the exact result, other units or bases
import QtQuick
import qs.core
import qs.components

Item {
    id: root

    // The selected Row record (null: nothing to show; the card stays as an empty `raised` card so
    // the width never changes while moving, §7).
    property var row: null
    // Quick Look (900 × 600).
    property bool quickLook: false
    // The loaded content for the row (text lines, folder entries, file metadata, the thumbnail
    // path), filled asynchronously; `loadedFor` is the row id it belongs to.
    property var content: null
    property string loadedFor: ""
    // The detail row selected inside a colour or calculator preview (Up/Down while
    // Spotlight.previewFocus).
    property int detailRow: 0

    // A value to copy (a colour format, the exact calculator result).
    signal copyRequested(string text)

    // Up/Down inside a colour or calculator preview (true when it moved); Enter copies the
    // current detail row.
    function moveDetail(delta: int): bool { throw new Error("not implemented"); }
    function copyDetail(): void { throw new Error("not implemented"); }
    // Load the content of `row` (Files.preview, Clipboard.decode / thumbnail), ignoring answers
    // for an earlier row.
    function _load(): void { throw new Error("not implemented"); }
}
