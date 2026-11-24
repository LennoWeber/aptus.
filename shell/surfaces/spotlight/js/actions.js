.pragma library
// The action catalogue of surfaces/spotlight.md §5.1 as data: names, keywords, verbs, arguments,
// risk, alternatives. Pure; Execute.qml performs them.
//
// A Catalogue entry:
//   { id: string ("wifi-off", "volume", "lock", …), group: "Session" | "Network" | "Attention" |
//       "Look" | "Display" | "Sound" | "Power" | "Capture" | "Shell" | "Windows" | "Files",
//     title: string ("Wi-Fi off"), titleArg: string ("Volume %s": the title with an argument),
//     glyph: string,
//     keywords: [string] (the bracketed words of §5.1 and obvious synonyms),
//     verbs: [string] (first words that give the +15 action-verb bias: "wifi", "dark", "lock"),
//     arg: "" | "duration" | "focus" ({ minutes, intent }) | "percent" | "kelvin" | "accent" |
//          "page" | "vpn" | "sink" | "source" | "workspace" | "window" | "name" (what follows
//          the name),
//     argRequired: bool (without the argument the row is not offered; the choice kinds accent,
//       page, vpn, sink, source and window then list one row per choice),
//     risk: bool (Log out, Restart, Shut down, Force quit, Empty trash),
//     confirm: string ("Press Enter again to restart"),
//     shift: null | { label: string, do: string } (Shift+Enter, the alternative: "Focus 50" →
//       choose an intent),
//     when: "" | "allowSuspend" | "vpn" | "vpnActive" | "recording" | "focusRunning" (a condition
//       the context must meet for the row to exist) }
//
// A parsed action argument: { value: var, text: string (as shown in the title) }
//
// An action Candidate (what candidates() returns; providers.js turns it into a Row):
//   { entry: Catalogue entry, arg: null | parsed argument, title: string, verbHit: bool,
//     match: js/rank.js Match }
//
// The catalogue's context (from Spotlight): { allowSuspend: bool, vpns: [name],
//   vpnActive: bool, recording: bool, focusRunning: bool, accents: [name], pages: [{ id, label }],
//   sinks: [{ id, label }], sources: [{ id, label }] (Audio's records: setDefaultSink takes the
//   id), windows: [window record], weights: Tokens.surfaces.spotlight }
.import "../../../services/js/fold.js" as Fold
.import "query.js" as Query
.import "rank.js" as Rank

// One catalogue entry with defaults.
function a(id, group, title, glyph, keywords, verbs, more) {
    var e = { id: id, group: group, title: title, titleArg: title + " %s", glyph: glyph, keywords: keywords,
              verbs: verbs, arg: "", argRequired: false, risk: false, confirm: "", shift: null, when: "" }
    for (var k in more || {}) e[k] = more[k]
    return e
}

