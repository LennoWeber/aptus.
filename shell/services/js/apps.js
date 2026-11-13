.pragma library
// Desktop-entry records and launch commands for Spotlight (surfaces/spotlight.md §5 Apps, §9
// Launching). Pure: Apps.qml hands in DesktopEntry values and gets plain records and command
// strings back.
//
// An App record (Apps.entries; from a DesktopEntry, noDisplay entries left out):
//   { id: string (desktop id without ".desktop"), name, genericName, comment, icon,
//     keywords: [string], categories: [string],
//     exec: string (execString, for display and the executable),
//     command: [string] (DesktopEntry.command: the parsed argument list without field codes;
//       launching quotes these words for the shell, never the raw exec line),
//     executable: string (the program's basename),
//     terminal: bool (runInTerminal), workingDirectory: string,
//     startupClass: string,
//     actions: [{ id, name, icon, command: [string] }] (desktop actions) }
//
// Desktop ids are compared without ".desktop": spotlight.pinned and the targets of
// spotlight.aliases may carry the suffix (the schema's example does) and are normalised.
//
// A Launch: { cmd: string (the shell command Hyprland's exec runs), scope: bool (wrapped in
//   systemd-run --scope), unit: string ("app-aptus-<id>-<random>" or "") }
//
// Lua quoting: commands reach Hyprland as hl.dsp.exec_cmd("<cmd>") through Hypr.dispatch; the
// string is quoted with decimal escapes for every byte outside printable ASCII and for `"` and
// `\` (as tests/e2e/nested.py lua_string).

// The terminal that runs terminal apps and `> cmd` (the one aptus starts for scratch, 09 §6).
var TERMINAL = "ghostty"
// Browsers' private-window flags (Shift/Ctrl+Enter on the web row), by desktop id prefix.
var PRIVATE_FLAGS = [
    { match: "zen", flag: "--private-window" },
    { match: "firefox", flag: "--private-window" },
    { match: "librewolf", flag: "--private-window" },
    { match: "chromium", flag: "--incognito" },
    { match: "google-chrome", flag: "--incognito" },
    { match: "brave", flag: "--incognito" }
]

// TODO(phase): id without .desktop; keywords/categories as arrays (QList → Array.from); command
//   = Array.from(entry.command); actions mapped to { id, name, icon, command }.
// The App record of a DesktopEntry-like object (id, name, genericName, comment, icon, keywords,
// categories, execString, runInTerminal, workingDirectory, startupClass, noDisplay, actions).
function record(entry) {
    invariant(entry && typeof entry.id === "string" && entry.id !== "", "a desktop entry without id")
    throw new Error("not implemented")
}
// TODO(phase): skip noDisplay and entries without a name; sort by name (localeCompare).
// App records of every shown entry, sorted by name.
function records(entries) { throw new Error("not implemented") }
// TODO(phase): remove %[fFuUick] tokens (with surrounding space), keep %%→%.
// The exec line without its field codes (%f %F %u %U %i %c %k; %% stays a percent).
function stripFieldCodes(exec) { throw new Error("not implemented") }
// TODO(phase): first word after env and VAR=value words, its basename; quotes respected.
// The program's basename from an exec line ("env FOO=1 /usr/bin/zen-browser %u" → "zen-browser").
function executable(exec) { throw new Error("not implemented") }
// TODO(phase): '' + s.replace(/'/g, "'\\''") + ''.
// A POSIX shell single-quoted word.
function shQuote(s) {
    invariant(typeof s === "string", "shQuote of a non-string")
    throw new Error("not implemented")
}
// TODO(phase): per UTF-8 byte: printable ASCII except " and \ as is, else \ddd decimal escape;
//   wrapped in double quotes.
// A Lua string literal (double-quoted, decimal escapes).
function luaString(s) {
    invariant(typeof s === "string", "luaString of a non-string")
    throw new Error("not implemented")
}
// TODO(phase): systemd-escape-like: [A-Za-z0-9:_.] kept, others \xNN; 'app-aptus-' + id + '-' +
//   random.
// The systemd unit name: "app-aptus-<id escaped for systemd>-<random hex>".
function unitName(id, random) {
    invariant(/^[0-9a-f]{4,}$/.test(random), "random is not hex")
    throw new Error("not implemented")
}
// TODO(phase): words = action ? action.command : app.command; terminal app →
//   terminalCommand(joined words); cmd = words.map(shQuote).join(' '); scopes → systemd-run --user
//   --scope --slice=app.slice --unit=<unitName> --quiet -- <cmd>.
// The Launch for an app (or one of its desktop actions), with files/URIs to open (Open with ▸:
// placed at the exec line's %f/%F/%u/%U, appended when it has none; [] none). opts: { scopes: bool, random: string,
// systemdRun: string (the program path) }.
function launchCommand(app, actionId, uris, opts) {
    invariant(app && Array.isArray(app.command) && app.command.length > 0, "an app without command")
    invariant(Array.isArray(uris), "uris is not a list")
    invariant(!opts.scopes || (typeof opts.systemdRun === "string" && opts.systemdRun !== ""), "scopes without a systemd-run path")
    throw new Error("not implemented")
}
// TODO(phase): TERMINAL [--class=cls] -e sh -c '<cmd>; exec "${SHELL:-sh}"' when hold, else
//   TERMINAL -e sh -c '<cmd>'.
// A command in a terminal: hold → the terminal stays open after it ends (Commands: Enter);
// cls → a window class (the scratch terminal).
function terminalCommand(cmd, hold, cls) {
    invariant(typeof cmd === "string" && cmd.trim() !== "", "an empty command")
    throw new Error("not implemented")
}
// TODO(phase): first PRIVATE_FLAGS entry whose match is contained in the lower-case id.
// The private-window flag for a browser desktop id ("" none known).
function privateFlag(browserId) { throw new Error("not implemented") }
// TODO(phase): aliases[folded query] with .desktop stripped; "" when none.
// The desktop id an alias names (spotlight.aliases, case-insensitive), "" none.
function resolveAlias(aliases, query) { throw new Error("not implemented") }
// TODO(phase): windows whose class equals (case-insensitive) app.startupClass, app.id or the
//   id's last dotted part; sort by focusHistoryId ascending.
// The windows of an app (class equal to its startupClass or id, case-insensitive), most recently
// focused first.
function windowsOf(app, windows) {
    invariant(Array.isArray(windows), "windows is not a list")
    throw new Error("not implemented")
}

// Invariants (phase 6): they throw "apps invariant: …".
function invariant(cond, message) { if (!cond) throw new Error("apps invariant: " + message) }
