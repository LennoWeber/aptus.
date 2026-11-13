pragma ComponentBehavior: Bound
// One workspace card of the overview (surfaces/overview.md §2): 16:9 at the monitor's aspect ×
// cardScale, `raised`, its windows at their real positions (OverviewWindow), the label below
// ("number · name", bodyStrong) that F2 turns into a field; the active workspace's card has a
// 2 px accent ring. During M-14 it travels from its pill's rectangle to its slot, the pill's look
// crossfading into the card's. The "new" card holds a `+`.
// The item's geometry is the morphing body (lerp of pillRect and slotRect); the windows are laid
// out for the slot's size and scaled with the body.
// Owner: S7.
import QtQuick

Item {
    id: root

    // The card (overview.js card).
    property var card: ({ kind: "workspace", id: 0, name: "", label: "", active: false, windows: 0 })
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
}
