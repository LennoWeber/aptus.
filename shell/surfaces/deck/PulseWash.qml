// The section pulse of surfaces/deck.md §9: a `hover` wash over its parent that comes and goes
// once over deck.sectionPulseMs when `pulsing` turns true.
// Owner: S5.
import QtQuick
import qs.core

Rectangle {
    id: root

    property bool pulsing: false
    property real radiusOf: Tokens.rowRadius
}
