.pragma library
// The providers of surfaces/spotlight.md §5 that answer from memory, the special rows of §10, and
// what each row type offers in the footer and the action menu (§2, §5.2). Pure: Spotlight.qml
// hands in the services' records and the settings; slow providers (files, calculator) build
// their rows here too when their answer arrives.
//
// A Row (one shape for every provider):
//   { id: string (stable: "app:<desktop id>", "win:<address>", "action:<id>[:<arg>]",
//          "setting:<key>", "file:<path>", "cmd:<text>", "emoji:<chars>", "ws:<id or name>",
//          "key:<bind id>", "calc:<expr>", "colour:<hex>", "timer:<…>", "url:<url>",
//          "path:<path>", "jot:<text>", "web:<key>:<terms>", "clip:<cliphist id>", "none:<…>"),
//     provider: "apps" | "windows" | "actions" | "settings" | "calculator" | "files" |
//               "clipboard" | "emoji" | "jot" | "timers" | "commands" | "workspaces" | "keys" |
//               "web" | "none" (the pattern rows of §4 belong to a provider of §5, so its
//               enabled/boost settings apply: colour → "calculator", url → "web", path →
//               "files", durations and stopwatch → "timers", focus → "actions"),
//     topHit: bool (a pattern row of §4 or the calculator's row: match 1.0, ranked first),
//     title: string, subtitle: string, typeLabel: string ("Application", "File", …: trailing),
//     icon: string (an icon name or file URL) | glyph: string (Material Symbols name) |
//       emoji: string | swatch: "#rrggbb" (exactly one of them is set),
//     ranges: [[start, length], …] (matched characters of the title),
//     score: number, parts: Score parts (js/rank.js),
//     selectable: bool (false for "No results for …"),
//     slow: bool (answered by a slow provider), seq: int (the keystroke it answers),
//     preview: null | { kind: (Preview.qml kinds), path?, text?, address?, hex?, calc? },
//     toggle: null | { key: string, value: bool } (a boolean setting's inline switch),
//     risk: bool (destructive: Enter twice, §5.1), confirm: string ("Press Enter again to
//       restart"),
//     enter, shift, ctrl: null | Action (what Enter with that modifier does; Alt+Enter is Enter:
//       spotlight.md gives it no meaning),
//     keys: { "ctrl+c"?: Action, "ctrl+delete"?: Action, "ctrl+s"?: Action } (the other keys of
//       05 §5 and §5: copy the value, close a window / delete a clip, pin a clip),
//     frecency: bool (choosing it is recorded: apps, actions, settings, files, commands, emoji,
//       workspaces, keys; not windows (addresses die), clipboard, calculator, jot, timers, web,
//       pattern or "none" rows, which would keep typed text in frecency.json),
//     data: var (provider-specific: the app record, the window record, the file record, …) }
//
// An Action: { do: string (Execute.qml verb: "launch", "focus", "run-action", "open-setting",
//   "copy", "paste", "type", "open", "show-in-folder", "menu", …), label: string (footer,
//   "Open"), arg: var }
//
// A Footer action: { keys: "↵" | "⇧↵" | "⌃↵" | "⌃K", label: string }
//
// A Menu row (components/Menu.qml): { id, label, glyph?, icon?, keys? (Menu.qml's text form:
//   "Ctrl+Enter", "Shift+Enter", "Ctrl+Delete"), risk?, confirm?, enabled?, separator?, checked?,
//   submenu? }; ids are Execute.qml verbs with their argument ("open-with:<desktop id>").
//
// Context (what providers and the ranking need besides the query):
//   { now: ms, home: string, workspace: int (the focused monitor's active workspace),
//     focusedClass: string, focusedAddress: string, focusedApp: string (its desktop id),
//     settings: { … the spotlight.*, files.*, clipboard.*, apps.*, power.allowSuspend values … },
//     weights: Tokens.surfaces.spotlight, catalogue: js/actions.js context,
//     frecency: { boost(id, query): number, global(id): number, hidden(id): bool, topApps(n): [desktop id] },
//     iconFor(class): string, appNameFor(class): string (from the Apps records), scope: string,
//     jotAvailable: bool,
//     pinned: [desktop id] (spotlight.pinned, normalised), openWith: [App] (the apps for the
//       selected file's type, filled asynchronously by Files.appsFor; [] until then) }
//
// Sources (the services' records, handed in by Spotlight.qml):
//   { apps: [App], windows: [window record], workspaces: [workspace record],
//     schema: settings-schema.json ({ pages, keys }), value(key): var (Config.get), binds: [Binds record],
//     emoji: [{ item, match }] (EmojiData.search of the query: folded once at load), clips: [Clip entry], recentFiles: [File], commands: [string],
//     recentIds: [row id] (Frecency.recent) }
.import "../../../services/js/fold.js" as Fold
.import "../../../services/js/apps.js" as AJ
.import "../../../services/js/files.js" as FJ
.import "../../../services/js/clip.js" as CJ
.import "rank.js" as Rank
.import "actions.js" as Actions
.import "query.js" as Query

