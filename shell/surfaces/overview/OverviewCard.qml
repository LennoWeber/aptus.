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

    // TODO(phase): x, y, width, height bind overview.js lerpRect(pillRect, slotRect, progress).
    // TODO(phase): the pill's look (its wash and label) crossfades into the card's (`raised`,
    // cardRadius) over the first half of the morph; the `+` on "new".
    // The window layer: the slot's size, its windows at their card-local rects.
    Item { id: windowLayer }

    // TODO(phase): windowLayer: slotRect's size, scaled by width / slotRect.width, inside a body
    // clip (the card's radius: pill and slot differ in aspect during the morph).
    // TODO(phase): dimmed → the body at filterDimAlpha.
    // TODO(phase): rings: the active card's activeCardRingWidth accent ring; the selection ring
    // (FocusRing geometry, accent) when selected.
    // TODO(phase): dropTarget → an accentWash over the body (M-15).
    // TODO(phase): the label labelGap below the body (bodyStrong, ink.sec; ink.main when active),
    // fading in with progress.
    // TODO(phase): while renaming, a Field in the label's place (forceFocus, text card.name,
    // selectAll); its accepted → renameAccepted(text).
    // TODO(phase): a MouseArea on the body below the windows → clicked.
}
