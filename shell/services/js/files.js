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