// The search engines of spotlight.searchEngine (any other value is a URL with %s).
var ENGINES = {
    duckduckgo: "https://duckduckgo.com/?q=%s",
    startpage: "https://www.startpage.com/do/search?q=%s",
    google: "https://www.google.com/search?q=%s",
    brave: "https://search.brave.com/search?q=%s",
    kagi: "https://kagi.com/search?q=%s"
}
// Argument kinds whose values may be recorded in frecency (no typed free text, no addresses).
var FRECENT_ARGS = ["percent", "kelvin", "workspace", "accent", "page", "sink", "source", "vpn", "duration"]
// The glyph of a file preview kind.
var FILE_GLYPHS = { folder: "folder", image: "image", pdf: "picture_as_pdf", text: "description", file: "draft" }

// A Row with every field present.
function row(o) {
    // one literal of a fixed shape (a for-in copy over defaults cost more than the ranking, 07 §12)
    return { id: o.id || "", provider: o.provider || "", title: o.title || "", subtitle: o.subtitle || "",
             typeLabel: o.typeLabel || "", icon: o.icon || "", glyph: o.glyph || "", emoji: o.emoji || "",
             swatch: o.swatch || "", ranges: o.ranges || [], score: o.score || 0, parts: o.parts || null,
             selectable: o.selectable !== false, slow: o.slow === true, seq: o.seq || 0, preview: o.preview || null,
             toggle: o.toggle || null, risk: o.risk === true, confirm: o.confirm || "", enter: o.enter || null,
             shift: o.shift || null, ctrl: o.ctrl || null, keys: o.keys || {}, frecency: o.frecency === true,
             topHit: o.topHit === true, data: o.data === undefined ? null : o.data }
}
// An Action.
function act(verb, label, arg) { return { do: verb, label: label, arg: arg === undefined ? null : arg } }
// The provider's enabled and boost settings.
function enabled(id, ctx) { return ctx.settings["spotlight.providers." + id + ".enabled"] !== false }
function boostOf(id, ctx) { var b = ctx.settings["spotlight.providers." + id + ".boost"]; return typeof b === "number" ? b : 0 }
// Score a row: its match, the type bias, frecency (when recorded) and context.
function finish(r, match, verbHit, query, ctx) {
    var w = ctx.weights
    var fre = r.frecency ? ctx.frecency.boost(r.id, query) + ctx.frecency.global(r.id) : 0
    return Rank.score(r, match, Rank.typeBias(r.provider, verbHit, boostOf(r.provider, ctx), w), fre, Rank.context(r, ctx, w), w)
}

// The rows of a Parsed query from every in-memory provider of its scope, scored and ranked
// (≤ maxResults), with the pattern rows of §4 on top where they apply, the no-results rows of
// §10 and the web row last. Slow providers are asked separately (Spotlight.qml).
function search(parsed, sources, ctx) {
    invariant(parsed && typeof parsed.scope === "string", "not a Parsed query")
    invariant(sources && Array.isArray(sources.apps) && Array.isArray(sources.windows), "sources incomplete")
    invariant(ctx && ctx.weights && ctx.weights.maxResults > 0, "context without weights")
    var q = parsed.folded
    var text = parsed.text.trim()
    var w = ctx.weights
    var rows = []
    function add(list) { for (var i = 0; i < list.length; i++) rows.push(list[i]) }
    switch (parsed.scope) {
    case "":
        if (parsed.long) { if (enabled("jot", ctx)) add(longQueryRows(parsed, ctx)); break }
        if (parsed.mode === "calc") break
        if (parsed.mode === "workspaces") { if (enabled("workspaces", ctx)) add(workspaceRows(text, sources, ctx)); break }
        if (parsed.mode === "web") break
        if (q === "") break
        if (enabled("apps", ctx)) add(appRows(q, sources, ctx))
        if (enabled("windows", ctx)) add(windowRows(q, sources, ctx))
        if (enabled("actions", ctx)) add(actionRows(q, parsed, ctx))
        if (enabled("settings", ctx)) add(settingRows(q, sources, ctx))
        if (enabled("files", ctx)) add(fileRows(sources.recentFiles, q, ctx, 0))
        if (enabled("clipboard", ctx) && q.length >= w.clipboardEverythingMinChars) add(clipRows(q, sources, ctx))
        add(patternRows(parsed, ctx))
        break
    case "files":
        if (enabled("files", ctx)) add(fileRows(sources.recentFiles, q, ctx, 0))
        if (text !== "" && text.indexOf("/") >= 0) {
            var p = "/" + text.replace(/^\/+/, "")
            rows.push(finish(row({ id: "path:" + p, provider: "files", title: "Open " + p, typeLabel: "Path", glyph: "folder_open",
                                   topHit: true, enter: act("open", "Open", p), shift: act("show-in-folder", "Show in folder", p) }),
                             null, false, q, ctx))
        }
        break
    case "clipboard": add(clipRows(q, sources, ctx)); break
    case "emoji": add(emojiRows(q, sources, ctx)); break
    case "run": add(commandRows(text, sources, ctx)); break
    case "jot": add(jotRows(text, ctx)); break
    case "keys": add(keyRows(q, sources, ctx)); break
    }
    rows = rows.filter(function (r) { return !ctx.frecency.hidden(r.id) })
    var ranked = Rank.sortRows(rows, w.maxResults)
    if (parsed.scope === "" && parsed.mode === "" && !parsed.long && q !== "" && !parsed.patterns.calc && ranked.length === 0)
        ranked = noResultRows(text)
    if (parsed.scope === "" && parsed.mode !== "calc" && enabled("web", ctx)) {
        var web = webRow(parsed, ctx)
        if (web) ranked.push(finish(web, null, false, q, ctx))
    }
    return ranked
}

