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
//     frecency: { boost(id, query): number, global(id): number, hidden(id): bool },
//     pinned: [desktop id] (spotlight.pinned, normalised), openWith: [App] (the apps for the
//       selected file's type, filled asynchronously by Files.appsFor; [] until then) }
//
// Sources (the services' records, handed in by Spotlight.qml):
//   { apps: [App], windows: [window record], workspaces: [workspace record],
//     schema: { key: settings-schema entry }, values: { key: value }, binds: [Binds record],
//     emoji: [{ item, match }] (EmojiData.search of the query: folded once at load), clips: [Clip entry], recentFiles: [File], commands: [string],
//     recentIds: [row id] (Frecency.recent) }
.import "../../../services/js/fold.js" as Fold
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

// TODO(phase): per scope: '' → long ? longQueryRows + web : apps, windows, actions, settings, emoji? no (only
//   `:`), clipboard (≥ clipboardEverythingMinChars), recent files, workspaces (mode ws),
//   commands? no, patternRows, keys? no; files → fileRows(recent) (+ the open-path row for '/' +
//   text); clipboard → clipRows (all when empty); emoji → emojiRows; run → commandRows; jot →
//   jotRows; keys → keyRows; skip providers with spotlight.providers.<id>.enabled false and
//   hidden ids; rank.sortRows(maxResults); empty everything result → noResultRows + web.
// The rows of a Parsed query from every in-memory provider of its scope, scored and ranked
// (≤ maxResults), with the pattern rows of §4 on top where they apply, the no-results rows of
// §10 and the web row last. Slow providers are asked separately (Spotlight.qml).
function search(parsed, sources, ctx) {
    invariant(parsed && typeof parsed.scope === "string", "not a Parsed query")
    invariant(sources && Array.isArray(sources.apps) && Array.isArray(sources.windows), "sources incomplete")
    invariant(ctx && ctx.weights && ctx.weights.maxResults > 0, "context without weights")
    throw new Error("not implemented")
}

// TODO(phase): pinned: spotlight.pinned (normalised ids, existing apps) else Frecency top apps, up to
//   pinnedTileCount; recent: Frecency recent ids → rowForId, skipping gone ones, recentRows of
//   them.
// The empty view (§2): { pinned: [Row] (spotlight.pinned, else the 8 most-used apps), recent:
// [Row] (the last recentRows results chosen, any provider) }.
function emptyView(sources, ctx) {
    invariant(sources && Array.isArray(sources.recentIds), "sources.recentIds missing")
    invariant(ctx && Array.isArray(ctx.pinned), "ctx.pinned missing")
    throw new Error("not implemented")
}

