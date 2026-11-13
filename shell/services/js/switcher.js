.pragma library
// The Alt+Tab switcher of surfaces/overview.md §1 as pure functions: the window list in MRU order,
// the selection, app cycling, the strip's geometry, and the state machine of the 150 ms quick
// switch. Switcher.qml feeds it Hypr's window records and its own MRU (from `activewindowv2`);
// SwitcherStrip draws what comes out.
//
// An item (one card; from a Hypr.windows record):
//   { address: "0x…", class, title, workspace: int, workspaceLabel: string (the workspace's
//     label, "" for the scratch workspace), monitor: string, scratch: bool (in special:scratch),
//     hidden: bool (no surface to capture: the app icon shows), fullscreen: bool }
//
// The state (Switcher.qml keeps its fields as properties):
//   { phase: "idle" | "armed" | "shown", items: [item] (the snapshot of the first Alt+Tab; [] when
//     idle), index: int (the selected item, -1 when idle), monitor: string (where it opened, "" when
//     idle) }
//   idle: nothing is shown and Alt+Tab has not been pressed; armed: Alt+Tab is down for less than
//   surfaces.switcher.altThresholdMs, no UI; shown: the strip is open in the notch.
//
// An event (what happened; Switcher.qml translates shortcuts, keys, timers and Hyprland into it):
//   { kind: "next" | "prev"      Alt+Tab / Alt+Shift+Tab (a shortcut, or Tab/arrows while shown),
//             "threshold"        the armed timer ran out,
//             "commit"           Alt released (the release bind), Enter, a click,
//             "cancel"           Esc,
//             "closed"           the switcher surface closed from outside (another surface, the
//                                active monitor changed, the monitor left),
//             "refused"          opening the surface was refused (locked, behind polkit),
//             "select"           a card was picked (pointer): index,
//             "cycleApp"         Alt+` / Alt+^: the next card of the selected card's app,
//             "gone"             a window of the list closed: address,
//     items?: [item] and monitor?: string (next/prev from idle: the snapshot and its monitor),
//     index?: int, address?: string }
//
// A step's result: { state, effects: [effect] }, an effect being
//   { kind: "arm" }                      start the threshold timer,
//   { kind: "disarm" }                   stop it,
//   { kind: "open" }                     open the switcher surface on state.monitor,
//   { kind: "close" }                    close it (before a focus: the shell gives the keyboard
//                                        back first, as the away catcher does),
//   { kind: "focus", address }           focus that window (Hyprland switches workspace and monitor)
//
// The strip's geometry (tokens surfaces.switcher): { width, height, contentWidth, scroll } in px;
// card i sits at padding / 2 + i × cardPitch + (cardPitch − cardWidth) / 2 within the content.