// The empty view (§2): { pinned: [Row] (spotlight.pinned, else the 8 most-used apps), recent:
// [Row] (the last recentRows results chosen, any provider) }.
function emptyView(sources, ctx) {
    invariant(sources && Array.isArray(sources.recentIds), "sources.recentIds missing")
    invariant(ctx && Array.isArray(ctx.pinned), "ctx.pinned missing")
    var w = ctx.weights
    var byId = {}
    for (var i = 0; i < sources.apps.length; i++) byId[sources.apps[i].id] = sources.apps[i]
    var ids = ctx.pinned.length ? ctx.pinned : ctx.frecency.topApps(w.pinnedTileCount)
    var pinned = []
    for (var p = 0; p < ids.length && pinned.length < w.pinnedTileCount; p++)
        if (byId[ids[p]]) pinned.push(appRow(byId[ids[p]], sources, ctx, null))
    var recent = []
    for (var r = 0; r < sources.recentIds.length && recent.length < w.recentRows; r++) {
        var rr = rowForId(sources.recentIds[r], sources, ctx)
        if (rr && !ctx.frecency.hidden(rr.id)) recent.push(rr)
    }
    return { pinned: pinned, recent: recent }
}

// The row of an app (also for pinned tiles and recent rows).
function appRow(app, sources, ctx, match) {
    var wins = AJ.windowsOf(app, sources.windows)
    var n = wins.length
    return row({ id: "app:" + app.id, provider: "apps", title: app.name,
                 subtitle: n ? "Running · " + n + (n === 1 ? " window" : " windows") : (app.genericName || app.comment || ""),
                 typeLabel: "Application", icon: app.icon || app.id, ranges: match && match.field === "name" ? match.ranges : [],
                 enter: n ? act("focus", "Switch to", wins[0].address) : act("launch", "Open", app.id),
                 shift: act("launch-new", "New window", app.id),
                 ctrl: app.actions.length ? act("menu", "Actions", null) : null,
                 frecency: true, data: app })
}

// The match Candidates of apps and settings, built once per record (the records are replaced
// when their service rebuilds them, so a WeakMap never holds a stale one): 07 §12's 8 ms.
var candidates = new WeakMap()
function appCandidate(app) {
    var c = candidates.get(app)
    if (c === undefined) {
        c = { name: app.name, keywords: [app.genericName, app.executable].concat(app.keywords), paths: [app.comment] }
        c.blob = Rank.blobOf(c)
        candidates.set(app, c)
    }
    return c
}
function settingCandidate(entry, sources) {
    var c = candidates.get(entry)
    if (c === undefined) {
        c = { name: entry.label, keywords: entry.keywords || [], paths: [entry.description || "", pageLabel(entry.page, sources)] }
        c.blob = Rank.blobOf(c)
        candidates.set(entry, c)
    }
    return c
}

