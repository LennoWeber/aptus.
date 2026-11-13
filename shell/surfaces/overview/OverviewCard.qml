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

    // TODO(phase): x, y, width, height: overview.js lerpRect(pillRect, slotRect, progress); the
    // pill's look (its wash and label) crossfading into the card's (`raised`, cardRadius) over
    // the first half of the morph; the `+` for "new".
    // The window layer: the slot's size, its windows at their card-local rects.
    Item { id: windowLayer }

    // TODO(phase): windowLayer: slotRect's size, scaled by width / slotRect.width, clipped to the
    // card's radius; dimmed (filterDimAlpha); the active card's 2 px accent ring
    // (activeCardRingWidth); the selection ring (FocusRing geometry, accent); dropTarget's
    // accentWash.
    // TODO(phase): the label below (labelGap, bodyStrong, ink.sec; ink.main when active), a Field
    // in its place while renaming (forceFocus, text = card.name, selectAll; accepted →
    // renameAccepted); a MouseArea on the body → clicked.
}
