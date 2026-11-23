# Probe results

The probes of [11-roadmap.md](11-roadmap.md) §1, as run on the laptop (ThinkPad P1 Gen 2, Fedora 44,
Hyprland 0.57.1, Quickshell 0.3.2 / Qt 6.11). One section per probe: date, how it was run, the
result, and the path chosen. A probe that is not listed has not been run yet.

## How the nested probes run

All probes marked *nested* ran in a Hyprland nested in Lenno's session, isolated like the e2e
harness will be ([07-architecture.md](07-architecture.md) §13):

```sh
env -u HYPRLAND_INSTANCE_SIGNATURE HOME=<tmp>/home \
    HYPRLAND_NO_SD_VARS=1 HYPRLAND_NO_SD_NOTIFY=1 \
    dbus-run-session -- Hyprland --config <tmp>/cfg/hyprland.lua
```

- `HYPRLAND_NO_SD_VARS=1` is required: without it the nested Hyprland would run
  `systemctl --user import-environment` and overwrite `WAYLAND_DISPLAY` and
  `HYPRLAND_INSTANCE_SIGNATURE` in the real user manager.
- `dbus-run-session` gives the nested session a private session bus, so a test shell never claims
  `org.freedesktop.Notifications`, the tray watcher or portal names on the real bus. The shell is
  started from inside the nested Hyprland (`hyprctl -i <sig> dispatch 'hl.dsp.exec_cmd(…)'`) so it
  inherits that bus and the temporary `HOME`.
- **Virtual keyboards do not trigger Hyprland binds.** `wtype` types into windows of the nested
  session but never fires a bind, so tests drive shortcuts with `hl.dsp.global("aptus:<name>")`
  over the Hyprland socket (the same dispatcher a bind calls) and type into surfaces with `wtype`.
- **Pointer input** comes from `tests/e2e/vpointer.py`, a stdlib-only Wayland client for
  `zwlr_virtual_pointer_v1` that only ever connects to the nested socket (`ydotool` is not used:
  it writes to `/dev/uinput` and would reach the real session).
- **`qs ipc` filters instances by `WAYLAND_DISPLAY`.** A call from outside the nested session must
  set `WAYLAND_DISPLAY` to the nested socket (or pass `--pid`), otherwise it reports "No running
  instances". `aptus msg` inherits the caller's display, which is right inside a session.

## P-01 · global shortcuts reach Quickshell — **pass** (2026-11-07, nested)

- `GlobalShortcut { appid: "aptus"; name: … }` objects (created by a `Variants`, one per name)
  appear in `hyprctl globalshortcuts` as `aptus:spotlight`, `aptus:deck`, `aptus:super-tap`, ….
- Latency, dispatcher to handler: 20 dispatches of `hl.dsp.global("aptus:spotlight")` written
  straight to `.socket.sock`, timestamp before the write vs. `Date.now()` in `onPressed`:
  min 0.0, median 0.8, max 1.2 ms (budget 10 ms). A bind adds only Hyprland's key matching.
- Note: a `Repeater` directly under `ShellRoot` creates nothing (it needs an `Item` parent); the
  shortcut registry uses `Variants`/`Instantiator`.
- **Path:** binds use `hl.dsp.global` as designed. Lenno confirms physical keys during the S1
  hands-on round (virtual keyboards cannot fire binds, see above).

## P-03 · Hyprland 0.57 Lua details — **pass, one spec fix** (2026-11-07, nested)

The complete Lua of [09-hyprland.md](09-hyprland.md) §4–§8 loaded with `hyprctl configerrors`
empty. Unknown fields are reported (`hl.window_rule: unknown field 'bogus_effect'`), so an empty
error list means every name was accepted.

| Item | Result |
|---|---|
| `require("aptus.init")` from `<config dir>/aptus/`, nested `require("aptus.look")` … | works; `package.loaded["aptus.gen"]` is shared between the modules |
| window-rule `center` | 920×640 window centred exactly ((931−920)/2, (1002−640)/2) |
| `pin`, `keep_aspect_ratio`, `idle_inhibit = "fullscreen"` | accepted; PiP window `pinned: true` |
| expressions in `size`/`move` (`monitor_w*0.7 monitor_h*0.6`, `monitor_w*0.15 40`, `monitor_w-494 monitor_h-284`) | evaluated exactly (651×601 at 140,40; 480×270 at 437,718 on a 931×1002 output) |
| curve `{ type = "spring", mass, stiffness, damping }` | accepted |
| `hl.dsp.window.move({ direction = "up" })` | swaps the tiles |
| `hl.dsp.window.move({ workspace = 3, follow = false })` | moves, focus stays |
| `hl.dsp.focus({ workspace = "m+1" })` / `"m-1"` | next/previous *existing* workspace on the monitor |
| `hl.dsp.workspace.toggle_special("scratch")` + a `workspace.created` handler (the `on_created_empty` rule is deprecated in 0.57.1, S1) | the scratch terminal starts in `special:scratch` |
| `hl.unbind("SUPER + C")` | removes the bind |
| `hyprctl eval 'hl.config({ general = { col = { active_border = … } } })'` | applies at runtime (`getoption` shows the new gradient) |
| bind options `release`, `long_press`, `transparent`, `locked`, `repeating`, `description` | accepted; `hyprctl binds -j` shows `release`, `longPress` and the description |
| `hl.gesture({ …, action = function() … end })` | accepted |