// Per-provider row builders (rows matched against the folded query, scored by rank.js).
function appRows(query, sources, ctx) {
    var w = ctx.weights, out = []
    var aliases = ctx.settings["spotlight.aliases"] || {}
    var aliased = {}
    for (var a in aliases) {
        var target = String(aliases[a]).replace(/\.desktop$/, "")
        ;(aliased[target] = aliased[target] || []).push(Fold.fold(a))
    }
    for (var i = 0; i < sources.apps.length; i++) {
        var app = sources.apps[i]
        var al = aliased[app.id] || []
        var c = appCandidate(app)
        var m = al.indexOf(query) >= 0 ? { score: 1, kind: "exact", field: "keyword", ranges: [] }
              : Rank.matchCandidate(query, al.length ? { name: c.name, keywords: c.keywords.concat(al), paths: c.paths } : c, w)
        // (an aliased app's candidate is built per keystroke without a blob: aliases are few)
        if (m) out.push(finish(appRow(app, sources, ctx, m), m, false, query, ctx))
    }
    return out
}
function windowRows(query, sources, ctx) {
    var w = ctx.weights, out = []
    for (var i = 0; i < sources.windows.length; i++) {
        var win = sources.windows[i]
        var cls = win["class"] || ""
        var app = ctx.appNameFor(cls)
        var ws = workspaceLabel(win.workspace, sources)
        var title = win.title || app
        var m = Rank.matchCandidate(query, { name: title, keywords: [cls, app, ws] }, w)
        if (!m) continue
        out.push(finish(row({ id: "win:" + win.address, provider: "windows", title: title,
                              subtitle: app + " · Workspace " + ws, typeLabel: "Window", icon: ctx.iconFor(cls),
                              ranges: m.field === "name" ? m.ranges : [], preview: { kind: "window", address: win.address },
                              enter: act("focus", "Switch to", win.address), shift: act("move-here", "Move here", win.address),
                              keys: { "ctrl+delete": act("close-window", "Close", win.address) }, data: win }),
                        m, false, query, ctx))
    }
    return out
}
// A workspace's label (its name, else its id).
function workspaceLabel(id, sources) {
    var list = sources.workspaces || []
    for (var i = 0; i < list.length; i++) if (list[i].id === id) return list[i].label || String(id)
    return String(id)
}
function actionRows(query, parsed, ctx) {
    var cands = Actions.candidates(parsed, ctx.catalogue)
    var out = []
    for (var i = 0; i < cands.length; i++) {
        var c = cands[i], e = c.entry
        var argValue = c.arg ? c.arg.value : null
        var id = "action:" + e.id + (c.arg && c.arg.text !== "" ? ":" + (typeof argValue === "object" ? JSON.stringify(argValue) : argValue) : "")
        out.push(finish(row({ id: id, provider: "actions", title: c.title, subtitle: e.group, typeLabel: "Action", glyph: e.glyph,
                              ranges: c.match.field === "name" && c.title === e.title ? c.match.ranges : [],
                              risk: e.risk, confirm: e.confirm,
                              enter: act("run-action", "Run", { id: e.id, arg: argValue }),
                              shift: e.shift ? act("run-action-shift", e.shift.label, { id: e.id, arg: argValue }) : null,
                              frecency: !c.arg || c.arg.text === "" || FRECENT_ARGS.indexOf(e.arg) >= 0, data: e }),
                        c.match, c.verbHit, query, ctx))
    }
    return out
}
// The row of a setting key.
function settingRow(key, entry, sources, ctx, match) {
    var page = pageLabel(entry.page, sources)
    var bool = entry.type === "bool"
    return row({ id: "setting:" + key, provider: "settings", title: entry.label,
                 subtitle: page + (entry.section ? " › " + entry.section : ""), typeLabel: "Setting", glyph: "settings",
                 ranges: match && match.field === "name" ? match.ranges : [],
                 toggle: bool ? { key: key, value: !!sources.value(key) } : null,
                 enter: act("open-setting", "Open", key), shift: bool ? act("toggle-setting", "Toggle", key) : null,
                 frecency: true, data: { key: key, page: entry.page } })
}
function pageLabel(id, sources) {
    var pages = (sources.schema && sources.schema.pages) || []
    for (var i = 0; i < pages.length; i++) if (pages[i].id === id) return pages[i].label
    return id ? id.charAt(0).toUpperCase() + id.substring(1) : "Settings"
}
function settingRows(query, sources, ctx) {
    var keys = (sources.schema && sources.schema.keys) || {}
    var out = []
    for (var key in keys) {
        var e = keys[key]
        if (!e.label || e.hidden) continue
        var m = Rank.matchCandidate(query, settingCandidate(e, sources), ctx.weights)
        if (m) out.push(finish(settingRow(key, e, sources, ctx, m), m, false, query, ctx))
    }
    return out
}
function emojiRows(query, sources, ctx) {
    var out = []
    var list = sources.emoji || []
    for (var i = 0; i < list.length; i++) {
        var it = list[i].item, m = list[i].match
        var name = it.n.charAt(0).toUpperCase() + it.n.substring(1)
        // a kaomoji is wider than the icon slot: it is the subtitle, with a glyph in the slot
        var kao = it.g === "kaomoji"
        var r = row({ id: "emoji:" + it.c, provider: "emoji", title: name, subtitle: kao ? it.c : (it.k || []).slice(0, 4).join(", "),
                      typeLabel: kao ? "Kaomoji" : it.g === "symbol" ? "Symbol" : "Emoji", emoji: kao ? "" : it.c,
                      glyph: kao ? "sentiment_satisfied" : "",
                      ranges: m && m.field === "name" ? m.ranges : [],
                      enter: act("type", "Type", it.c), shift: act("copy", "Copy", it.c),
                      ctrl: it.t ? act("menu", "Skin tone", null) : null, frecency: true, data: it })
        // keep EmojiData's order for an empty query; else the match decides
        out.push(finish(r, m || { score: 1 - i / 10000 }, false, query, ctx))
    }
    return out
}
// The strip of skin-tone modifiers.
var TONES = /\uD83C[\uDFFB-\uDFFF]/g
// The emoji with a skin tone (1…5, Ctrl+Enter menu), ZWJ sequences included.
function withTone(chars, tone) {
    invariant(tone >= 0 && tone <= 5, "tone out of range")
    var base = String(chars).replace(TONES, "")
    if (tone === 0) return base
    var hi = base.charCodeAt(0)
    var n = hi >= 0xD800 && hi <= 0xDBFF ? 2 : 1                 // the first code point (a surrogate pair)
    var rest = base.substring(n)
    if (rest.charAt(0) === "\uFE0F") rest = rest.substring(1)    // the modifier replaces the presentation selector
    return base.substring(0, n) + "\uD83C" + String.fromCharCode(0xDFFA + tone) + rest
}
function clipRows(query, sources, ctx) {
    var out = []
    var clips = sources.clips || []
    var scoped = query === "" || ctx.scope === "clipboard"
    for (var i = 0; i < clips.length; i++) {
        var e = clips[i]
        var title = CJ.title(e)
        var m = null
        if (query !== "") {
            if (!scoped && e.image) continue            // §5: the everything scope matches text only
            m = Rank.matchText(query, title, ctx.weights.matchScores)
            if (!m || (!scoped && m.kind === "fuzzy")) continue
            m.field = "name"
        }
        var r = row({ id: "clip:" + e.id, provider: "clipboard", title: title, subtitle: e.pinned ? "Pinned" : "",
                      typeLabel: e.image ? "Image" : "Text", glyph: e.pinned ? "keep" : (e.image ? "image" : "content_paste"),
                      ranges: m ? m.ranges : [],
                      preview: e.image ? { kind: "image", clip: e.id, format: e.format } : { kind: "clip-text", clip: e.id },
                      enter: act("clip-copy", "Copy", e.id), shift: act("clip-paste", "Paste", e.id),
                      keys: { "ctrl+s": act(e.pinned ? "clip-unpin" : "clip-pin", e.pinned ? "Unpin" : "Pin", e.id),
                              "ctrl+delete": act("clip-delete", "Delete", e.id), "ctrl+c": act("clip-copy", "Copy", e.id) },
                      data: e })
        // history order (pinned first, newest next) for an empty query, the match otherwise
        out.push(finish(r, m || { score: 1 - i / 10000 }, false, query, ctx))
    }
    return out
}
function jotRows(text, ctx) {
    var t = text.trim()
    if (t === "") return [row({ id: "none:jot", provider: "none", title: "Type a note", selectable: false, glyph: "edit_note",
                                subtitle: "Enter appends it to the inbox; [] makes it a todo" })]
    var todo = /^\[\s?\]\s*/.test(t)
    var body = t.replace(/^\[\s?\]\s*/, "")
    return [finish(row({ id: "jot:", provider: "jot", title: (todo ? "Add todo “" : "Jot “") + body + "”",
                         subtitle: ctx.jotAvailable ? "Inbox" : "Jot is not available yet", typeLabel: "Jot",
                         glyph: todo ? "check_box_outline_blank" : "edit_note", topHit: true,
                         enter: act("jot", "Jot", { text: body, todo: todo }),
                         shift: act("jot-open", "Jot and open Today", { text: body, todo: todo }) }), null, false, "", ctx)]
}
// One command row.
function commandRow(cmd, subtitle, top) {
    return row({ id: "cmd:" + cmd, provider: "commands", title: cmd, subtitle: subtitle, typeLabel: "Command", glyph: "terminal",
                 topHit: top, enter: act("run-terminal", "Run", cmd), shift: act("run-background", "Run in background", cmd),
                 ctrl: act("run-scratch", "Run in scratch", cmd), frecency: true })
}
function commandRows(text, sources, ctx) {
    var out = []
    if (text !== "") out.push(finish(commandRow(text, "Run in a terminal", true), null, false, "", ctx))
    var hist = sources.commands || []
    var f = Fold.fold(text)
    for (var i = 0; i < hist.length; i++) {
        if (hist[i] === text || (f !== "" && Fold.fold(hist[i]).indexOf(f) < 0)) continue
        out.push(finish(commandRow(hist[i], "Earlier", false), { score: 0.5 - i / 1000 }, false, "", ctx))
    }
    return out
}
function workspaceRows(text, sources, ctx) {
    var list = (sources.workspaces || []).filter(function (x) { return !x.special })
    var t = text.trim(), out = []
    function wsRow(id, label, sub) {
        return finish(row({ id: "ws:" + id, provider: "workspaces", title: "Workspace " + label, subtitle: sub, typeLabel: "Workspace",
                            glyph: "space_dashboard", enter: act("ws-go", "Go", id), shift: act("ws-move", "Move window here", id),
                            frecency: true }), { score: 1 }, false, "", ctx)
    }
    if (/^\d{1,2}$/.test(t)) {
        var n = +t
        var found = list.filter(function (x) { return x.id === n })[0]
        if (found) out.push(wsRow(n, found.label, found.windows + (found.windows === 1 ? " window" : " windows")))
        else if (n >= 1 && n <= 10) out.push(wsRow(n, String(n), "Empty"))
        return out
    }
    var f = Fold.fold(t)
    for (var i = 0; i < list.length; i++) {
        var x = list[i]
        if (f !== "" && Fold.fold(x.label).indexOf(f) < 0) continue
        out.push(wsRow(x.id, x.label, x.windows + (x.windows === 1 ? " window" : " windows")))
    }
    return out
}
function keyRows(query, sources, ctx) {
    var binds = sources.binds || []
    if (binds.length === 0)
        return [row({ id: "none:keys", provider: "none", title: "No keybinds known yet", selectable: false, glyph: "keyboard" })]
    var out = []
    for (var i = 0; i < binds.length; i++) {
        var b = binds[i]
        if (b.hidden) continue
        var m = query === "" ? { score: 1 - i / 10000 } : Rank.matchCandidate(query, { name: b.description || b.id, keywords: [b.chord, b.group] }, ctx.weights)
        if (!m) continue
        out.push(finish(row({ id: "key:" + b.id, provider: "keys", title: b.description || b.id, subtitle: b.group || "",
                              typeLabel: b.chord || "", glyph: "keyboard", ranges: m.ranges || [],
                              enter: act("key-perform", "Run", b.id), frecency: true, data: b }), m, false, query, ctx))
    }
    return out
}
function fileRows(files, query, ctx, seq) {
    invariant(Array.isArray(files), "files is not a list")
    invariant(typeof seq === "number", "seq missing")
    var out = []
    for (var i = 0; i < files.length; i++) {
        var f = files[i]
        var m = null
        if (query !== "") {
            m = Rank.matchCandidate(query, { name: f.name, paths: [f.path] }, ctx.weights)
            // a search hit has every word, maybe in another order (2026-invoice for "invoice 2026"):
            // it stays, ranked low
            if (!m && f.source !== "search") continue
        } else if (f.source === "search") continue
        var kind = FJ.previewKind(f)
        out.push(finish(row({ id: "file:" + f.path, provider: "files", title: f.name, subtitle: f.dir,
                              typeLabel: f.isDir ? "Folder" : "File", glyph: FILE_GLYPHS[kind] || "draft",
                              ranges: m && m.field === "name" ? m.ranges : [], slow: f.source === "search", seq: seq,
                              preview: { kind: kind, path: f.path },
                              enter: act("open", "Open", f.path), shift: act("show-in-folder", "Show in folder", f.path),
                              ctrl: f.isDir ? null : act("menu", "Open with", null),
                              keys: { "ctrl+c": act("copy-text", "Copy path", f.path) }, frecency: true, data: f }),
                        m || { score: 1 - i / 10000 }, false, query, ctx))
    }
    return out
}
// The pattern rows of §4: timers, stopwatch, colour, URL, path.
function patternRows(parsed, ctx) {
    var p = parsed.patterns, out = []
    var d = p.duration
    if (d && enabled("timers", ctx)) {
        if (d.alarm)
            out.push(row({ id: "timer:alarm:" + d.at, provider: "timers", title: "Alarm " + d.at + (d.label ? " · " + d.label : ""),
                           typeLabel: "Alarm", glyph: "alarm", topHit: true, enter: act("alarm", "Set alarm", d),
                           shift: act("rewrite", "Add a label", "alarm " + d.at + " ") }))
        else
            out.push(row({ id: "timer:" + d.ms, provider: "timers", title: "Timer " + Actions.durationText(d.ms) + (d.label ? " · " + d.label : ""),
                           typeLabel: "Timer", glyph: "timer", topHit: true, enter: act("timer", "Start", d),
                           shift: act("rewrite", "Start with a label", "timer " + Actions.durationText(d.ms).replace(/ /g, "") + " ") }))
    }
    if (p.stopwatch && enabled("timers", ctx))
        out.push(row({ id: "timer:stopwatch", provider: "timers", title: "Stopwatch", typeLabel: "Timer", glyph: "timer",
                       topHit: true, enter: act("stopwatch", "Start", null) }))
    if (p.colour && enabled("calculator", ctx))
        out.push(row({ id: "colour:" + p.colour.hex, provider: "calculator", title: p.colour.hex,
                       subtitle: p.colour.input.toLowerCase() !== p.colour.hex ? p.colour.input : "Colour", typeLabel: "Colour",
                       swatch: p.colour.hex, topHit: true, preview: { kind: "colour", hex: p.colour.hex },
                       enter: act("copy", "Copy", p.colour.hex), keys: { "ctrl+c": act("copy", "Copy", p.colour.hex) } }))
    if (p.url && enabled("web", ctx))
        out.push(row({ id: "url:" + p.url, provider: "web", title: "Open " + p.url.replace(/^https:\/\//, ""), typeLabel: "Link",
                       glyph: "link", topHit: true, enter: act("url", "Open", p.url), shift: act("copy", "Copy", p.url) }))
    if (p.path && enabled("files", ctx))
        out.push(row({ id: "path:" + p.path, provider: "files", title: "Open " + parsed.text.trim(), typeLabel: "Path",
                       glyph: "folder_open", topHit: true, enter: act("open", "Open", p.path),
                       shift: act("show-in-folder", "Show in folder", p.path) }))
    for (var i = 0; i < out.length; i++) finish(out[i], null, false, parsed.folded, ctx)
    return out
}
// The calculator's row from an aptus-calc Answer (null for kind "none").
function calcRow(answer, ctx) {
    invariant(answer && typeof answer.kind === "string", "not a calc answer")
    if (answer.kind === "none" || !enabled("calculator", ctx)) return null
    var r = row({ id: "calc:" + answer.expr, provider: "calculator", title: answer.title, subtitle: answer.expr,
                  typeLabel: answer.kind === "number" ? "Calculator" : answer.kind === "unit" ? "Conversion"
                           : answer.kind === "base" ? "Conversion" : answer.kind === "date" ? "Date" : "Time",
                  glyph: answer.kind === "date" ? "event" : answer.kind === "time" ? "schedule" : "calculate",
                  topHit: true, slow: true, seq: answer.seq, preview: { kind: "calc", calc: answer },
                  enter: act("copy", "Copy", answer.copy), shift: act("paste", "Paste", answer.copy),
                  ctrl: act("copy", "Copy expression", answer.expr + " = " + answer.value),
                  keys: { "ctrl+c": act("copy", "Copy", answer.copy) } })
    return finish(r, null, false, "", ctx)
}
// The web row: the search (or the web shortcut's site) for the text; null below webMinQueryChars.
function webRow(parsed, ctx) {
    var text = parsed.web ? parsed.web.terms : parsed.text.trim().replace(/\s+/g, " ")
    if (!parsed.web && text.length < ctx.weights.webMinQueryChars) return null
    var url = webUrl(parsed.web ? parsed.web.url : String(ctx.settings["spotlight.searchEngine"] || "duckduckgo"), text)
    var host = parsed.web ? (/^https?:\/\/(?:www\.)?([^\/]+)/.exec(parsed.web.url) || [0, parsed.web.key])[1] : ""
    return row({ id: "web:" + (parsed.web ? parsed.web.key : "") + ":" + text, provider: "web",
                 title: parsed.web ? "Search " + host + " for “" + text + "”" : "Search the web for “" + text + "”",
                 typeLabel: "Web", glyph: "travel_explore", topHit: !!parsed.web,
                 enter: act("web", "Open", url), shift: act("copy", "Copy URL", url), ctrl: act("web-private", "Private window", url) })
}
// §10: "No results for “xyz”" (not selectable) and "Search files for “xyz”".
function noResultRows(text) {
    return [row({ id: "none:" + text, provider: "none", title: "No results for “" + text + "”", selectable: false, glyph: "search_off" }),
            row({ id: "none:files", provider: "none", title: "Search files for “" + text + "”", glyph: "manage_search",
                  enter: act("files-scope", "Search files", text) })]
}
// §10: a multi-line or long query: "Jot this" (the web and calculator rows come separately).
function longQueryRows(parsed, ctx) {
    var first = parsed.text.trim().split("\n")[0]
    return [finish(row({ id: "jot:long", provider: "jot", title: "Jot this", subtitle: first.length > 80 ? first.substring(0, 80) + "…" : first,
                         typeLabel: "Jot", glyph: "edit_note", enter: act("jot", "Jot", { text: parsed.text.trim(), todo: false }) }),
                   { score: 1 }, false, "", ctx)]
}

// The search URL of an engine name or a URL with %s for the terms (encoded).
function webUrl(engine, terms) {
    invariant(typeof engine === "string" && engine !== "", "no engine")
    var tpl = ENGINES[engine] || engine
    var enc = encodeURIComponent(terms)
    return tpl.indexOf("%s") >= 0 ? tpl.replace("%s", enc) : tpl + enc
}
// "3 results", "1 result", "No results".
function countText(rows) {
    var n = 0
    for (var i = 0; i < rows.length; i++) if (rows[i].selectable && rows[i].provider !== "none" && rows[i].id.indexOf("web:") !== 0) n++
    return n === 0 ? "No results" : n === 1 ? "1 result" : n + " results"
}
// The footer's actions for a row (§2): Enter, the most useful modifier, ⌃K Actions.
function footerActions(row) {
    if (!row || !row.enter) return []
    var out = [{ keys: "↵", label: row.enter.label }]
    if (row.shift) out.push({ keys: "⇧↵", label: row.shift.label })
    else if (row.ctrl) out.push({ keys: "⌃↵", label: row.ctrl.label })
    out.push({ keys: "⌃K", label: "Actions" })
    return out
}
// The menu row of an Action with its key text.
function mrow(id, label, glyph, keys, more) {
    var r = { id: id, label: label, glyph: glyph || "" }
    if (keys) r.keys = keys
    for (var k in more || {}) r[k] = more[k]
    return r
}
// The action menu for a row (§5.2): every action of that result with its key. ctx gives the
// pinned list and, for files, the apps that open the type (ctx.openWith: [App]).
function menuFor(r, ctx) {
    invariant(r && typeof r.provider === "string", "not a row")
    var sep = { separator: true }
    var hide = mrow("hide", "Hide from results", "visibility_off")
    switch (r.provider) {
    case "apps":
        var app = r.data, out = [mrow(r.enter.do + ":" + r.enter.arg, r.enter.label, "open_in_new", "Enter"),
                                 mrow("launch-new:" + app.id, "New window", "add", "Shift+Enter")]
        if (app.actions.length) {
            out.push(sep)
            for (var i = 0; i < app.actions.length; i++)
                out.push(mrow("launch-action:" + app.id + "|" + app.actions[i].id, app.actions[i].name, "", i === 0 ? "Ctrl+Enter" : ""))
        }
        var pinned = ctx.pinned.indexOf(app.id) >= 0
        out.push(sep, mrow((pinned ? "unpin-app:" : "pin-app:") + app.id, pinned ? "Unpin from Spotlight" : "Pin to Spotlight", "keep"),
                 hide, mrow("desktop-file:" + app.id, "Show desktop file", "description"))
        return out
    case "files":
        var f = r.data
        if (!f) return [mrow(r.enter.do + ":" + r.enter.arg, r.enter.label, "open_in_new", "Enter"), mrow("show-in-folder:" + r.enter.arg, "Show in folder", "folder", "Shift+Enter")]
        var withApps = (ctx.openWith || []).map(function (x) { return mrow("open-with:" + x.id, x.name, "", "", { icon: x.icon }) })
        var fo = [mrow("open:" + f.path, "Open", "open_in_new", "Enter")]
        if (!f.isDir) fo.push(mrow("open-with", "Open with", "apps", "Ctrl+Enter", withApps.length ? { submenu: withApps } : { enabled: false }))
        fo.push(mrow("show-in-folder:" + f.path, "Show in folder", "folder", "Shift+Enter"),
                mrow("copy-text:" + f.path, "Copy path", "content_copy", "Ctrl+C"), mrow("copy-file:" + f.path, "Copy file", "file_copy"),
                mrow("open-terminal:" + (f.isDir ? f.path : f.path.replace(/\/[^\/]*$/, "") || "/"), "Open in terminal", "terminal"),
                sep, mrow("trash:" + f.path, "Move to trash", "delete", "", { risk: true, confirm: "Move to the trash?" }))
        return fo
    case "windows":
        var a = r.data.address
        return [mrow("focus:" + a, "Switch to", "open_in_new", "Enter"), mrow("move-here:" + a, "Move here", "move_down", "Shift+Enter"),
                mrow("float:" + a, r.data.floating ? "Tile" : "Float", "picture_in_picture"),
                mrow("close-window:" + a, "Close", "close", "Ctrl+Delete"), sep,
                mrow("kill-window:" + a, "Force quit", "dangerous", "", { risk: true, confirm: "Force quit this window?" })]
    case "clipboard":
        var e = r.data
        return [mrow("clip-copy:" + e.id, "Copy", "content_copy", "Enter"), mrow("clip-paste:" + e.id, "Paste", "content_paste_go", "Shift+Enter"),
                mrow((e.pinned ? "clip-unpin:" : "clip-pin:") + e.id, e.pinned ? "Unpin" : "Pin", "keep", "Ctrl+S"),
                mrow("clip-delete:" + e.id, "Delete", "delete", "Ctrl+Delete"), sep,
                mrow("clip-clear", "Delete all…", "delete_sweep", "", { risk: true, confirm: "Delete every entry that is not pinned?" })]
    default:
        var o = []
        if (r.enter) o.push(mrow("row:enter", r.enter.label, "", "Enter", r.risk ? { risk: true, confirm: r.confirm } : {}))
        if (r.shift) o.push(mrow("row:shift", r.shift.label, "", "Shift+Enter"))
        if (r.ctrl && r.ctrl.do !== "menu") o.push(mrow("row:ctrl", r.ctrl.label, "", "Ctrl+Enter"))
        if (r.provider === "emoji" && r.data && r.data.t) {
            var tones = []
            for (var t = 1; t <= 5; t++) tones.push(mrow("type:" + withTone(r.data.c, t), withTone(r.data.c, t), ""))
            o.push(mrow("tones", "Skin tone", "palette", "Ctrl+Enter", { submenu: tones }))
        }
        if (r.frecency) o.push(sep, hide)
        return o
    }
}
// A row the user chose: the Row for the empty view's recent list from its id (apps, windows
// gone, files, actions, settings, commands), or null when it no longer exists.
function rowForId(id, sources, ctx) {
    var colon = id.indexOf(":")
    var kind = id.substring(0, colon), rest = id.substring(colon + 1)
    var i
    switch (kind) {
    case "app":
        for (i = 0; i < sources.apps.length; i++) if (sources.apps[i].id === rest) return appRow(sources.apps[i], sources, ctx, null)
        return null
    case "file":
        for (i = 0; i < sources.recentFiles.length; i++)
            if (sources.recentFiles[i].path === rest) return fileRows([sources.recentFiles[i]], "", ctx, 0)[0] || null
        return null
    case "action":
        // "action:<id>" or, for an argument kind of FRECENT_ARGS, "action:<id>:<value>" (actionRows)
        var cut = rest.indexOf(":")
        var e = Actions.byId(cut < 0 ? rest : rest.substring(0, cut))
        if (!e || !Actions.holds(e, ctx.catalogue)) return null
        var arg = null
        if (cut >= 0) {
            if (FRECENT_ARGS.indexOf(e.arg) < 0) return null
            arg = Actions.storedArg(e.arg, rest.substring(cut + 1), ctx.catalogue)
            if (!arg) return null
        } else if (e.argRequired) return null
        return row({ id: id, provider: "actions", title: arg ? e.titleArg.replace("%s", arg.text) : e.title, subtitle: e.group,
                     typeLabel: "Action", glyph: e.glyph, risk: e.risk, confirm: e.confirm,
                     enter: act("run-action", "Run", { id: e.id, arg: arg ? arg.value : null }),
                     shift: arg && e.shift ? act("run-action-shift", e.shift.label, { id: e.id, arg: arg.value }) : null,
                     frecency: true, data: e })
    case "setting":
        var entry = sources.schema && sources.schema.keys ? sources.schema.keys[rest] : null
        return entry && entry.label ? settingRow(rest, entry, sources, ctx, null) : null
    case "cmd":
        return commandRow(rest, "Command", false)
    default:
        return null
    }
}

// Invariants (phase 6): they throw "providers invariant: …".
function invariant(cond, message) { if (!cond) throw new Error("providers invariant: " + message) }
