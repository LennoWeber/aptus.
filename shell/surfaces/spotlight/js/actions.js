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
//     arg: "" | "duration" | "focus" ({ minutes, intent }) | "percent" | "kelvin" | "accent" |
//          "page" | "vpn" | "sink" | "source" | "workspace" | "window" | "name" (what follows
//          the name),
//     argRequired: bool (without the argument the row is not offered),
//     risk: bool (Log out, Restart, Shut down, Force quit, Empty trash),
//     confirm: string ("Press Enter again to restart"),
//     shift: null | { label: string, do: string } (Shift+Enter, the alternative: "Focus 50" →
//       choose an intent),
//     when: "" | "power.allowSuspend" | "vpn" | "recording" | … (a condition the context must
//       meet for the row to exist) }
//
// A parsed action argument: { value: var, text: string (as shown in the title) }
//
// An action Candidate (what candidates() returns; providers.js turns it into a Row):
//   { entry: Catalogue entry, arg: null | parsed argument, title: string, verbHit: bool,
//     match: js/rank.js Match }
//
// The catalogue's context (from Spotlight): { allowSuspend: bool, vpns: [name],
//   vpnActive: bool, recording: bool, accents: [name], pages: [{ id, label }],
//   sinks: [{ id, label }], sources: [{ id, label }] (Audio's records: setDefaultSink takes the
//   id), windows: [window record] }
.import "query.js" as Query
.import "rank.js" as Rank

// The catalogue (§5.1), in group order.
var CATALOGUE = []

// TODO(phase): duration: query.parseDuration; focus: query.parseFocus; percent: 0..100 (with or without %);
//   kelvin: 1000..10000 (with or without K); accent/page/vpn/sink/source/window: prefix match on
//   the context's names; workspace: 1..10 or a name; name: any non-empty text.
// Parse the text after an action's name as its argument kind; null when it is not one.
function parseArg(kind, text, ctx) {
    invariant(typeof kind === "string" && kind !== "", "no argument kind")
    invariant(typeof text === "string", "text is not a string")
    throw new Error("not implemented")
}

// TODO(phase): for every entry whose `when` holds: match the folded query against title and keywords
//   (rank.matchCandidate); if the query starts with one of its verbs (or its title) and the rest
//   parses as its arg → a candidate with the arg in the title; argRequired entries only with an
//   arg; verbHit when the query's first word is a verb.
// Every catalogue entry the Parsed query (js/query.js: `folded` to match, `text` for argument
// values such as names and intents) reaches (by title, keywords or a verb followed by an
// argument), with its argument parsed: [Candidate]. ctx: the catalogue's context.
function candidates(parsed, ctx) {
    invariant(parsed && typeof parsed.folded === "string" && typeof parsed.text === "string", "not a Parsed query")
    invariant(ctx && Array.isArray(ctx.vpns) && Array.isArray(ctx.sinks), "catalogue context incomplete")
    throw new Error("not implemented")
}

// TODO(phase): CATALOGUE.find by id (memoised map).
// The entry with this id, or null.
function byId(id) {
    invariant(typeof id === "string", "id is not a string")
    throw new Error("not implemented")
}

// Invariants (phase 6): they throw "actions invariant: …".
function invariant(cond, message) { if (!cond) throw new Error("actions invariant: " + message) }