**Spec fix.** `SUPER + Super_L` carries two aptus binds (tap on release, hold on long press). The
`bind()` helper of 09 §7 called `hl.unbind(chord)` before every bind, so the hold bind deleted the
tap bind. The helper now unbinds a chord only the first time aptus binds it in a load, and copies
`opts` instead of mutating the shared `L`/`R` tables. Verified: both `Super_L` binds coexist
(`rel=True` and `lp=True`). [09-hyprland.md](09-hyprland.md) §7 is updated.

## P-11 · one full-monitor Overlay layer with a changing mask — **pass** (2026-11-07, nested)

A `PanelWindow` (Overlay, `aptus-shell`, anchored on all edges, `ExclusionMode.Ignore`) with
`mask: Region { item: open ? full : bar }` and `keyboardFocus: open ? Exclusive : None`:

| Check | Result |
|---|---|
| closed: click on a window below the layer | the window is focused |
| closed: click inside the bar mask | the layer gets it; the active window does not change |
| open: click on a window area (away catcher) | caught by the layer; the active window does not change |
| open: typing | key events reach the layer, none reach the window |
| close | Hyprland gives keyboard focus back to the window that had it |
| 30 open/close toggles | no `openlayer`/`closelayer` event on socket2, the layer address never changes (no remap) |

**Path:** the single-layer design (D-08) stays. The 30-minute "no stuck pointer or keyboard" soak
happens during normal use from S3 on; any regression switches to the fallback (one layer per
drawer).

## P-23 · file watching off in normal runs — **pass** (2026-11-07, nested)

`ShellRoot { settings.watchFiles: Quickshell.env("APTUS_DEV") === "1" }`:

- without `APTUS_DEV`: editing `shell.qml` in place does not reload the shell;
- with `APTUS_DEV=1` (positive control): the same edit reloads it within a second.
- Replacing the file (`sed -i`, new inode) was not picked up even with watching on; editors that
  write in place or keep the inode reload normally. Irrelevant for normal runs.

**Path:** `shell.qml` sets `settings.watchFiles` from `APTUS_DEV`; `aptus dev` exports it.

## P-14 · lid inhibitor without polkit — **first half passes; the second half is Lenno's** (2026-11-07, S6 2026-11-18)

`pkaction` shows `org.freedesktop.login1.inhibit-handle-lid-switch` with `implicit any: no`, so a
process outside a session could have been refused. It is not: a transient user unit
(`systemd-run --user --wait --collect systemd-inhibit --no-ask-password --what=handle-lid-switch
--mode=block true`) takes the block inhibitor with exit code 0 and no prompt, as does a process in
the session scope. The second half (lid closed → lock only; after logout, logind's own policy
again) needs Lenno's hands and the S6 lock; it runs then.

S6 (nested, fakes only: no real `systemd-run`, `systemd-inhibit` or logind): the inhibitor is
`aptus lid start` (`lib/aptus/lid`: `systemd-run --user --unit=aptus-lid --collect
--property=BindsTo=aptus-guard.service --property=After=aptus-guard.service systemd-inhibit
--what=handle-lid-switch --mode=block --who=aptus … sleep infinity`), run by the shell at its start
and whenever `power.lidAction` changes (`tests/unit/test_lid.py`, `tests/e2e/test_s6_lid.py`: the
closed lid locks and turns the internal output off; docked it disables it and re-enables it on
opening; `PrepareForSleep` locks at once). The unit is isolation code, held back at the merge until
the S2 round trip has passed. Without it `aptus lid status` answers "not held" and logind's own
policy applies, which is the designed fallback (`suspend` behaviour, the lock on `PrepareForSleep`).

Lenno's check, in an aptus session after install, on mains, no external monitor:
1. `aptus lid status` prints `held`; `systemd-inhibit --list | grep aptus` shows
   `handle-lid-switch` `block`; `systemctl --user show -p BindsTo aptus-lid` names
   `aptus-guard.service`. No polkit prompt has appeared since login.
2. Close the lid for 10 s, open it: the machine did not suspend (`journalctl -b -u
   systemd-logind | tail` has no "Suspending"), the aptus lock screen shows; unlock.
3. With an external monitor: close the lid: eDP-1 goes off (`hyprctl monitors` lists it disabled),
   the session is not locked; open it: eDP-1 is back.
4. Log out (`Super+M`); in the greeter or Umbriel: `systemd-inhibit --list | grep aptus` is empty
   and `systemctl --user status aptus-lid` says the unit is not loaded; closing the lid now
   suspends as logind is configured.

**Path:** if a prompt appears at (1) or the inhibitor outlives the session at (4):
`power.lidAction = suspend` (no lid inhibitor; the lock on `PrepareForSleep` covers it).

## P-22 · fingerprint — **hidden path passes; the finger is Lenno's** (2026-11-07, S6 2026-11-18)

`fprintd-list lenno`: one Synaptics reader, **no finger enrolled**. `lock.fingerprint` stays off by
default and hidden while nothing is enrolled. Enrolling (`fprintd-enroll`) is machine state that
Umbriel would also see; it is Lenno's choice and not part of aptus. The probe runs in S6.

S6 (nested, fake `fprintd-list`/`fprintd-verify`, the test PAM stack):
- Hidden path (`test_fingerprint_hidden_without_a_finger_or_a_reader`): with `lock.fingerprint`
  on, no finger enrolled, and then no reader at all ("No devices available", exit 1): no glyph,
  no `fprintd-verify`, the password unlocks; nothing waits on the reader.
- Beside PAM (`test_fingerprint_beside_pam`, the test stack has no `pam_fprintd`): a finger
  enrolled and the setting on: the glyph shows, `fprintd-verify` runs beside the password, its
  success unlocks.
