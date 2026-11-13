.pragma library
// Desktop-entry records and launch commands for Spotlight (surfaces/spotlight.md §5 Apps, §9
// Launching). Pure: Apps.qml hands in DesktopEntry values and gets plain records and command
// strings back.
//
// An App record (Apps.entries; from a DesktopEntry, noDisplay entries left out):
//   { id: string (desktop id without ".desktop"), name, genericName, comment, icon,
//     keywords: [string], categories: [string],
//     exec: string (execString), executable: string (the program's basename),
//     terminal: bool (runInTerminal), workingDirectory: string,
//     startupClass: string,
//     actions: [{ id, name, icon }] (desktop actions) }
//
// A Launch: { cmd: string (the shell command Hyprland's exec runs), scope: bool (wrapped in
//   systemd-run --scope), unit: string ("app-aptus-<id>-<random>" or "") }
//
// Lua quoting: commands reach Hyprland as hl.dsp.exec_cmd("<cmd>") through Hypr.dispatch; the
// string is quoted with decimal escapes for every byte outside printable ASCII and for `"` and
// `\` (as tests/e2e/nested.py lua_string).
