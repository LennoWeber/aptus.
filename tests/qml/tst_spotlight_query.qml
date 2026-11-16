// Spotlight's query grammar (surfaces/spotlight.md §3–§4, js/query.js) and the action catalogue's
// argument parsing (§5.1, js/actions.js).
import QtQuick
import QtTest
import "../../shell/surfaces/spotlight/js/query.js" as Q
import "../../shell/surfaces/spotlight/js/actions.js" as A
import "../../shell/services/js/fold.js" as Fold

TestCase {
    name: "spotlightquery"

    readonly property var opts: ({ longChars: 200, home: "/home/u", webShortcuts: { gh: "https://github.com/search?q=%s" } })
    function parse(t, scope) { return Q.parse(t, scope || "", opts) }

    function test_fold() {
        compare(Fold.fold("Zürich Straße"), "zurich strasse")
        compare(Fold.fold("“Café” – ok"), "\"cafe\" - ok")
        const m = Fold.foldMap("Ärger")
        compare(m.text, "arger")
        compare(m.map, [0, 1, 2, 3, 4])
        compare(Fold.foldMap("a😀b").text, "a😀b")
    }

    function test_scopes_data() {
        return [
            { tag: "files", t: "/notes", scope: "files", rest: "notes" },
            { tag: "emoji", t: ":smile", scope: "emoji", rest: "smile" },
            { tag: "run", t: "> htop", scope: "run", rest: "htop" },
            { tag: "jot", t: "+buy milk", scope: "jot", rest: "buy milk" },
            { tag: "keys", t: "?", scope: "keys", rest: "" },
            { tag: "clipboard needs a space", t: "v foo", scope: "clipboard", rest: "foo" },
            { tag: "v alone is text", t: "vim", scope: null },
            { tag: "plain text", t: "firefox", scope: null }
        ]
    }
    function test_scopes(data) {
        const d = Q.detectScope(data.t)
        if (data.scope === null) { compare(d, null); return }
        compare(d.scope, data.scope)
        compare(d.rest, data.rest)
    }

    function test_modes() {
        const c = parse("= 2+2")
        compare(c.mode, "calc")
        verify(c.patterns.calc)
        const ws = parse("ws 3")
        compare(ws.mode, "workspaces")
        compare(ws.text, "3")
        const web = parse("gh quickshell")
        compare(web.mode, "web")
        compare(web.web.terms, "quickshell")
        verify(parse("x".repeat(201)).long)
        verify(parse("a\nb").long)
    }

    function test_patterns_data() {
        return [
            { tag: "calc arithmetic", t: "2+3*4", key: "calc", want: true },
            { tag: "calc units", t: "5 km in mi", key: "calc", want: true },
            { tag: "calc base", t: "0xff", key: "calc", want: true },
            { tag: "calc dates", t: "days until 24 dec", key: "calc", want: true },
            { tag: "calc time zone", t: "14:00 in tokyo", key: "calc", want: true },
            { tag: "no calc for words", t: "firefox", key: "calc", want: false },
            { tag: "hex colour", t: "#9cf", key: "colour", want: "#99ccff" },
            { tag: "rgb colour", t: "rgb(154, 207, 174)", key: "colour", want: "#9acfae" },
            { tag: "hsl colour", t: "hsl(0, 100%, 50%)", key: "colour", want: "#ff0000" },
            { tag: "timer", t: "25m tea", key: "duration", want: 1500000 },
            { tag: "timer with h", t: "1h 30m", key: "duration", want: 5400000 },
            { tag: "conversion is no timer", t: "90 min in h", key: "duration", want: null },
            { tag: "alarm", t: "alarm 7:05", key: "alarm", want: "07:05" },
            { tag: "stopwatch", t: "stopwatch", key: "stopwatch", want: true },
            { tag: "url with path", t: "github.com/x/y", key: "url", want: "https://github.com/x/y" },
            { tag: "bare host", t: "example.com", key: "url", want: "https://example.com" },
            { tag: "file name is no url", t: "isolation.md", key: "url", want: null },
            { tag: "home path", t: "~/Code", key: "path", want: "/home/u/Code" },
            { tag: "verb", t: "Wifi off", key: "verb", want: "wifi" }
        ]
    }
    function test_patterns(data) {
        const p = parse(data.t).patterns
        let got
        switch (data.key) {
        case "colour": got = p.colour ? p.colour.hex : null; break
        case "duration": got = p.duration && !p.duration.alarm ? p.duration.ms : null; break
        case "alarm": got = p.duration && p.duration.alarm ? p.duration.at : null; break
        default: got = p[data.key]
        }
        compare(got, data.want)
    }

    function test_colour_formats() {
        const f = Q.colourFormats("#ff0000")
        verify(JSON.stringify(f).indexOf("rgb(255") >= 0, JSON.stringify(f))
        compare(Q.hslToHex(120, 100, 50), "#00ff00")
    }

    function test_web_url_shortcut() {
        compare(Q.parseWeb("gh a b", opts.webShortcuts).terms, "a b")
        compare(Q.parseWeb("nope a", opts.webShortcuts), null)
    }

    readonly property var cat: ({ allowSuspend: true, vpns: ["work"], vpnActive: false, recording: false, focusRunning: false,
                                  accents: ["Blue", "Green"], pages: [{ id: "look", label: "Look" }],
                                  sinks: [{ id: 41, label: "Speakers" }, { id: 42, label: "Headphones" }], sources: [],
                                  windows: [], weights: { matchKeywordFactor: 0.85, matchPathFactor: 0.5,
                                  matchScores: { exact: 1, prefix: 0.9, wordStart: 0.8, substring: 0.6, fuzzyMin: 0.3, fuzzyMax: 0.5 } } })
    function cands(t) { return A.candidates(parse(t), cat) }
    function find(list, id) { return list.filter(c => c.entry.id === id)[0] }

    function test_action_arguments() {
        let c = find(cands("volume 40"), "volume")
        verify(c, "volume with a number")
        compare(c.arg.value, 40)
        c = find(cands("focus 50 thesis"), "focus")
        compare(c.arg.value.minutes, 50)
        compare(c.arg.value.intent, "thesis")
        verify(c.verbHit)
        const sinks = cands("output headph").filter(x => x.entry.arg === "sink")
        verify(sinks.length >= 1)
        compare(sinks[0].arg.value, 42)
        // a choice kind without an argument lists one row per choice
        const accents = cands("accent").filter(x => x.entry.arg === "accent")
        compare(accents.length, 2)
    }
    function test_action_conditions() {
        verify(!find(cands("stop focus"), "focus-stop"), "focus-stop needs a running focus")
        verify(find(cands("suspend"), "suspend"))
        const noSuspend = Object.assign({}, cat, { allowSuspend: false })
        verify(!A.candidates(parse("suspend"), noSuspend).some(c => c.entry.id === "suspend"))
    }
    function test_risky_actions_confirm() {
        for (const id of ["logout", "reboot", "poweroff"]) {
            const e = A.byId(id)
            verify(e, id)
            verify(e.risk && e.confirm !== "", id)
        }
        compare(A.durationText(5400000), "1 h 30 min")
    }
}