// The catalogue (§5.1), in group order.
var CATALOGUE = [
    a("lock", "Session", "Lock", "lock", ["lock", "sperren", "lock screen"], ["lock"]),
    a("logout", "Session", "Log out", "logout", ["logout", "exit", "sign out", "abmelden"], ["logout"],
      { risk: true, confirm: "Press Enter again to log out" }),
    a("reboot", "Session", "Restart", "restart_alt", ["reboot", "restart", "neustart"], ["restart", "reboot"],
      { risk: true, confirm: "Press Enter again to restart" }),
    a("poweroff", "Session", "Shut down", "power_settings_new", ["poweroff", "shutdown", "power off", "herunterfahren"],
      ["shutdown", "poweroff"], { risk: true, confirm: "Press Enter again to shut down" }),
    a("suspend", "Session", "Suspend", "bedtime", ["suspend", "sleep"], ["suspend"], { when: "allowSuspend" }),

    a("wifi-on", "Network", "Wi-Fi on", "wifi", ["wifi on", "wlan on", "wireless"], ["wifi", "wlan"]),
    a("wifi-off", "Network", "Wi-Fi off", "wifi_off", ["wifi off", "wlan off", "wireless"], ["wifi", "wlan"]),
    a("bt-on", "Network", "Bluetooth on", "bluetooth", ["bluetooth on", "bt on"], ["bluetooth", "bt"]),
    a("bt-off", "Network", "Bluetooth off", "bluetooth_disabled", ["bluetooth off", "bt off"], ["bluetooth", "bt"]),
    a("airplane", "Network", "Airplane mode", "flight", ["airplane", "flight mode", "flugmodus"], ["airplane"]),
    a("vpn-connect", "Network", "Connect VPN", "vpn_lock", ["vpn", "connect vpn"], ["vpn", "connect"],
      { arg: "vpn", argRequired: true, when: "vpn" }),
    a("vpn-disconnect", "Network", "Disconnect VPN", "vpn_key_off", ["vpn off", "disconnect vpn"], ["vpn", "disconnect"],
      { when: "vpnActive" }),

    a("dnd-on", "Attention", "Do not disturb on", "do_not_disturb_on", ["dnd", "do not disturb", "quiet", "silence"], ["dnd"]),
    a("dnd-off", "Attention", "Do not disturb off", "do_not_disturb_off", ["dnd off", "do not disturb off"], ["dnd"]),
    a("dnd-for", "Attention", "Do not disturb for", "do_not_disturb_on", ["dnd for", "do not disturb for"], ["dnd"],
      { arg: "duration", argRequired: true, titleArg: "Do not disturb for %s" }),
    a("focus", "Attention", "Focus", "center_focus_strong", ["focus", "pomodoro", "concentrate"], ["focus"],
      { arg: "focus", shift: { label: "Choose an intent", do: "focus-intent" } }),
    a("focus-stop", "Attention", "Stop focus", "stop_circle", ["stop focus", "end focus"], ["stop"], { when: "focusRunning" }),
    a("quiet-bar", "Attention", "Quiet bar", "visibility_off", ["quiet bar", "hide bar", "calm"], ["quiet"]),

    a("dark", "Look", "Dark mode", "dark_mode", ["dark", "dark theme", "dunkel"], ["dark"]),
    a("light", "Look", "Light mode", "light_mode", ["light", "light theme", "hell"], ["light"]),
    a("auto", "Look", "Auto mode", "brightness_auto", ["auto", "automatic theme"], ["auto"]),
    a("accent", "Look", "Accent", "palette", ["accent", "colour", "color"], ["accent"], { arg: "accent", argRequired: true }),
    a("wallpaper-next", "Look", "Next wallpaper", "wallpaper", ["wallpaper", "background", "next wallpaper"], ["wallpaper"]),
    a("wallpaper-gallery", "Look", "Wallpaper gallery", "photo_library", ["wallpaper gallery", "backgrounds"], ["wallpaper", "gallery"]),
    a("glass-on", "Look", "Glass on", "blur_on", ["glass on", "blur", "transparency"], ["glass"]),
    a("glass-off", "Look", "Glass off", "blur_off", ["glass off", "no blur", "opaque"], ["glass"]),

    a("nightlight-on", "Display", "Night light on", "nightlight", ["night light on", "blue light", "warm"], ["night", "nightlight"]),
    a("nightlight-off", "Display", "Night light off", "nightlight", ["night light off"], ["night", "nightlight"]),
    a("nightlight-temp", "Display", "Night light", "nightlight", ["night light", "temperature"], ["night", "nightlight"],
      { arg: "kelvin", argRequired: true }),
    a("brightness", "Display", "Brightness", "brightness_medium", ["brightness", "display", "screen"], ["brightness"],
      { arg: "percent", argRequired: true }),
    a("caffeine-on", "Display", "Caffeine on", "coffee", ["caffeine on", "keep awake", "no sleep"], ["caffeine"]),
    a("caffeine-off", "Display", "Caffeine off", "coffee", ["caffeine off", "allow sleep"], ["caffeine"]),

    a("volume", "Sound", "Volume", "volume_up", ["volume", "sound", "lautstärke"], ["volume", "vol"], { arg: "percent", argRequired: true }),
    a("mute", "Sound", "Mute", "volume_off", ["mute", "silence sound", "stumm"], ["mute"]),
    a("unmute", "Sound", "Unmute", "volume_up", ["unmute", "sound on"], ["unmute"]),
    a("mic-mute", "Sound", "Mic mute", "mic_off", ["mic mute", "microphone off"], ["mic"]),
    a("output", "Sound", "Output", "speaker", ["output", "speaker", "headphones", "sink"], ["output"], { arg: "sink", argRequired: true }),
    a("input", "Sound", "Input", "mic", ["input", "microphone", "source"], ["input"], { arg: "source", argRequired: true }),

    a("profile-performance", "Power", "Performance", "bolt", ["performance", "power profile", "fast"], ["performance"]),
    a("profile-balanced", "Power", "Balanced", "balance", ["balanced", "power profile"], ["balanced"]),
    a("profile-saver", "Power", "Power saver", "eco", ["power saver", "power profile", "battery saver"], ["saver"]),

    a("shot-region", "Capture", "Screenshot region", "screenshot_region", ["screenshot", "capture", "snip"], ["screenshot"]),
    a("shot-window", "Capture", "Screenshot window", "select_window", ["screenshot window", "capture window"], ["screenshot"]),
    a("shot-screen", "Capture", "Screenshot screen", "screenshot_monitor", ["screenshot screen", "capture screen"], ["screenshot"]),
    a("rec-region", "Capture", "Record region", "screen_record", ["record", "screencast", "video"], ["record"]),
    a("rec-screen", "Capture", "Record screen", "screen_record", ["record screen", "screencast"], ["record"]),
    a("rec-stop", "Capture", "Stop recording", "stop", ["stop recording"], ["stop"], { when: "recording" }),
    a("colour-picker", "Capture", "Colour picker", "colorize", ["color picker", "colour", "pick", "eyedropper"], ["colour", "color"]),

    a("settings", "Shell", "Settings", "settings", ["settings", "preferences", "einstellungen"], ["settings"]),
    a("settings-page", "Shell", "Settings ›", "settings", ["settings"], ["settings"],
      { arg: "page", argRequired: true, titleArg: "Settings › %s" }),
    a("keys", "Shell", "Keys", "keyboard", ["keybinds", "shortcuts", "cheatsheet"], ["keys"]),
    a("restart-shell", "Shell", "Restart shell", "refresh", ["restart shell", "reload shell", "quickshell"], ["restart"]),
    a("reload-hyprland", "Shell", "Reload Hyprland", "sync", ["reload", "hyprland", "config"], ["reload"]),
    a("doctor", "Shell", "Doctor", "medical_services", ["doctor", "health", "diagnose"], ["doctor"]),

    a("close-window", "Windows", "Close window", "close", ["close window"], ["close"]),
    a("force-quit", "Windows", "Force quit", "dangerous", ["force quit", "kill"], ["kill", "force"],
      { arg: "window", argRequired: true, risk: true, confirm: "Press Enter again to force quit" }),
    a("float", "Windows", "Float/Tile", "picture_in_picture", ["float", "tile", "floating"], ["float", "tile"]),
    a("fullscreen", "Windows", "Fullscreen", "fullscreen", ["fullscreen", "maximize"], ["fullscreen"]),
    a("rename-ws", "Windows", "Rename workspace", "edit", ["rename workspace", "name workspace"], ["rename"],
      { arg: "name", argRequired: true, titleArg: "Rename workspace to %s" }),
    a("move-window", "Windows", "Move window to", "move_item", ["move window", "send window"], ["move"],
      { arg: "workspace", argRequired: true, titleArg: "Move window to %s" }),

    a("folder-home", "Files", "Home", "home", ["home folder", "files"], ["home"]),
    a("folder-downloads", "Files", "Downloads", "download", ["downloads folder"], ["downloads"]),
    a("folder-documents", "Files", "Documents", "description", ["documents folder"], ["documents"]),
    a("folder-pictures", "Files", "Pictures", "image", ["pictures folder", "photos"], ["pictures"]),
    a("folder-screenshots", "Files", "Screenshots", "screenshot_monitor", ["screenshots folder"], ["screenshots"]),
    a("folder-recordings", "Files", "Recordings", "videocam", ["recordings folder", "videos"], ["recordings"]),
    a("empty-trash", "Files", "Empty trash", "delete_forever", ["empty trash", "trash", "bin", "papierkorb"], ["trash", "empty"],
      { risk: true, confirm: "Press Enter again to empty the trash" })
]
var CHOICE_KINDS = ["accent", "page", "vpn", "sink", "source", "window"]
var _byId = null

