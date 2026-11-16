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
// The field codes of the Desktop Entry spec that take files or URLs.
var FILE_CODES = ["%f", "%F", "%u", "%U"]
// Field codes dropped from a command word list.
var DROP_CODES = ["%i", "%c", "%k", "%d", "%D", "%n", "%N", "%v", "%m"]

// A plain array from a QML list or JS array (null → []).
function list(v) {
    if (!v) return []
    if (Array.isArray(v)) return v.slice()
    var out = []
    for (var i = 0; i < v.length; i++) out.push(v[i])
    return out
}
// The App record of a DesktopEntry-like object (id, name, genericName, comment, icon, keywords,
// categories, execString, command, runInTerminal, workingDirectory, startupClass, noDisplay,
// actions).
function record(entry) {
    invariant(entry && typeof entry.id === "string" && entry.id !== "", "a desktop entry without id")
    var exec = String(entry.execString || "")
    var command = list(entry.command).map(String)
    return {
        id: entry.id.replace(/\.desktop$/, ""), name: String(entry.name || ""), genericName: String(entry.genericName || ""),
        comment: String(entry.comment || ""), icon: String(entry.icon || ""),
        keywords: list(entry.keywords).map(String), categories: list(entry.categories).map(String),
        exec: exec, command: command, executable: executable(exec || command.join(" ")),
        terminal: !!entry.runInTerminal, workingDirectory: String(entry.workingDirectory || ""),
        startupClass: String(entry.startupClass || ""),
        actions: list(entry.actions).map(function (a) {
            return { id: String(a.id || ""), name: String(a.name || ""), icon: String(a.icon || ""), command: list(a.command).map(String) }
        }).filter(function (a) { return a.id !== "" && a.name !== "" && commandWords(a.command, []).length > 0 })
    }
}
// App records of every shown entry with a command, sorted by name.
function records(entries) {
    var out = [], seen = {}
    var all = list(entries)
    for (var i = 0; i < all.length; i++) {
        var e = all[i]
        if (!e || e.noDisplay || !e.name || !e.id) continue
        var r = record(e)
        if (seen[r.id] || commandWords(r.command, []).length === 0) continue
        seen[r.id] = true
        out.push(r)
    }
    out.sort(function (a, b) { return a.name.localeCompare(b.name) })
    return out
}
// The exec line without its field codes (%f %F %u %U %i %c %k; %% stays a percent).
function stripFieldCodes(exec) {
    return String(exec).replace(/(^|\s)%[fFuUickdDnNvm](?=\s|$)/g, "").replace(/%%/g, "%").replace(/\s+/g, " ").trim()
}
// The words of an exec line, quotes respected (a simple POSIX-like split).
function splitWords(s) {
    var out = [], cur = "", q = "", has = false
    for (var i = 0; i < s.length; i++) {
        var c = s.charAt(i)
        if (q) {
            if (c === q) q = ""
            else if (c === "\\" && q === "\"" && i + 1 < s.length) cur += s.charAt(++i)
            else cur += c
        } else if (c === "'" || c === "\"") { q = c; has = true }
        else if (c === "\\" && i + 1 < s.length) { cur += s.charAt(++i); has = true }
        else if (/\s/.test(c)) { if (cur !== "" || has) out.push(cur); cur = ""; has = false }
        else cur += c
    }
    if (cur !== "" || has) out.push(cur)
    return out
}
// The program's basename from an exec line ("env FOO=1 /usr/bin/zen-browser %u" → "zen-browser").
function executable(exec) {
    var ws = splitWords(stripFieldCodes(exec))
    var i = 0
    if (ws[i] === "env") {
        i++
        while (i < ws.length && (/^[A-Za-z_][A-Za-z0-9_]*=/.test(ws[i]) || ws[i].charAt(0) === "-")) i++
    }
    var prog = ws[i] || ""
    return prog.substring(prog.lastIndexOf("/") + 1)
}
// A POSIX shell single-quoted word.
function shQuote(s) {
    invariant(typeof s === "string", "shQuote of a non-string")
    return "'" + s.replace(/'/g, "'\\''") + "'"
}
// The UTF-8 bytes of a string (lone surrogates become "?").
function utf8(s) {
    var enc
    try { enc = encodeURIComponent(s) } catch (e) { enc = encodeURIComponent(s.replace(/[\uD800-\uDFFF]/g, "?")) }
    var out = []
    for (var i = 0; i < enc.length; i++) {
        if (enc.charAt(i) === "%") { out.push(parseInt(enc.substr(i + 1, 2), 16)); i += 2 }
        else out.push(enc.charCodeAt(i))
    }
    return out
}
// A Lua string literal (double-quoted, decimal escapes, three digits each).
function luaString(s) {
    invariant(typeof s === "string", "luaString of a non-string")
    var out = "\""
    var bytes = utf8(s)
    for (var i = 0; i < bytes.length; i++) {
        var b = bytes[i]
        if (b >= 0x20 && b < 0x7f && b !== 0x22 && b !== 0x5c) out += String.fromCharCode(b)
        else out += "\\" + ("00" + b).slice(-3)
    }
    return out + "\""
}
// The systemd unit name: "app-aptus-<id escaped for systemd>-<random hex>".
function unitName(id, random) {
    invariant(/^[0-9a-f]{4,}$/.test(random), "random is not hex")
    var bytes = utf8(String(id))
    var esc = ""
    for (var i = 0; i < bytes.length; i++) {
        var c = String.fromCharCode(bytes[i])
        if (/[A-Za-z0-9:_.]/.test(c) && !(i === 0 && c === ".")) esc += c
        else esc += "\\x" + ("0" + bytes[i].toString(16)).slice(-2)
    }
    return "app-aptus-" + esc + "-" + random
}
// The command's words with the file field code replaced by `uris` (appended when it has none and
// uris are given); the other field codes dropped, %% → %.
function commandWords(words, uris) {
    var out = [], placed = false
    for (var i = 0; i < words.length; i++) {
        var w = words[i]
        if (FILE_CODES.indexOf(w) >= 0) {
            if (!placed && uris.length) out = out.concat(w === "%f" || w === "%u" ? uris.slice(0, 1) : uris)
            placed = true
            continue
        }
        if (DROP_CODES.indexOf(w) >= 0) continue
        out.push(w.replace(/%%/g, "%"))
    }
    if (!placed && uris.length) out = out.concat(uris)
    return out
}
// The Launch for an app (or one of its desktop actions), with files/URIs to open (Open with ▸:
// placed at the exec line's %f/%F/%u/%U, appended when it has none; [] none). opts: { scopes: bool,
// random: string, systemdRun: string (the program path), terminal: string (default TERMINAL) }.
function launchCommand(app, actionId, uris, opts) {
    invariant(app && Array.isArray(app.command), "not an app record")
    invariant(Array.isArray(uris), "uris is not a list")
    invariant(!opts.scopes || (typeof opts.systemdRun === "string" && opts.systemdRun !== ""), "scopes without a systemd-run path")
    var source = app.command
    if (actionId) {
        var act = app.actions.filter(function (a) { return a.id === actionId })[0]
        invariant(act !== undefined, "no desktop action " + actionId)
        source = act.command
    }
    var words = commandWords(source, uris)
    invariant(words.length > 0, "an app without command")
    var cmd = words.map(shQuote).join(" ")
    if (app.terminal) cmd = terminalCommand(cmd, false, "", opts.terminal)
    var unit = ""
    if (opts.scopes) {
        unit = unitName(app.id, opts.random)
        cmd = shQuote(opts.systemdRun) + " --user --scope --slice=app.slice --quiet --unit=" + shQuote(unit) + " -- " + cmd
    }
    if (app.workingDirectory) cmd = "cd " + shQuote(app.workingDirectory) + " && " + cmd
    return { cmd: cmd, scope: !!opts.scopes, unit: unit }
}
// A command in a terminal: hold → the terminal stays open after it ends (Commands: Enter);
// cls → a window class (the scratch terminal); term → the terminal program (default TERMINAL; a
// test passes its fake).
function terminalCommand(cmd, hold, cls, term) {
    invariant(typeof cmd === "string" && cmd.trim() !== "", "an empty command")
    // a newline, not ";": `cmd &` and `cmd # note` must not break the hold
    var inner = hold ? cmd + "\nexec \"${SHELL:-sh}\"" : cmd
    return (term ? shQuote(term) : TERMINAL) + (cls ? " --class=" + shQuote(cls) : "") + " -e sh -c " + shQuote(inner)
}
// The private-window flag for a browser desktop id ("" none known).
function privateFlag(browserId) {
    var id = String(browserId || "").toLowerCase()
    for (var i = 0; i < PRIVATE_FLAGS.length; i++) if (id.indexOf(PRIVATE_FLAGS[i].match) >= 0) return PRIVATE_FLAGS[i].flag
    return ""
}
// The desktop id an alias names (spotlight.aliases, case-insensitive), "" none.
function resolveAlias(aliases, query) {
    var q = String(query || "").trim().toLowerCase()
    if (q === "" || !aliases) return ""
    for (var k in aliases) if (k.toLowerCase() === q) return String(aliases[k]).replace(/\.desktop$/, "")
    return ""
}
// The windows of an app (class equal to its startupClass, its id or the id's last dotted part,
// case-insensitive), most recently focused first.
function windowsOf(app, windows) {
    invariant(Array.isArray(windows), "windows is not a list")
    if (!app) return []
    var id = app.id.toLowerCase()
    var names = [id, id.substring(id.lastIndexOf(".") + 1)]
    if (app.startupClass) names.push(app.startupClass.toLowerCase())
    var out = windows.filter(function (w) { return names.indexOf(String(w["class"] || "").toLowerCase()) >= 0 })
    out.sort(function (a, b) { return a.focusHistoryId - b.focusHistoryId })
    return out
}

// Invariants (phase 6): they throw "apps invariant: …".
function invariant(cond, message) { if (!cond) throw new Error("apps invariant: " + message) }
