.pragma library
// The action catalogue of surfaces/spotlight.md §5.1 as data: names, keywords, verbs, arguments,
// risk, alternatives. Pure; Execute.qml performs them.
//
// A Catalogue entry:
//   { id: string ("wifi-off", "volume", "lock", …), group: "Session" | "Network" | "Attention" |
//       "Look" | "Display" | "Sound" | "Power" | "Capture" | "Shell" | "Windows" | "Files",
//     title: string ("Wi-Fi off"; with an argument: "Volume 40 %", built by the arg parser),
//     glyph: string,
//     keywords: [string] (the bracketed words of §5.1 and obvious synonyms),
//     verbs: [string] (first words that give the +15 action-verb bias: "wifi", "dark", "lock"),
//     arg: "" | "duration" | "minutes" | "percent" | "kelvin" | "accent" | "page" | "vpn" |
//          "sink" | "source" | "workspace" | "window" | "profile" (what follows the name),
//     argRequired: bool (without the argument the row is not offered),
//     risk: bool (Log out, Restart, Shut down, Force quit, Empty trash),
//     confirm: string ("Press Enter again to restart"),
//     alt: null | { label: string, do: string } (Shift+Enter: "Focus 50" → choose an intent),
//     when: "" | "power.allowSuspend" | "vpn" | "recording" | … (a condition the context must
//       meet for the row to exist) }
//
// A parsed action argument: { value: var, text: string (as shown in the title) }
