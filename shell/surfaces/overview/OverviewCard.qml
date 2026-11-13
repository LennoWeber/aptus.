pragma ComponentBehavior: Bound
// One workspace card of the overview (surfaces/overview.md §2): 16:9 at the monitor's aspect ×
// cardScale, `raised`, its windows at their real positions (OverviewWindow), the label below
// ("number · name", bodyStrong) that F2 turns into a field; the active workspace's card has a
// 2 px accent ring. During M-14 it travels from its pill's rectangle to its slot, the pill's look
// crossfading into the card's. The "new" card holds a `+`.
// Owner: S7.
import QtQuick

Item {
    id: root

    // The card (overview.js card).
    property var card: ({ kind: "workspace", id: 0, name: "", label: "", active: false, windows: 0 })
    // Its pill in the bar and its slot in the row, in the parent's coordinates (overview.js rects).
    property var pillRect: ({ x: 0, y: 0, width: 0, height: 0 })
    property var slotRect: ({ x: 0, y: 0, width: 0, height: 0 })
    // M-14 progress (0 on the pill, 1 in the slot).
    property real progress: 0
    // The card body's size in its slot (the window rects are laid out for it).
    property real cardWidth: 0
    property real cardHeight: 0
    // The keyboard selection is this card itself (focus-ring geometry in accent).
    property bool selected: false
    // A filter is typed and nothing in this card matches: the card dims.
    property bool dimmed: false
    // A dragged window hovers this card (accentWash, M-15).
    property bool dropTarget: false
    // The label is a rename field (F2).
    property bool renaming: false
    // The thumbnails show (they fade in overview.thumbDelay after the open starts).
    property bool thumbsShown: false

    // A click on the card's empty area: go to the workspace.
    signal clicked()
    // The rename field: Enter (the text) or Esc.
    signal renameAccepted(string text)
    signal renameCancelled()

    // The rename field's initial text (the current name).
    readonly property string _nameNow: card.name || ""
}
