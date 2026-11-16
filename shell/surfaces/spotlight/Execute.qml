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
//     keep: bool           the row stays (a toggled setting, a pin) }
//
// Frecency is recorded once, by Spotlight.activate (rows with Row.frecency); Execute never does.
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

    readonly property var _close: ({ close: true })
    readonly property var _keep: ({ close: false, keep: true })

    // What Enter with these modifiers does to a row (Row.enter / shift / ctrl; Alt+Enter is Enter): an Outcome.
    function run(row: var, modifiers: int): var {
        let action = row.enter;
        if ((modifiers & Qt.ControlModifier) && row.ctrl) action = row.ctrl;
        else if ((modifiers & Qt.ShiftModifier) && row.shift) action = row.shift;
        if (!action) return null;
        return perform(action, row);
    }
    // A menu row of the action menu (§5.2) for a result: an Outcome.
    function menu(row: var, id: string): var {
        if (id === "row:enter") return perform(row.enter, row);
        if (id === "row:shift") return perform(row.shift, row);
        if (id === "row:ctrl") return perform(row.ctrl, row);
        const cut = id.indexOf(":");
        const verb = cut < 0 ? id : id.substring(0, cut);
        const arg = cut < 0 ? null : id.substring(cut + 1);
        return perform({ do: verb, arg: arg }, row);
    }
    // Perform one Action of a row: an Outcome.
    function perform(action: var, row: var): var {
        if (!action) return null;
        const a = action.arg;
        switch (action.do) {
        case "launch": Apps.launch(a, false, ""); return _close;
        case "launch-new": Apps.launch(a, true, ""); return _close;
        case "launch-action": {
            const p = String(a).split("|");
            Apps.launch(p[0], true, p[1] || "");
            return _close;
        }
        case "menu": return { close: false, menu: true };
        case "focus": Hypr.focusWindow(a); return _close;
        case "move-here": {
            const ws = _workspace();
            if (ws !== "") Hypr.moveToWorkspace(a, ws);
            Hypr.focusWindow(a);
            return _close;
        }
        case "close-window": Hypr.closeWindow(a); return _close;
        case "kill-window": Hypr.killWindow(a); return _close;
        case "float": Hypr.toggleFloating(a); return _close;
        case "run-action": return _action(a.id, a.arg, false);
        case "run-action-shift": return _action(a.id, a.arg, true);
        case "open-setting": return _settings({ key: a });
        case "toggle-setting":
            Config.set(a, !Config.get(a));
            return _keep;
        case "copy": Clipboard.copyText(String(a), null); return _close;
        case "copy-text": Clipboard.copyText(String(a), null); return _close;
        case "paste": Clipboard.pasteText(String(a), previousWindow); return _close;
        case "type": Clipboard.typeText(String(a), previousWindow); return _close;
        case "clip-copy": Clipboard.copy(a, null); return _close;
        case "clip-paste": Clipboard.paste(a, previousWindow); return _close;
        case "clip-pin": Clipboard.pin(a); return _keep;
        case "clip-unpin": Clipboard.unpin(a); return _keep;
        case "clip-delete": Clipboard.remove(a); return _keep;
        case "clip-clear": Clipboard.clear(); return _keep;
        case "open": Files.open(a); return _close;
        case "open-with":                             // the submenu's rows carry the app (open-with:<id>)
            if (a && row.data && row.data.path) Files.openWith(row.data.path, String(a));
            return _close;
        case "show-in-folder": Files.showInFolder(a); return _close;
        case "copy-file": Files.copyFile(a); return _close;
        case "open-terminal": Files.openTerminal(a); return _close;
        case "trash": Files.trash(a); return { close: false, keep: true, drop: row.id };
        case "jot":
        case "jot-open":
            if (!Jot.available) {
                Log.info("spotlight", "jot: not available yet");
                return _keep;
            }
            if (a.todo) Jot.todo(a.text); else Jot.add(a.text);
            SurfaceManager.post("event", { text: a.todo ? "Todo added" : "Jotted", glyph: "edit_note" });
            if (action.do === "jot-open") SurfaceManager.open("today", {}, monitorName);
            return _close;
        case "timer": Timers.add(a.label || "Timer", a.ms); return _close;
        case "alarm": Timers.alarm(a.at, a.label || ""); return _close;
        case "stopwatch": Timers.stopwatch(""); return _close;
        case "rewrite": return { close: false, query: String(a) };
        case "run-terminal": Apps.runInTerminal(a); return _close;
        case "run-background": Apps.runInBackground(a); return _close;
        case "run-scratch": Apps.runInScratch(a); return _close;
        case "ws-go": Hypr.focusWorkspace(String(a)); return _close;
        case "ws-move":
            if (previousWindow !== "") Hypr.moveToWorkspace(previousWindow, String(a));
            Hypr.focusWorkspace(String(a));
            return _close;
        case "key-perform": Binds.perform(a); return _close;
        case "url":
        case "web": Apps.openUrl(a, false); return _close;
        case "web-private": Apps.openUrl(a, true); return _close;
        case "files-scope": return { close: false, scope: "files", query: String(a) };
        case "pin-app": _setPinned(a, true); return _keep;
        case "unpin-app": _setPinned(a, false); return _keep;
        case "hide": Frecency.hide(row.id); return _keep;
        case "desktop-file":
            Apps.desktopFile(a, path => { if (path !== "") Files.showInFolder(path); });
            return _close;
        default:
            Log.warn("spotlight", "unknown action " + action.do);
            return null;
        }
    }
    // A catalogue action (§5.1) with its argument: an Outcome.
    function _action(id: string, arg: var, shift: bool): var {
        switch (id) {
        case "lock": Session.lock(); break;
        case "logout": Session.logout(); break;
        case "reboot": Session.reboot(); break;
        case "poweroff": Session.poweroff(); break;
        case "suspend": Session.suspend(); break;
        case "wifi-on": Network.setWifiEnabled(true); break;
        case "wifi-off": Network.setWifiEnabled(false); break;
        case "bt-on": Bt.setEnabled(true); break;
        case "bt-off": Bt.setEnabled(false); break;
        case "airplane": Network.setAirplane(!Network.airplane); break;
        case "vpn-connect": Network.connectVpn(String(arg)); break;
        case "vpn-disconnect": Network.disconnectVpn(); break;
        case "dnd-on": Dnd.turnOn(); break;
        case "dnd-off": Dnd.turnOff(); break;
        case "dnd-for": Dnd.forSeconds(Math.round(arg / 1000)); break;
        case "focus": {
            const f = arg || { minutes: 0, intent: "" };
            // Shift+Enter: choose an intent (the query becomes "focus <n> " to type it)
            if (shift) return { close: false, query: "focus " + (f.minutes || 25) + " " };
            Focus.start(f.minutes || 0, f.intent || "");
            break;
        }
        case "focus-stop": Focus.stop(); break;
        case "quiet-bar": Focus.toggleQuietBar(); break;
        case "dark": Theme.setMode("dark"); break;
        case "light": Theme.setMode("light"); break;
        case "auto": Theme.setMode("auto"); break;
        case "accent": Theme.setAccent(String(arg)); break;
        case "wallpaper-next": Wallpaper.next(); break;
        case "wallpaper-gallery": SurfaceManager.open("gallery", {}, monitorName); break;
        case "glass-on": Theme.setGlass(true); break;
        case "glass-off": Theme.setGlass(false); break;
        case "nightlight-on": NightLight.setActive(true); break;
        case "nightlight-off": NightLight.setActive(false); break;
        case "nightlight-temp": NightLight.setTemperature(arg); break;
        case "brightness": Brightness.set(arg / 100); break;
        case "caffeine-on": Idle.setKeepAwake(true); break;
        case "caffeine-off": Idle.setKeepAwake(false); break;
        case "volume": Audio.setVolume(arg / 100); break;
        case "mute": Audio.setMuted(true); break;
        case "unmute": Audio.setMuted(false); break;
        case "mic-mute": Audio.setMicMuted(true); break;
        case "output": Audio.setDefaultSink(arg); break;
        case "input": Audio.setDefaultSource(arg); break;
        case "profile-performance": Power.setProfile("performance"); break;
        case "profile-balanced": Power.setProfile("balanced"); break;
        case "profile-saver": Power.setProfile("power-saver"); break;
        case "shot-region": Capture.region(); break;
        case "shot-window": Capture.window(); break;
        case "shot-screen": Capture.screen(); break;
        case "rec-region": Capture.record(); break;
        case "rec-screen": Capture.recordScreen(); break;
        case "rec-stop": Capture.stop(); break;
        case "colour-picker": Capture.colour(); break;
        case "settings": return _settings({});
        case "settings-page": return _settings({ page: String(arg) });
        case "keys": SurfaceManager.open("keys", {}, monitorName); break;
        case "restart-shell": Apps.spawn([Paths.bin + "/aptus", "msg", "shell", "restart"], null); break;
        case "reload-hyprland": Hypr.reload(); break;
        case "doctor": Apps.runInTerminal(Paths.bin + "/aptus doctor"); break;
        case "close-window": if (previousWindow !== "") Hypr.closeWindow(previousWindow); break;
        case "force-quit": Hypr.killWindow(String(arg)); break;
        case "float": if (previousWindow !== "") Hypr.toggleFloating(previousWindow); break;
        case "fullscreen": if (previousWindow !== "") Hypr.toggleFullscreen(previousWindow); break;
        case "rename-ws": {
            const ws = _workspace();
            if (ws !== "") Hypr.renameWorkspace(+ws, String(arg));
            break;
        }
        case "move-window":
            if (previousWindow !== "") Hypr.moveToWorkspace(previousWindow, String(arg));
            break;
        case "folder-home": Files.open(Paths.home); break;
        case "folder-downloads": Files.open(Paths.home + "/Downloads"); break;
        case "folder-documents": Files.open(Paths.home + "/Documents"); break;
        case "folder-pictures": Files.open(Paths.home + "/Pictures"); break;
        case "folder-screenshots": Files.open(_dir("capture.dir")); break;
        case "folder-recordings": Files.open(_dir("capture.recordDir")); break;
        case "empty-trash": Files.emptyTrash(); break;
        default:
            Log.warn("spotlight", "unknown catalogue action " + id);
            return null;
        }
        return _close;
    }
    // Settings at a key or page (S10's surface; logged until it exists).
    function _settings(args: var): var {
        if (!SurfaceManager.open("settings", args, monitorName)) Log.info("spotlight", "settings: not available yet");
        return _close;
    }
    // The active workspace of Spotlight's monitor ("" unknown).
    function _workspace(): string {
        const m = Hypr.monitor(monitorName);
        return m && m.activeWorkspace !== undefined ? String(m.activeWorkspace) : "";
    }
    // A directory setting with `~` expanded.
    function _dir(key: string): string {
        const d = String(Config.get(key) || "~");
        return d === "~" || d.indexOf("~/") === 0 ? Paths.home + d.substring(1) : d;
    }
    // Add / remove a desktop id in spotlight.pinned (normalised without ".desktop").
    function _setPinned(id: string, on: bool): void {
        const list = (Config.get("spotlight.pinned") || []).map(x => String(x).replace(/\.desktop$/, "")).filter(x => x !== id);
        if (on) list.push(id);
        Config.set("spotlight.pinned", list);
    }
}
