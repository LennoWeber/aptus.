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

    // TODO(phase): bound to Spotlight's monitorName and previousWindow (no own state).
    // The Hyprland monitor Spotlight is on.
    property string monitorName: ""
    // The window that had focus when Spotlight opened (paste-back, typing an emoji, Move here).
    property string previousWindow: ""
    // The query typed when the row was chosen (frecency), set by Spotlight before each run.
    property string query: ""

    // TODO(phase): action = modifiers & Ctrl ? row.ctrl : modifiers & Shift ? row.shift :
    //   row.enter (fall back to enter); perform(action, row).
    // What Enter with these modifiers does to a row (Row.enter / shift / ctrl / alt): an Outcome.
    function run(row: var, modifiers: int): var { throw new Error("not implemented"); }
    // TODO(phase): the menu id's verb and argument (split at the first ':') → perform({ do, arg
    //   }, row).
    // A menu row of the action menu (§5.2) for a result: an Outcome.
    function menu(row: var, id: string): var { throw new Error("not implemented"); }
    // TODO(phase): switch on action.do: launch (Apps.launch), focus (Hypr.focusWindow), move-
    //   here (Hypr.moveToWorkspace + focus), close-window, kill-window (risk), float, run-action
    //   (_action), open-setting (SurfaceManager.open('settings', { key }) ), toggle-setting
    //   (Config.set, keep), copy/paste (Clipboard; calc and colour values via copyText/pasteText),
    //   type (Clipboard.typeText emoji), open/show-in-folder/open-with/copy-path/copy-file/open-
    //   terminal/trash (Files), jot (Jot.add / todo; then SurfaceManager.post('event', { text:
    //   'Jotted' })), jot-open (and SurfaceManager.open('today')), timer/alarm/stopwatch (Timers),
    //   run-terminal/run-background/run-scratch (Apps; Frecency records cmd:), workspace-
    //   go/workspace-move (Hypr), key-perform (Binds.perform), web/web-copy/web-private
    //   (Apps.openUrl, Clipboard.copyText), url/path (Apps.openUrl / Files.open), files-scope ({
    //   scope: 'files', query }), pin/unpin (Config.set spotlight.pinned), hide (Frecency.hide),
    //   show-desktop-file (Files.showInFolder of the entry's file), clip-pin/clip-unpin/clip-
    //   delete/clip-clear (Clipboard), skin-tone menu; returns the Outcome (close true for
    //   everything that leaves the shell).
    // Perform one Action of a row: an Outcome.
    function perform(action: var, row: var): var { throw new Error("not implemented"); }
    // TODO(phase): the §5.1 catalogue ids → services:
    //   Session.lock/logout/reboot/poweroff/suspend,
    //   Network.setWifiEnabled/setAirplane/connectVpn/disconnectVpn, Bt.setEnabled,
    //   Dnd.turnOn/turnOff/forSeconds, Focus.start(minutes, intent)/stop/toggleQuietBar (alt:
    //   rewrite the query to 'focus n ' for the intent), Theme.setMode/setAccent/setGlass,
    //   Wallpaper.next, SurfaceManager.open('gallery'), NightLight.setActive/setTemperature,
    //   Brightness.set(n/100), Idle.setKeepAwake,
    //   Audio.setVolume/setMuted/setMicMuted/setDefaultSink/Source, Power.setProfile,
    //   Capture.region/window/screen/record/recordScreen/stop/colour,
    //   SurfaceManager.open('settings'[, page]) / open('keys'), restart shell (aptus msg? the
    //   shell's own Quickshell.reload(false)?), Hypr.reload, Apps.runInTerminal('aptus doctor'),
    //   Hypr window ops, Files folders (Files.open of XDG dirs), Files.emptyTrash; stubs log 'not
    //   available yet' and keep.
    // A catalogue action (§5.1) with its argument: an Outcome.
    function _action(id: string, arg: var, alt: bool): var { throw new Error("not implemented"); }
}
