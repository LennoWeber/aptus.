pragma ComponentBehavior: Bound
// The Deck's Display page (surfaces/deck.md §8 Display): the eDP-1 brightness slider; external
// monitors' brightness when DDC/CI answers (Ddc; hidden otherwise); Night light: a switch, the
// temperature slider 2500–6000 K, the schedule (Sunset to sunrise / Custom / Off) and, for
// Custom, two time fields. Scale and refresh rate stay in hyprland.lua (not here).
// Owner: S5.
import QtQuick
import qs.core
import qs.components
import qs.services
import "js/pages.js" as P

DeckPage {
    id: root

    title: "Display"

    // The night-light texts (pages.js) and the external monitors' rows.
    readonly property var nightLight: ({ state: "", schedule: "off", sun: "" })
    // (Ddc display records carry live brightness: the delegates come from externalModel, synced
    // by id, and look their record up, so a slider being dragged is never recreated.)
    readonly property var externals: []
    readonly property ListModel externalModel: ListModel {}
    // The custom schedule's fields while edited ("" not edited).
    property string fromText: ""
    property string toText: ""

    function pageKey(event: var): bool { throw new Error("not implemented"); }
    function rowRect(id: string): var { throw new Error("not implemented"); }
    // A custom time field's Enter: kept when it is "HH:mm", else the old text comes back.
    function _timeEntered(which: string, text: string): void { throw new Error("not implemented"); }
}
