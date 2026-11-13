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
// Search: plocate --ignore-case --limit <filesPlocateLimit> --basename <terms>, its lines kept
// when under a root of files.roots, not excluded by files.exclude (a path or a folder name at any
// depth), and not hidden (a path component starting with ".") unless files.showHidden; when it
// gives fewer than filesFdFallbackBelow, fd --max-depth <filesFdMaxDepth> --max-results
// <filesFdMaxResults> over the same roots, killed after filesFdTimeoutMs.

// Name suffixes by preview kind (lower case, without the dot).
var IMAGE_EXT = ["png", "jpg", "jpeg", "gif", "webp", "bmp", "svg", "avif", "tif", "tiff", "ico"]
var TEXT_EXT = ["txt", "md", "markdown", "rst", "org", "log", "csv", "tsv", "json", "jsonc", "toml", "yaml", "yml", "ini",
                "conf", "cfg", "xml", "html", "htm", "css", "scss", "js", "mjs", "ts", "tsx", "jsx", "qml", "py", "sh",
                "bash", "zsh", "fish", "lua", "c", "h", "cc", "cpp", "hpp", "rs", "go", "java", "kt", "rb", "pl", "php",
                "sql", "tex", "bib", "diff", "patch", "service", "desktop", "nix", "vim", "el", "zig", "swift"]

// TODO(phase): regex over <bookmark ...> blocks: href (file:// only, decodeURIComponent),
//   visited || modified (ISO → ms), mime type; dedupe by path; newest first.
// The File records of a recently-used.xbel text (only file:// hrefs, decoded), newest first.
function parseXbel(text, home) {
    invariant(typeof text === "string", "text is not a string")
    invariant(home.charAt(0) === "/", "home is not absolute")
    throw new Error("not implemented")
}
// TODO(phase): name = basename, dir = shortDir(parent), mime '' unless known.
// A File record for a path.
function fileRecord(path, home, isDir, source, visited) {
    invariant(typeof path === "string" && path.charAt(0) === "/", "path is not absolute")
    throw new Error("not implemented")
}
// TODO(phase): replace home with ~; more than 4 components → first two, …, last one.
// "~/Code/…/design" for a directory (home shortened, middle elided past three components).
function shortDir(dir, home) { throw new Error("not implemented") }
// TODO(phase): ~ → home; strip trailing /; dedupe; drop roots inside another root.
// files.roots with `~` expanded, normalised, without duplicates or roots inside other roots.
function expandRoots(roots, home) {
    invariant(Array.isArray(roots), "roots is not a list")
    throw new Error("not implemented")
}
// TODO(phase): path === root or startsWith(root + '/').
// The path is under one of the roots.
function underRoots(path, roots) {
    invariant(roots.every(function (r) { return r.charAt(0) === "/" }), "a root is not absolute (expandRoots first)")
    throw new Error("not implemented")
}
// TODO(phase): entry containing / → expanded prefix match; else any path component equal to the
//   entry.
// files.exclude hits the path: an entry with a `/` (after `~` expansion) is a path prefix,
// anything else a folder name at any depth.
function excluded(path, excludes, home) { throw new Error("not implemented") }
// TODO(phase): a component after the root starts with '.'.
// A component of the path below its root starts with ".".
function hidden(path, roots) { throw new Error("not implemented") }
// TODO(phase): keep underRoots && !excluded && (showHidden || !hidden), stop at max.
// The search hits that stay (roots, excludes, hidden), in input order, at most `max`. opts:
// { roots: [abs path] (expandRoots), excludes: [string], home, showHidden: bool, max: int }.
function filter(paths, opts) {
    invariant(Array.isArray(paths), "paths is not a list")
    invariant(opts && Array.isArray(opts.roots) && opts.max > 0, "opts incomplete")
    throw new Error("not implemented")
}
// TODO(phase): ['--ignore-case', '--limit', String(limit), '--basename', ...words].
// plocate's argument list for the query's terms (every word must match: plocate ANDs patterns).
function plocateArgs(query, limit) {
    invariant(limit > 0, "limit must be positive")
    throw new Error("not implemented")
}
// TODO(phase): ['--ignore-case', '--max-depth', d, '--max-results', n, '--absolute-path', '--
//   color', 'never', (showHidden ? '--hidden' : ''), ...excludes.flatMap(e => ['--exclude', e]),
//   pattern (words joined by '.*', regex-escaped), ...roots].
// fd's argument list (case-insensitive, files and folders, hidden per setting, the excludes,
// every root as a search path).
function fdArgs(query, roots, excludes, showHidden, w) {
    invariant(roots.length > 0 && roots.every(function (r) { return r.charAt(0) === "/" }), "fd needs absolute roots (never the whole disk)")
    throw new Error("not implemented")
}
// TODO(phase): isDir → folder; ext in IMAGE_EXT or mime image/* → image; pdf → pdf; TEXT_EXT or
//   mime text/* → text; else file.
// The preview kind of a file record.
function previewKind(file) { throw new Error("not implemented") }
// TODO(phase): map by path, newer visited wins, sort by visited desc, slice n.
// Recent files: aptus-opened files and xbel entries merged by path (newest visit wins), only
// existing ones are checked later; newest first, at most n.
function mergeRecent(xbel, opened, n) { throw new Error("not implemented") }

// Invariants (phase 6): they throw "files invariant: …".
function invariant(cond, message) { if (!cond) throw new Error("files invariant: " + message) }
