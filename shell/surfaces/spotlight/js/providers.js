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
//     frecency: { boost(id, query): number, global(id): number, hidden(id): bool } }
//
// Sources (the services' records, handed in by Spotlight.qml):
//   { apps: [App], windows: [window record], workspaces: [workspace record],
//     schema: { key: settings-schema entry }, values: { key: value }, binds: [Binds record],
//     emoji: EmojiData.items, clips: [Clip entry], recentFiles: [File], commands: [string],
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

// The rows of a Parsed query from every in-memory provider of its scope, scored and ranked
// (≤ maxResults), with the pattern rows of §4 on top where they apply, the no-results rows of
// §10 and the web row last. Slow providers are asked separately (Spotlight.qml).
function search(parsed, sources, ctx) { throw new Error("not implemented") }

// The empty view (§2): { pinned: [Row] (spotlight.pinned, else the 8 most-used apps), recent:
// [Row] (the last recentRows results chosen, any provider) }.
function emptyView(sources, ctx) { throw new Error("not implemented") }

// Per-provider row builders (rows matched against the folded query, scored by rank.js).
function appRows(query, sources, ctx) { throw new Error("not implemented") }
function windowRows(query, sources, ctx) { throw new Error("not implemented") }
function actionRows(query, parsed, ctx) { throw new Error("not implemented") }
function settingRows(query, sources, ctx) { throw new Error("not implemented") }
function emojiRows(query, sources, ctx) { throw new Error("not implemented") }
function clipRows(query, sources, ctx) { throw new Error("not implemented") }
function jotRows(text, ctx) { throw new Error("not implemented") }
function commandRows(text, sources, ctx) { throw new Error("not implemented") }
function workspaceRows(text, sources, ctx) { throw new Error("not implemented") }
function keyRows(query, sources, ctx) { throw new Error("not implemented") }
function fileRows(files, query, ctx, seq) { throw new Error("not implemented") }
// The pattern rows of §4: timers, stopwatch, focus, colour, URL, path.
function patternRows(parsed, ctx) { throw new Error("not implemented") }
// The calculator's row from an aptus-calc Answer (null for kind "none").
function calcRow(answer, ctx) { throw new Error("not implemented") }
// The web row: the search (or the web shortcut's site) for the text; null below webMinQueryChars.
function webRow(parsed, ctx) { throw new Error("not implemented") }
// §10: "No results for “xyz”" (not selectable) and "Search files for “xyz”".
function noResultRows(text) { throw new Error("not implemented") }
// §10: a multi-line or long query: "Jot this" (the web and calculator rows come separately).
function longQueryRows(parsed, ctx) { throw new Error("not implemented") }

// The search URL of an engine name or a URL with %s for the terms (encoded).
function webUrl(engine, terms) { throw new Error("not implemented") }
// "3 results", "1 result", "No results".
function countText(rows) { throw new Error("not implemented") }
// The footer's actions for a row (§2): Enter, the most useful modifier, ⌃K Actions.
function footerActions(row) { throw new Error("not implemented") }
// The action menu for a row (§5.2): every action of that result with its key. ctx gives the
// pinned list and, for files, the apps that open the type (ctx.openWith: [App]).
function menuFor(row, ctx) { throw new Error("not implemented") }
// A row the user chose: the Row for the empty view's recent list from its id (apps, windows
// gone, files, actions, settings, commands), or null when it no longer exists.
function rowForId(id, sources, ctx) { throw new Error("not implemented") }