- The real stack `/etc/pam.d/hyprlock` (→ `system-auth`) has `pam_fprintd` before `pam_unix`: with a
  finger enrolled, PAM itself asks for the finger first and the shell does not run
  `fprintd-verify` (session.md §1). `pam_fprintd` waits up to its own timeout (30 s by default)
  before `pam_unix` asks for the password: a password typed meanwhile is held and sent then.

Lenno's check, only if a finger is ever enrolled (`fprintd-enroll`, his choice; Umbriel sees it):
1. In an aptus session, `Super+L`: the pill shows the fingerprint glyph and PAM's finger prompt
   under it; touch the reader: it unlocks.
2. `Super+L`, type the password and Enter without touching: it unlocks once `pam_fprintd` gives up
   (≤ 30 s); note how long it took.
3. Unplugging is not possible (built-in reader): skip the "reader absent" case.

**Path:** if (2) is too slow, the designed fallback: the option stays off (`lock.fingerprint` has no
effect on the PAM path) and Lenno removes `pam_fprintd` from his own PAM stack if he wants that
(system file, root: not aptus's decision).

## P-04 · recovery before the next compositor — **pre-check: the assumed order does not hold; fallback** (2026-11-09, read-only)

The full probe needs a hard power-off with a held lease; Lenno runs it (steps below). A read-only
pre-check on the current boot already tests the premise of 02 §7 ("finishes before the user
manager reports ready"):

| Event (this boot, monotonic) | Time |
|---|---|
| user manager starts its default transaction | 104.252 s |
| `basic.target` reached | 104.2748 s |
| `user@1000.service` active (READY=1 received by PID 1) | 104.2751 s |
| `default.target` reached, "Startup finished in 192ms" | 104.2947 s |
| greetd's next PAM module (`pam_kwallet5`) runs | 104.3059 s |

The user manager (systemd 259) reports ready at **basic.target**. `Before=default.target` therefore
does not hold greetd back. Ordering the unit before basic.target is not possible:
- the dconf restore needs `dconf.service`, which has default dependencies (After=basic.target);
- that order would deadlock until the timeout.

(`dbus-broker.service` itself is `Before=basic.target`, so the bus would be available.)

**Path:** the designed fallback. The unit starts with the user manager (`DefaultDependencies=no`)
and races the session start. A late recovery affects only apps started in that window; dconf
values reach running apps live. 02 §7, the exit matrix and the unit comment are updated.

A possible improvement, Lenno's call (not built):
- restore file and ini slots in a unit before basic.target (no D-Bus);
- leave the dconf keys to a second, transient run after it.

**Steps for Lenno** (after S2 is installed with `install.sh`; about five minutes):
1. `systemctl --user is-enabled aptus-recover.service` prints `enabled`.
2. Log into the Hyprland session. `aptus-lease status` shows `state: held`. Open a terminal so
   the session is in normal use.
3. Hard power-off: hold the power button for about 10 s. The guard cannot run.
4. Power on and log into **Umbriel** at the greeter.
5. In Umbriel, run:
   ```sh
   systemctl show "user@$(id -u).service" -p ActiveEnterTimestampMonotonic
   journalctl --user -b -o short-monotonic --no-pager | grep -m2 -E "Reached target (basic|default).target"
   journalctl --user -b -o short-monotonic --no-pager -u aptus-recover.service
   pgrep -l -f umbriel | head -3
   ```
   For the compositor's pid from the last line, `awk '{printf "%.2f s\n", $22/100}'
   /proc/<pid>/stat` gives its start time in seconds since boot. `systemd-analyze --user
   critical-chain aptus-recover.service` gives the unit's own chain.
6. `aptus-lease status` shows no journal, `ls ~/.local/state/aptus/lease/history/ | tail -1`
   shows the new entry, and `aptus doctor isolation` passes.
7. Pass if "Finished aptus-recover.service" is earlier than the compositor's start time. Otherwise
   the fallback stands, and the margin tells whether the split above is worth building.

## P-05 · a running GTK 3 app re-reads user CSS — **no; new windows only (fallback)** (2026-11-09, nested)

The setup:
- Nemo (GTK 3) ran in a nested Hyprland with a temporary HOME.
- `gtk-3.0/gtk.css` contained `@import url("noctalia.css")`, and `noctalia.css` set a red window
  background.

Results:
- Rewriting `noctalia.css` (atomic rename) to green: the running window stayed red for 5 s.
- Closing the window and opening a new one: green.
- No `gtk-theme` toggle was tried. 02 §5.5 makes `gtk-theme` record-only, so aptus never writes it.

**Path:** the accepted fallback. GTK 3 colours apply to new windows. libadwaita/GTK 4 light/dark
stays live through `color-scheme`. 02 §4 row 1 and the 08 reload table now say so.

## P-06 · kitty with `KITTY_CONFIG_DIRECTORY` and a symlink mirror — **pass** (2026-11-09, nested)

Kitty 0.49.2. The temporary HOME held:
- `~/.config/kitty/kitty.conf` with `include themes/noctalia.conf`, and `themes/noctalia.conf`
  with a red background;
- a mirror whose `kitty.conf` is a symlink to the real one, and whose `themes/noctalia.conf` is a
  real file with a green background.

| Check | Result |
|---|---|
| `kitty +runpy` with `load_config`, `KITTY_CONFIG_DIRECTORY=<mirror>` | background `#00ff00`: the relative `include` resolves inside the mirror |
| the same without the variable | `#ff0000` (the real config, as Umbriel sees it) |
| a nested kitty started with the variable | shows the mirror's colours |
| rewrite the mirror file, `SIGUSR1` to that kitty (this HOME only) | live change to the new colour |

Kitty 0.49 has no `--debug-config` flag, so the check uses `kitty +runpy`.

**Path:** the scope design (02 §4 row 6) as specified, with `SIGUSR1` as the reload.

## P-07 · Ghostty reloads on `SIGUSR2` — **pass** (2026-11-09, nested)

The setup:
- Ghostty 1.3.1 in a nested Hyprland with a temporary HOME;
- `config` set `theme = noctalia`, and `themes/noctalia` set a red background.

Results:
- Rewriting the theme to green: no change after 1 s, because Ghostty does not watch the file.
- `SIGUSR2` to that Ghostty's pid (this HOME only): green within 0.5 s.

**Path:** `signal:ghostty:SIGUSR2`, as designed (08 §7).

## FileView and a swapped symlink — **not seen; watch a stable file** (2026-11-09, nested, S2)

Quickshell 0.3.2 `FileView` with `watchChanges`:

| Setup | Result |
|---|---|
| path `<dir>/current/resolved.json`; `current` is a symlink swapped atomically to gen-2, then gen-3 | `fileChanged` never fires |
| a stable file replaced by an atomic write (rename) | fires every time (2 of 2) |

**Path:** after each render, aptus-theme writes `state/theme/resolved.json`, a stable file
replaced atomically. Tokens watches that file, not `current/…`. 07 §7 is updated with S2.

## `builtin:hyprland`: `hyprctl eval` re-reads generated.lua — **pass** (2026-11-10, nested, S2)

Nested Hyprland 0.57.1, temporary HOME, the aptus block loaded:

| Check | Result |
|---|---|
| `hyprctl -j getoption general:col.active_border` | `{"gradient": "ff9acfae 0deg", "set": true}`: the key is `gradient` (gaps report `css`) |
| `hyprctl eval 'hl.config({ general = { col = { active_border = "rgb(ff0000)" } } })'` | `ok`; `getoption` reports `ffff0000` at once |
| `tests/e2e/test_s2.py::test_logout`: accent changed through `aptus msg theme accent`, Theme.qml runs `aptus-theme apply` | the hook's chunk (`dofile` of generated.lua, then `hl.config`) logs `reload hyprland: applied`; the border equals generated.lua's new accent; `configerrors` stays empty |

**Path:** as designed (08 §7).

Wave-2 simplify R15 (2026-11-12, nested, the same Hyprland): the mapping moved into
`hypr/paint.lua`, which `look.lua` calls at start and the hook evaluates. `hyprctl eval
'require("aptus.paint")(require("aptus.gen"))'` answers `ok` and `package.loaded["aptus.paint"]`
is set inside `eval`: it runs in the config's Lua state, so the hook uses `require` (no path).
`getoption` of the border colours, `gaps_out`, the shadow colour and range, `background_color` and
`border_size` after start is identical with the old and the new `look.lua`; the hook restores all
of them after a foreign `hl.config`. `tests/e2e/test_s2.py` checks them at start and after the
accent change (`assert_paint`).

## P-17 · Material Symbols FILL/wght animated through `font.variableAxes` — **pass** (2026-11-09, nested)

A probe shell (`qs -p`, inside the nested session) with 30 glyphs of the bundled
`MaterialSymbolsRounded.ttf` (40 px) in one Overlay layer; each glyph animates FILL 0 ↔ 1 and wght
400 ↔ 500 every 140 ms through `font.variableAxes`, then the same 30 glyphs as the fallback (two
`Text`s, FILL 0 and FILL 1, cross-faded). A `FrameAnimation` records frame intervals; 6 s each.

| Mode | Frames | Mean | p50 | p95 | p99 | Max | > 20 ms |
|---|---|---|---|---|---|---|---|
| axes (`font.variableAxes`) | 330 | 16.66 ms | 17 | 17 | 20 | 26 | 3 |
| cross-fade (fallback) | 329 | 16.67 ms | 17 | 17 | 18 | 19 | 0 |

Three screenshots 70 ms apart differ in ink (4254 / 3936 / 4241 grey-sum units over the glyph
rows): the axes really change the rendered outlines, not just the opacity. 30 glyphs animating at
once is far more than the shell ever does (one glyph per state change).

**Path:** `Glyph.qml` keeps animating FILL and wght through `font.variableAxes` (03 §5, M-03); the
cross-fade fallback is not needed. (A probe note: inside a `Text`, `font` names the Text's own font
property, so a `FontLoader` must not have the id `font`.)

**Later finding (S4, 2026-11-16): memory.** Every in-between axis value is a font instance of its
own, and each new instance pages more of the 15 MB font into the shell: Spotlight's selected-row
glyph (FILL 0 → 1 on every selection move) took the font from 2.4 to 15.2 MB resident, and the
shell to 260 MB after one search instead of 241–243 MB (nested, `/proc/<pid>/smaps`); FILL
quantised to quarters still paged 8.6 MB, two fixed faces 4.9–6.1 MB. Spotlight's rows therefore use the cross-fade (two
`Glyph`s with FILL 0 and 1, opacity over `small`). `Glyph.qml` itself still animates the axes for
the rare single-glyph state changes; a surface that animates FILL often uses the cross-fade.

## P-20 · aptus owns `org.freedesktop.Notifications` — **pass** (2026-11-09, nested)

- Activatable services on this machine (read only): only
  `/usr/share/dbus-1/services/org.kde.plasma.Notifications.service` (`Exec=plasma_waitforname`,
  starts no server for the freedesktop name); mako, dunst and swaync are not installed. On the
  real session bus the name belongs to Noctalia (Umbriel); the aptus session never runs Noctalia.
- Nested session (private bus of `dbus-run-session`): with the shell running,
  `GetServerInformation` answers `('quickshell', 'quickshell', '', '1.2')`; `notify-send -a Kitty
  -A ok=OK -A no=Later 'Build finished' '<b>…</b>'` shows the toast with markup and two buttons;
  `-u critical` stays until dismissed and shows over a fullscreen window; `CloseNotification`
  from the sender removes it.
- `NotificationServer` has no "registered" signal, so `Notifications.serverActive` comes from a
  one-shot `GetServerInformation` call 1.5 s after start (true when it names Quickshell; a warning
  names the other server otherwise).

**Path:** no doctor check is needed (it was the fallback if another server could take the name).

## P-09 · `ScreencopyView` of toplevels — **pass for ≤ 10 windows; a cheaper fallback above** (2026-11-13, nested, S7)

A nested session with a headless output `S7SHOT` (1920 × 1080 @ 60), kitty test windows that print
at about 60 Hz on three workspaces, the S7 shell. Numbers from the shell's perf log (07 §12), its
`/proc/<pid>/smaps_rollup` and `stat`, and a frame counter on the overview's window (probe only).

| Case | Result |
|---|---|
| overview open, 10 live captures | 60 fps held; shell CPU ≈ 370 ms/s while open, ≈ 0 closed |
| memory | Pss + 10 MB on the first open (components compiled), + 0–1 MB on later opens (< 40 MB) |
| first frame, captures created with the overview | 18–30 ms (over the 16.7 ms budget) |
| first frame, windows created after the first `frameSwapped` | 3–11 ms after open (created → frame 11–13 ms warm, 26–35 ms cold) |
| thumbnails (first content) | 32–78 ms warm (budget 120 ms); 253–354 ms on the very first, cold open |
| 11–13 windows, `live: false` + `captureFrame()` every 1 s each (the designed fallback) | ≈ 40 fps, ≈ 300 ms/s CPU: a one-shot capture costs ≈ 23 ms CPU, no saving over live |
| the same without a periodic refresh | 0 fps at rest, ≈ 0 CPU, thumbnails 44–66 ms |
| the overview open on an empty monitor | 0 fps at rest |
| switcher (one-shot captures, 6 cards) | every thumbnail filled in the screenshot taken 1 s after the strip opened (not timed) |

Two behaviours of Quickshell 0.3.2's `ScreencopyView`:
- It paints aspect-fit inside its own size; the switcher sizes it from `sourceSize` to cover its
  thumbnail.
- A capture whose window resizes meanwhile (a tiled neighbour opens) ends with
  `WARN … Ending recording due to screencopy failure` and no `stopped` signal; `captureFrame()`
  without a context logs "Cannot capture frame, as no recording context is ready". Both are
  Quickshell's warnings. aptus restarts the capture when the window's size changes (the
  `Hypr.windows` record), once at once and then after `thumbRetryMs`.

Wave-3 e2e (2026-11-16, nested, `WAYLAND_DEBUG=client` on the shell): a capture request
(`capture_toplevel_with_wlr_toplevel_handle`) that reaches Hyprland 0.57.1 after its window went
is dropped. `captureToplevel` returns before it creates the frame, and no `failed` is sent. When
Quickshell later destroys that frame (on the handle's `closed`, or when the view's source
changes), Hyprland answers `invalid object <frame>`. That is a fatal protocol error: the shell
ends, and the supervisor starts it again. A live capture requests a frame on every paint, so
closing a live-captured window crashed the shell 2 of 10 times, whether it was closed by a
middle click in the overview or from outside with `hyprctl`. The overview now stops a window's
capture before it closes the window (Ctrl+Delete, middle click): 0 of 40 crashes. Wave-3 simplify:
the guard lives in `Hypr`, so it covers every close the shell dispatches (the overview, its drag
proxy and flyer, the switcher's Q and middle click, Spotlight's live preview and its close and
force-quit rows). `Hypr.closeWindow` / `killWindow` mark the address before the dispatch, and
`Hypr.captureSource(address)`, which every `ScreencopyView` of a window binds to, is null for a
marked or unknown window. The mark leaves a turn after `closewindow`, once the toplevel is gone,
or after `surfaces.overview.closeGuardMs` (5 s) when the window stays (its app asks first). A window that
closes on its own while captured live can still hit the race (3 of 50 crashes when closed from
outside). That needs a fix in Hyprland (create the frame, send `failed`) or in Quickshell;
aptus cannot see the close coming.

**Path:** live captures for ≤ `liveThumbMax` (10) windows on the monitor, created one turn after
the overview's first frame. Above that, captured once on open and after a resize, with the
selected window live (overview.md §2); the 1 s refresh of 11-roadmap is not used.

## P-10 · the `ALT + Alt_L` release bind while the switcher holds the keyboard — **pass, with a focus replay** (2026-11-13, nested, S7)

- Lenno's real `hyprland.lua` (read only) binds no `Alt+Tab`, `Super+Tab` or `Super+minus`, so the
  aptus binds act inside the nested window.
- Automated (the binds fired with `hl.dsp.global`, as virtual keyboards trigger no binds):
  `switcher-next`, wait for the strip, `Tab` typed into it with `wtype`, `switcher-commit`. The
  commit arrives, but the focus dispatched while the shell's exclusive-keyboard layer still holds
  the keyboard is refused; when the layer lets go, Hyprland refocuses the window focused before
  (socket2: `activewindow>>,` then the old window). Without a fix 1 of 100 commits focused the
  selection; `Qt.callLater` before the dispatch does not help.
- Fix (`Hypr.focusWindow`): remember the wanted window for 500 ms; the first focus change to
  another window in that time dispatches the focus once more. With it: 100 of 100.
- Phase-7 review: the replay fires only for a focus change back to the window focused at the
  dispatch (the release's refocus), so it cannot undo someone else's focus change.
- Wave-3 e2e (2026-11-16): sometimes the release leaves no window focused, because Hyprland's
  last window was closed in the overview meanwhile. Then socket2 sends only `activewindow>>,`.
  This happened in 2 of 6 such runs, after `test_s4_spotlight` in 1 of 2 combined runs. A
  closed window now leaves the MRU order, and "no window focused" also dispatches the focus
  again: at once, and when the 500 ms end with still none. It does so only while the focused
  monitor still shows the workspace it showed at the dispatch, so a user who moved on is not
  pulled back (`hypr.js replayStep`). Probe loop: 18 of 18. Before the change, the "closed then
  click" case failed 2 of 6.
- The physical release (hold Alt, Tab twice, let go) is a manual check for Lenno (PHASES.md S7).

**Path:** commit on the `Alt_L` release as designed; `Enter`, a click and `Esc` work as well. The
1.2 s pause fallback is not used.

S7 phase 7 (2026-11-16, `tests/e2e/test_s7_zbudgets.py`, 4 windows, warm opens): first frame
1–2 ms after the open, thumbnails 18–26 ms.

## P-02 · Super tap fires only on a lone press-release — **route and bind pass; the physical half is Lenno's** (2026-11-16, nested)

- Nested session: `hyprctl binds -j` lists `SUPER + Super_L` twice, once with `release` (route
  `super-tap`) and once with `longPress` (route `keys-peek`); `configerrors` is empty. The route
  opens Spotlight in the everything scope, the same route again closes it, and after a shown
  keys peek the release only ends the peek (`Shortcuts.qml`). Tested by
  `tests/e2e/test_s4_spotlight.py::test_shortcuts_open_switch_and_close`.
- Not runnable nested: a virtual keyboard (`wtype`) never fires Hyprland binds (S0 finding), so
  "50 chords and 20 `Super+drag`s produce no tap" needs the physical keyboard in an aptus
  session. Until Lenno has run it, `spotlight.superTap` stays `true` (the designed default).
- Lenno's check, in an aptus session: (1) tap Super alone 10 times: Spotlight opens each time,
  the next tap closes it. (2) 50 chords, among them `Super+Space`, `Super+1…5`, `Super+Q`,
  `Super+Shift+V`, `Super+L`, `Super+Tab`: Spotlight never opens from the release of Super.
  (3) 20 window drags with `Super` + left button: no Spotlight. (4) hold Super for a second: the
  keys peek shows and releasing only ends it. `aptus logs` shows a `shortcut super-tap` debug
  line for every tap that fired (`aptus msg shell log debug` first).

**Path:** if (2) or (3) ever opens Spotlight, the fallback of 11-roadmap applies: set
`spotlight.superTap` to `false` (`Super+Space` stays; Keys via `Super+K`).

## P-16 · paste-back with `wtype` after focus returns — **pass in kitty, foot and Ghostty; Zen and Electron are Lenno's** (2026-11-16, nested)

- Nested session, the terminal runs `stty raw -echo; cat > file`, the test copies a distinct
  text, opens the clipboard scope on it and presses `Shift+Enter`: Spotlight closes, the shell
  waits until the previous window has focus (15 ms polls, at most `pasteFocusWaitMs`), then runs
  `wtype` with `Ctrl+Shift+V` (the window's class is in `clipboard.terminalClasses`).
  kitty 20/20, foot 20/20, Ghostty 20/20; from `Shift+Enter` to the text in the file 117–132 ms
  median, 150 ms worst (it includes Spotlight's close and wl-copy). Test:
  `test_paste_back_into_the_previous_window`; with no previous window the text is only copied
  and the "Copied" event shows (`test_paste_back_without_its_window_only_copies`).
- `wtype` creates a virtual keyboard with its own keymap for each call; none of the three
  terminals lost a paste or showed a stray character from the keymap switch.
- Not run: Zen and an Electron app (both use `Ctrl+V`; a browser profile and an Electron app in a
  temporary HOME are not worth faking). Lenno's check, in an aptus session: copy a line, focus a
  text field in Zen (then in an Electron app such as VS Code or Signal), `Super+Shift+V`, pick
  the row, `Shift+Enter`; 20 times each; the text must arrive every time and nothing else.

**Path:** no fallback needed for terminals. If Zen or Electron drops pastes: raise
`pasteFocusWaitMs`, else the fallback of 11-roadmap (copy only, event "Copied — Ctrl+V to paste").

## P-13 · `Quickshell.Networking` for the Deck's Wi-Fi — **read-only half passes; connect and failure reasons are Lenno's** (2026-11-17, nested, S5)

- A throw-away Quickshell config in the nested session read the module (nothing written, no scan
  started). The singleton fills **asynchronously**: on first access `backend` is NetworkManager
  but `wifiEnabled` and `wifiHardwareEnabled` are false and `devices` is empty; 3 ms later
  `wifiEnabled` turns true, by 29 ms the devices are there (Bluetooth's adapter too): the Wi-Fi
  device `wlp82s0` (type Wifi, `connected`, state Connected, `scannerEnabled` false) and the
  unplugged wired device (state Unknown), connectivity Full, `canCheckConnectivity` true.
  **Consequence:** the backend's `ready` waits for a device; the bar starts the service at shell
  start, so the Deck never shows the empty first state; the "Wi-Fi off" event already waits for
  S3's `_started`.
- With the scanner off the device lists only the network it is connected to (one record, its
  `nmSettings` holding the saved profile): the Wi-Fi page turns the scanner on while it is open
  (deck.md §8), the main view never does.
- One record per SSID (the two APs of the same SSID that `nmcli device wifi list` shows are one
  WifiNetwork). `security` of a WPA2 network is `WifiSecurityType.Wpa2Psk`; the types'
  `toString` gives display texts ("WPA2", "Full internet connectivity"), so network.js maps the
  enum **values** through a name → value map built from the types, never `toString`.
- The enums of 0.3.2 (qmltypes): WifiSecurityType Wpa3SuiteB192, Sae, Wpa2Eap, Wpa2Psk, WpaEap,
  WpaPsk, StaticWep, DynamicWep, Leap, Owe, Open, Unknown; ConnectionState Unknown, Connecting,
  Connected, Disconnecting, Disconnected; ConnectionFailReason Unknown, NoSecrets,
  WifiClientDisconnected, WifiClientFailed, WifiAuthTimeout, WifiNetworkLost; methods
  `connect()`, `connectWithPsk(psk)`, `disconnect()`, `forget()`, signal
  `connectionFailed(reason)`; `WifiDevice.scannerEnabled` (no "scan running" property).
- nmcli covers what the module lacks, read-only checked: `nmcli -t -f
  GENERAL.TYPE,GENERAL.CONNECTION,IP4.ADDRESS device show` (blocks per device, `IP4.ADDRESS[1]`);
  `nmcli -t -f IN-USE,SSID,RATE device wifi list --rescan no` (the in-use AP marked `*`, rate
  "1170 Mbit/s"; the same SSID can appear once per AP); `nmcli -s -g
  802-11-wireless-security.psk connection show id <name>` returns the saved PSK of a
  user-visible profile without a prompt (only its length was looked at); `connection show`
  types are `802-11-wireless`, `vpn`, `wireguard`.
- Tests: everything else runs against the network double (`NetworkDouble` over
  `aptus-test-network.json`, the fake nmcli): connect known, open, secured with the right and a
  wrong password, timeout, hidden, forget, share, VPN up/down, hard block, no Wi-Fi device.
- **Lenno's manual steps** (in an aptus session; they change real Wi-Fi state, so no test does
  them): 1. Deck → Wi-Fi page; a secured network that is not saved (a phone hotspot with a known
  password works): click it, type a **wrong** password, Enter. Expected: "Connecting…", then
  "Wrong password" within ~30 s, the field kept, and `nmcli connection show` lists **no** new
  profile for it (the service forgets it). Send `aptus logs | grep service.network` if the text
  says anything else: the log names the module's reason. 2. Type the **right** password, Enter.
  Expected: "Connected", the row moves to the top, the bar's network item follows. 3. Expand the
  current network: IP and speed shown; Share shows a QR code a phone camera joins with.
  4. Forget it (confirm): it leaves the saved list.

**Path:** the module for state, the list, connect and forget; nmcli for details, rate, the
password of the QR, VPN and hidden networks (deck.md §10 already says so). Fallback (nmcli for
everything) not needed unless step 1 shows a reason other than "Wrong password".

## hyprsunset inside the nested session — **pass** (2026-11-17, nested, S5)

- `hyprsunset` v0.4.0 started inside the nested session binds `hyprland-ctm-control-v1` v2 of
  the nested Hyprland and puts its socket into the nested instance's runtime dir; `hyprctl -i
  <nested> hyprsunset temperature 4000` answers `ok` (4 ms), `identity` answers `ok`; the real
  session is never reached (every call names the nested signature).
- Started without arguments it applies **6000 K at once** ("Setting the temperature to 6000K
  (default)"): aptus-sunset must start it with `-i` (02 §7 step 6 already does).
- `hyprsunset temperature` (no value) answers the last temperature set, also after `identity`
  (it still said 4000): the service tracks what it sent itself (`_sent`) and uses the query only
  as the availability check. Without hyprsunset hyprctl answers "Couldn't connect to
  …/.hyprsunset.sock. (3)": available is "the answer is a number".

## SplitParser without a marker, and a child's stdin — **pass** (2026-11-17, nested, S5)

- `SplitParser { splitMarker: "" }` emits each chunk as it arrives: a prompt without a newline
  ("Enter PIN code: ") arrived 0 ms after it was printed, the rest 1.5 s later as its own chunk.
  The Bluetooth agent's prompts (bluetoothctl prints them without a newline) are read this way and
  assembled by bluetooth.js `parseAgent`.
- `Process { stdinEnabled: true }` with `write("yes\n")` from the chunk handler answered a
  `(yes/no)` prompt; the child read "yes".

## P-12 · the shell killed while locked — **pass 10/10** (2026-11-18, nested, S6)

- `tests/e2e/test_s6_lock.py::test_p12_shell_killed_while_locked_relocks`: the nested session is
  locked, the nested `qs` (its own pid, never by name) gets SIGKILL ten times, 11 s apart (three
  crashes within 10 s would switch the supervisor to its slow retry, 07 §10). Each time the
  supervisor restarted the shell, which found `~/.local/state/aptus/locked` and locked again at
  once (no capture, no intro: phase `locked`, `instant`). From the kill to the new lock:
  1.26–1.36 s (the supervisor's 1 s restart delay plus the start). The marker stayed throughout;
  the password then unlocked and removed it.
- Meanwhile Hyprland keeps the session locked (`misc.allow_session_lock_restore = true`; the S6
  probe showed that a lock client that goes away leaves the session locked and a second client may
  take the lock over).
- A refused lock (test hook `refuseLock`) starts the fallback hyprlock (fake), restarts it when it
  exits non-zero and counts as locked until it exits 0 (`test_refused_lock_falls_back_to_hyprlock`);
  the supervisor's crash-limit hyprlock under `APTUS_TEST` comes only from the test bin
  (`tests/unit/test_supervise.py`).

**Path:** as designed; the hyprlock fallback stays for the crash limit and a refused lock.

## P-18 · `PamContext` with the service `hyprlock` — **pass with a test stack; the real account is Lenno's** (2026-11-18, nested, S6)

- `PamContext` takes `configDirectory` + `config`; under `APTUS_TEST` only, the shell uses
  `$HOME/.aptus-test/pam/aptus-test` (`[success=done default=ignore] pam_exec.so expose_authtok`
  with a script that accepts one test password, then `pam_deny`; never `pam_unix`, never a real
  account). Outside `APTUS_TEST` it is `config: "hyprlock"` from `/etc/pam.d`.
- Correct password unlocks (50 cycles, `test_lock_unlock_50_times`); a wrong one shakes the pill
  and shows "Wrong password"; faillock's two lines ("The account is locked due to 3 failed
  logins." / "(1 minute left to unlock)") are collected per attempt and shown as "Account locked
  for 1 min" (`test_wrong_password_then_faillock`).
- `/etc/pam.d/hyprlock` → `login` → `system-auth`: `pam_faildelay 2 s`, `pam_fprintd`, `pam_unix`,
  `pam_deny`; **no `pam_faillock`**, so faillock's text cannot occur on this machine as configured
  (the relay is tested with the test stack). PAM's own prompt arrives in German ("Passwort: ") and
  is not shown; its messages are relayed as sent.

Lenno's check, in an aptus session after install (one wrong password only; never three):
1. `Super+L`; type a wrong password, Enter: after about 2 s the pill shakes and "Wrong password"
   shows; the field is empty and keeps the focus.
2. Type the right password, Enter: it unlocks (the veil fades into the desktop).
3. `aptus logs | grep 'PAM:'` shows the attempts without any password text.

**Path:** as designed (service `hyprlock`). Fallback if (2) fails: the PAM service `login`
(`Session.qml`, the production `config`).

## P-19 · Quickshell `PolkitAgent` registers in Hyprland — **the double passes; the real agent is Lenno's** (2026-11-18, nested, S6)

- Never against the real polkitd from a test: a nested session shares the real session's
  `XDG_SESSION_ID`, so an agent registered there could take Lenno's prompts. Under `APTUS_TEST`
  the shell uses a double with `PolkitAgent`'s API, fed by `$HOME/.aptus-test/polkit-request.json`
  (`tests/e2e/test_s6_polkit.py`: a wrong then a right password, Esc and a click outside cancel,
  a request while locked opens after the unlock, a request at the shell's start opens late, a
  failed registration posts its toast).
- No other agent runs in a Hyprland session here (polkit-kde-agent autostarts only in KDE);
  `hyprpolkitagent` is not installed.

Lenno's check, in an aptus session after install:
1. `aptus msg shell state | grep -o '"registered":[a-z]*'` prints `"registered":true` (and
   `aptus logs` has no "polkit: not registered").
2. `pkexec true`: the aptus prompt opens in the notch with the action id
   `org.freedesktop.policykit.exec`; a wrong password shakes it and keeps it open; the right one
   closes it and `pkexec` exits 0 (`echo $?`).
3. `pkexec true` again, then Esc: the prompt closes and `pkexec` reports that it was dismissed
   (exit 126).

**Path:** as designed. Fallback if (1) is false or (2) shows no prompt: `hyprpolkitagent`, which
needs `sudo dnf install hyprpolkitagent` and an `exec-once` that only Lenno adds.

## IdleInhibitor on a layer surface; IdleMonitor timeouts — **not honoured; set while disabled** (2026-11-17/18, nested, S6)

- Quickshell's `IdleInhibitor` on a 1 × 1 layer surface (background and overlay layer) is ignored
  by Hyprland 0.57.1: the idle timers kept firing. Keep awake therefore switches aptus's timers
  off and holds a logind `idle` inhibitor (`systemd-inhibit --what=idle`) instead (session.md §2,
  deck.md, 07 §6). The `idle_inhibit fullscreen` window rule is honoured.
- Quickshell 0.3.2's `IdleMonitor` ignores a `timeout` changed while it is `enabled`, and one
  enabled with timeout 0 and given its timeout later never fires. `Idle._apply` switches a monitor
  off, sets the timeout and switches it on again (`tests/e2e/test_s6_idle.py`).

## Session lock objects — **a destroyed lock stays locked; one lock object per process** (2026-11-17, nested, S6)

- `WlSessionLock` locks in ≈ 7 ms, `secure` ≈ 36 ms later. Destroying a locked `WlSessionLock`
  leaves the session locked (Hyprland's "lock dead" screen): fail closed. The same process can
  never lock again afterwards ("Failed to acquire session lock", `locked` flips back to false), so
  the lock object is a permanent child of `Lock`, never in a Loader, and a refusal shows as
  `locked` turning false (→ the hyprlock fallback).
- A capture of every output before the lock (`ScreencopyView`, `live: false`, `grabToImage`) takes
  ≈ 60 ms; the veil's first frame arrives ≈ 40 ms after it is created.
- `hl.dsp.dpms({ action = "off" | "on", monitor = … })`; `hl.monitor` is no dispatcher, so the
  docked lid disables eDP-1 through `hl.dispatch` inside a function, and re-enabling needs
  `disabled = false`.
