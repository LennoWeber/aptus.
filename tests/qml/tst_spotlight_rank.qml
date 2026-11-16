// Spotlight's ranking (surfaces/spotlight.md §6) through providers.search with fixed records:
// exact > prefix > word start > substring > fuzzy, the type bias, frecency (prefix and global),
// context, hidden results, top hits, the web row last, and the pinned tiles of the empty view.
// Table-driven: every case is a query, the setup it needs and what must come first or in order.
import QtQuick
import QtTest
import "../../shell/surfaces/spotlight/js/providers.js" as P
import "../../shell/surfaces/spotlight/js/query.js" as Q
import "../../shell/surfaces/spotlight/js/rank.js" as R
import "../../shell/services/js/frecency.js" as F

TestCase {
    id: tc
    name: "spotlightrank"

    property var w: null
    readonly property real now: 1763000000000

    function initTestCase() {
        const xhr = new XMLHttpRequest()
        xhr.open("GET", Qt.resolvedUrl("../../theme/tokens.json"), false)
        xhr.send()
        w = JSON.parse(xhr.responseText).surfaces.spotlight
        verify(w.maxResults > 0)
    }

    function app(id, name, more) {
        const r = { id: id, name: name, genericName: "", comment: "", icon: id, keywords: [], categories: [], exec: id,
                    command: [id], executable: id, terminal: false, workingDirectory: "", startupClass: "", actions: [] }
        for (const k in more || {}) r[k] = more[k]
        return r
    }
    readonly property var apps: [
        app("org.mozilla.firefox", "Firefox", { genericName: "Web Browser", keywords: ["internet", "www"] }),
        app("fire-dragon", "Fire Dragon"),
        app("code", "Code"),
        app("codec-tool", "Codec Tool"),
        app("terminal", "Terminal"),
        app("org.gnome.Terminal", "Gnome Terminal"),
        app("com.visualstudio.code", "Visual Studio Code"),
        app("audiostudio", "Audiostudio"),
        app("thunderbird", "Thunderbird"),
        app("zurich-maps", "Zürich Maps"),
        app("lockbox", "Lockbox"),
        app("com.mitchellh.ghostty", "Ghostty", { startupClass: "com.mitchellh.ghostty" }),
        app("darktable", "darktable"),
        app("thermometer", "Thermometer"),
        app("notes", "Notes", { comment: "Write quickly" })
    ]
    readonly property var schema: ({ pages: [{ id: "look", label: "Look" }], keys: {
        "appearance.mode": { type: "enum", page: "look", section: "Theme", label: "Appearance mode", keywords: ["dark", "light"] },
        "bar.clock.seconds": { type: "bool", page: "look", section: "Clock", label: "Show seconds", keywords: [] }
    } })

    function makeStore() { return F.empty() }
    function ctxFor(store, more) {
        const c = {
            now: now, home: "/home/u", workspace: 1, focusedClass: "", focusedAddress: "", focusedApp: "",
            settings: {}, weights: w, scope: "", jotAvailable: false, pinned: [], openWith: [],
            iconFor: cls => cls, appNameFor: cls => cls,
            catalogue: { allowSuspend: true, vpns: [], vpnActive: false, recording: false, focusRunning: false,
                         accents: ["Blue", "Green"], pages: [{ id: "look", label: "Look" }], sinks: [], sources: [], windows: [],
                         weights: w },
            frecency: { boost: (id, q) => F.boost(store, id, q, now, w), global: id => F.globalBoost(store, id, now, w),
                        hidden: id => F.isHidden(store, id), topApps: n => F.topIds(store, n, "app:", now, w).map(x => x.substring(4)) }
        }
        for (const k in more || {}) c[k] = more[k]
        return c
    }
    function sources(more) {
        const s = { apps: apps, windows: [], workspaces: [], schema: schema, value: k => false, binds: [], emoji: [], clips: [],
                    recentFiles: [], commands: [], recentIds: [] }
        for (const k in more || {}) s[k] = more[k]
        return s
    }
    function search(text, store, ctxMore, srcMore) {
        const parsed = Q.parse(text, "", { longChars: w.longQueryChars, home: "/home/u", webShortcuts: {} })
        return P.search(parsed, sources(srcMore), ctxFor(store || makeStore(), ctxMore))
    }
    function ids(rows) { return rows.map(r => r.id) }
    function before(rows, a, b) {
        const i = ids(rows).indexOf(a), j = ids(rows).indexOf(b)
        return i >= 0 && j >= 0 && i < j
    }
    // a store where `id` was chosen n times after typing `q`
    function chosen(id, q, n, store) {
        const s = store || makeStore()
        for (let i = 0; i < n; i++) F.record(s, id, q, now - i * 60000, w)
        return s
    }

    function test_ranking_data() {
        return [
            { tag: "exact first", q: "code", first: "app:code" },
            { tag: "exact over prefix", q: "code", order: ["app:code", "app:codec-tool"] },
            { tag: "prefix over word start", q: "term", order: ["app:terminal", "app:org.gnome.Terminal"] },
            { tag: "word start over substring", q: "studio", order: ["app:com.visualstudio.code", "app:audiostudio"] },
            { tag: "acronym is a word start", q: "vsc", first: "app:com.visualstudio.code" },
            { tag: "substring matches", q: "hunder", first: "app:thunderbird" },
            { tag: "fuzzy with few gaps", q: "thndr", first: "app:thunderbird" },
            { tag: "scattered letters are noise", q: "tbd", absent: "app:thunderbird" },
            { tag: "fuzzy starts at a word", q: "code", absent: "action:rec-region" },
            { tag: "one letter matches word starts only", q: "o", absent: "app:code" },
            { tag: "descriptions need three letters", q: "qu", absent: "app:notes" },
            { tag: "descriptions match from three letters", q: "qui", order: ["app:notes", "web::qui"] },
            { tag: "diacritics folded", q: "zurich", first: "app:zurich-maps" },
            { tag: "case folded", q: "FIREFOX", first: "app:org.mozilla.firefox" },
            { tag: "keyword below the name", q: "browser", first: "app:org.mozilla.firefox" },
            { tag: "tie broken by title", q: "fire", order: ["app:fire-dragon", "app:org.mozilla.firefox"] },
            { tag: "prefix frecency wins a tie", q: "fire", store: () => chosen("app:org.mozilla.firefox", "fi", 3),
              order: ["app:org.mozilla.firefox", "app:fire-dragon"] },
            { tag: "frecency is per prefix", q: "fire", store: () => chosen("app:fire-dragon", "dr", 1),
              order: ["app:fire-dragon", "app:org.mozilla.firefox"] },
            { tag: "frecency learns a prefix over an exact", q: "code", store: () => chosen("app:codec-tool", "co", 20),
              order: ["app:codec-tool", "app:code"] },
            { tag: "frecency never lifts fuzzy over prefix", q: "term", store: () => chosen("app:thermometer", "te", 20),
              order: ["app:terminal", "app:thermometer"] },
            { tag: "action verb bias beats an app prefix", q: "lock", order: ["action:lock", "app:lockbox"] },
            { tag: "verb bias for dark", q: "dark", order: ["action:dark", "app:darktable"] },
            { tag: "app over setting at equal match", q: "dark", order: ["app:darktable", "setting:appearance.mode"] },
            { tag: "hidden results are gone", q: "firefox", store: () => F.hide(makeStore(), "app:org.mozilla.firefox"),
              absent: "app:org.mozilla.firefox" },
            { tag: "web row is last", q: "firefox", last: "web::firefox" },
            { tag: "a URL is a top hit", q: "github.com/lenno/aptus", first: "url:https://github.com/lenno/aptus" },
            { tag: "a colour is a top hit", q: "#ff0000", first: "colour:#ff0000" },
            { tag: "a duration is a top hit", q: "25m tea", first: "timer:1500000" },
            { tag: "a file name is no URL", q: "isolation.md", absentPrefix: "url:" },
            { tag: "nothing found", q: "qqqzzzx", order: ["none:qqqzzzx", "none:files"], last: "web::qqqzzzx" },
            { tag: "arithmetic waits for the calculator", q: "2+2", absentPrefix: "none:" },
            { tag: "focused app ranks lower", q: "fire", ctx: { focusedApp: "fire-dragon" },
              order: ["app:org.mozilla.firefox", "app:fire-dragon"] }
        ]
    }
    function test_ranking(data) {
        const rows = search(data.q, data.store ? data.store() : null, data.ctx)
        const got = ids(rows)
        if (data.first) compare(got[0], data.first, JSON.stringify(got))
        if (data.last) compare(got[got.length - 1], data.last, JSON.stringify(got))
        if (data.order) verify(before(rows, data.order[0], data.order[1]), JSON.stringify(got))
        if (data.absent) verify(got.indexOf(data.absent) < 0, JSON.stringify(got))
        if (data.absentPrefix) verify(!got.some(id => id.indexOf(data.absentPrefix) === 0), JSON.stringify(got))
    }

    // Context: windows on the current workspace rank above equal ones elsewhere.
    function test_window_context() {
        const wins = [{ address: "0x1", "class": "kitty", title: "notes a", workspace: 2, focusHistoryId: 1 },
                      { address: "0x2", "class": "kitty", title: "notes b", workspace: 1, focusHistoryId: 2 }]
        const rows = search("notes", null, {}, { windows: wins })
        verify(before(rows, "win:0x2", "win:0x1"), JSON.stringify(ids(rows)))
    }
    // The global boost lifts a result chosen with an empty query.
    function test_global_boost() {
        const s = chosen("app:fire-dragon", "", 5)
        verify(F.globalBoost(s, "app:fire-dragon", now, w) > 0)
        compare(F.boost(s, "app:fire-dragon", "fi", now, w), 0)
        const rows = search("fire", s)
        verify(before(rows, "app:fire-dragon", "app:org.mozilla.firefox"))
    }
    // Score parts add up and the cap holds.
    function test_parts_and_cap() {
        const rows = search("o", null)
        verify(rows.length <= w.maxResults)
        for (const r of rows) if (r.parts) fuzzyCompare(r.score, r.parts.match + r.parts.typeBias + r.parts.frecency + r.parts.context, 1e-9)
        const many = []
        for (let i = 0; i < 80; i++) many.push({ id: "x:" + i, provider: "apps", title: "t" + i, score: i, topHit: false })
        compare(R.sortRows(many, w.maxResults).length, w.maxResults)
    }
    // Pinned tiles: spotlight.pinned in its order; without pins the most-used apps.
    function test_pinned_tiles() {
        let v = P.emptyView(sources(), ctxFor(makeStore(), { pinned: ["com.mitchellh.ghostty", "org.mozilla.firefox", "gone"] }))
        compare(ids(v.pinned), ["app:com.mitchellh.ghostty", "app:org.mozilla.firefox"])
        const s = chosen("app:thunderbird", "", 4, chosen("app:code", "", 2))
        v = P.emptyView(sources(), ctxFor(s))
        compare(ids(v.pinned).slice(0, 2), ["app:thunderbird", "app:code"])
    }
    // Recent rows from frecency ids, skipping what no longer exists.
    function test_recent_rows() {
        const v = P.emptyView(sources({ recentIds: ["app:code", "app:gone", "action:lock", "setting:bar.clock.seconds", "cmd:htop"] }),
                              ctxFor(makeStore()))
        compare(ids(v.recent), ["app:code", "action:lock", "setting:bar.clock.seconds", "cmd:htop"])
    }
    // Wave-3 review: an action recorded with its argument comes back with it ("Volume 50 %"); a
    // value that no longer parses is skipped.
    function test_recent_rows_with_an_argument() {
        const v = P.emptyView(sources({ recentIds: ["action:volume:50", "action:volume:500", "action:volume"] }),
                              ctxFor(makeStore()))
        compare(ids(v.recent), ["action:volume:50"])
        compare(v.recent[0].title, "Volume 50 %")
        compare(v.recent[0].enter.arg, { id: "volume", arg: 50 })
    }
    // Clipboard scope: pinned entries first, then newest.
    function test_clipboard_pinned_first() {
        const clips = [{ id: "9", text: "pinned thing", image: false, pinned: true },
                       { id: "12", text: "newest", image: false, pinned: false },
                       { id: "11", text: "older", image: false, pinned: false }]
        const parsed = Q.parse("", "clipboard", { longChars: w.longQueryChars, home: "/home/u" })
        const rows = P.search(parsed, sources({ clips: clips }), ctxFor(makeStore(), { scope: "clipboard" }))
        compare(ids(rows), ["clip:9", "clip:12", "clip:11"])
    }
    // A search hit has every word, in any order: it stays (ranked low); a recent file must match.
    function test_search_hits_in_any_word_order() {
        const f = (path, source) => ({ path: path, name: path.substring(path.lastIndexOf("/") + 1), dir: "~/Documents",
                                       isDir: false, mime: "", visited: 0, source: source })
        const rows = P.fileRows([f("/home/u/Documents/2026-invoice.pdf", "search"), f("/home/u/Documents/2026-invoice.txt", "recent")],
                                "invoice 2026", ctxFor(makeStore()), 3)
        compare(ids(rows), ["file:/home/u/Documents/2026-invoice.pdf"])
    }
    // The stability merge: a late slow row lands below the selection, an early one ranks.
    function test_merge_slow() {
        const cur = [{ id: "app:a", provider: "apps", title: "a", score: 90, topHit: false },
                     { id: "app:b", provider: "apps", title: "b", score: 80, topHit: false }]
        const calc = [{ id: "calc:1", provider: "calculator", title: "= 2", score: 100, topHit: true, slow: true }]
        let m = R.mergeSlow(cur, "calculator", calc, "app:a", false, false, w.maxResults)
        compare(m.rows[0].id, "calc:1")
        m = R.mergeSlow(cur, "calculator", calc, "app:b", true, true, w.maxResults)
        compare(ids(m.rows), ["app:a", "app:b", "calc:1"])
        compare(m.selected, 1)
    }
}
