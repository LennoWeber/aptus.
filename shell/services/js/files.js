.pragma library
// Recent files and file search of surfaces/spotlight.md §5 Files and §9. Pure: Files.qml reads
// the files and runs the programs; these parse, filter and build argument lists.
//
// A File record:
//   { path: string (absolute), name: string (basename), dir: string (the parent, `~` shortened
//       for the subtitle), isDir: bool, mime: string ("" unknown),
//     visited: ms (when it was last used: xbel `visited`/`modified`, or aptus opened it; 0 for a
//       search hit), source: "recent" | "aptus" | "search" }
//
// recently-used.xbel (GTK, read only): <xbel><bookmark href="file:///…" modified="…"
//   visited="…"><info><metadata><mime:mime-type type="…"/>…</bookmark></xbel>
//
// The preview kind of a path by its name and type (§7): "image" | "text" | "pdf" | "folder" |
// "file".
//
// Search: plocate --ignore-case --limit <filesPlocateLimit> --basename -- <terms>, its lines kept
// when under a root of files.roots, not excluded by files.exclude (a path or a folder name at any
// depth), and not hidden (a path component starting with ".") unless files.showHidden; when it
// gives fewer than filesFdFallbackBelow, fd --max-depth <filesFdMaxDepth> --max-results
// <filesFdMaxResults> -- <pattern> over the same roots, killed after filesFdTimeoutMs. An empty
// files.roots means no search; `--` always ends the options (a query starting with "-" is a
// pattern, never an fd or plocate option).

// Name suffixes by preview kind (lower case, without the dot).
var IMAGE_EXT = ["png", "jpg", "jpeg", "gif", "webp", "bmp", "svg", "avif", "tif", "tiff", "ico"]
var TEXT_EXT = ["txt", "md", "markdown", "rst", "org", "log", "csv", "tsv", "json", "jsonc", "toml", "yaml", "yml", "ini",
                "conf", "cfg", "xml", "html", "htm", "css", "scss", "js", "mjs", "ts", "tsx", "jsx", "qml", "py", "sh",
                "bash", "zsh", "fish", "lua", "c", "h", "cc", "cpp", "hpp", "rs", "go", "java", "kt", "rb", "pl", "php",
                "sql", "tex", "bib", "diff", "patch", "service", "desktop", "nix", "vim", "el", "zig", "swift"]

