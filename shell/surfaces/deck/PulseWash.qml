// The section pulse of surfaces/deck.md §9: a translucent ink.main layer at the `hover` wash
// amount (washes.hover) over its parent, which fades in and out once over deck.sectionPulseMs when
// `pulsing` turns true. Translucent (unlike Wash, which is opaque and lies under the content), so
// the tile's or slider's content stays readable through it; the user of it sets `radius`.
// Owner: S5.
import QtQuick
import qs.core

Rectangle {
    id: root

    property bool pulsing: false
}
