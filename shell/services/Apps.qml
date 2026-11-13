pragma Singleton
// Apps: desktop entries, icons, running-app lookup.
// Owner: S3 (class → icon lookup for the bar), S4 (entries, launch, running apps: surfaces/
// spotlight.md §5 Apps, §9 Launching). Records: services/js/apps.js.
import QtQuick
import Quickshell
import qs.core

Singleton {
    id: root

    // TODO(phase): AJ.records(DesktopEntries.applications.values) in _rebuild.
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
    // TODO(phase): AJ.windowsOf(byId[id], Hypr.windows).
    // S4: launching and running apps (surfaces/spotlight.md §5 Apps, §9 Launching).
    // The open windows of an app (window records, most recently focused first).
    function windowsOf(id: string): var { throw new Error("not implemented"); }
    // TODO(phase): running && !newInstance → Hypr.focusWindow(most recent); else
    //   exec(AJ.launchCommand(app, actionId, [], { scopes: Config.get('apps.launchInScopes'), random,
    //   systemdRun: _tool('systemd-run') }).cmd).
    // Launch an app (newInstance false and running: focus its most recent window instead); one of
    // its desktop actions with actionId. Records frecency through the caller, not here.
    function launch(id: string, newInstance: bool, actionId: string): void { throw new Error("not implemented"); }
    // TODO(phase): Hypr.dispatch('hl.dsp.exec_cmd(' + AJ.luaString(cmd) + ')'); under APTUS_TEST
    //   a missing fake for the program (systemd-run, xdg-open, gio) → Log.warn and no exec.
    // Run a shell command through Hyprland's exec (scoped when apps.launchInScopes; `name` names
    // the scope unit).
    function exec(cmd: string, name: string): void { throw new Error("not implemented"); }
    // TODO(phase): exec(AJ.terminalCommand(cmd, true, '')).
    // `> cmd` (§5 Commands): in a new terminal window that stays open; in the background with a
    // toast of the exit status and last output line; in the scratch terminal.
    function runInTerminal(cmd: string): void { throw new Error("not implemented"); }
    // TODO(phase): Run sh -c cmd (a Run per call, destroyed after); finished →
    //   SurfaceManager.post('toast', { summary: cmd, body: 'exit n · last line', glyph }).
    function runInBackground(cmd: string): void { throw new Error("not implemented"); }
    // TODO(phase): exec(AJ.terminalCommand(cmd, true, 'aptus.scratch')) and Hypr.toggleScratch()
    //   when the scratch workspace is not shown.
    function runInScratch(cmd: string): void { throw new Error("not implemented"); }
    // TODO(phase): privateWindow → the default browser's desktop id (xdg-settings get default-
    //   web-browser, cached) + AJ.privateFlag; else exec(xdg-open url).
    // Open a URL in the default browser (xdg-open), or in a private window of it.
    function openUrl(url: string, privateWindow: bool): void { throw new Error("not implemented"); }
    // TODO(phase): Qt.callLater-free: a 0 ms Timer after valuesChanged (coalesces bursts);
    //   entries, byId, revision++.
    // TODO(phase): Run sh -c over $XDG_DATA_HOME and $XDG_DATA_DIRS (…/applications/<id>.desktop,
    //   dashes as subdirectories) → done(path) | done('') (DesktopEntry has no file path).
    // The desktop file of an app (Show desktop file, §5.2), delivered to `done(path)`.
    function desktopFile(id: string, done: var): void { throw new Error("not implemented"); }
    // Rebuild entries/byId from DesktopEntries (§10: on change, in the background).
    function _rebuild(): void { throw new Error("not implemented"); }
    // TODO(phase): Paths.test ? (exists(Paths.testBin + '/' + name) ? that : '') : name.
    // A program's path: under APTUS_TEST only from $HOME/.aptus-test/bin ("" when it has no fake).
    function _tool(name: string): string { throw new Error("not implemented"); }

    Connections {
        target: DesktopEntries.applications
        function onValuesChanged(): void { root._byClass = {}; }
    }
}
