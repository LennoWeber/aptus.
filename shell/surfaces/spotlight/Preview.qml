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
import Quickshell.Wayland
import qs.core
import qs.components
import qs.services
import "js/query.js" as Q
import "../../services/js/clip.js" as CJ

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
    // The row id whose load waits for previewDebounceMs ("" none).
    property string _pendingFor: ""
    // The detail row selected inside a colour or calculator preview (Up/Down while
    // Spotlight.previewFocus), and whether that focus is on.
    property int detailRow: 0
    property bool detailFocus: false

    // A value to copy (a colour format, the exact calculator result).
    signal copyRequested(string text)

    readonly property var _t: Tokens.surfaces.spotlight
    readonly property var _p: row && row.preview ? row.preview : null
    readonly property string kind: _p ? _p.kind : ""
    // The detail rows of a colour or calculator preview: [{ label, value }].
    readonly property var details: {
        if (kind === "colour") return Q.colourFormats(_p.hex);
        if (kind === "calc") return [{ label: "Result", value: _p.calc.copy }].concat(_p.calc.detail || []);
        return [];
    }

    onRowChanged: {
        detailRow = 0;
        _load();
    }

    // Up/Down inside a colour or calculator preview (true when it moved); Enter copies the
    // current detail row.
    function moveDetail(delta: int): bool {
        const n = details.length;
        if (n === 0) return false;
        const next = Math.max(0, Math.min(n - 1, detailRow + delta));
        if (next === detailRow) return false;
        detailRow = next;
        return true;
    }
    function copyDetail(): void {
        if (detailRow >= 0 && detailRow < details.length) copyRequested(details[detailRow].value);
    }
    // Load the content of `row` previewDebounceMs after the selection settles (scrolling through
    // the rows starts no process per row).
    function _load(): void {
        // (not _p: its binding may still hold the last row)
        const id = row && row.preview ? row.id : "";
        // the same row again (a keystroke or a slow merge rebuilds the records): keep what is
        // shown, or keep waiting for it
        if (id !== "" && (id === loadedFor || (id === _pendingFor && loadTimer.running))) return;
        content = null;
        loadedFor = "";
        _pendingFor = id;
        if (id !== "") loadTimer.restart();
        else loadTimer.stop();
    }
    // The load itself (Files.preview, Clipboard.decode / thumbnail), ignoring answers for an
    // earlier row.
    function _fetch(): void {
        if (!row || !row.preview || row.id !== _pendingFor) return;
        const id = row.id, p = row.preview;
        const done = c => { if (root.row && root.row.id === id) { root.content = c; root.loadedFor = id; } };
        if (p.path !== undefined && ["text", "folder", "pdf", "file", "image"].indexOf(p.kind) >= 0) {
            if (p.kind === "image") done({ source: Paths.url(p.path) });
            else Files.preview(p.path, p.kind, done);
        } else if (p.kind === "image" && p.clip !== undefined) {
            Clipboard.thumbnail(p.clip, path => done({ source: Paths.url(path) }));
        } else if (p.kind === "clip-text") {
            Clipboard.decode(p.clip, root._t.previewClipBytes, text => done({ text: text.substring(0, 20000),
                                                    code: CJ.looksLikeCode(text, root._t.previewCodeIndicatorMin) }));
        }
    }
    function _size(bytes: real): string {
        if (bytes < 1024) return bytes + " B";
        const units = ["KiB", "MiB", "GiB", "TiB"];
        let v = bytes, u = -1;
        do { v /= 1024; u++; } while (v >= 1024 && u < units.length - 1);
        return (v < 10 ? v.toFixed(1) : Math.round(v)) + " " + units[u];
    }

    Timer {
        id: loadTimer
        interval: root._t.previewDebounceMs
        onTriggered: root._fetch()
    }
    Rectangle {
        anchors.fill: parent
        radius: root._t.previewRadius
        color: Tokens.raised
        border.color: Tokens.line
        border.width: Tokens.frameLineWidth
    }
    Item {
        id: body
        anchors.fill: parent
        anchors.margins: Tokens.s5
        clip: true

        // image / pdf thumbnail / window
        Rectangle {
            anchors.fill: parent
            radius: Tokens.rowRadius
            color: Tokens.sunken
            visible: root.kind === "image" || root.kind === "window" || (root.kind === "pdf" && !!root.content && root.content.thumb !== "")
            Image {
                anchors.fill: parent
                anchors.margins: Tokens.s2
                visible: root.kind !== "window"
                asynchronous: true
                fillMode: Image.PreserveAspectFit
                sourceSize.width: root._t.quickLookWidth
                sourceSize.height: root._t.quickLookHeight
                source: !root.content ? "" : root.kind === "image" ? (root.content.source || "")
                       : root.kind === "pdf" && root.content.thumb ? "file://" + root.content.thumb : ""
            }
            Loader {
                anchors.fill: parent
                anchors.margins: Tokens.s2
                active: root.kind === "window"
                sourceComponent: ScreencopyView {
                    captureSource: root._p ? Hypr.captureSource(root._p.address) : null
                    live: true
                    constraintSize: Qt.size(width, height)
                }
            }
        }
        // text file / clipboard text
        Flickable {
            anchors.fill: parent
            visible: (root.kind === "text" || root.kind === "clip-text") && !!root.content
            contentHeight: textBody.implicitHeight
            clip: true
            Text {
                id: textBody
                width: parent.width
                wrapMode: root.kind === "clip-text" ? Text.WrapAnywhere : Text.NoWrap
                elide: root.kind === "text" ? Text.ElideRight : Text.ElideNone
                color: Tokens.inkSec
                font.family: root.kind === "text" || (root.content && root.content.code) ? Tokens.fontMono : Tokens.fontUi
                font.pixelSize: Tokens.font("micro").pixelSize
                textFormat: Text.PlainText
                text: !root.content ? "" : root.kind === "text" ? (root.content.lines || []).join("\n") : (root.content.text || "")
            }
        }
        // folder
        Column {
            anchors.fill: parent
            spacing: Tokens.s2
            visible: root.kind === "folder" && !!root.content
            Label {
                text: root.content && root.content.count !== undefined ? root.content.count + (root.content.count === 1 ? " item" : " items") : ""
                type: "bodyStrong"
            }
            Repeater {
                model: root.kind === "folder" && root.content ? root.content.entries : []
                delegate: Label {
                    required property var modelData
                    width: parent ? parent.width : 0
                    text: String(modelData)
                    type: "micro"
                    ink: "sec"
                }
            }
        }
        // other files, and a PDF without thumbnail
        Column {
            anchors.centerIn: parent
            width: parent.width
            spacing: Tokens.s3
            visible: (root.kind === "file" || (root.kind === "pdf" && (!root.content || !root.content.thumb))) && root.row !== null
            Glyph {
                anchors.horizontalCenter: parent.horizontalCenter
                name: root.row ? root.row.glyph || "draft" : "draft"
                size: Tokens.glyphEmpty
                colour: Tokens.inkSec
            }
            Label {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: root.row ? root.row.title : ""
                type: "bodyStrong"
            }
            Label {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                visible: !!root.content && root.content.size !== undefined
                text: root.content && root.content.size !== undefined
                      ? root._size(root.content.size) + (root.content.mime ? " · " + root.content.mime : "")
                        + (root.content.modified ? " · " + Qt.formatDateTime(new Date(root.content.modified), "d MMM yyyy, HH:mm") : "")
                      : ""
                type: "micro"
                ink: "meta"
            }
            Label {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: root._p && root._p.path ? root._p.path : ""
                type: "micro"
                ink: "faint"
                elide: Text.ElideMiddle
            }
        }
        // colour and calculator: a header and the detail rows (Tab focuses them, Enter copies)
        Column {
            anchors.fill: parent
            spacing: Tokens.s2
            visible: root.kind === "colour" || root.kind === "calc"
            Rectangle {
                width: parent.width
                height: Tokens.s10 * 2
                radius: Tokens.rowRadius
                visible: root.kind === "colour"
                color: root.kind === "colour" ? root._p.hex : "transparent"
                border.color: Tokens.line
                border.width: Tokens.frameLineWidth
            }
            Label {
                width: parent.width
                visible: root.kind === "calc"
                text: root.kind === "calc" ? root._p.calc.expr : ""
                type: "micro"
                ink: "meta"
            }
            Label {
                width: parent.width
                visible: root.kind === "calc"
                text: root.kind === "calc" ? root._p.calc.value : ""
                type: "title"
                tabular: true
            }
            Repeater {
                model: root.details
                delegate: Item {
                    id: detail
                    required property var modelData
                    required property int index
                    width: parent ? parent.width : 0
                    height: Tokens.listRow.height
                    Wash {
                        anchors.fill: parent
                        radius: Tokens.rowRadius
                        current: root.detailFocus && root.detailRow === detail.index
                        hovered: detailMouse.containsMouse
                    }
                    Label {
                        anchors.left: parent.left
                        anchors.leftMargin: Tokens.padRowH
                        anchors.verticalCenter: parent.verticalCenter
                        text: detail.modelData.label
                        type: "micro"
                        ink: "meta"
                        elide: Text.ElideNone
                    }
                    Text {
                        anchors.right: parent.right
                        anchors.rightMargin: Tokens.padRowH
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - Tokens.s10 - Tokens.padRowH * 2
                        horizontalAlignment: Text.AlignRight
                        elide: Text.ElideLeft
                        text: detail.modelData.value
                        color: Tokens.inkMain
                        font.family: Tokens.fontMono
                        font.pixelSize: Tokens.font("micro").pixelSize
                    }
                    MouseArea {
                        id: detailMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: root.copyRequested(detail.modelData.value)
                    }
                }
            }
        }
    }
}