// Human text for a duration in ms ("1 h 30 min", "45 s").
function durationText(ms) {
    var s = Math.round(ms / 1000), h = Math.floor(s / 3600), m = Math.floor((s % 3600) / 60), r = s % 60
    var parts = []
    if (h) parts.push(h + " h")
    if (m) parts.push(m + " min")
    if (r && !h) parts.push(r + " s")
    return parts.join(" ")
}

// The choices of a choice kind from the context: [{ value, text }].
function choices(kind, ctx) {
    var out = []
    var list = kind === "accent" ? ctx.accents : kind === "page" ? ctx.pages : kind === "vpn" ? ctx.vpns
             : kind === "sink" ? ctx.sinks : kind === "source" ? ctx.sources : ctx.windows
    for (var i = 0; i < (list || []).length; i++) {
        var c = list[i]
        if (kind === "accent" || kind === "vpn") out.push({ value: String(c), text: String(c) })
        else if (kind === "page") out.push({ value: c.id, text: c.label })
        else if (kind === "window") out.push({ value: c.address, text: c.title || c["class"] })
        else out.push({ value: c.id, text: c.label })
    }
    return out
}

// Parse the text after an action's name as its argument kind; null when it is not one.
function parseArg(kind, text, ctx) {
    invariant(typeof kind === "string" && kind !== "", "no argument kind")
    invariant(typeof text === "string", "text is not a string")
    var t = text.trim()
    var m
    switch (kind) {
    case "duration":
        var d = Query.parseDuration(t)
        return d && !d.alarm ? { value: d.ms, text: durationText(d.ms) } : null
    case "focus":
        var f = Query.parseFocus(t)
        return f ? { value: f, text: (f.minutes ? f.minutes + " min" : "") + (f.intent ? (f.minutes ? " · " : "") + f.intent : "") } : null
    case "percent":
        m = /^(\d{1,3})\s*%?$/.exec(t)
        return m && +m[1] <= 100 ? { value: +m[1], text: m[1] + " %" } : null
    case "kelvin":
        m = /^(\d{4,5})\s*k?$/i.exec(t)
        return m && +m[1] >= 1000 && +m[1] <= 10000 ? { value: +m[1], text: m[1] + " K" } : null
    case "workspace":
        m = /^(\d{1,2})$/.exec(t)
        if (m) return +m[1] >= 1 && +m[1] <= 10 ? { value: +m[1], text: m[1] } : null
        return t !== "" ? { value: t, text: t } : null
    case "name":
        return t !== "" ? { value: t, text: "“" + t + "”" } : null
    default:
        if (CHOICE_KINDS.indexOf(kind) < 0 || t === "") return null
        var q = Fold.fold(t), list = choices(kind, ctx)
        for (var i = 0; i < list.length; i++) if (Fold.fold(list[i].text).indexOf(q) === 0) return list[i]
        for (var j = 0; j < list.length; j++) if (Fold.fold(list[j].text).indexOf(q) >= 0) return list[j]
        return null
    }
}

