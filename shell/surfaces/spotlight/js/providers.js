.pragma library
// The providers of surfaces/spotlight.md §5 that answer from memory, the special rows of §10, and
// what each row type offers in the footer and the action menu (§2, §5.2). Pure: Spotlight.qml
// hands in the services' records and the settings; slow providers (files, calculator) build
// their rows here too when their answer arrives.
//
// A Row (one shape for every provider):
//   { id: string (stable: "app:<desktop id>", "win:<address>", "action:<id>[:<arg>]",
//          "setting:<key>", "file:<path>", "cmd:<text>", "emoji:<chars>", "ws:<id or name>",
//          "key:<bind id>", "calc:<expr>", "colour:<hex>", "timer:<…>", "focus:<…>", "url:<url>",
//          "path:<path>", "jot:<text>", "web:<key>:<terms>", "clip:<cliphist id>", "none:<…>"),
//     provider: "apps" | "windows" | "actions" | "settings" | "calculator" | "files" |
//               "clipboard" | "emoji" | "jot" | "timers" | "commands" | "workspaces" | "keys" |
//               "web" | "none",
//     title: string, subtitle: string, typeLabel: string ("Application", "File", …: trailing),
//     icon: string (an icon name or file URL) | glyph: string (Material Symbols name) |
//       emoji: string | swatch: "#rrggbb" (exactly one of them is set),
//     ranges: [[start, length], …] (matched characters of the title),
//     score: number, parts: Score parts (js/rank.js),
//     selectable: bool (false for "No results for …"),
//     slow: bool (answered by a slow provider), seq: int (the keystroke it answers),
//     preview: null | { kind: (Preview.qml kinds), path?, text?, address?, hex?, calc? },
//     toggle: null | { key: string, value: bool } (a boolean setting's inline switch),
//     risk: bool (destructive: Enter twice, §5.1), confirmText: string ("Press Enter again to
//       restart"),
//     enter, shift, ctrl, alt: null | Action (what Enter with that modifier does),
//     data: var (provider-specific: the app record, the window record, the file record, …) }
//
// An Action: { do: string (Execute.qml verb: "launch", "focus", "run-action", "open-setting",
//   "copy", "paste", "type", "open", "show-in-folder", "menu", …), label: string (footer,
//   "Open"), arg: var }
//
// A Footer action: { keys: "↵" | "⇧↵" | "⌃↵" | "⌥↵" | "⌃K", label: string }
//
// A Menu row (components/Menu.qml): { id, label, glyph?, icon?, keys?, risk?, confirm?, enabled?,
//   separator?, checked?, submenu? }; ids are Execute.qml verbs with their argument
//   ("menu:open-with:<desktop id>").
//
// Context (what providers and the ranking need besides the query):
//   { now: ms, workspace: int (the focused monitor's active workspace), focusedClass: string,
//     focusedAddress: string, settings: { … the spotlight.*, files.*, clipboard.*, apps.*,
//     power.allowSuspend values … }, weights: Tokens.surfaces.spotlight }
