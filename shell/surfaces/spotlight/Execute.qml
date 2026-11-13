// What a Spotlight row does (surfaces/spotlight.md §5, §5.1, §5.2): maps a row's action
// (Row.enter / shift / ctrl / alt, a menu row's id) to the services and tells Spotlight what
// happens next. One object per Spotlight.
//
// An Outcome:
//   { close: bool          Spotlight closes (activation that leaves the shell, 05 §3),
//     query: string|undefined   a rewritten query (timers' label prompt, focus intent, Search
//                          files for …),
//     scope: string|undefined   a new scope (Search files for …: "files"),
//     menu: var|undefined  rows for the action menu (Ctrl+Enter on an app, Open with ▸),
//     confirm: bool        a destructive row asks for its second Enter,
//     keep: bool           the row stays (a toggled setting, a pin) }
import QtQuick
import qs.core
import qs.services

QtObject {
    id: root

    // The Hyprland monitor Spotlight is on.
    property string monitorName: ""
    // The window that had focus when Spotlight opened (paste-back, typing an emoji, Move here).
    property string previousWindow: ""
    // The query typed when the row was chosen (frecency), set by Spotlight before each run.
    property string query: ""

    // What Enter with these modifiers does to a row (Row.enter / shift / ctrl / alt): an Outcome.
    function run(row: var, modifiers: int): var { throw new Error("not implemented"); }
    // A menu row of the action menu (§5.2) for a result: an Outcome.
    function menu(row: var, id: string): var { throw new Error("not implemented"); }
    // Perform one Action of a row: an Outcome.
    function perform(action: var, row: var): var { throw new Error("not implemented"); }
    // A catalogue action (§5.1) with its argument: an Outcome.
    function _action(id: string, arg: var, alt: bool): var { throw new Error("not implemented"); }
}
