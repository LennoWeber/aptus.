pragma ComponentBehavior: Bound
// One Spotlight result (surfaces/spotlight.md §2): 44 high, radius 8; the icon 28 (an app icon, a
// glyph, an emoji or a swatch); the title in `bodyStrong` with the matched characters in `ink.main`
// and the rest in `ink.sec`; the subtitle in `micro` `ink.meta`; trailing the type in `ink.meta`
// or a keycap `⌃1`–`⌃9`; settings booleans show a switch. A destructive row waiting for its second
// Enter reads "Press Enter again to …" with a `warning` glyph in `crit` (§5.1). A "no results" row
// is `ink.meta` and not selectable (§10).
import QtQuick
import qs.core
import qs.components

Item {
    id: root

    // The Row record (js/providers.js) and its place, from the view's model (the rows array).
    required property var modelData
    required property int index
    readonly property var row: modelData
    property bool selected: false
    // Waiting for the second Enter of a destructive action.
    property bool confirming: false
    // "⌃1" … "⌃9" for the first nine rows, "" otherwise.
    property string quickKey: ""
    // Stagger in (a row that was not visible before, M-10), with its delay.
    property bool stagger: false
    property int staggerIndex: 0

    signal clicked(int modifiers)
    signal rightClicked(real x, real y)
    signal hovered()
    signal toggled()

    readonly property var _t: Tokens.surfaces.spotlight
    readonly property bool _selectable: row.selectable !== false
    readonly property string _glyph: confirming ? "warning" : row.glyph
    readonly property bool _matched: !confirming && row.ranges && row.ranges.length > 0

    implicitHeight: _t.rowHeight
    implicitWidth: _t.listWidth
    opacity: stagger && !Motion.reduced ? 0 : 1
    Accessible.role: Accessible.ListItem
    Accessible.name: confirming ? row.confirm : row.title
    Accessible.description: row.subtitle
    Accessible.selected: selected

    // M-10: a row that was not on screen fades in after its stagger delay.
    SequentialAnimation {
        running: root.stagger && !Motion.reduced
        PauseAnimation { duration: Math.min(root.staggerIndex * Motion.staggerStep, Motion.staggerTotalMax) }
        StandardAnimation { target: root; property: "opacity"; to: 1; duration: Motion.ms("small", false) }
    }
    // The title with the matched characters in ink.main, the rest in ink.sec (escaped first).
    function _styled(): string {
        const t = String(row.title);
        const esc = s => s.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
        let out = "", at = 0;
        const sec = Tokens.inkSec.toString(), main = Tokens.inkMain.toString();
        for (const r of row.ranges) {
            if (r[0] < at) continue;
            out += "<font color=\"" + sec + "\">" + esc(t.substring(at, r[0])) + "</font>";
            out += "<font color=\"" + main + "\">" + esc(t.substr(r[0], r[1])) + "</font>";
            at = r[0] + r[1];
        }
        return out + "<font color=\"" + sec + "\">" + esc(t.substring(at)) + "</font>";
    }

    Wash {
        anchors.fill: parent
        radius: Tokens.rowRadius
        visible: root._selectable
        hovered: mouse.containsMouse
        current: root.selected && !root.ListView.view
        pressed: mouse.pressed && mouse.pressedButtons === Qt.LeftButton
    }
    Item {
        id: lead
        x: Tokens.padRowH
        anchors.verticalCenter: parent.verticalCenter
        width: root._t.rowIconSize
        height: width

        Loader {
            anchors.centerIn: parent
            active: !root.confirming && root.row.icon !== ""
            sourceComponent: AppIcon {
                icon: root.row.icon
                name: root.row.title
                size: root._t.rowIconSize
            }
        }
        // 03 §8: the selected row's glyph turns FILL 1. Two faces with a fixed FILL cross-fade (the
        // P-17 fallback) instead of one animating the axis: every in-between FILL value is another
        // font instance, and those paged most of the 15 MB icon font into the shell (S4 phase 7).
        property real fill: root.selected ? 1 : 0
        Behavior on fill {
            enabled: !Motion.reduced
            StandardAnimation { duration: Motion.ms("small", !root.selected) }
        }
        Repeater {
            model: root._glyph !== "" && (root.confirming || root.row.icon === "") && root.row.emoji === "" && root.row.swatch === "" ? 2 : 0
            Glyph {
                required property int index
                anchors.centerIn: parent
                opacity: index === 1 ? lead.fill : 1 - lead.fill
                visible: opacity > 0
                name: root._glyph
                size: Tokens.glyphHeader
                on: index === 1
                colour: root.confirming ? Tokens.crit : (root._selectable ? (root.selected ? Tokens.inkMain : Tokens.inkSec) : Tokens.inkMeta)
            }
        }
        Text {
            anchors.centerIn: parent
            visible: !root.confirming && root.row.emoji !== ""
            text: root.row.emoji
            font.pixelSize: Tokens.glyphHeader
            color: Tokens.inkMain
            renderType: Text.NativeRendering
        }
        Rectangle {
            anchors.centerIn: parent
            visible: !root.confirming && root.row.swatch !== ""
            width: Tokens.glyphHeader
            height: width
            radius: width / 2
            color: root.row.swatch !== "" ? root.row.swatch : "transparent"
            border.color: Tokens.line
            border.width: Tokens.frameLineWidth
        }
    }
    Column {
        anchors.left: lead.right
        anchors.leftMargin: Tokens.gapRowIcon
        anchors.right: trail.left
        anchors.rightMargin: trail.width > 0 ? Tokens.s5 : 0
        anchors.verticalCenter: parent.verticalCenter

        Label {
            width: parent.width
            type: "bodyStrong"
            ink: root.confirming ? "crit" : (root._selectable ? (root._matched ? "sec" : "main") : "meta")
            textFormat: root._matched ? Text.StyledText : Text.PlainText
            text: root.confirming ? root.row.confirm : (root._matched ? root._styled() : root.row.title)
        }
        Label {
            width: parent.width
            visible: text !== "" && !root.confirming
            text: root.row.subtitle
            type: "micro"
            ink: "meta"
        }
    }
    Row {
        id: trail
        anchors.right: parent.right
        anchors.rightMargin: Tokens.padRowH
        anchors.verticalCenter: parent.verticalCenter
        spacing: Tokens.s4

        Switch {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.row.toggle !== null
            checked: root.row.toggle ? root.row.toggle.value : false
            accessibleName: root.row.title
            onToggled: root.toggled()
        }
        Label {
            anchors.verticalCenter: parent.verticalCenter
            visible: text !== "" && root.row.toggle === null
            text: root.row.typeLabel
            type: "micro"
            ink: "meta"
            elide: Text.ElideNone
        }
        Keycap {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.quickKey !== "" && root.selected
            text: root.quickKey
        }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        anchors.rightMargin: root.row.toggle !== null ? trail.width + Tokens.padRowH : 0
        enabled: root._selectable
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onPositionChanged: event => {
            const p = root.mapToItem(null, event.x, event.y);
            if (SpotlightState.pointerMoved(p.x, p.y)) root.hovered();
        }
        onClicked: event => {
            if (event.button === Qt.RightButton) {
                const p = root.mapToItem(null, event.x, event.y);
                root.rightClicked(p.x, p.y);
            } else {
                root.clicked(event.modifiers);
            }
        }
    }
}
