pragma Singleton
pragma ComponentBehavior: Bound
// Apps: desktop entries, icons, running-app lookup.
// Owner: S3 (class → icon lookup for the bar), S4 (entries, launch, running apps: surfaces/
// spotlight.md §5 Apps, §9 Launching). Records: services/js/apps.js.
//
// Programs: under APTUS_TEST every program these services start comes from
// $HOME/.aptus-test/bin (`toolPath`; a missing fake fails with "not found" and nothing real runs).
// Only `launch` wraps in a systemd scope (AJ.launchCommand); `exec` runs a command as given.
import QtQuick
import Quickshell
import qs.core
import "js/apps.js" as AJ
import "js/notifications.js" as N

Singleton {
    id: root

    // The App records of every shown desktop entry (js/apps.js), rebuilt when the desktop files
    // change (§10: in the background; Spotlight sees them on its next keystroke).
    property var entries: []
    // App record by desktop id.
    property var byId: ({})
    // Bumped when entries are rebuilt.
    property int revision: 0
    // The service works (S3: the class → icon and name lookup).
    readonly property bool available: true
    // Window class → { icon, name } looked up once (desktop entries change rarely; cleared when
    // they do).
    property var _byClass: ({})
    // The default browser's desktop id ("" until read; private windows).
    property string _browser: ""
    // The icon name for a window class (desktop entry StartupWMClass, id, then the class itself).
    function iconFor(windowClass: string): string { return _lookup(windowClass).icon; }
    // The app's name for a window class (desktop entry name, else the class) — empty titles and tooltips.
    function nameFor(windowClass: string): string { return _lookup(windowClass).name; }
    // The desktop entry for a window class or desktop-entry id (heuristicLookup), or null.
    function entryFor(windowClass: string): var {
        if (!windowClass) return null;
        return DesktopEntries.byId(windowClass) || DesktopEntries.heuristicLookup(windowClass) || null;
    }
    // The desktop entry id for a window class ("" none), from the cache (Hypr.windowForApp).
    function idFor(windowClass: string): string { return _lookup(windowClass).id; }
    // { icon, name, id } of a class, cached in _byClass.
    function _lookup(windowClass: string): var {
        const c = String(windowClass || "");
        if (c === "") return { icon: "", name: "", id: "" };
        const hit = _byClass[c];
        if (hit) return hit;
        const e = entryFor(c);
        const r = { icon: e && e.icon ? e.icon : c, name: e && e.name ? e.name : c, id: e ? e.id : "" };
        _byClass[c] = r;        // a cache: no binding reads it
        return r;
    }
    // S4: launching and running apps (surfaces/spotlight.md §5 Apps, §9 Launching).
    // The open windows of an app (window records, most recently focused first).
    function windowsOf(id: string): var { return AJ.windowsOf(byId[id] || null, Hypr.windows); }
    // Launch an app (newInstance false and running: focus its most recent window instead); one of
    // its desktop actions with actionId. Records frecency through the caller, not here.
    function launch(id: string, newInstance: bool, actionId: string): void { launchWith(id, actionId, [], newInstance); }
    // Launch an app with files/URIs (Open with ▸) or one of its actions; scoped when
    // apps.launchInScopes.
    function launchWith(id: string, actionId: string, uris: var, newInstance: bool): void {
        const app = byId[id];
        if (!app) {
            Log.warn("service.apps", "no desktop entry " + id);
            return;
        }
        if (!newInstance && !actionId && uris.length === 0) {
            const wins = windowsOf(id);
            if (wins.length > 0) {
                Hypr.focusWindow(wins[0].address);
                return;
            }
        }
        exec(_launch(app, actionId, uris).cmd);
    }
    // Run a shell command through Hyprland's exec (as given: no scope).
    function exec(cmd: string): void {
        Hypr.dispatch("hl.dsp.exec_cmd(" + AJ.luaString(cmd) + ")");
    }
    // `> cmd` (§5 Commands): in a new terminal window that stays open; in the background with a
    // toast of the exit status and last output line; in the scratch terminal.
    function runInTerminal(cmd: string): void { exec(AJ.terminalCommand(cmd, true, "", _terminal())); }
    function runInBackground(cmd: string): void {
        // only the last line is kept (`> yes` must not fill the shell's memory)
        spawn(["bash", "-c", 'set -o pipefail; { eval "$1"; } 2>&1 | tail -n 1', "_", cmd], (out, err, code) => {
            const last = out.trim();
            SurfaceManager.post("toast", N.systemToast(cmd, (code === 0 ? "Done" : "Exit " + code) + (last ? " · " + last : ""),
                                                       code === 0 ? "terminal" : "error", false, Tokens.surfaces.toast.maxTimeoutMs));
        });
    }
    // The window rule opens it on special:scratch and shows that workspace (not `silent`); a
    // toggle here could meet an empty scratch and start rules.lua's own terminal too.
    function runInScratch(cmd: string): void {
        Hypr.dispatch("hl.dsp.exec_cmd(" + AJ.luaString(AJ.terminalCommand(cmd, true, "aptus.scratch", _terminal()))
                      + ", { workspace = \"special:scratch\" })");
    }
    // Open a URL in the default browser (xdg-open), or in a private window of it.
    function openUrl(url: string, privateWindow: bool): void {
        if (!privateWindow) {
            exec(AJ.shQuote(toolPath("xdg-open")) + " " + AJ.shQuote(url));
            return;
        }
        const go = () => {
            const app = byId[_browser];
            const flag = AJ.privateFlag(_browser);
            if (!app || flag === "") {
                exec(AJ.shQuote(toolPath("xdg-open")) + " " + AJ.shQuote(url));
                return;
            }
            exec(_launch(app, "", []).cmd + " " + AJ.shQuote(flag) + " " + AJ.shQuote(url));
        };
        if (_browser !== "") { go(); return; }
        spawn([toolPath("xdg-settings"), "get", "default-web-browser"], out => {
            _browser = out.trim().replace(/\.desktop$/, "");
            go();
        });
    }
    // The desktop file of an app (Show desktop file, §5.2), delivered to `done(path)`.
    function desktopFile(id: string, done: var): void {
        const dirs = [Paths.dataHome].concat(String(Quickshell.env("XDG_DATA_DIRS") || "/usr/local/share:/usr/share").split(":"));
        spawn(["sh", "-c", 'id="$1"; shift; for d in "$@"; do for f in "$d/applications/$id.desktop" "$d/applications/$(printf %s "$id" | tr - /).desktop"; do '
               + '[ -f "$f" ] && { printf %s "$f"; exit 0; }; done; done; exit 1', "_", id].concat(dirs.filter(d => d !== "")),
              (out, err, code) => done(code === 0 ? out : ""));
    }
    // Run a program once and hand its output to `done(stdout, stderr, code)` (a Run per call).
    function spawn(command: var, done: var): void {
        const r = runner.createObject(root, { command: command });
        r.finished.connect((out, err, code) => {
            r.destroy();
            if (done) done(out, err, code);
        });
        r.start();
    }
    // A tool run through `sh`, so that a missing one (a session without the test's fakes, a
    // machine without ddcutil) only exits 127, with no Process error in the log (S5): the command
    // for a Process, and one run with done(stdout, stderr, code). Every such tool's output is
    // parsed, so it runs untranslated (LC_ALL=C.UTF-8: nmcli answers in German on this laptop),
    // with UTF-8 kept for names.
    function toolCommand(name: string, args: var): var {
        return ["sh", "-c", 'command -v "$0" >/dev/null 2>&1 || exit 127; export LC_ALL=C.UTF-8; exec "$0" "$@"', toolPath(name)].concat(args);
    }
    function tool(name: string, args: var, done: var): void { spawn(toolCommand(name, args), done); }
    // A program's path: under APTUS_TEST only from $HOME/.aptus-test/bin (Session, Idle use it too).
    function toolPath(name: string): string { return Paths.test ? Paths.home + "/.aptus-test/bin/" + name : name; }
    // (the old name; Clipboard and Files still call it)
    function _tool(name: string): string { return toolPath(name); }
    // The terminal program ("" = AJ.TERMINAL; the fake under APTUS_TEST).
    function _terminal(): string { return Paths.test ? toolPath(AJ.TERMINAL) : ""; }
    // The Launch of an app record.
    function _launch(app: var, actionId: string, uris: var): var {
        const random = ("0000000" + Math.floor(Math.random() * 0x100000000).toString(16)).slice(-8);
        return AJ.launchCommand(app, actionId, uris, { scopes: Config.get("apps.launchInScopes") !== false, random: random,
                                                       systemdRun: toolPath("systemd-run"), terminal: _terminal() });
    }
    // Rebuild entries/byId from DesktopEntries (§10: on change, in the background).
    function _rebuild(): void {
        const list = AJ.records(DesktopEntries.applications.values);
        const map = {};
        for (const a of list) map[a.id] = a;
        entries = list;
        byId = map;
        revision++;
    }

    Component {
        id: runner
        Run {}
    }
    Timer {
        id: rebuildTimer
        interval: 0
        onTriggered: root._rebuild()
    }
    Connections {
        target: DesktopEntries.applications
        function onValuesChanged(): void {
            root._byClass = {};
            rebuildTimer.restart();
        }
    }
    Component.onCompleted: rebuildTimer.restart()
}
