// A label with a value and − / + buttons (the Power page's idle minutes): walks through a list
// of values; ← → on the keyboard.
// Owner: S5.
import QtQuick
import qs.core
import qs.components

Item {
    id: root

    property string label: ""
    // The value now and the text shown for it ("5 min", "Never").
    property int value: 0
    property string valueText: ""
    // The values − and + walk through, in order (pages.js idleStepper: only values Config accepts,
    // 0 = never last); − / + are disabled at the ends.
    property var steps: []
    property bool keyboardFocus: false

    signal changed(int value)

    // − (direction −1) or + (+1): the neighbouring step, emitted through `changed`.
    function step(direction: int): void { throw new Error("not implemented"); }
}
