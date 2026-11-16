// Spotlight's service libraries (services/js: frecency, files, clip, apps) and the row helpers of
// js/providers.js (surfaces/spotlight.md §5, §6, §7, §9).
import QtQuick
import QtTest
import "../../shell/services/js/frecency.js" as F
import "../../shell/services/js/files.js" as FJ
import "../../shell/services/js/clip.js" as CJ
import "../../shell/services/js/apps.js" as AJ
import "../../shell/surfaces/spotlight/js/providers.js" as P

TestCase {
    name: "spotlightlibs"

    readonly property var w: ({ frecencyHalfLifeDays: 7, frecencyBoostMax: 30, frecencyGlobalMax: 10, frecencyPrefixChars: 2,
                                frecencyKeepTimestamps: 20, frecencyDropDays: 90, filesFdMaxDepth: 6, filesFdMaxResults: 50 })
    readonly property real now: 1763000000000
    readonly property real day: 86400000

    // ---- frecency
    function test_frecency_record_and_boost() {
        const s = F.empty()
        F.record(s, "app:firefox", "Fi", now, w)
        compare(s.results["app:firefox"], [now])
        compare(s.prefixes["fi"]["app:firefox"], [now])
        fuzzyCompare(F.boost(s, "app:firefox", "fire", now, w), 30 * (1 - Math.exp(-1)), 1e-9)
        compare(F.boost(s, "app:firefox", "x", now, w), 0)          // shorter than the prefix
        compare(F.boost(s, "app:firefox", "ab", now, w), 0)
        // a week later the weight halved
        fuzzyCompare(F.weightSum([now - 7 * day], now, w), 0.5, 1e-9)
    }
    function test_frecency_prune_and_normalise() {
        const s = F.empty()
        for (let i = 0; i < 25; i++) F.record(s, "app:a", "", now - i * 1000, w)
        compare(s.results["app:a"].length, 20)
        const junk = F.normalise({ v: 1, results: { "app:a": [now - 100 * day, now], "bad": [now], "app:b": ["x"] },
                                   prefixes: { fi: { "app:a": [now] }, zz: [] }, hidden: ["app:c", 3, "app:c"] }, now, w)
        compare(junk.results["app:a"], [now])
        verify(!("bad" in junk.results))
        verify(!("app:b" in junk.results))
        verify(!("zz" in junk.prefixes))
        compare(junk.hidden, ["app:c"])
        compare(F.normalise(null, now, w).v, 1)
        compare(F.normalise({ v: 2 }, now, w).results, {})
    }
    function test_frecency_merge_keeps_prefixes_and_hides() {
        // wave-3 review: what was chosen or hidden before frecency.json was read joins the file
        const file = F.empty()
        F.record(file, "app:a", "fi", now - 5000, w)
        const early = F.empty()
        F.record(early, "app:a", "fi", now - 100, w)
        F.record(early, "app:b", "", now - 50, w)
        F.hide(early, "app:c")
        const s = F.merge(file, early, now, w)
        compare(s.results["app:a"], [now - 5000, now - 100])
        compare(s.prefixes["fi"]["app:a"], [now - 5000, now - 100])
        compare(s.results["app:b"], [now - 50])
        verify(F.isHidden(s, "app:c"))
        F.hide(s, "app:c")
        compare(s.hidden, ["app:c"])
    }
    function test_frecency_recent_top_hidden() {
        const s = F.empty()
        F.record(s, "app:a", "", now - 3000, w)
        F.record(s, "cmd:htop", "", now - 2000, w)
        F.record(s, "app:b", "", now - 1000, w)
        F.record(s, "app:a", "", now - 500, w)
        compare(F.recentIds(s, 10, ""), ["app:a", "app:b", "cmd:htop"])
        compare(F.recentIds(s, 10, "cmd:"), ["cmd:htop"])
        compare(F.topIds(s, 1, "app:", now, w), ["app:a"])
        F.hide(s, "app:a")
        verify(F.isHidden(s, "app:a"))
        compare(F.recentIds(s, 10, "app:"), ["app:b"])
        F.unhide(s, "app:a")
        verify(!F.isHidden(s, "app:a"))
    }

    // ---- files
    readonly property string xbel: '<?xml version="1.0"?><xbel version="1.0" xmlns:mime="http://www.freedesktop.org/standards/shared-mime-info">' +
        '<bookmark href="file:///home/u/Docs/a%20b.pdf" added="2026-11-01T10:00:00Z" modified="2026-11-02T10:00:00Z" visited="2026-11-03T10:00:00Z">' +
        '<info><metadata owner="http://freedesktop.org"><mime:mime-type type="application/pdf"/></metadata></info></bookmark>' +
        '<bookmark href="file://otherhost/x.txt" visited="2026-11-04T10:00:00Z"></bookmark>' +
        '<bookmark href="https://example.com/" visited="2026-11-04T10:00:00Z"></bookmark>' +
        '<bookmark href="file:///home/u/Code/aptus" modified="2026-11-05T10:00:00Z"><info><metadata><mime:mime-type type="inode/directory"/></metadata></info></bookmark>' +
        '</xbel>'
    function test_xbel() {
        const r = FJ.parseXbel(xbel, "/home/u")
        compare(r.map(f => f.path), ["/home/u/Code/aptus", "/home/u/Docs/a b.pdf"])
        verify(r[0].isDir)
        compare(r[1].mime, "application/pdf")
        compare(r[1].dir, "~/Docs")
        compare(FJ.previewKind(r[1]), "pdf")
        compare(FJ.parseXbel("garbage", "/home/u"), [])
    }
    function test_paths_and_filters() {
        compare(FJ.shortDir("/home/u/Code/Projekte/aptus/design", "/home/u"), "~/Code/…/design")
        compare(FJ.shortDir("/home/u/Code", "/home/u"), "~/Code")
        const roots = FJ.expandRoots(["~", "~/Code", "/data/", "relative"], "/home/u")
        compare(roots, ["/home/u", "/data"])
        const opts = { roots: roots, excludes: ["node_modules", "~/Private"], home: "/home/u", showHidden: false, max: 3 }
        compare(FJ.filter(["/home/u/a.txt", "/etc/passwd", "/home/u/x/node_modules/y", "/home/u/Private/k",
                           "/home/u/.config/z", "/data/b", "/data/c", "/home/u/d"], opts),
                ["/home/u/a.txt", "/data/b", "/data/c"])
        verify(FJ.hidden("/home/u/.cache/x", ["/home/u"]))
        verify(!FJ.hidden("/home/u/.cache/x", ["/home/u/.cache"]))
    }
    function test_search_args_end_options() {
        const p = FJ.plocateArgs("-Xrm foo", 200)
        compare(p.slice(-3), ["--", "-Xrm", "foo"])
        const f = FJ.fdArgs("-Xrm a.b", ["/home/u"], ["node_modules"], false, w)
        compare(f.slice(-3), ["--", "-Xrm.*a\\.b", "/home/u"])
        verify(f.indexOf("") < 0)
        verify(f.indexOf("--exclude=node_modules") >= 0)
        let threw = false
        try { FJ.fdArgs("x", ["/"], [], false, w) } catch (e) { threw = true }
        verify(threw, "fd never searches the whole disk")
    }
    function test_merge_recent() {
        const a = [{ path: "/a", visited: 5 }, { path: "/b", visited: 1 }]
        const b = [{ path: "/b", visited: 9 }]
        compare(FJ.mergeRecent(a, b, 5).map(f => f.path + f.visited), ["/b9", "/a5"])
    }

    // ---- clip
    function test_clip_list() {
        const text = "12\thello world\n11\t[[ binary data 12 KiB png 640x480 ]]\n10\told\nbad line\n9\tpinned one\n"
        const e = CJ.parseList(text, ["9", "77"])
        compare(e.map(x => x.id), ["9", "12", "11", "10"])
        verify(e[0].pinned)
        verify(e[2].image)
        compare(e[2].width, 640)
        compare(CJ.title(e[2]), "Image · 640 × 480")
        compare(CJ.title({ image: false, text: "  \n  two   spaces " }), "two spaces")
        compare(CJ.parsePins(CJ.pinsText(["3", "1"])), ["3", "1"])
        compare(CJ.parsePins("{nope"), [])
        verify(CJ.looksLikeCode("function f() {\n    return 1;\n}", 2))
        verify(!CJ.looksLikeCode("Dear Lenno,\nthanks.", 2))
    }

    // ---- apps
    function test_quoting() {
        compare(AJ.shQuote("it's"), "'it'\\''s'")
        compare(AJ.luaString("a\"b\\c\td1é"), "\"a\\034b\\092c\\009d1\\195\\169\"")
        compare(AJ.unitName("org.gnome.Nautilus", "00ab12cd"), "app-aptus-org.gnome.Nautilus-00ab12cd")
        compare(AJ.unitName("my app", "beef"), "app-aptus-my\\x20app-beef")
        compare(AJ.stripFieldCodes("zen %u --x %% %F"), "zen --x %")
        compare(AJ.executable("env FOO=1 /usr/bin/zen-browser %u"), "zen-browser")
        compare(AJ.executable("'/opt/my app/run' --x"), "run")
    }
    function app(more) {
        const r = { id: "zen", name: "Zen", command: ["/usr/bin/zen", "%u"], terminal: false, workingDirectory: "", actions: [
            { id: "new-private-window", name: "New private window", icon: "", command: ["/usr/bin/zen", "--private-window", "%u"] }] }
        for (const k in more || {}) r[k] = more[k]
        return r
    }
    function test_launch_commands() {
        compare(AJ.launchCommand(app(), "", [], { scopes: false }).cmd, "'/usr/bin/zen'")
        compare(AJ.launchCommand(app(), "", ["/tmp/a b.html"], { scopes: false }).cmd, "'/usr/bin/zen' '/tmp/a b.html'")
        compare(AJ.launchCommand(app(), "new-private-window", [], { scopes: false }).cmd, "'/usr/bin/zen' '--private-window'")
        const s = AJ.launchCommand(app(), "", [], { scopes: true, random: "0011aabb", systemdRun: "/t/bin/systemd-run" })
        compare(s.cmd, "'/t/bin/systemd-run' --user --scope --slice=app.slice --quiet --unit='app-aptus-zen-0011aabb' -- '/usr/bin/zen'")
        compare(s.unit, "app-aptus-zen-0011aabb")
        const t = AJ.launchCommand(app({ terminal: true, command: ["htop"], workingDirectory: "/home/u" }), "", [], { scopes: false })
        compare(t.cmd, "cd '/home/u' && ghostty -e sh -c ''\\''htop'\\'''")
        compare(AJ.terminalCommand("ls", true, "aptus.scratch"), "ghostty --class='aptus.scratch' -e sh -c 'ls\nexec \"${SHELL:-sh}\"'")
        compare(AJ.terminalCommand("firefox &", true, ""), "ghostty -e sh -c 'firefox &\nexec \"${SHELL:-sh}\"'")
    }
    function test_records_and_windows() {
        const entries = [
            { id: "b.desktop", name: "Beta", command: ["beta"], execString: "beta %U", keywords: ["x"], actions: [] },
            { id: "hidden", name: "Hidden", noDisplay: true, command: ["h"] },
            { id: "dbus-only", name: "No exec", command: [] },
            { id: "org.foo.Alpha", name: "Alpha", command: ["alpha"], execString: "alpha", startupClass: "AlphaWin", actions: [] }
        ]
        const r = AJ.records(entries)
        compare(r.map(a => a.id), ["org.foo.Alpha", "b"])
        compare(r[1].executable, "beta")
        const wins = [{ address: "0x1", "class": "alphawin", focusHistoryId: 3 }, { address: "0x2", "class": "Alpha", focusHistoryId: 0 },
                      { address: "0x3", "class": "other", focusHistoryId: 1 }]
        compare(AJ.windowsOf(r[0], wins).map(x => x.address), ["0x2", "0x1"])
        compare(AJ.privateFlag("app.zen_browser.zen"), "--private-window")
        compare(AJ.privateFlag("org.chromium.Chromium"), "--incognito")
        compare(AJ.resolveAlias({ FF: "firefox.desktop" }, "ff"), "firefox")
    }

    // ---- providers' helpers
    readonly property var ctx: ({ settings: {}, weights: { maxResults: 50, webMinQueryChars: 2 }, pinned: ["zen"], openWith: [],
                                  frecency: { boost: () => 0, global: () => 0, hidden: () => false } })
    function test_tones() {
        compare(P.withTone("👍", 3), "👍🏽")
        compare(P.withTone("👍🏽", 0), "👍")
        compare(P.withTone("🧑‍💻", 1), "🧑🏻‍💻")
    }
    function test_web_and_counts() {
        compare(P.webUrl("duckduckgo", "a b&c"), "https://duckduckgo.com/?q=a%20b%26c")
        compare(P.webUrl("https://x.org/s?q=%s&l=de", "z"), "https://x.org/s?q=z&l=de")
        compare(P.countText([]), "No results")
        compare(P.countText([{ id: "app:a", selectable: true, provider: "apps" }, { id: "web::a", selectable: true, provider: "web" }]), "1 result")
        const f = P.footerActions({ enter: { label: "Open" }, shift: { label: "New window" } })
        compare(f.map(x => x.keys), ["↵", "⇧↵", "⌃K"])
    }
    function test_menus() {
        const appRow = { provider: "apps", enter: { do: "launch", label: "Open", arg: "zen" }, data: app() }
        const m = P.menuFor(appRow, ctx)
        const ids = m.filter(x => !x.separator).map(x => x.id)
        verify(ids.indexOf("launch-action:zen|new-private-window") >= 0, JSON.stringify(ids))
        verify(ids.indexOf("unpin-app:zen") >= 0)
        verify(ids.indexOf("desktop-file:zen") >= 0)
        const clip = P.menuFor({ provider: "clipboard", data: { id: "4", pinned: false } }, ctx)
        verify(clip.some(x => x.id === "clip-pin:4" && x.keys === "Ctrl+S"))
        verify(clip.some(x => x.id === "clip-clear" && x.risk))
    }
}