// An attribute of an XML start tag ("" when missing), entities decoded.
function attr(tag, name) {
    var m = new RegExp("\\s" + name + "=\"([^\"]*)\"").exec(tag)
    return m ? unescapeXml(m[1]) : ""
}
function unescapeXml(s) {
    return s.replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&quot;/g, "\"").replace(/&apos;/g, "'").replace(/&amp;/g, "&")
}
// An ISO time → ms (0 when it does not parse).
function isoMs(s) {
    var t = Date.parse(s)
    return isFinite(t) ? t : 0
}
// The File records of a recently-used.xbel text (only local file:/// hrefs, decoded), newest first.
function parseXbel(text, home) {
    invariant(typeof text === "string", "text is not a string")
    invariant(home.charAt(0) === "/", "home is not absolute")
    var re = /<bookmark\b([^>]*)>([\s\S]*?)<\/bookmark>/g
    var byPath = {}
    var m
    while ((m = re.exec(text)) !== null) {
        var href = attr(m[1], "href")
        if (href.indexOf("file:///") !== 0) continue          // file://host/… and other schemes are not local
        var path
        try { path = decodeURIComponent(href.substring(7)) } catch (e) { continue }
        if (path.charAt(0) !== "/" || path.indexOf("\n") >= 0) continue
        path = path.length > 1 ? path.replace(/\/+$/, "") : path
        var visited = Math.max(isoMs(attr(m[1], "visited")), isoMs(attr(m[1], "modified")))
        var mime = /<mime:mime-type\s+type="([^"]*)"/.exec(m[2])
        var mt = mime ? unescapeXml(mime[1]) : ""
        var rec = fileRecord(path, home, mt === "inode/directory", "recent", visited)
        rec.mime = mt
        if (!byPath[path] || byPath[path].visited < visited) byPath[path] = rec
    }
    var out = Object.keys(byPath).map(function (k) { return byPath[k] })
    out.sort(function (a, b) { return b.visited - a.visited })
    return out
}
// A File record for a path.
function fileRecord(path, home, isDir, source, visited) {
    invariant(typeof path === "string" && path.charAt(0) === "/", "path is not absolute")
    var cut = path.lastIndexOf("/")
    var parent = cut <= 0 ? "/" : path.substring(0, cut)
    return { path: path, name: path === "/" ? "/" : path.substring(cut + 1), dir: shortDir(parent, home), isDir: !!isDir,
             mime: "", visited: visited || 0, source: source || "recent" }
}
// "~/Code/…/design" for a directory (home shortened, middle elided past four components).
function shortDir(dir, home) {
    var d = String(dir)
    if (home && (d === home || d.indexOf(home + "/") === 0)) d = "~" + d.substring(home.length)
    var parts = d.split("/")
    var lead = parts[0] === "" ? 1 : 0                      // an absolute path starts with ""
    if (parts.length - lead > 4) return parts.slice(0, lead + 2).join("/") + "/…/" + parts[parts.length - 1]
    return d
}
// files.roots with `~` expanded, normalised, without duplicates or roots inside other roots.
function expandRoots(roots, home) {
    invariant(Array.isArray(roots), "roots is not a list")
    var list = []
    for (var i = 0; i < roots.length; i++) {
        var r = String(roots[i] || "").trim()
        if (r === "~" || r.indexOf("~/") === 0) r = home + r.substring(1)
        if (r.charAt(0) !== "/") continue
        r = r.length > 1 ? r.replace(/\/+$/, "") : r
        if (list.indexOf(r) < 0) list.push(r)
    }
    return list.filter(function (r) {
        return !list.some(function (o) { return o !== r && (o === "/" || r.indexOf(o + "/") === 0) })
    })
}
// The path is under one of the roots.
function underRoots(path, roots) {
    invariant(roots.every(function (r) { return r.charAt(0) === "/" }), "a root is not absolute (expandRoots first)")
    for (var i = 0; i < roots.length; i++)
        if (path === roots[i] || roots[i] === "/" || path.indexOf(roots[i] + "/") === 0) return true
    return false
}
// files.exclude hits the path: an entry with a `/` (after `~` expansion) is a path prefix,
// anything else a folder name at any depth.
function excluded(path, excludes, home) {
    var parts = null
    for (var i = 0; i < excludes.length; i++) {
        var e = String(excludes[i] || "").trim()
        if (e === "") continue
        if (e.indexOf("/") >= 0) {
            if (e === "~" || e.indexOf("~/") === 0) e = home + e.substring(1)
            e = e.replace(/\/+$/, "")
            if (e !== "" && (path === e || path.indexOf(e + "/") === 0)) return true
        } else {
            parts = parts || path.split("/")
            if (parts.indexOf(e) >= 0) return true
        }
    }
    return false
}
// A component of the path below its root starts with ".".
function hidden(path, roots) {
    var root = ""
    for (var i = 0; i < roots.length; i++)
        if ((path === roots[i] || path.indexOf(roots[i] === "/" ? "/" : roots[i] + "/") === 0) && roots[i].length > root.length) root = roots[i]
    var rest = path.substring(root === "/" ? 1 : root.length + 1).split("/")
    for (var k = 0; k < rest.length; k++) if (rest[k].charAt(0) === ".") return true
    return false
}
// The search hits that stay (roots, excludes, hidden), in input order, at most `max`. opts:
// { roots: [abs path] (expandRoots), excludes: [string], home, showHidden: bool, max: int }.
function filter(paths, opts) {
    invariant(Array.isArray(paths), "paths is not a list")
    invariant(opts && Array.isArray(opts.roots) && opts.max > 0, "opts incomplete")
    var out = [], seen = {}
    for (var i = 0; i < paths.length && out.length < opts.max; i++) {
        var p = String(paths[i])
        p = p.length > 1 ? p.replace(/\/+$/, "") : p
        if (p.charAt(0) !== "/" || seen[p]) continue
        if (!underRoots(p, opts.roots) || excluded(p, opts.excludes || [], opts.home)) continue
        if (!opts.showHidden && hidden(p, opts.roots)) continue
        seen[p] = true
        out.push(p)
    }
    return out
}
// The query's words (whitespace-separated, empty ones dropped).
function words(query) { return String(query).trim().split(/\s+/).filter(function (x) { return x !== "" }) }
// plocate's argument list for the query's terms (every word must match: plocate ANDs patterns);
// `--` ends the options, so a word starting with "-" stays a pattern.
function plocateArgs(query, limit) {
    invariant(limit > 0, "limit must be positive")
    var ws = words(query)
    invariant(ws.length > 0, "an empty query")
    return ["--ignore-case", "--limit", String(limit), "--basename", "--"].concat(ws)
}
// A regex-escaped word for fd.
function reEscape(s) { return s.replace(/[.*+?^${}()|[\]\\]/g, "\\$&") }
// fd's argument list (case-insensitive, files and folders, hidden per setting, the excludes,
// every root as a search path); `--` before the pattern, so a query can never be an option.
function fdArgs(query, roots, excludes, showHidden, w) {
    invariant(roots.length > 0 && roots.every(function (r) { return r.charAt(0) === "/" && r !== "/" }),
              "fd needs absolute roots below / (never the whole disk)")
    var ws = words(query)
    invariant(ws.length > 0, "an empty query")
    var args = ["--ignore-case", "--max-depth", String(w.filesFdMaxDepth), "--max-results", String(w.filesFdMaxResults),
                "--absolute-path", "--color", "never"]
    if (showHidden) args.push("--hidden")
    for (var i = 0; i < excludes.length; i++) {
        var e = String(excludes[i] || "").trim()
        if (e !== "") args.push("--exclude=" + e)
    }
    args.push("--", ws.map(reEscape).join(".*"))
    var out = args.concat(roots)
    invariant(out[out.length - roots.length - 2] === "--", "the pattern must follow --")
    return out
}
// The lower-case name suffix ("" none).
function extOf(name) {
    var dot = name.lastIndexOf(".")
    return dot > 0 ? name.substring(dot + 1).toLowerCase() : ""
}
// The preview kind of a file record.
function previewKind(file) {
    if (file.isDir) return "folder"
    var ext = extOf(file.name), mime = file.mime || ""
    if (IMAGE_EXT.indexOf(ext) >= 0 || mime.indexOf("image/") === 0) return "image"
    if (ext === "pdf" || mime === "application/pdf") return "pdf"
    if (TEXT_EXT.indexOf(ext) >= 0 || mime.indexOf("text/") === 0) return "text"
    return "file"
}
// Recent files: aptus-opened files and xbel entries merged by path (newest visit wins), only
// existing ones are checked later; newest first, at most n.
function mergeRecent(xbel, opened, n) {
    var by = {}
    var all = xbel.concat(opened)
    for (var i = 0; i < all.length; i++) {
        var f = all[i]
        if (!by[f.path] || by[f.path].visited < f.visited) by[f.path] = f
    }
    var out = Object.keys(by).map(function (k) { return by[k] })
    out.sort(function (a, b) { return b.visited - a.visited })
    return out.slice(0, n)
}

// Invariants (phase 6): they throw "files invariant: …".
function invariant(cond, message) { if (!cond) throw new Error("files invariant: " + message) }
