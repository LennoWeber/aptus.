// A label with a value and − / + buttons (the Power page's idle minutes): walks through a list
// of values; ← → on the keyboard.
// Owner: S5.
import QtQuick
import qs.core
import qs.components
import "js/pages.js" as P

Item {
    id: root

    property string label: ""
    // The value now and the text shown for it ("5 min", "Never").
    property int value: 0
    property string valueText: ""
    // The values − and + walk through, in order (pages.js idleStepper: only values Config accepts,
    // 0 = never last); − / + are disabled at the ends.
    property var steps: []
    // As a JS array (a list passed through a delegate's modelData arrives as a sequence, which
    // pages.js refuses).
    readonly property var _steps: Array.from(steps || [])
    property bool keyboardFocus: false

    signal changed(int value)

    // − (direction −1) or + (+1): the neighbouring step, emitted through `changed`.
    function step(direction: int): void {
        if (_steps.length === 0) return;
        const next = P.stepIdle(_steps, value, direction);
        if (next !== value) changed(next);
    }
    function _can(direction: int): bool { return _steps.length > 0 && P.stepIdle(_steps, value, direction) !== value; }

    implicitHeight: Tokens.listRow.height

    Rectangle {
        id: ring
        anchors.fill: parent
        radius: Tokens.rowRadius
        color: "transparent"
        FocusRing {
            target: ring
            targetRadius: ring.radius
            shown: root.keyboardFocus
        }
    }
    Label {
        // left like the page's other labels (x with anchors.right alone moved it to the buttons)
        anchors.left: parent.left
        anchors.leftMargin: Tokens.padRowH
        anchors.right: minus.left
        anchors.rightMargin: Tokens.s4
        anchors.verticalCenter: parent.verticalCenter
        elide: Text.ElideRight
        text: root.label
    }
    IconButton {
        id: minus
        anchors.right: valueLabel.left
        anchors.verticalCenter: parent.verticalCenter
        glyph: "remove"
        tooltip: "Shorter"
        disabledReason: root._can(-1) ? "" : "Shortest already"
        onClicked: root.step(-1)
    }
    Label {
        id: valueLabel
        anchors.right: plus.left
        anchors.verticalCenter: parent.verticalCenter
        width: widest.advanceWidth + 2 * Tokens.s2
        horizontalAlignment: Text.AlignHCenter
        tabular: true
        text: root.valueText
        TextMetrics {
            id: widest
            font: valueLabel.font
            text: "2 h 30 min"
        }
    }
    IconButton {
        id: plus
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        glyph: "add"
        tooltip: "Longer"
        disabledReason: root._can(1) ? "" : "Longest already"
        onClicked: root.step(1)
    }
}