// The argument of a recorded row id back from its stored text ("action:volume:50" → 50 for
// `percent`): { value, text } as parseArg gives it, null when it is gone (a removed sink, a page).
function storedArg(kind, stored, ctx) {
    invariant(typeof kind === "string" && kind !== "", "no argument kind")
    var s = String(stored)
    switch (kind) {
    case "percent": return /^\d{1,3}$/.test(s) && +s <= 100 ? { value: +s, text: s + " %" } : null
    case "kelvin": return /^\d{4,5}$/.test(s) ? { value: +s, text: s + " K" } : null
    case "duration": return /^\d+$/.test(s) && +s > 0 ? { value: +s, text: durationText(+s) } : null
    case "workspace": return parseArg(kind, s, ctx)
    default:
        if (CHOICE_KINDS.indexOf(kind) < 0) return null
        var list = choices(kind, ctx)
        for (var i = 0; i < list.length; i++) if (String(list[i].value) === s) return list[i]
        return null
    }
}

// The entry's condition holds in the context.
function holds(entry, ctx) {
    switch (entry.when) {
    case "allowSuspend": return !!ctx.allowSuspend
    case "vpn": return (ctx.vpns || []).length > 0
    case "vpnActive": return !!ctx.vpnActive
    case "recording": return !!ctx.recording
    case "focusRunning": return !!ctx.focusRunning
    default: return true
    }
}

