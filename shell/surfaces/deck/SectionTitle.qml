// A section title of a Deck page (surfaces/deck.md §8): micro, meta ink, at the row padding,
// sitting on the bottom of its s5 band above the rows.
// Owner: S5.
import QtQuick
import qs.core
import qs.components

Label {
    x: Tokens.padRowH
    height: implicitHeight + Tokens.s5
    verticalAlignment: Text.AlignBottom
    bottomPadding: Tokens.s2
    type: "micro"
    ink: "meta"
}
