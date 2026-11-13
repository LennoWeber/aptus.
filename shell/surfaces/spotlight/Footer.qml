pragma ComponentBehavior: Bound
// Spotlight's footer (surfaces/spotlight.md §2): 28 high. With results: the count on the left
// ("3 results") and the selection's actions as keycaps on the right (`↵ Open`, `⇧↵ …`,
// `⌃K Actions`). Empty view: the scope prefixes as keycaps with their names in `ink.meta`
// (`/ files`, `: emoji`, `v clipboard`, `> run`, `+ jot`, `? keys`).
import QtQuick
import qs.core
import qs.components
import "js/query.js" as Q

Item {
    id: root

    // "3 results", "No results", "" (empty view).
    property string countText: ""
    // The selection's actions: [{ keys: "↵", label: "Open" }, …] (js/providers.js footerActions).
    property var actions: []
    // Show the scope hints instead (the empty view).
    property bool hints: false

    implicitHeight: Tokens.surfaces.spotlight.footerHeight

    Label {
        anchors.left: parent.left
        anchors.leftMargin: Tokens.padRowH
        anchors.verticalCenter: parent.verticalCenter
        visible: !root.hints
        text: root.countText
        type: "micro"
        ink: "meta"
    }
    Row {
        anchors.right: parent.right
        anchors.rightMargin: Tokens.padRowH
        anchors.verticalCenter: parent.verticalCenter
        spacing: Tokens.s5
        visible: !root.hints

        Repeater {
            model: root.actions
            delegate: Row {
                id: pair
                required property var modelData
                spacing: Tokens.s2
                Keycap {
                    anchors.verticalCenter: parent.verticalCenter
                    text: pair.modelData.keys
                }
                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    text: pair.modelData.label
                    type: "micro"
                    ink: "meta"
                    elide: Text.ElideNone
                }
            }
        }
    }
    Row {
        anchors.left: parent.left
        anchors.leftMargin: Tokens.padRowH
        anchors.verticalCenter: parent.verticalCenter
        spacing: Tokens.s5
        visible: root.hints

        Repeater {
            model: Q.SCOPES
            delegate: Row {
                id: hint
                required property var modelData
                spacing: Tokens.s2
                Keycap {
                    anchors.verticalCenter: parent.verticalCenter
                    text: hint.modelData.prefix
                }
                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    text: hint.modelData.hint
                    type: "micro"
                    ink: "meta"
                    elide: Text.ElideNone
                }
            }
        }
    }
}
