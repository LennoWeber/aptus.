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

    // TODO(phase): a raised Rectangle (previewRadius); a Loader per kind: image (Image,
    //   PreserveAspectFit, on sunken; asynchronous, sourceSize capped), text/clip-text (Label
    //   micro mono, wrapped, previewTextLines), pdf (Image of the thumbnail or icon + size),
    //   folder (count + entries), file (big Glyph/AppIcon by mime, size, type, modified, path),
    //   window (ScreencopyView of the toplevel, live only while selected: Hypr window → Quickshell
    //   toplevel by address), colour (big Swatch + four rows hex/rgb/hsl/oklch via core
    //   colour.js), calc (expr, value, detail rows).
    // The selected Row record (null: nothing to show; the card stays as an empty `raised` card so
    // the width never changes while moving, §7).
    property var row: null
    // TODO(phase): the same content at quickLookWidth × quickLookHeight; the bulge grows with
    //   sizeSpring (previewGrowMs).
    // Quick Look (900 × 600).
    property bool quickLook: false
    // TODO(phase): _load() on row change; answers carry the row id and are dropped when
    //   loadedFor differs.
    // The loaded content for the row (text lines, folder entries, file metadata, the thumbnail
    // path), filled asynchronously; `loadedFor` is the row id it belongs to.
    property var content: null
    property string loadedFor: ""
    // TODO(phase): highlighted with the current Wash while Spotlight.previewFocus.
    // The detail row selected inside a colour or calculator preview (Up/Down while
    // Spotlight.previewFocus).
    property int detailRow: 0

    // A value to copy (a colour format, the exact calculator result).
    signal copyRequested(string text)

    // TODO(phase): clamp within the kind's detail rows (colour: 4; calc: detail.length + 1).
    // Up/Down inside a colour or calculator preview (true when it moved); Enter copies the
    // current detail row.
    function moveDetail(delta: int): bool { throw new Error("not implemented"); }
    // TODO(phase): copyRequested(value of detailRow) → Spotlight → Clipboard.copyText and close.
    function copyDetail(): void { throw new Error("not implemented"); }
    // TODO(phase): by kind: file kinds → Files.preview(path, kind, done); clip image →
    //   Clipboard.thumbnail; clip text → Clipboard.decode; others need nothing.
    // Load the content of `row` (Files.preview, Clipboard.decode / thumbnail), ignoring answers
    // for an earlier row.
    function _load(): void { throw new Error("not implemented"); }
}
