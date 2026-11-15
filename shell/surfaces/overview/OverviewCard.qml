pragma ComponentBehavior: Bound
// One workspace card of the overview (surfaces/overview.md §2): 16:9 at the monitor's aspect ×
// cardScale, `raised`, its windows at their real positions (OverviewWindow), the label below
// ("number · name", bodyStrong) that F2 turns into a field; the active workspace's card has a
// 2 px accent ring. During M-14 it travels from its pill's rectangle to its slot, the pill's look
// crossfading into the card's. The "new" card holds a `+`.
// The item's geometry is the morphing body (lerp of pillRect and slotRect). The Overview puts the
// card's OverviewWindows inside it (children go to the window layer, the default property): they
// are laid out for the slot's size, and the layer scales with the body; the Overview binds each
// window's state and handles its signals itself.
// Owner: S7.
import QtQuick
import Quickshell.Widgets
import qs.core
import qs.components
import "js/overview.js" as O

Item {
    id: root

    // The card's windows (OverviewWindow children, a Repeater of them).
    default property alias windows: windowLayer.data

    // The card (overview.js card).
    property var card: ({ kind: "workspace", id: -1, name: "", label: "", active: false, windows: 0 })
    // Its pill in the bar and its slot (overview.js slot: the body, scroll applied), both in the
    // overview's coordinates.
    property var pillRect: ({ x: 0, y: 0, width: 0, height: 0 })
    property var slotRect: ({ x: 0, y: 0, width: 0, height: 0 })
    // M-14 progress (0 on the pill, 1 in the slot).
    property real progress: 0
    // The label's place below the body (overview.js layout labelGap, labelHeight).
    property real labelGap: 0
    property real labelHeight: 0
    // The keyboard selection is this card itself (focus-ring geometry in accent).
    property bool selected: false
    // A filter is typed and nothing in this card matches: the card dims.
    property bool dimmed: false
    // A dragged window hovers this card (accentWash, M-15).
    property bool dropTarget: false
    // The label is a rename field (F2); Esc cancels through the overview's back().
    property bool renaming: false
    // The thumbnails show (overview.thumbDelay after the open starts).
    property bool thumbShown: false

    // A click on the card's empty area: go to the workspace.
    signal clicked()
    // The rename field's Enter, with the text.
    signal renameAccepted(string text)

    readonly property var _rect: O.lerpRect(pillRect, slotRect, progress)
    // The pill's look over the first half of the morph (1 on the pill, 0 from halfway).
    readonly property real _pillLook: Math.max(0, 1 - 2 * progress)
    readonly property real _radius: pillRect.height / 2 + (Tokens.cardRadius - pillRect.height / 2) * progress
    readonly property var _t: Tokens.surfaces.overview

    x: _rect.x
    y: _rect.y
    width: _rect.width
    height: _rect.height

    onRenamingChanged: if (renaming) {
        renameField.text = card.name;
        renameField.forceFocus();
        renameField.selectAll();
    }

    ClippingRectangle {
        id: body
        anchors.fill: parent
        radius: root._radius
        color: root.dropTarget ? Tokens.accentWash : Tokens.raised
        opacity: root.dimmed ? root._t.filterDimAlpha : 1
        Behavior on color { StandardColorAnimation { duration: Motion.ms("hover", false) } }
        Behavior on opacity { StandardAnimation { duration: Motion.ms("fade", false) } }

        MouseArea {
            anchors.fill: parent
            onClicked: root.clicked()
        }
        // the active pill's accent fill and the pill's number, fading over the first half
        Rectangle {
            anchors.fill: parent
            visible: root.card.active && root._pillLook > 0
            color: Tokens.accent
            opacity: root._pillLook
        }
        Label {
            anchors.centerIn: parent
            visible: root._pillLook > 0 && root.card.kind === "workspace"
            opacity: root._pillLook
            type: "bar"
            tabular: true
            ink: root.card.active ? "onAccent" : "sec"
            text: String(root.card.id)
        }
        Item {
            id: windowLayer
            width: root.slotRect.width
            height: root.slotRect.height
            transformOrigin: Item.TopLeft
            scale: root.width / Math.max(1, root.slotRect.width)
        }
        Glyph {
            anchors.centerIn: parent
            visible: root.card.kind === "new"
            opacity: 1 - root._pillLook
            name: "add"
            size: Tokens.glyphHeader
            colour: Tokens.inkSec
        }
    }
    // the active workspace's accent ring
    Rectangle {
        anchors.fill: parent
        visible: root.card.active
        opacity: 1 - root._pillLook
        color: "transparent"
        radius: root._radius
        border.width: root._t.activeCardRingWidth
        border.color: Tokens.accent
    }
    FocusRing {
        target: body
        targetRadius: root._radius
        shown: root.selected && root.progress >= 1
    }
    Label {
        y: root.height + root.labelGap
        width: root.width
        height: root.labelHeight
        visible: !root.renaming
        opacity: root.progress * root.progress
        type: "bodyStrong"
        ink: root.card.active ? "main" : "sec"
        text: root.card.label
    }
    Field {
        id: renameField
        y: root.height + root.labelGap + (root.labelHeight - height) / 2
        width: root.width
        height: root.labelHeight + Tokens.s4
        visible: root.renaming
        placeholder: String(root.card.id)
        onAccepted: root.renameAccepted(text)
    }
}