// A candidate with an argument.
function withArg(entry, arg, verbHit, match) {
    return { entry: entry, arg: arg, title: entry.titleArg.replace("%s", arg.text), verbHit: verbHit, match: match }
}

// Every catalogue entry the Parsed query (js/query.js: `folded` to match, `text` for argument
// values such as names and intents) reaches (by title, keywords or a verb followed by an
// argument), with its argument parsed: [Candidate]. ctx: the catalogue's context.
// The heads of the catalogue's argument entries by index (the folded title, the keywords and
// verbs, longest first; null for an entry without argument), built once.
var _heads = null
function headsOf(i) {
    if (_heads === null) _heads = CATALOGUE.map(function (e) {
        return e.arg ? [Fold.fold(e.title)].concat(e.keywords, e.verbs).sort(function (x, y) { return y.length - x.length }) : null
    })
    return _heads[i]
}
function candidates(parsed, ctx) {
    invariant(parsed && typeof parsed.folded === "string" && typeof parsed.text === "string", "not a Parsed query")
    invariant(ctx && Array.isArray(ctx.vpns) && Array.isArray(ctx.sinks), "catalogue context incomplete")
    var q = parsed.folded.trim()
    if (q === "") return []
    var words = parsed.text.trim().split(/\s+/)
    var verb = parsed.patterns ? parsed.patterns.verb : (q.split(" ")[0] || "")
    var w = ctx.weights
    var out = []
    for (var i = 0; i < CATALOGUE.length; i++) {
        var e = CATALOGUE[i]
        if (!holds(e, ctx)) continue
        var verbHit = e.verbs.indexOf(verb) >= 0
        if (e.arg) {
            // `<head> <argument>`: the head is the title, a keyword or a verb
            var heads = headsOf(i)
            var done = false
            for (var h = 0; h < heads.length && !done; h++) {
                var head = heads[h]
                if (q.indexOf(head + " ") !== 0) continue
                var argText = words.slice(head.split(" ").length).join(" ")
                var arg = parseArg(e.arg, argText, ctx)
                if (arg) {
                    out.push(withArg(e, arg, verbHit, { score: 1, kind: "prefix", field: "name", ranges: [] }))
                    done = true
                }
            }
            if (done) continue
            var m = Rank.matchCandidate(q, { name: e.title, keywords: e.keywords }, w)
            if (!m) continue
            if (CHOICE_KINDS.indexOf(e.arg) >= 0) {
                var list = choices(e.arg, ctx)
                for (var c = 0; c < list.length; c++) out.push(withArg(e, list[c], verbHit, m))
            } else if (!e.argRequired) {
                out.push({ entry: e, arg: e.arg === "focus" ? { value: { minutes: 0, intent: "" }, text: "" } : null,
                           title: e.title, verbHit: verbHit, match: m })
            }
            continue
        }
        var mm = Rank.matchCandidate(q, { name: e.title, keywords: e.keywords }, w)
        if (mm) out.push({ entry: e, arg: null, title: e.title, verbHit: verbHit, match: mm })
    }
    return out
}

// The entry with this id, or null.
function byId(id) {
    invariant(typeof id === "string", "id is not a string")
    if (!_byId) {
        _byId = {}
        for (var i = 0; i < CATALOGUE.length; i++) _byId[CATALOGUE[i].id] = CATALOGUE[i]
    }
    return _byId[id] || null
}

// Invariants (phase 6): they throw "actions invariant: …".
function invariant(cond, message) { if (!cond) throw new Error("actions invariant: " + message) }