// TODO(phase): Candidate { name, keywords: genericName + keywords + executable + aliases pointing at it,
//   paths: comment }; running (windowsOf) → title stays, subtitle 'Running · n windows', enter =
//   focus most recent, shift = new instance; ctrl = menu of desktop actions.
// Per-provider row builders (rows matched against the folded query, scored by rank.js).
function appRows(query, sources, ctx) { throw new Error("not implemented") }
// TODO(phase): Candidate { name: title, keywords: class, app name, workspace name }; enter focus, shift move-
//   here, keys ctrl+delete close; preview window (address).
function windowRows(query, sources, ctx) { throw new Error("not implemented") }
// TODO(phase): Actions.candidates(query, ctx.catalogue) → rows with risk/confirm/alt from the entry; verbHit
//   gives the verb bias.
function actionRows(query, parsed, ctx) { throw new Error("not implemented") }
// TODO(phase): schema entries with a label (skip patterns and hidden ones): Candidate { name: label, keywords,
//   paths: description, page › section }; bool → toggle { key, value }; enter open-setting, shift
//   toggle (bools).
function settingRows(query, sources, ctx) { throw new Error("not implemented") }
// TODO(phase): EmojiData.search via sources.emoji (already folded keys); title = name, emoji = c; enter type,
//   shift copy, ctrl skin-tone menu when t.
function emojiRows(query, sources, ctx) { throw new Error("not implemented") }
// TODO(phase): strip existing U+1F3FB…1F3FF; insert the modifier after the first code point of
//   each person part of a ZWJ sequence that is a modifier base (emoji.json t marks the base),
//   before any U+FE0F; tone 0 = none.
// The emoji with a skin tone (1…5, Ctrl+Enter menu), ZWJ sequences included.
function withTone(chars, tone) {
    invariant(tone >= 0 && tone <= 5, "tone out of range")
    throw new Error("not implemented")
}
// TODO(phase): match the folded preview text (substring/fuzzy) or all entries for an empty query; pinned
//   first; image entries get preview kind image; enter copy, shift paste, keys ctrl+s pin,
//   ctrl+delete delete, ctrl+c copy.
function clipRows(query, sources, ctx) { throw new Error("not implemented") }
// TODO(phase): 'Jot “text”' (enter jot, shift jot-and-open-today); `[] ` prefix → 'Add todo'; available false
//   → subtitle 'Jot is not available yet'.
function jotRows(text, ctx) { throw new Error("not implemented") }
// TODO(phase): first the typed command (enter terminal, shift background, ctrl scratch), then history commands
//   matching (Frecency.commands) as rows with the same actions.
function commandRows(text, sources, ctx) { throw new Error("not implemented") }
// TODO(phase): `ws` alone: every workspace; a number → that id (also empty ones 1..10); a name → workspaces
//   whose name matches; enter go, shift move-focused-window.
function workspaceRows(text, sources, ctx) { throw new Error("not implemented") }
// TODO(phase): Binds records: Candidate { name: description, keywords: [keys, group] }; trailing keycaps;
//   enter perform (Binds.perform(id)).
function keyRows(query, sources, ctx) { throw new Error("not implemented") }
// TODO(phase): File records → rows: title name, subtitle shortDir, typeLabel 'Folder'|'File', icon by
//   mime/kind, preview kind (files.previewKind); enter open, shift show-in-folder, ctrl open-with
//   menu, keys ctrl+c copy path; slow + seq for search hits.
function fileRows(files, query, ctx, seq) {
    invariant(Array.isArray(files), "files is not a list")
    invariant(typeof seq === "number", "seq missing")
    throw new Error("not implemented")
}
// TODO(phase): parsed.patterns: duration → timer/alarm row (timers); stopwatch; colour → swatch row
//   (calculator, preview colour); url → open link (web); path → open path (files); each topHit.
// The pattern rows of §4: timers, stopwatch, focus, colour, URL, path.
function patternRows(parsed, ctx) { throw new Error("not implemented") }
// TODO(phase): answer.kind none → null; title answer.title, subtitle expr, glyph 'calculate', topHit, preview
//   calc (value, detail); enter copy+close, shift paste, ctrl copy 'expr = value'.
// The calculator's row from an aptus-calc Answer (null for kind "none").
function calcRow(answer, ctx) {
    invariant(answer && typeof answer.kind === "string", "not a calc answer")
    throw new Error("not implemented")
}
// TODO(phase): text length ≥ webMinQueryChars (or a web shortcut) → 'Search the web for “text”' / 'Search
//   <host> for “terms”'; enter open, shift copy URL, ctrl private window; provider web (bias
//   −1000 keeps it last).
// The web row: the search (or the web shortcut's site) for the text; null below webMinQueryChars.
function webRow(parsed, ctx) { throw new Error("not implemented") }
// TODO(phase): { provider none, selectable false, title 'No results for “text”' } and 'Search files for
//   “text”' (enter switches to the files scope).
// §10: "No results for “xyz”" (not selectable) and "Search files for “xyz”".
function noResultRows(text) { throw new Error("not implemented") }
// TODO(phase): 'Jot this' (jot provider) only; Spotlight adds the calculator row when it parses and the web
//   row.
// §10: a multi-line or long query: "Jot this" (the web and calculator rows come separately).
function longQueryRows(parsed, ctx) { throw new Error("not implemented") }

// TODO(phase): ENGINES[engine] || engine; replace %s with encodeURIComponent(terms).
// The search URL of an engine name or a URL with %s for the terms (encoded).
function webUrl(engine, terms) {
    invariant(typeof engine === "string" && engine !== "", "no engine")
    throw new Error("not implemented")
}
// TODO(phase): selectable rows without web/none: 0 → 'No results', 1 → '1 result', n → 'n results'.
// "3 results", "1 result", "No results".
function countText(rows) { throw new Error("not implemented") }
// TODO(phase): [{ ↵, row.enter.label }, { ⇧↵, row.shift.label } when present, { ⌃↵, row.ctrl.label } when
//   there is room (only when no shift), { ⌃K, 'Actions' }]; risk rows: [{ ↵, 'Press again' }].
// The footer's actions for a row (§2): Enter, the most useful modifier, ⌃K Actions.
function footerActions(row) {
    invariant(row && row.enter, "a row without an Enter action")
    throw new Error("not implemented")
}
// TODO(phase): §5.2 per provider: apps (Open/Switch to, New window, desktop actions, Pin/Unpin to Spotlight,
//   Hide from results, Show desktop file), files (Open, Open with ▸ ctx.openWith, Show in folder,
//   Copy path, Copy file, Open in terminal for folders, Move to trash risk), windows (Switch to,
//   Move here, Float/Tile, Close, Force quit risk), clipboard (Copy, Paste, Pin/Unpin, Delete,
//   Delete all… risk); others: their enter/shift/ctrl actions + Hide from results; keys in
//   Menu.qml text form.
// The action menu for a row (§5.2): every action of that result with its key. ctx gives the
// pinned list and, for files, the apps that open the type (ctx.openWith: [App]).
function menuFor(row, ctx) {
    invariant(row && typeof row.provider === "string", "not a row")
    throw new Error("not implemented")
}
// TODO(phase): split the id prefix: app → appRows match-less row for that app; file → fileRecord if it still
//   exists (Files.recent knows); action/setting/cmd/emoji/ws/key → their row builders by id;
//   anything else null.
// A row the user chose: the Row for the empty view's recent list from its id (apps, windows
// gone, files, actions, settings, commands), or null when it no longer exists.
function rowForId(id, sources, ctx) { throw new Error("not implemented") }

// Invariants (phase 6): they throw "providers invariant: …".
function invariant(cond, message) { if (!cond) throw new Error("providers invariant: " + message) }
