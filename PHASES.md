# PHASES.md — aptus v2 work log

The work log for aptus v2, from stage S0 on. The v1 log is in the `v1-final` tag.

- Spec: `design/` (source of truth). Plan: `design/11-roadmap.md` §2. Brief: `design/handoff-prompt.md`.
- Workflow: every stage runs the seven phases of `phasen-entwicklung` back to back (no waiting for
  "weiter"); one commit per phase (`S<n> <area>: phase <k>: …`); each phase is logged here with
  what was done, how it was checked and the result. Reviews after phases 2, 3, 4, 6, 7 are done by
  a fresh subagent that sees only the goal, the phase rules and the diff.
- Branch `v2` (from `v2-design`); `v1-final` = `337d6c7`.

## Status

| Wave | Stages | State |
|---|---|---|
| 0 | S0 probes | P-01, P-03, P-11, P-23 pass; P-14 half; the rest run with their stage |
| 1 | S1 Foundation | done: phases 1–7, wave-1 review, simplify |
| 2 | S2 Isolation ‖ S3 Bar and notch | done: phases 1–7 each, wave-2 review, security reviews, simplify; Lenno's isolation round trip pending |
| 3 | S4 Spotlight ‖ S5 Deck ‖ S6 Session ‖ S7 Windows | done: phases 1–7 each, wave-3 review, security review, simplify (call-site follow-ups open) |
| 4 | S8 Time and attention ‖ S9 Capture ‖ S10 Settings and gallery | — |
| 5 | S11 Finish, acceptance | — |

## Open items for Lenno

- Physical-key check of P-01 (virtual keyboards cannot fire binds): during the S1 hands-on round.
- P-22: no finger is enrolled; enrolling is Lenno's choice (machine-wide, Umbriel would see it).
- The S2 isolation round trip (install, Hyprland login, kill -9, power-off, P-04 measurement):
  steps in the wave-2 section below; isolation code from wave 3 (S6) merges only after it passed.
- S2 decisions: the stale restore after a power-off when Umbriel logs in before recover ran; the
  ≤ 1 s window in which Umbriel can see aptus paint when it logs in mid-session; whether to split
  recovery (P-04); doctor check 3's false alarm if hyprland.lua runs
  `dbus-update-activation-environment --all`; "only aptus-lease writes a leased slot" read as
  "only the lease package" (session and theme call it in-process).
- S3 hands-on: every hardware key shows its OSD; a real tray app's menu with a submenu; touchpad
  and TrackPoint scrolling on the volume item and the pills; listen to `shell/assets/sounds/chime.oga`.
- S4/S7 hands-on: P-02 on the laptop (a lone Super tap opens Spotlight; 50 Super+key chords and
  20 Super+drags do not; holding Super shows the hold behaviour); P-16 paste-back in Zen and an
  Electron app (20 Shift+Enter pastes each from the clipboard scope); P-10 with the physical
  keyboard (nested, three kitty windows, Alt+Tab+Tab release 20 times: the selected window gets
  the focus every time).
- Idle RSS budget (07 §12, 260 MB): the shell measures 255–257 MB before S4 and 259–267 MB after
  it (last full run 261 MB). Subset the 15 MB icon font (S1 asset) or set a budget that matches
  what the e2e check measures?
- P-09 upstream: a window that closes by itself while the overview shows it live can still end the
  shell (3 of 50, Hyprland 0.57.1 drops a late capture request without `failed`); keep live
  thumbnails or capture once on open (the P-09 fallback)?
- After the round trip: re-apply S4's `aptus-clipd` start (revert `03bdecd`); until then the
  clipboard history fills only while `aptus-clip-store watch` runs.

---

## S0 · Probes (2026-11-07)

**Setup.** `v2` branched from `v2-design` (`833275c`), `v1-final` tagged on `337d6c7`, both pushed.

**What ran.** A nested Hyprland with a temporary `HOME`, a private D-Bus (`dbus-run-session`) and
`HYPRLAND_NO_SD_VARS=1` (so the real user manager's environment is never touched), the full
`09-hyprland.md` Lua, and a 60-line probe shell. Results with details: `design/probes.md`.

| Probe | Result | Consequence |
|---|---|---|
| P-01 | pass: `aptus:*` listed; dispatch → handler median 0.8 ms | binds use `hl.dsp.global` |
| P-03 | pass; every rule effect, expression, dispatcher and option accepted | **spec fix:** `bind()` in 09 §7 unbinds a chord only once (the Super hold bind deleted the tap bind) and no longer mutates the shared `L`/`R` option tables |
| P-11 | pass: mask click-through, away catcher, None ↔ Exclusive without remap (30 toggles) | D-08 stays |
| P-23 | pass: `settings.watchFiles` from `APTUS_DEV`, positive control reloads | `aptus dev` sets `APTUS_DEV=1` |
| P-14 | first half passes: the lid block inhibitor is granted to a transient user unit without polkit | second half (lid → lock) in S6 with Lenno |
| P-22 | not runnable: no finger enrolled | runs in S6 if Lenno enrols one |

**Findings for the harness** (recorded in probes.md, used by S1): virtual keyboards never fire
Hyprland binds, so e2e tests dispatch `hl.dsp.global` over the socket; pointer input comes from a
stdlib Wayland virtual-pointer client (`tests/e2e/vpointer.py`), never `ydotool`; `qs ipc` only
sees instances on the caller's `WAYLAND_DISPLAY`.

**Checked by:** each probe's pass condition from 11-roadmap §1, measured as listed; P-03 also
checked negatively (an unknown field is reported, so silence means acceptance).

**Slip:** one `hyprctl notify` test was sent without `-i` and showed a 2-second red "x"
notification in Lenno's real session. No other effect. Rule since then: every `hyprctl` in
development carries `-i <nested signature>`; the e2e harness enforces it (07 §13).

---

## S1 · Foundation

### Phase 1 · plan (2026-11-07)

**Goal.** Everything later stages build on, so that S2–S10 only add or fill files in their own
folders: v1 removal; Python `paths`/`atomic`/`log`/`hypr`; the CLI skeleton; `aptus-session`
(scope-only) and `aptus-supervise`; `install.sh` (non-destructive, diff + approval); the complete
`hypr/` Lua (09); `theme/tokens.json` with every token of 03 and 04; `Tokens`, `Motion`, `Config`
(full schema of 10), `Paths`, `Log`, `Format`; the `SurfaceManager` with every surface id and the
transition rules of 07 §5; every `GlobalShortcut` and `IpcHandler` of 07 §7 (stubs routed to
service/surface stubs); the component library of 03 §9; `MonitorShell` with the wallpaper,
reserve and shell layers; wallpaper drawing; the frame (one shape with every drawer's bulge) and a
static bar; the test harness (pytest, qmltestrunner, qmllint with 0 warnings, nested Hyprland
with `APTUS_TEST=1`).

**Architecture decisions** (not spelled out in the spec; they make parallel stages possible):

1. **Logic in pure JS, state in QML.** Transition rules, config validation, colour maths, format
   helpers and the frame path live in `.pragma library` files under `shell/core/js/`; the
   singletons are thin wrappers. qmltestrunner tests the JS directly (Quickshell's `Singleton`
   needs `qs`).
2. **Stub files for every stage-owned root type.** `MonitorShell` and `shell.qml` instantiate
   `Bar`, `Notch`, `Deck`, `Overview`, `CaptureOverlay`, `RecFrame`, `Lock`, `SettingsWindow` from
   their stage folders; `NotchModes.qml` maps notch-mode ids to `Spotlight`, `Switcher`, `Today`,
   `SessionSheet`, `PolkitPrompt`, `Gallery`, `Jot`, `Keys`, `FocusPicker`. S1 writes each as a
   stub with the final interface; the owning stage fills it and never needs to touch
   `MonitorShell`.
3. **One frame shape.** `Frame` draws the frame band and every open drawer's bulge as one path
   (the content area's outline gets a dent per bulge), so drawers are seamless with any alpha
   (glass). Drawers publish a `BulgeSpec` (x, width, height, cove, dock: `top` | `topLeft` |
   `topRight` | `topFull`); the path maths is `core/js/bulge.js`. Fullscreen slide-out (M-31) and
   the frame half of the intro (M-01) are in `Frame`, so S3 never edits it.
4. **Notch-mode contract** (`components/NotchMode.qml`): `monitorName`, `args`, `active`
   (false while leaving), `bulgeWidth`/`bulgeHeight` (what the notch springs to),
   `takesKeyboard`, `back(): bool` (Esc ladder: true when it stepped back internally),
   `closeRequested()`. Drawers (`Deck`, `Overview`) have the same `back()` and a `bulge` spec.
5. **Esc ladder** = `SurfaceManager.back()`: close the menu; else call the top surface's
   registered back function; when it returns false, close the surface.
6. **Services as stubs with their action methods.** `services/qmldir` lists every service of
   07 §6 plus `Switcher`, `Progress` (notch §11); each stub already has the methods the shortcut
   and IPC registries call (`Audio.stepVolume`, `Media.toggle`, `Focus.toggle`, …), logging
   "not available yet" until its stage fills it. `Hypr` (monitors, focused monitor, active
   window, fullscreen per monitor, toplevel geometry for the away catcher) and `Wallpaper`
   (resolution and drawing; gallery, rotation, analysis are S10) are implemented in S1 because
   the manager and the wallpaper layer need them.
7. **Config**: `Config.get(key)` reads a `revision` counter so bindings re-evaluate on change;
   `set/reset`, validation from the schema (types, ranges, enums, cross-key rules of 10), atomic
   debounced write of non-defaults with `"v": 2`, unknown keys kept, a v1 file (no `"v"`) is never
   read and is backed up to `settings.json.v1` before the first write.
8. **Test mode**: `APTUS_TEST=1` derives every XDG path from `HOME` (inherited `XDG_*` outside
   `HOME` are ignored), runtime flags go to `$HOME/.aptus-run/`, logs to `$HOME/aptus-*.log`,
   `aptus-lease`/units/env import refuse or skip, and `hypr.py` refuses to talk to the instance in
   `APTUS_REAL_HYPRLAND_SIGNATURE` (set by the harness from the parent session).
9. **Locking never fails open**: the `Super+L` command becomes
   `aptus msg session lock || hyprlock -c <aptus conf> || hyprlock` (the aptus conf only exists
   after S2's first render); 09 §7 is updated in phase 7.

**Files** (new unless noted):

| Area | Files |
|---|---|
| v1 removal | delete `shell/ greeter/ system/ packages/ theme/ config/ hypr/ docs/ HANDOFF.md aptus-lint.* bin/*` (v1) |
| Python | `lib/aptus/{__init__,paths,atomic,log,hypr,cli,msg,session,supervise}.py`, `lib/aptus/doctor/{__init__,config,deps}.py`, `lib/aptus/install/{__init__,hyprlua}.py` |
| bin | `aptus`, `aptus-session`, `aptus-supervise` (thin launchers into `lib/aptus`) |
| hypr | `hypr/{init,env,look,motion,rules,binds}.lua` (09, complete) |
| theme | `theme/tokens.json` |
| shell core | `shell/shell.qml`, `shell/core/{qmldir,Tokens,Motion,Config,Paths,Log,Format,SurfaceManager,MonitorState,Shortcuts,Ipc,NotchModes}.qml`, `shell/core/js/{colour,rules,config,format,bulge,sun}.js` |
| components | `shell/components/{qmldir,Bulge,BulgeSpec,NotchMode,Label,Glyph,Wash,FocusRing,Button,IconButton,Tile,Switch,Slider,Segmented,Field,Keycap,Ring,Level,Row,List,Menu,MenuHost,Tooltip,Badge,EmptyState,AppIcon,Thumb,Scrim}.qml` |
| services | `shell/services/qmldir` + one file per service (stubs; `Hypr`, `Wallpaper` implemented) |
| surfaces | `frame/Frame.qml`, `wallpaper/WallpaperLayer.qml`, `bar/Bar.qml` (static skeleton), stubs: `notch/Notch.qml`, `deck/Deck.qml`, `overview/Overview.qml`, `capture/{CaptureOverlay,RecFrame}.qml`, `lock/Lock.qml`, `settings/SettingsWindow.qml`, `spotlight/Spotlight.qml`, `switcher/Switcher.qml`, `today/Today.qml`, `session/SessionSheet.qml`, `polkit/PolkitPrompt.qml`, `gallery/Gallery.qml`, `jot/Jot.qml`, `keys/Keys.qml`, `focus/FocusPicker.qml`, each folder with its `qmldir` |
| windows | `shell/windows/MonitorShell.qml` |
| config | `shell/config/settings-schema.json` |
| assets | `shell/assets/fonts/MaterialSymbolsRounded.ttf` + `LICENSE` (Apache 2.0, from google/material-design-icons) |
| install | `install.sh` (rewritten) |
| tests | `tests/run` (all), `tests/lint.sh` (qmllint), `tests/unit/test_*.py`, `tests/qml/tst_*.qml`, `tests/e2e/{nested.py,vpointer.py,hyprland.lua,test_s1.py}` |
| docs | `README.md`, `CLAUDE.md` (v2 status lines), `.gitignore` |

**Risks.** (a) The frame path rebuilt per animation frame could cost GPU time on the UHD 630:
measured in phase 7 (frame time in the nested session), fallback is a separate shape per bulge
overlapping the bar by 1 px (only visible with glass). (b) Quickshell IPC with optional arguments:
checked in phase 5; `aptus msg` pads missing arguments with `""` from `qs ipc show`. (c) `qs ipc`
exit codes when no shell runs decide whether the lock fallback fires: checked in phase 5.
(d) qmllint and `qs.*` imports: the v1 approach (a temporary `qs → shell` link passed with `-I`)
is reused. (e) `pytest` is not installed (needs root, asked); until then tests run in a scratch
venv, and the suite is plain pytest.

**Checks (end of S1).** pytest green; qmltestrunner green; qmllint 0 warnings; nested session:
the shell starts through `aptus-session start` → `aptus-supervise` → `qs`, shows wallpaper, frame
and static bar on the nested output (grim screenshot reviewed), `hyprctl globalshortcuts` lists
every name of 07 §7, `aptus msg shell state` returns JSON, `aptus msg surface open spotlight` /
`back` change the state as 07 §5 says, the reserve layer reserves 32 px, the mask lets clicks
through, `hyprctl configerrors` is empty, `install.sh` in a temporary `HOME` shows the
`hyprland.lua` diff and installs only after "y".

### Phase 2 · structures (2026-11-07)

**Done.**
- `theme/tokens.json`: palettes Ember/Linen with every role, ANSI 16 (08 §3), six accents with
  Papirus and GNOME names, washes, contrast-high and glass amounts, frame line, shadow; type
  families, scale, text-scale steps; glyph and app-icon sizes; geometry, spacing, paddings;
  component dimensions of 03 §9; motion durations, curves, springs, choreography, the M-xx
  catalogue numbers; app fonts and cursor; `surfaces` (512 surface-specific numbers from every
  surface document, extracted by a helper and checked here).
- `shell/config/settings-schema.json`: all 120 keys of 10-settings (92 + 28 expanded provider
  keys) with type, default, values/labels, range, page, section, label, description, keywords,
  `visibleIf`, notes; pages; templates; cross-key rules. Checked mechanically against the
  10-settings tables: no key missing or extra, every default equal.
- QML types: `MonitorState`, `BulgeSpec`, `NotchMode`, `Drawer`; property declarations of
  `Tokens`, `Motion`, `Config`, `Paths`, `Log`, `Format`, `SurfaceManager`; 30 service stubs
  (owner stage in each header); 28 component types; 21 surface root types; module `qmldir`s
  (`qs.core`, `qs.components`, `qs.services`, `qs.surfaces.<name>`, `qs.registry`,
  `qs.windows`).
- Python: `Paths` dataclass, `Mode`/`StartReport`, `RestartPolicy`/`CrashLog`, `Check`,
  `Removal`/`Plan`, `HyprError`/`RefusedInstance`.
- Material Symbols Rounded (variable, Apache 2.0) in `shell/assets/fonts/` with its licence.

**Changes to the plan found while writing.**
- Module order core ← components ← services ← surfaces ← registry ← windows ← shell.qml, to
  avoid import cycles: `Shortcuts`, `Ipc`, `NotchModes` moved from `qs.core` to `qs.registry`;
  core gets service data through `Binding`s in `shell.qml` (`Tokens.wallpaperHue`,
  `SurfaceManager.activeMonitor/currentWindow/locked`); `Notch` receives the mode components as
  `modeComponents` instead of importing the registry.
- Surface types that would collide with service singletons are named `SwitcherStrip`,
  `KeysSheet`, `JotSheet`.
- The lid state moved from `Power` to `Session`, so no file has two owners in the same wave.
- Spec fix: the overview's drop height is 330 px (overview.md §2, from its card layout);
  04-motion M-14 said 320 and is corrected.

### Phase 3 · signatures (2026-11-07)

**Done** (placeholder bodies throw / `raise NotImplementedError`; nothing is called yet):
- `shell/core/js/`: `colour.js` (sRGB ↔ OKLab/OKLCH, `over`, `toward`, hue distance),
  `resolve.js` (08 §3: `resolve`, `accentFor`, `groundAlpha`, the role order), `rules.js`
  (07 §5 / 05 §2–§3 as pure functions over plain state: open/close/toggle/back, post/dismiss/
  arbitrate/expire, menus, monitor add/remove/active, lock, fullscreen, settings focus; surface id
  lists and the 30 s / 4 s constants), `config.js` (defaults, validate, crossCheck, load,
  serialise, equal, visible), `format.js` (03 §4), `bulge.js` (normalise, framePath,
  bodiesPath), `sun.js` (NOAA times, modeAt, nextChange; 07:00/19:00 fallback).
- QML singletons: `SurfaceManager` (open/close/toggle/back/post/dismiss/state/isOpen/
  monitorState, menus, back handlers, settings focus, syncMonitors and internals), `Config`
  (get/set/reset/resetPage/validate/entry/reload), `Tokens` (resolveNow/apply/alpha/font),
  `Motion` (ms/curve/spring), `Log`, `Format` (wrappers), `Paths` (expand/insideHome/url/
  ensureDir).
- `qs.registry`: `Shortcuts` (the 44 names of 07 §7, pressed/released), `NotchModes` (ids,
  component()), `Ipc` (every target and function of 07 §7 as `IpcHandler`s).
- Service action methods the registries call: Hypr (dispatch, focusWindow, windowAt, monitor),
  Wallpaper (pathFor, set, next), Audio, Brightness, Media, Switcher, Session, Theme, Focus, Dnd,
  Capture, Jot, Notifications.inject. Other services get their methods from their own stage.
- Components: `NotchMode.back()`/`Drawer.back()` (default false: the contract's real default),
  `Menu.moveCurrent/triggerCurrent`, `Field.forceFocus/selectAll/clear`.
- `hypr/init.lua` (generated-value defaults), `hypr/binds.lua` (`G`, `bind`, `LOCK`,
  `overrides`, `unbound`, `L`, `R`).
- Python: `paths.resolve/get/inside`, `atomic.write_bytes/write_text/write_json/fsync_dir/
  symlink`, `log.level_from_env/setup`, `hypr.signature/socket_path/request/request_json/
  dispatch/eval_lua/notify/config_errors`, `msg.parse_show/build/call/main` + `ALIASES`,
  `cli.parser/cmd_logs/cmd_dev/main`, `session.check_environment/start/write_status/
  exec_supervisor/stop/main`, `supervise.shell_command/next_delay/crashed_out/on_crash_limit/
  run/main`, `doctor.run/render/main`, `doctor.config.check/validate`, `doctor.deps.check` with
  the package lists, `install.v1_leftovers/plan/plan_uninstall/describe/apply/main` +
  `install/__main__.py`, `install.hyprlua.statements/plan_install/plan_uninstall/diff/
  removed_lua/parse_removed` + the removal patterns and the block text.
- Test skeletons: `tests/conftest.py` (temp-HOME fixture), 13 `tests/unit/test_*.py`, 7
  `tests/qml/tst_*.qml`, `tests/e2e/nested.py` (harness API), `tests/e2e/test_s1.py`;
  `tests/e2e/vpointer.py` moved unchanged from the S0 probe (already working code).

**Reported (gaps of earlier phases, filled here because the signatures need them).**
- Phase 2 missed `windows/MonitorShell.qml` (its `qmldir` entry existed) and the
  `install.Action` record; both added with properties/fields only.
- `dnd for <duration>`: `for` is reserved in JavaScript, so the `IpcHandler` function is
  `forDuration` and `aptus msg` maps the name (`msg.ALIASES`); 07 §7 updated.
- Phase-1 decision 9 (lock never fails open) lands in `binds.lua`'s `LOCK`
  (`aptus msg session lock || hyprlock -c <conf> || hyprlock`); 09 §7 is updated with the rest
  of the Lua in phase 7.
- Checked: a property named `on` (Glyph, Tile, Wash, IconButton, Dnd) loads and lints cleanly
  in Qt 6.11.

### Review of phases 2 and 3 (2026-11-07)

Two fresh reviewers (phase-2 diff `234a4d3..af12051`, phase-3 diff `af12051..3cb08c8`). Both arrived
after phase 3 was committed, so their fixes share one commit; structure fixes follow phase-2 rules,
signature fixes phase-3 rules.

**Phase 2: accepted and fixed**
- `Bulge.top` shadowed Item's FINAL `top` (the frame would not load) → `barHeight`.
- `enabled` redeclared in 8 components (lint warnings, broke disabling of children) → removed,
  the inherited `enabled` is used.
- Name clashes with QtQuick: the `Keys` service hid the `Keys` attached type, `Row` hid the
  positioner → `Binds` service, `ListRow` component; rule in 07 §2: QtQuick.Controls only with a
  namespace.
- tokens.json held copies of settings (idle times, close timeout, history limits, clipboard size,
  focus durations, slider steps, ranges) and of the supervisor policy → removed (the schema and
  `supervise.py` own them). 124 surface numbers that duplicated `geometry`, `components`,
  `motion.durations` or `motion.catalogue` removed after a check that every pair was equal; the
  surface groups now hold only surface-specific numbers (512 → 369). `activityPriorities` and
  `matchScores` are maps.
- Same-file edits by parallel stages: `Paths.qml` now has every path of 07 §9 (with the owning
  stage); an extension point for the notch: `Activity` (live activities) and `NotchCard` (result
  cards shown as toasts with `payload.card`) base types, the `qs.registry` `Activities` table, and
  stubs in each owner's folder (`notch/MediaActivity`, `notch/ProgressActivity` S3;
  `focus/FocusActivity`, `focus/TimerActivity`, `today/MeetingActivity` S8;
  `capture/RecordingActivity`, `capture/CaptureCard`, `capture/ColourCard` S9;
  `session/StillOpenCard` S6). Service data shapes for what other stages read: Hypr workspaces/
  special/urgent + window actions (S1 implements them), Audio devices and streams, Network list/
  VPN/airplane, Bt devices, Power profiles, Focus state machine, Timers/Agenda/Progress item
  shapes, Capture recording details and last capture, Binds overrides/conflicts/perform (S8 builds
  them, S10 calls them), `Apps.iconFor` (owner S3 for the bar's icons, S4 for the rest).
- Missing shared components → `Checkbox`, `RollingDigits`, `Ellipsis`, `ErrorLine`, `PagerDots`,
  `Swatch` (03 §9 and tokens updated).
- Shared-element interfaces: `Bar.pillRects` → `Overview.pillRects` (M-14), `Notch.clockRect` /
  `NotchMode.clockRect` + `takesClock` (M-20), `CaptureOverlay.selection` + toast
  `payload.flyFrom` (M-23); NotchMode flags `scrim`, `catchesOutside`, `sizeSpring`.
- Spec updated: 07 §2 (layout, registry, module order, SettingsWindow/SwitcherStrip/KeysSheet/
  JotSheet), 07 §5 (capture state `{ mode, args }`; cards and the peek are not interactive), 07 §6
  (lid in Session, Binds, Switcher, Progress).
- Spec contradictions decided: bar padding 8 from the frame edge = 14 from the screen edge
  (bar.md wins, 03 §7 fixed); toast app icon 24 (notch.md wins, 03 §5 fixed); the capture overlay
  lives in `aptus-shell` (one layer, so M-23's flight into the notch is possible; capture.md §3
  fixed); `ambient` token name of 04 used (`Motion.ambientTheme/ambientWallpaper`); button
  padding 12 and badge pill height 16 written into 03 §9.
- Schema: `nightLight.temperature` has no `visibleIf` (the Deck turns night light on by hand);
  `deck.tiles` unique; `dnd.schedule.days` 1–7, unique; `insideHome` also for `list<path>`;
  `wallpaper.dir` `mustExist`; new `bar.tray.order` (settings.md's "drag order"); `deck.*` moved
  to the Bar and frame section in 10 and settings.md §3. Re-checked: schema keys = 10's keys.
- `paths.py`: `hypr_runtime` (the real Hyprland socket dir, also in tests), lease files, theme
  `current`, generated/binds Lua, agenda, clipboard db, runtime flags, caches.
- Smaller: `Tokens.accents`/`neutrals` (neutrals = ink.sec, ink.meta, settings.md §5),
  `Tokens.wallpaperChroma`, `Config.v1File/pending/_backupV1`, Menu rows `keys`/`confirm`,
  `Check.warn`.

**Phase 2: rejected**
- Rename the `on` properties: they load and lint cleanly in Qt 6.11 (checked) and read naturally.
- `type.textScale.barHeight` duplicates the schema's derived `bar.height`: the geometry is a
  design token; the schema entry only documents the derived value. `test_tokens` checks that both
  are equal instead.
- Literal defaults in `Tokens.qml`/`Motion.qml` are a phase-7 matter: every property is bound to
  `raw` there, and a failed tokens.json load is logged as an error.

**Phase 3: accepted and fixed**
- Blocker: the root-level autouse fixture would have removed the real signature before the e2e
  harness read it, and `hypr.signature` refused only on equality → fixture moved to
  `tests/unit/conftest.py`, `tests/e2e/conftest.py` reads the real signature first and provides a
  session `nested` fixture, `hypr.check_allowed` fails closed when the real signature is unknown and
  runs on every request.
- Locking could fail open: `qs ipc call` exits 0 for most errors (probe below) → `msg.classify`,
  exit codes, a 2 s timeout; `session lock` answers `error: …` while the shell cannot lock;
  09 §7 and 07 §10 updated in this commit.
- `START_RE` missed Lenno's three-line autostart → statement-level patterns with `re.S`, comments
  are never statements (a commented-out autostart stays).
- `aptus logs` as specified matched nothing (journalctl ANDs `-t` with `-u`; checked) → two
  queries merged by time; 07 §11 updated.
- The `aptus-session` tag never reached the journal → `log.JournalHandler` (native socket) when not
  under a unit; never in tests.
- `paths.get()` cached across test HOMEs → not cached under `APTUS_TEST`.
- Missing: `settingsFocused` state (+ `setSettingsFocused`, renamed to avoid the clash),
  `post(…, key)` replacing in place and `update()`, `arbitrate(m, now, opts)` returning
  `{ kind, entry }` with the fullscreen and pinned-card tiers, Deck page stack owned by the manager,
  `config.js` `MIGRATIONS`/`migrate`, limits passed in instead of constants in `rules.js`.
- Optional QML parameters: an omitted typed `string` arrives as `"undefined"` (probe) → optional
  parameters of the manager API (and `Wallpaper.set`, `Focus.start`) are `var`.
- Nits: TYPE_CHECKING imports in doctor; deps lists fixed (+ systemd-cat, journalctl, grim,
  Papirus); `--yes-to-base` dropped; `Ipc settings.open(pageOrKey)`; rules.js field names equal
  SurfaceManager's; `menu` removed from the surface ids; `NotchModes.ids` = `rules.NOTCH_MODES`;
  `toggle` returns bool; `test_binds_lua.py`; `aptus dev on|off` is a flag the supervisor reads
  (`supervise.shell_env`); more `tst_rules`/`tst_config` cases.
- Reported: `install/__main__.py`, the conftest `sys.path` lines and `back(): bool { return false }`
  are tiny wiring/behaviour in phase 3 (accepted as the contract defaults); the registry files
  first appeared in phase 3 (phase 2 had only their qmldir entries).

**Probe (phase-5 risks b and c, run early in a scratch shell with a private bus and runtime dir):**
`qs ipc call` with too few arguments, an unknown function, a bad int or a throwing handler prints a
message (or nothing) and exits **0**; with no instance it exits **255**; `qs ipc show` lists
`function name(arg: type): type` per target. `aptus msg` therefore pads arguments from `show`,
classifies the output, and treats an empty answer as an error.

### Phase 4 · TODO markers (2026-11-07)

**Done** (comments only, 110 `TODO(phase)` markers outside PHASES.md; no code):
- Wiring places that exist only as comment files so far: `shell/shell.qml` (watchFiles, Bindings
  into core, monitor sync, MonitorShell per screen with the registry tables, Shortcuts/Ipc/Lock/
  SettingsWindow, start order with the locked marker and the intro flag), `hypr/{env,look,motion,
  rules}.lua` (09 §3–§6 verbatim), `bin/{aptus,aptus-session,aptus-supervise}` (launchers),
  `install.sh`, `tests/run`, `tests/lint.sh`, `tests/e2e/hyprland.lua`, `.qmllint.ini`.
- In the S1 stubs: `MonitorShell` (the three layers, mask/away catcher/keyboard, the surface stack
  with the registry tables, RecFrame), core singletons (tokens/schema/settings FileViews, palette
  resolution and M-30 Behaviors, accents/chroma, migrations and pending keys, debounce, rules.js
  plumbing, limits from tokens, optional-argument normalisation), registries (Variants of
  GlobalShortcuts and the routing table, NotchModes and Activities component tables, Ipc answers
  and the lock fallback), `Hypr` and `Wallpaper` (implemented in S1), the "not available yet"
  bodies of every other service's action methods, every component of 03 §9, `Frame`, `Bar`,
  `WallpaperLayer`, `hypr/init.lua` and `hypr/binds.lua`.
- Docs: `README.md` (v2 rewrite) and `CLAUDE.md` (status lines).

**Missing from phases 2–3 (reported, corrected after the review):** phase 4 created 15
comment-only files that phases 2–3 should have laid down as placeholders: `shell/shell.qml` (the
root type), `bin/{aptus,aptus-session,aptus-supervise}`, `hypr/{env,look,motion,rules}.lua`,
`install.sh`, `tests/run`, `tests/lint.sh`, `tests/e2e/hyprland.lua`, `.qmllint.ini`.
Marker convention: in new Python, JS and test files the placeholder body with its docstring is the
marker (each `raise NotImplementedError` / `notImplemented(…)` / `fail("not implemented")` is a place
to fill); `TODO(phase)` marks wiring that has no placeholder body.

### Review of phase 4 (fresh reviewer, diff `d09b302..c64013b`)

**Fixed (markers and docs only):**
- `Frame`: `barHeight` (not the renamed `top`) and `innerRadius`; M-31 runs on catalogue
  `fullscreen.out/in` (180/240), not the surface timings.
- M-31 fully marked: `Frame.hidden ← monitor.fullscreen`, the 400 ms hot-edge push sets `revealed`,
  the mask while revealed, the Bar follows the frame's hide.
- `shell.qml`: start-order steps 2 (layers start hidden) and 3 (eager Hypr, Notifications, Idle,
  Session, Wallpaper).
- `Tokens`: textScale → barHeight/type, `frame.edge` → frameEdge.
- `Wallpaper`: the resolution chain of wallpaper.md §3 (`monitors` → `byMode` → `all` → newest
  image → ground), filling `images`; `WallpaperLayer`: tile, focus, sourceSize × scale, async.
- `MonitorShell`: `screen: modelData`, transparent layers, introProgress/notchWidth/fill/focus
  wiring, away catcher calls `close(monitor.top, name)`; long TODOs split to two lines (also `Hypr`,
  `Ipc`, `install.sh`).
- `Shortcuts`: overview-open/-close open/close; super-tap and keys-peek honour their settings.
- `Format`: QML `import "js/format.js" as F`. `binds.lua`: TODOs at `G`, `overrides`, `bind`.
- `install.sh`: `python3 -s` with PYTHONPATH (`-I` ignores it); APTUS_TEST refuses when HOME is
  the passwd home; mode 755 noted on every launcher and script.
- `supervise.py`: qs output → `systemd-cat -t aptus-shell`, under APTUS_TEST `$HOME/aptus-shell.log`;
  single-instance flock.
- e2e start path: `nested.py` fills the temp HOME (bin links, config copy with the `aptus` link in
  `<tmp>/cfg`); the `hyprland.start` hook starts the shell, `start_shell` only waits.
- `install`: `~/.config/hypr` is a stow link into `~/dotfiles`, so the `aptus` link would be an
  untracked file there; the plan shows the resolved path and asks for it as its own group.
- `test_install.py`: an install.sh wrapper test marked. `.gitignore` cleanup marked.
- Spec: 07 §3 names the intro flag `intro.<signature>` as the code does; a stray blank line in 09 §7
  removed.

**Gaps for phases 2–3 (filled after the phase-5 probe, with the probe's gaps):**
- Fullscreen never reaches core: `SurfaceManager` needs a `fullscreenMonitors` input (bound from
  `Hypr.fullscreenMonitors` in shell.qml, applied through `rules.setFullscreen`).
- `Session.canLock` (false in the stub) so Ipc's `session.lock` answers without S6 editing Ipc.
- `Bar.hide` (the frame's slide-out amount) for M-31.

### Phase 5 · probe (2026-11-07, thrown away)

**Done.** The whole of S1 implemented inside the placeholders and TODOs on a throw-away branch
(`s1-probe` in a worktree under the session scratchpad; kept outside the repo as the reference
patch for phase 7). Core, rules, config, tokens, services Hypr/Wallpaper, registry, frame, bar,
wallpaper layer, MonitorShell, shell.qml, the Lua of 09, Python tools, the test harness; the
component library by a helper agent.

**Checked.** qmltestrunner: 106 tests pass (config 23, rules 35, bulge/colour/format/resolve/sun).
pytest: unit tests pass (two binds tests skipped, see below). qmllint over all 109 QML files:
0 warnings. Nested Hyprland (`APTUS_TEST=1`, temp HOME): the start chain hyprland.start →
aptus-session → aptus-supervise → qs works; `pytest tests/e2e` 9/9 (shell starts, every
GlobalShortcut listed, `aptus msg shell state`, surface open/back, reserve zone 32 px, mask
click-through with kitty, configerrors empty, no deprecated config, screenshot); grim screenshots
show wallpaper, frame edge, bar reserve and the inner coves; a new image in the wallpaper folder
appears within ~2.5 s; the scratch terminal floats below the bar.

**Problems found and their fixes (they shape phase 7):**
- `Behavior` inside a lazily created singleton crashes qs 0.3.2 (SIGSEGV in
  `QQmlData::deferData`). Tokens crossfades with one `NumberAnimation` on `_t` instead; spec 04 §6.
- Quickshell.Hyprland: two `refresh*()` in the same JS turn leave every list empty, and
  `refreshMonitors()` clears `focusedMonitor` until the next `refreshWorkspaces()`; the shell saw
  no monitor at all. Hypr queues refreshes (`_pending`, `_refresh`), one per 15 ms tick, monitors
  always followed by workspaces; `focused` comes from `Hyprland.focusedMonitor`. Spec 07 §6.
- A lazy singleton starts with its bindings already evaluated, so `on<Prop>Changed` never fires
  for the first value, and a handler can run before a binding on the same property updates.
  Wallpaper lists the folder with `FolderListModel` (the spec's source) instead of `find`. Spec 07 §6.
- Hyprland 0.57.1 deprecates the workspace rule `on_created_empty` (a notification on every
  start). The scratch terminal starts from a `workspace.created` handler; verified that the
  handler gets the workspace and that a reload drops old handlers. Spec 09 §5, probes.md.
- V4's `JSON.parse` gives no error position; config.js scans for it itself (settings.md §4).
- qmllint: GlobalShortcut needs scoped suppressions (its qmltypes lack the Quickshell
  dependency); `.qmllint.ini` needs a `[Warnings]` section; Process.onExited's
  `QProcess::ExitStatus` does not resolve, so `onRunningChanged`; inline components cannot see the
  outer file's ids (WallpaperLayer uses two explicit Images).
- A Python test wrote through the `~/.local/bin/aptus` link of a temp HOME into `<repo>/bin/aptus`
  (restored); `install.apply` must refuse to write through links.

**Gaps, by phase (filled in the same commit as this entry, each under its phase's rules):**
- Phase 2 (structures): `config.load` result `migrated`; passive entries `shown`/`waited`;
  `SurfaceManager.fullscreenMonitors` (list; `Hypr.fullscreenMonitors` becomes a list too),
  `_lastActive`, `_fields`, `_hasPassive`; `Bar.hide`; `Frame.edgeNow`/`barNow`; `Config._v1Text`;
  Tokens `_r`, `_autoMode`, `_themeMs`, `_from`, `_to`, `_t`, colour roles readonly (bound to
  `_blend`); Motion `_m`, `_systemReduced`; Hypr `_windowEvents`, `_pending`; Wallpaper `_dir`;
  Shortcuts `_routes`; WallpaperLayer `_aFront`, `_scale`, `_native`, `_hAlign`, `_vAlign`;
  `Bulge.lineColour`/`lineWidth` (the frame line is the same path stroked); `Session.canLock`; `available` on Focus, Dnd, Capture, Jot (Ipc answers an error while false);
  `CrashLog.streak`/`started`; MonitorState `id: root` + rules.js import; shell.qml's ShellRoot
  with `introProgress`, `_startChecked`, `_ready` (it was comment-only). Components: a
  `ComponentShared` singleton (glyph font loaded once from the repo, tooltip regrace clock, ink and
  state-layer lookups; qmldir line); `MonitorState.menu` gains `anchorX/anchorY` and
  `onTriggered(row)` (nothing carried the chosen row back; 07 §5); `Field.text` an alias of the
  input; `Slider.glyphClicked()`; `disabledReason` on Button and IconButton (`enabled: false` kills
  the hover the tooltip needs); Glyph becomes an Item with two Texts (glyph-swap crossfade, 04 §3
  rule 6, also P-17's fallback); private state of every component (Menu, MenuHost, Tooltip, Tile,
  Slider, Segmented, RollingDigits, …); tokens `surfaces.notch.cardWidth/resultCardHeight/cardHeights`
  (notch.md §5's numbers had no token).
- Phase 3 (signatures): config.js helpers (`isObj`, `clone`, `expand`, `insideHome`,
  `insideHomeTypes`, `fail`, `okv`, `checkInt`, `inValues`, `checkShapeField`, `locateError`,
  `errorPosition`, `sortedStringify`, public `deriveAll`, `TIME_RE`); `resolve.accentFor(…,
  paletteName)`; rules.js helpers (`isCard` … `findEntry`), `tick`, a trailing `now` on
  openMenu/closeMenu/addMonitor/removeMonitor/setActive/setLocked/setFullscreen/
  setSettingsFocused, `expire(m, now, limits)`, arbitrate `opts.limits` (no `recording`);
  `sun.eventMinutes`/`at`/`RAD`; `format.pad2`; `colour.round8`, public `colour.mix` (OKLab; `over`/`toward` build on it, Tokens' crossfade
  blends linearly);
  `bulge.num`; QML helpers `Config._store`, `Paths._xdg`, `SurfaceManager._syncActive`, Tokens
  `_colours`/`_shown`/`_mix`/`_blend`/`_updateAuto`, Hypr `_client`/`_target`/`_refresh`,
  Wallpaper `_list`, Shortcuts `_activeNotch`/`_spotlightScope`, WallpaperLayer
  `_modeFor`/`_load`/`_ready`; new tests `test_derived_follows_text_scale`,
  `test_previous_window_recorded`, `test_logs_without_journalctl`, `test_dev_flag_shell_down`,
  `test_crash_limit_without_marker_only_notifies`, `test_command_and_env`,
  `test_no_deprecated_config`, `tst_components` (14 tests); `List.navigate(key, modifiers)`
  (Spotlight's field keeps the focus and forwards keys); `Motion.catalogueMs(path, out)` (reduced
  motion for catalogue durations); the component helpers. Conventions in the docs: "critical" = priority ≥ 2; menus count as
  interactive but toasts queue only behind interactive notch modes, Overview and Capture (07 §5,
  notch.md §9 now say so). The probe suppressed OSD under the Deck; 05 §2 lets them coexist, so
  phase 7 follows the spec.
- Phase 4 (TODOs): Tokens crossfade and mode `auto`; Hypr refresh queue and `focused`; Wallpaper
  FolderListModel; Config backup `printErrors: false`, `set` refuses cross-rule breaks via
  `_store`; SurfaceManager never writes `activeMonitor`/`locked`, fullscreen input and the
  500 ms tick; Ipc `canLock`/`available` answers and the restart Process; Shortcuts lint
  suppressions; shell.qml fullscreen binding; tests/run `QML_XHR_ALLOW_FILE_READ=1`;
  `install.apply` never writes through links; supervise delay index = streak (the 2 s step is
  reachable when crashes are spread out, e.g. 0, 6, 12 s: no spec change); nested.py removes a
  left-over runtime dir; binds tests run under `/usr/bin/luajit` with a stub `hl`. Components:
  NotchMode and Drawer own the content choreography (04 §3 rule 1); the hosts register back
  handlers (Notch for modes, MonitorShell for Deck and Overview); the mask covers the monitor
  while a menu is open; size defaults from tokens instead of literals (Glyph, AppIcon, Ring, Thumb,
  Activity/NotchCard card heights); Button press scale from tokens (the TODO said 0.97, 03 says
  0.98); Keycap `raised` (the TODO said sunken); `tests/qml/mock` for tst_components
  (qmltestrunner cannot load the real Quickshell plugin).
- Spec, settled where it was silent (03 §9 "Behaviour settled while building the library"):
  controlled inputs, disabled-with-reason, filled-control washes, tile layout, menu and tooltip
  behaviour, List key forwarding; Deck tile labels are the diagram's short forms (52 px beside the
  chevron, deck.md §3).
- Missed by the probe itself: Theme's S1 part (setMode/toggleMode/setAccent/setGlass write
  Config; Super+T needs it) stayed a stub; phase 7 fills it.

- Housekeeping: four `__pycache__/*.pyc` files were committed by mistake in phases 2–4; phase 7
  removes them from the index together with the `.gitignore` TODO.

**Rejected (with reason):** a public `aptus.schema` module and a stable `Check.id` for doctor
(the schema test can import `doctor.config.validate`; check names `config: <key>` are stable).


### Review of the phase-5 gap fill (fresh reviewer, diff `c14c1f7..1b546fa`)

No rule violations (every body a placeholder, defaults literal, the Field alias with a bare
`TextInput` accepted as the structure an alias needs); every listed gap present; lint shows no
syntax errors; tokens.json valid. **Fixed:**
- OSD under the Deck: the probe suppressed it, 05 §2 lets the Deck coexist with OSD, so the
  rules doc follows the spec (phase 7 changes the probe's arbitration accordingly).
- Toasts also queue behind Overview and Capture: written into 07 §5 and notch.md §9 (the spec
  named only interactive notch modes).
- 07 §5 passive entry gains `key`, `shown`, `waited`; Tokens comments name `_themeMs`, not Motion;
  one blend for the crossfade (linear, Tokens._mix). (The review fix also dropped `colour.mix`
  as unused; phase 7 found `over`/`toward` use it and restored it.)
- ComponentShared gets `_glyphFont` (a QtObject has no default property for a FontLoader child).
- `cardHeightMin` → `resultCardHeight` (Progress cards are 80, so "min" was wrong).
- Ring/Thumb TODOs name `thickness`/`radius`; `fullscreenMonitors` moved to SurfaceManager's public
  inputs; `Config._store` documented (how reset() goes through it); `Session.canLock` readonly
  with the public properties; Bulge's reference fixed and its new properties logged; Hypr
  `_windowEvents` comment; 0.57.1 in 09; shell.qml keeps only the imports its structure uses;
  TODOs no longer glued to `id: root`; blank lines in test_binds_lua.py.

### Phase 6 · invariants (2026-11-07)

**Done** (assertions only; placeholders keep their bodies after the checks, no TODO removed):
- `rules.js`: `checkState(monitors, global)` and `checkRequest(req)` (thrown as "rules invariant:
  …"): monitor key = name; a legal notch state; the Deck stack starts with `main`; Overview alone
  (no Deck, notch at rest); never the Deck with an interactive notch mode; capture on all monitors
  or none and never under a menu; no menu or capture while locked; polkit on at most one monitor
  and exactly the one `polkitMonitor` names; queued requests only while polkit is open; settings
  focused ⇒ open; passive kinds legal, ids unique and ≤ `passiveSerial`, keys unique. Every
  public operation checks its input; a TODO makes `finish()` check every result.
- `config.js`: `checkSchema` before every schema use, `checkSerialise` (no `"v"`, no key both an
  override and unknown), `load` takes a string.
- `resolve.js`: `checkInputs` (mode already resolved from `auto`, a known accent or `wallpaper`,
  a known contrast).
- `install`: `check_action` before `apply` does anything: no action outside HOME, inside the repo
  (also through a link), or in Umbriel's/Noctalia's files; moves only into the v1 backup or the
  install state; links only into the repo; only `hyprland.lua` is edited.
- `supervise`: `RestartPolicy` refuses a policy that could spin or never give up; `next_delay`
  refuses a negative streak or a crash before the run started.
- Tests: `test_invariants_reject_broken_state` (runs now, passes), `test_policy_rejects_nonsense`
  and `test_check_action_refuses` (their fixture needs `paths.get`, so they run in phase 7; the same
  checks ran by hand: the policy refuses 5/5 bad ones).

**Checked against the probe** (scratch copies of the probe's libraries with the checks added):
rules with `checkState` after every operation: 34/35 tests pass; the failure is a real bug the
invariant found: when the last monitor that holds polkit goes away, the requests queued behind
polkit stay forever (nothing to replay them onto). Phase 7 drops the queue then
(`test_last_polkit_monitor_removed_drops_queue`). config 23/23 and resolve 12/12 with the
preconditions (one candidate invariant, "the current accent is known", was dropped: the probe
falls back on purpose, the value can come from a resolution written outside). `check_action`
accepts all 14 actions of the probe's install plan with v1 leftovers and the 5 of its uninstall
plan, and refuses a write through a link into the repo and a move out of `~/.config/umbriel`.

**Not asserted, on purpose:** Tokens.apply's input (current/shell.json comes from outside, so it is
validated and ignored when malformed, not asserted); `activeMonitor ∈ monitors` (Hyprland can
report the focus before the monitor list).

### Review of phase 6 (fresh reviewer, diff `d881f03..86ce7e5`; fixed in phase 7)

| Finding | Resolution |
|---|---|
| "Overview ⇒ notch at rest" has no spec rule behind it (polkit is "above everything") | Kept: "Overview alone" (05 §2) and the code close Overview when an interactive mode opens; the rule is now a row of 07 §5. Cards and the Keys peek are refused under Overview. |
| "locked ⇒ no menu or capture" has no spec rule | Kept and specified (07 §5 row "lock"): lock closes menus and Capture at once, everything else stays under the lock. |
| Capture "all monitors or none" breaks on a hot-plugged monitor | Real bug (`addMonitor` would have thrown). A monitor added during the selection cancels it (07 §5, capture.md §7); a removed one drops out. Test added. |
| Missing: capture beside Spotlight/notch modes, polkit in the queue, queue entries unchecked | Added. Capture now closes menus, interactive notch modes, Deck and Overview first unless `includeShell` (capture.md §7, made explicit); never beside polkit; the queue holds no polkit request and every entry passes `checkRequest`. |
| `~/.config/noctalia`, autostart, fonts, user units not protected | Added to `check_action` (leased slots: `TODO(S2)`, the slot table is S2's). |
| A link onto a real file, a move onto an existing target | Already refused by `apply()` at run time; `check_action` is the plan check, where the file in the way still exists (plan() moves it first), so it cannot refuse there. Documented. |
| `edit-hyprland`'s removed-lines file not bound to the install state | Added. |
| `..` gets around the HOME check; relative link targets resolve against the cwd | Fixed: paths must be absolute and normalised. |
| An edit writes through a hyprland.lua link | Fixed: edits resolve the full path (a link into the repo is refused). |
| Queue drop on polkit-monitor removal not in the spec | Added to 07 §5: the prompt moves to the active monitor, the queue stays; with no monitor left the request is cancelled and the queue dropped. |
| Non-string notch → TypeError, not an invariant | Fixed (`legalNotch` uses `isCard`, which checks the type). |
| A bad state wedges SurfaceManager | Rejected: `finish()` checks every result before SurfaceManager applies it, so a broken state is never stored; a throwing operation leaves the old state. |
| supervise comment says "never give up" | Fixed. |
| Only one valid baseline in the tests; reasons not pinned | 7 allowed states and 15 more forbidden ones in `tst_rules`; `test_check_action_refuses` pins each reason (18 cases, plus the `..`, prefix-sibling, relative and link cases). |

### Phase 7 · implementation (2026-11-07/08)

**How:** the phase-5 probe (branch `s1-probe`, kept as a reference, never merged) was squash-merged
onto phase 6, every conflict taken from the probe; then everything phase 5 and 6 decided that the
probe lacked was applied on top:
- JS libraries: probe bodies under phase 6's checks (`finish()` now runs `checkState` on every
  result); the decisions of the phase-6 review above; `colour.mix` kept (used by `over`/`toward`).
- Python: `check_action` runs over the whole plan before `apply()` does anything; the supervisor's
  delay follows the crash streak (crashes at 0, 6, 12 s wait 0.5, 1, 2 s; a run of ≥ 10 s starts a
  new streak), the slow retry still counts crashes in the window; `crashes.started` set per start.
- QML: `Hypr.fullscreenMonitors` is a list (bound directly, and also applied to a monitor that
  appears later); `Session.canLock` readonly; `available` flags on Focus, Dnd, Capture, Jot with Ipc
  answering "error: <x> is not available yet"; Theme's setters write Config (S1 part, logs a
  refusal); Glyph is an Item with two Texts and the swap crossfade (0.8 → 1, plain crossfade with
  reduced motion); `disabledReason` on Button and IconButton (faint, no wash, no click, tooltip says
  why); `Motion.catalogueMs(path, out)` used by Menu, MenuHost, Scrim, Ellipsis, Frame, MonitorShell;
  card heights from `surfaces.notch.cardHeights`/`resultCardHeight`; MonitorShell registers the
  Deck's and Overview's `back()`; Notch's back registration is `TODO(S3)`, Tokens' `shell.json`
  watch `TODO(S2)`.
- **New type phase 5 did not find:** `components/Choreographed.qml`, the base of NotchMode and
  Drawer for the content choreography of 04 §3 rule 1 (content from 60 ms over `fade`, rising
  8 px; on exit out first over 100 ms; a plain crossfade with reduced motion). One base instead of
  the same states/transitions in both.
- Tests and tooling: `tests/lint.sh` (qmllint over shell/ incl. the JS libraries, `--max-warnings
  0`; checked that a warning fails it); `tests/qml/mkmock.py` builds the import dir qmltestrunner
  needs (own minimal Quickshell doubles, qs.core doubles, the real components, Tokens/Motion without
  their Quickshell parts) and `tests/run` uses it; `tst_components` ported from the probe's smoke
  tests (14 functions plus Glyph swap, `disabledReason`, choreography); `test_binds_lua` runs
  `hypr/binds.lua` under luajit with a stub `hl` (every route bound, lock through exec with its
  fallback, hardware keys `locked`, each chord unbound once before its first bind, overrides
  apply); `nested.py stop` removes a killed nested session's runtime dir (never the real one).
- Repo: `README.md` rewritten for v2 (11 §4.5); `CLAUDE.md` status lines; `.gitignore`
  (`__pycache__/`, `.pytest_cache/`, v1's lint file dropped); tracked `.pyc` files removed; main's
  doc comments restored where the probe had dropped or weakened them.
- Spec, same commit: 07 §5 four rows (interactive mode vs Overview, lock, polkit monitor removed,
  monitor added during Capture); capture.md §7 (what closes before the freeze, `includeShell`,
  polkit, hot-plug).

**Checked:**
- `tests/run`: pytest 88 passed; qmltestrunner 131 passed (rules 41, components 19, the rest
  unchanged); lint 117 files, 0 warnings.
- `pytest tests/e2e` in a nested Hyprland: 9/9 (start, global shortcuts listed, state JSON, open +
  back, reserve zone, mask click-through, `configerrors` empty, no deprecated options, screenshot).
- By hand in a nested session: `shell state` lists the services; `theme mode light` switches the
  frame to Linen through Config (screenshot), back to dark; `focus stop` and `capture region`
  answer "error: … is not available yet"; `surface open deck` + `surface back` closes the Deck
  through the registered back step; no warnings in the shell log except the portal app-ID notice
  of the nested session.
- No `TODO(phase)` left; remaining TODOs name their stage.

**Open:** Deck, Overview, notch modes are their stages' stubs, so the choreography is covered by
tests, not seen on screen yet. The physical-key check of P-01 stays for Lenno's hands-on round.

### Review of phase 7 (fresh reviewer, diff `86ce7e5..18f9c29`; fixed in "phase 7: review fixes")

| Finding | Resolution |
|---|---|
| Locking throws: `onLockedChanged` snapshots `locked: true` before rules.js has seen the lock, so `checkState` refuses the closing menu/Capture | Fixed: SurfaceManager keeps `_lastLocked` (the lock state as rules.js last saw it) for the snapshot. `tst_surfacemanager` (new, 7 tests) fails without it. |
| A submenu fills the whole monitor (Loader with `anchors.fill` resizes it) and gets the parent's space wrong | Fixed: the submenu Loader is placed at 0,0 without anchors; `_space`/`_spaceV` are writable and passed through `setSource`. Test fails with the old code. |
| `install.sh` can stop halfway: a link fails on a file whose move was declined, a move onto an existing target fails after earlier steps ran | Fixed: `apply()` checks the whole plan first (every blocked link has an approved move, no move target exists), then runs in the order mkdir → move → link → edit (`ORDER`). `main()` leaves out a link whose blocking file stays, and skips the hyprland group when `~/.config/hypr/aptus` is not linked (`_aptus_linked`). Tests added. |
| A second polkit request opens on the focused monitor beside the first; a polkit monitor removed while locked keeps a queue nobody replays | Fixed in rules.js: a new request replaces the shown one where it is; with no monitor to move to (or locked) the request is cancelled and the queue dropped (as 07 §5 says). Tests added. |
| No Esc in the shell's own windows; shortcuts of unbuilt surfaces grab the keyboard with nothing on screen; Super+M does nothing | Fixed: MonitorShell's content item takes focus and routes Esc to `SurfaceManager.back()` (e2e `test_escape_closes_mode` types Escape into the nested session; fails without the handler). `Shortcuts.notBuilt` (one line per stage, each stage removes its own) makes those shortcuts log "not available yet"; IPC still opens them for tests. `Session.logout()` falls back to `hl.dsp.exit()`. |
| `restore` can run twice and put the removed lines back twice | Fixed: after a restore `removed.lua` is renamed `removed.lua.restored-<stamp>`. Test added. |
| The supervisor leaves the slow retry after one more crash outside the window and shows the crash notice again | Fixed: `CrashLog.slow_from` keeps the slow retry until a run of ≥ 10 s; the notice fires once per slow streak. Tests added. |
| `Config.reset()`/`resetPage()` skip the cross-key rules (a reset can leave `focus.default` outside the durations, dimAfter > lockAfter) | Fixed: both go through `_resetKeys`, which cross-checks the whole result and refuses like `set()`; they return "" or the message. `tst_configsingleton` (new) covers it and fails without the check. |
| No QML test covers SurfaceManager.qml, Config.qml or Tokens.qml | Added: the mock import dir now generates the real SurfaceManager and Config (a `Quickshell.Io` double: FileView reads through XHR, writes stay in memory; FileViewError) and the real Tokens; `tst_surfacemanager`, `tst_configsingleton`, `tst_tokens`. |
| e2e `configerrors` passes when hyprctl gives no JSON | Fixed: `None` fails. |
| IPC answers "ok" for things that did nothing (`notch toast` without Notifications, reboot/poweroff without logind, a refused theme value) | Fixed: `Notifications.available`, `Session.canPower`; Theme's setters return the refusal and Ipc answers "error: …". |
| `aptus doctor config` words problems differently from the shell and rejects `60.0` for whole numbers | Fixed: the shell's wording without the label; integral floats are whole numbers (JSON has one number type). `tests/fixtures/validate-cases.json` (33 cases) is checked against both `doctor/config.py` (pytest) and `config.js` (`tst_config`). |
| Tokens restarts the 400 ms crossfade on every appearance setting, even when the palette does not change | Fixed: an unchanged resolution starts no crossfade (`tst_tokens` fails without the guard). |
| `now` defaults handled per call site; `pinnedCardTimeout` missing from the limits | `nowOr` moved into `finish()` and `post()` (test added). `pinnedCardTimeout` is S3's (pinned cards are), marked `TODO(S3)`. |
| `WallpaperLayer` sets `sourceSize: undefined` | Rejected: `sourceSize` is resettable, `undefined` resets it; no warning in the shell log. |
| New APIs not reported | Reported here: `Ipc.notYet`; `SurfaceManager._syncFullscreen`, `_lastLocked`; `Shortcuts.notBuilt`, `_built`; `Session.canPower`, the logout fallback; `Notifications.available`; Theme setters → string; `Config.reset`/`resetPage` → string, `_resetKeys`; Menu `_space`/`_spaceV` writable; install `ORDER`, `_aptus_linked`; `CrashLog.slow_from`; `Nested.key`, `nested.py` as a script (`python3 tests/e2e/nested.py`: a nested session with the shell until Ctrl+C). |

**Checked:** `tests/run`: pytest 93 passed, qmltestrunner 154 passed (rules 44, components 19,
config 24, configsingleton 7, surfacemanager 7, tokens 5, the rest unchanged), lint 117 files,
0 warnings; `pytest tests/e2e`: 10/10. Each new test was run against the old code once and failed.

### Wave-1 review (`/code-review high`, diff `f579932..a1ffada`)

| Finding | Resolution |
|---|---|
| A second `install.sh` with new removals replaces `removed.lua`, so uninstall loses the first install's Noctalia lines | Fixed: the record grows (the old one is kept as `removed.lua.<stamp>`); a line removed again replaces its old entry, so it is put back once. `test_second_install_keeps_earlier_removals`; `test_uninstall_plan` caught the double-restore case on the way. |
| `wallpaper next` without an own image on the focused monitor wipes every monitor's own image (and is hidden behind `byMode`) | Fixed per wallpaper.md §6: `next` changes `all` only, monitors with their own image keep it (`byMode` still wins, as the resolution order says). e2e `test_wallpaper_next_keeps_monitor_images`. |
| A key used by two kinds (OSD "volume", toast "volume") throws in `finish()` | Fixed: `post()` coalesces per kind and key, so the invariant is per kind too. Test extended (failed before). |
| The hyprland.lua edit replaces a symlinked hyprland.lua with a copy | Fixed: read, back up and write the file the link leads to (the one `check_action` checked). `test_edit_follows_a_link`. Lenno's file is a plain file today. |
| `Config._save()` races `Paths.ensureDir` (fire-and-forget mkdir) | Rejected as a bug: Quickshell 0.3.2's FileView creates missing folders on write (tested: `setText` into `a/b/x.json` under a fresh folder saves). `ensureDir` was redundant and is removed (Config, Wallpaper, Paths, the mock). |
| `shell restart` quits even when the flag was not written; the supervisor then ends | Fixed: the flag is written through a FileView and the shell quits on `saved` only (a failure is logged, the shell keeps running). No `sh` any more. e2e `test_shell_restart`. |
| `_apply` reassigns `passive`, `passiveTop`, `deckPages` on every operation (the 500 ms tick) | Fixed: fields are compared by content two levels deep (payloads and menu callbacks by reference). `test_unchanged_fields_fire_nothing` (failed before). |
| `setActive` closes activity cards on the old monitor, but "passive content stays" | Rejected: cards show only on the active monitor (05 §7); "passive content" in 07 §5 is the toast/OSD/event queue. Made explicit in the 07 §5 row and the code comment; a test covers the card case. |
| Without `XDG_RUNTIME_DIR`, Paths.qml and paths.py disagree on the runtime folder | Fixed: paths.py falls back to `$HOME/.aptus-run` as Paths.qml does (QML cannot know the uid); Hyprland's sockets stay under `/run/user/<uid>`. `test_paths` updated. |
| M-28's wallpaper scale 1.02 is a literal | Fixed: `motion.catalogue.wallpaper.scaleFrom` (1 with reduced motion). |

**Checked:** `tests/run`: pytest 95, qmltestrunner 155, lint 117 files 0 warnings; `pytest
tests/e2e`: 12/12.

### Wave-1 simplify (`simplify` on the wave diff; four reviewers: reuse, quality, efficiency, altitude)

| Area | Change |
|---|---|
| Rules engine | `begin()` checks the state and fills the limits with their defaults once (16 `checkState` calls and `DRAWERS`/`OTHER` gone); `monitorOf` owns the polkit-monitor rule; `nextDeadline` gives the expiry of the oldest unshown event, so SurfaceManager arms one single-shot timer instead of a 500 ms tick. |
| SurfaceManager | Every operation goes through `_run(op, …)`; the global state is kept as `_g` (`_hasPassive`, `_lastActive`, `_lastLocked` gone); limits come straight from the tokens. |
| Motion, Tokens | Motion: `ms()`, `catalogueMs()`, `catalogueValue()`, `scaleFrom()` and `springs` instead of 20 copied properties; lookups before tokens.json has loaded give 0 silently (the shell log of a nested run had "unknown duration intro"). Tokens coalesces re-resolutions with `Qt.callLater`. |
| Components | `StandardAnimation`, `StandardColorAnimation`, `SnappySpring` replace 36 copies of the curve and spring settings. Choreographed carries the host contract NotchMode and Drawer shared (monitorName, args, takesKeyboard, keys, closeRequested, back). Glyph lays out its leaving text only during a swap. |
| Lazy drawers (04 §8) | `DrawerSlot` loads Deck and Overview from opening until their exit has finished (`Drawer.busy`, default `Choreographed.leaving`) and forwards bulge and `back()`, so S5/S7 never edit MonitorShell. MenuHost was lazy already; CaptureOverlay's stub tells S9 to load its content the same way. `test_drawer_slot` (fails without the hold). |
| Shell start | The locked-marker and intro-flag checks are two FileViews instead of two `sh` Processes. |
| Config, Paths, Ipc, registry | Config: one `_commit` path for set/reset/resetPage, reload only when the file differs from what it wrote. Paths.qml uses config.js `expand`/`insideHome`. Ipc: `guarded()` for the not-yet-built services, theme modes and the time pattern from the schema/config.js. Activities/NotchModes read the ids from rules.js. Shortcuts: `names` from the route table. |
| aptus msg | Calls first and runs `qs ipc show` only on a usage error (one process per call instead of two); "Too many arguments" is a usage error. |
| install, doctor | install: `_bin_links`, `_links_into_repo`, `_blocked`, `hyprlua.read_removed`, `hyprlua._lines`; `install/__main__.py` removed (install.sh imports `main`). doctor: `cross_check` mirrors config.js `crossCheck` (same relation indexing, same words); `crossCases` in `validate-cases.json` are checked by both suites. Forbidden packages: one `rpm -q` call. |
| supervise, hypr, session | `next_delay` returns `(delay, switched)` (`crashed_out` and `slow_from` gone, `CrashLog.slow`); `hypr._expect_ok`; `Paths.make_runtime()`; session uses `hypr.ENV_SIG` and `paths.test`. |
| binds.lua | The overview gestures use `G()`; the binds test runs gesture actions instead of grepping the source. |
| Tests | Shared fixtures `fake_hypr`, `stub_bin`, `FakeQs`; e2e uses `Nested.paths` and the route table. The mock builds Tokens, Motion, Config and SurfaceManager in one loop; dead mock files gone. |

Skipped, with the reason:

| Finding | Why |
|---|---|
| Animate the wallpaper colour change | It happens on a wallpaper change only; the crossfade covers it. |
| imgA/imgB of WallpaperLayer as an inline component | Inline components cannot reach the outer ids under `ComponentBehavior: Bound`; the copy is two short blocks. |
| Label composition helper, env export helper | One caller each. |
| Move `Shortcuts.notBuilt` elsewhere | Any other home would be shared by more files; it belongs to the routes. |
| A global revision counter | S10's (settings UI) concern. |
| Literal fallbacks in Tokens/Motion | Placeholders before tokens.json has loaded; MonitorShells appear only after it has (07 §3 step 2), so nothing draws with them. |

Handed to S3 (in its brief): Hypr's refetch on title events and the eager `windows` list (E1), the
Frame shadow blurring the whole monitor instead of the bulge bounding box (E4), Bulge normalising
twice (E12).

**New APIs:** `DrawerSlot`, `Drawer.busy`, `Choreographed.leaving` and the contract members it now
holds; `StandardAnimation`, `StandardColorAnimation`, `SnappySpring`; `Motion.catalogueValue`,
`scaleFrom`, `springs`; `Rules.nextDeadline`, `withDefaults`; `Paths.make_runtime`;
`hyprlua.read_removed`; `doctor.config.cross_check`; `supervise.next_delay` → `(delay, switched)`.

**Checked:** `tests/run`: pytest 97, qmltestrunner 159, lint 121 files 0 warnings; `pytest
tests/e2e`: 12/12. A nested run (shell start, overview open and Esc, theme toggle): screenshots
right, shell log without warnings (only the portal's app-id note of the nested session).

---

## S2 · Isolation

### Phase 1 · plan (2026-11-09)

**Goal** (11 §2 row S2, brief `.claude/briefs/s2.md`). `aptus-lease` (take | update | release |
recover | status), `aptus-guard`, `aptus-recover.service`, the renderer with every target of 02 §4
and its reload hook (`aptus-theme render | apply | targets`, `theme/targets.toml`,
`theme/templates/<target>/…`), `aptus doctor isolation` (all eight checks of 02 §10), the `Lease`
service (read-only) and `Theme`'s render requests, `aptus-session start` with recover → render →
preflight → take → env import → guard, install/uninstall of the recovery unit and the check-8
baseline. Probes P-04 (steps for Lenno), P-05, P-06, P-07 (nested). D-03 untracking: list and
commands for the main session only.

**Facts found while reading** (read-only; `~/.config/umbriel` and `~/.local/state/noctalia` never
opened):
- Noctalia is 5.4.1 (native). Its built-in templates are listed in
  `/usr/share/noctalia/assets/templates/builtin.toml` (`gtk3`, `gtk4`, `kcolorscheme`, `qt`,
  `kitty`, `ghostty`, `foot`, `alacritty`, `btop`, `cava`, `hyprland`, compositors, `umbriel`, …);
  community templates come from the `noctalia-dev/community-templates` catalogue (`zen-browser`,
  `pywalfox`, `thunderbird`, `discord`, `claude-code`, `antigravity`, `vscode`, `steam`, `brave`,
  `hyprtoolkit`, `papirus-icons`, `spicetify`, `libreoffice`, `fuzzel`, `thunar`, `tmux`,
  `starship`, `fastfetch`, `neovim`, `lazyvim`, `yazi`, `bat`, …). Noctalia's docs: the enabled ids
  are `[theme.templates] builtin_ids` / `community_ids` (with `enable_builtin_templates`,
  `enable_community_templates`) and `[theme.templates.user.<id>]`, read from
  `~/.config/noctalia/*.toml` with `~/.local/state/noctalia/settings.toml` as the final overlay.
  `~/.config/noctalia` is empty here, so the coverage check (runtime code, read-only) reads the
  file 02 §4 names; tests use fixtures.
- The `thunar` community template writes a GTK 3 extension with literal colours
  (`gtk-3.0/noctalia-extensions/thunar.thunar.css`), imported from Noctalia's `noctalia.css`: not
  in 02 §4; it becomes target `thunar` (lease, only if present) so Thunar does not keep Noctalia's
  colours.
- LibreOffice's artifact is `~/.local/state/noctalia/libreoffice-theme-staging/Theme_Colors.xcu`,
  inside Noctalia's state, which I-1 forbids: the `libreoffice` bake cannot exist; it stays
  Noctalia's whatever `isolation.bakeTargets` says (doctor and the targets list say why).
- `hyprland.lock` in `$XDG_RUNTIME_DIR/hypr/<sig>/` holds Hyprland's pid; `XDG_SESSION_ID` is
  inherited by `aptus-session`; a session left on another VT is logind state `online`, not
  `active`.
- Leased files reached through a stow link into `~/dotfiles`: `hypr/hyprtoolkit.conf` (tracked),
  `nvim/lua/matugen.lua` (tracked), `nvim/colors/noctalia.lua`, `btop/themes/noctalia.theme`
  (untracked). The kitty theme (scoped, tracked) and fastfetch's stale copy are tracked too.

**Decisions where the spec is silent** (each written into the spec in the phase that builds it):
1. **Test safety.** Under `APTUS_TEST=1` every tool with an effect outside the process (`dconf`,
   `systemctl`, `systemd-run`, `loginctl`, `dbus-send`, `tmux`, `nvim`, `pywalfox`, `spicetify`,
   `bat`) is looked up only in `$HOME/.aptus-test/bin` (fakes that record their calls); without a
   fake the step is skipped and logged. `aptus-lease`, `aptus-guard` and `aptus-theme` refuse to
   run when `APTUS_TEST=1` and HOME is not a directory below the system temp dir (or is the
   passwd home): `paths.require_safe_home`. Signals go only to processes whose environment carries
   this session's signature (and, under test, this HOME).
2. **Preflight** (02 §5.3): "another active graphical session" = a logind session of this user
   with class `user`, type `wayland`/`x11`/`mir`, state `active` or `online`, id ≠ this session's
   `XDG_SESSION_ID`. A `noctalia` process of this user (02 §8) also means scope-only.
3. **Environment import only while the lease is held**: in scope-only mode another session may be
   using the user manager, so nothing is imported (02 §6).
4. **Journal.** Step 5 records each slot's `before` and its *planned* `after` (status `pending`);
   step 7 marks them `held`. An update records the old hash as `after_prev` before writing. So a
   crash at any point leaves enough to recognise aptus's own paint. Release per slot: equal to
   `before` → nothing to write; else (own paint or a conflict, saved under `conflicts/`) restore
   `before` and verify; a failed slot keeps the journal in `releasing`.
5. **ini-sections** (kdeglobals): blocks = preamble + `[header]` sections (verbatim text); a
   section matches the globs by its header name (`Colors:Header][Inactive` matches `Colors:*`);
   `before` stores each matching section with the name of the non-matching block before it
   (anchor). Write and restore remove the matching sections and insert the new ones after their
   anchors (unknown anchor: end of file); everything else stays byte-identical, also a missing
   final newline.
6. **dconf**: the fixed key set of 02 §5.5; `gtk-theme` is recorded, never written.
7. **Template language** (08 §4) with the roles of `resolve` (+ `ansi0`…`ansi15`, `mode`,
   `accent.name`, `papirus.folder`, `gnome.accent`, `font.*`, `cursor.*`). aptus's templates keep
   the structure of Noctalia's (same variable names, includes, sections), so the wiring keeps
   working; colours come from a fixed Noctalia-role → aptus-role table (written into 08 §4).
8. **Generations**: `gen-<n>/` holds every output, `resolved.json` and `inputs.json` (the
   wallpaper inputs the shell passed, reused by the session-start render). The shell watches
   `current/resolved.json` (07 §7 said `shell.json`; one file, renamed in the spec).
9. **Coverage**: enabled ids (built-in, community, `user:<id>`) against the targets' `noctalia`
   lists; ids whose output only another compositor reads (`umbriel`, `niri`, `sway`, `labwc`,
   `mango`, `scroll`) are inert in Hyprland (an `[inert]` table in `targets.toml`); a user template
   is also covered when its output path is a target's slot.
10. **Golden files**: full outputs for Ember/jade and Linen/jade, plus a hash manifest of every
    target for 2 palettes × 6 accents (07 §13).
11. **Doctor rules** made exact: check 2 accepts a slot changed after the release time (Noctalia
    wrote it in Umbriel) and fails a restored slot that differs without being touched since; a
    changed dconf value is a warning. Check 7 compares `~/.local/share/fonts` with the install
    baseline and fails on any of aptus's own font files. Check 8: a changed file whose mtime lies
    inside a recorded lease period fails; outside every lease period it is Lenno's change in
    Umbriel.
12. **Recovery unit**: `DefaultDependencies=no`, `Before=default.target`, plus
    `After=dbus.socket` (dconf writes need the bus), `ExecStart=%h/.local/bin/aptus-lease recover`,
    installed as a link into the repo and enabled with `systemctl --user enable`.
13. **Guard**: `aptus-guard <hyprland-pid> <signature>`; pidfd + SIGTERM through a self-pipe;
    releases only a lease owned by that pid and signature; a 30 s tick retries queued bakes
    (spicetify, only when opted in); writes `guard.state` (`ok`, `scope-only`, `failed`).
    `aptus-session stop` (logout path) stops the guard unit, which releases.
14. **Lease service**: journal, `guard.state` and `session.json` read-only; `notice` (the notch's
    one-time message: "Another session is open — some apps keep Noctalia's colours.", "Noctalia
    is running — some apps keep Noctalia's colours.", "Some apps could not be themed — they keep
    Noctalia's colours."), `warning` for the bar, `statusLine` for settings (settings.md §7).
15. **Theme service**: after a resolution change (mode, accent, glass, contrast, ground alpha) and
    `frame.edge`/`motion.reduce`, debounced 250 ms after the crossfade, runs `aptus-theme apply
    --inputs <json>` with the resolved mode and the wallpaper inputs; exposes `lastApply`,
    `failed`.

**Files** (new unless noted):

| Area | Files |
|---|---|
| launchers | `bin/aptus-lease`, `bin/aptus-guard`, `bin/aptus-theme`; `bin/aptus` unchanged (dispatch is in `cli.py`) |
| lease | `lib/aptus/lease/{__init__,journal,slots,recover,preflight,system,guard,cli}.py`, `lib/aptus/lease/kinds/{__init__,file,ini,dconf}.py` |
| theme | `lib/aptus/theme/{__init__,palette,resolve,sun,inputs,targets,noctalia,render,scope,own,hooks,apply,cli}.py` |
| doctor | `lib/aptus/doctor/isolation.py`; `doctor/__init__.py` (wiring) |
| changed | `paths.py` (new paths, `require_safe_home`), `session.py` (start/stop), `cli.py` (`theme`, `lease`), `install/__init__.py` (leased slots in `check_action`, unit link + enable, baseline, uninstall of 02 §11) |
| data | `theme/targets.toml`, `theme/templates/<target>/…` (36 rows + thunar), `systemd/aptus-recover.service` |
| shell | `shell/services/Lease.qml`, `shell/services/lease.js`, `shell/services/Theme.qml`, `shell/core/Tokens.qml` (the TODO(S2) spot only) |
| tests | `tests/unit/test_{lease_kinds,lease_journal,lease,exit_matrix,guard,preflight,theme_resolve,theme_render,theme_apply,hooks,coverage,doctor_isolation,session_s2,install_s2}.py`, `tests/unit/slotfix.py` (fixtures from the real slot files), `tests/golden/`, `tests/qml/tst_lease.qml`, `tests/e2e/test_s2.py` |
| spec | 02 (§4 thunar and libreoffice rows, §5.3, §5.5, §6, §7 unit, §10 rules), 07 (§7, §13), 08 (§4, §5 manifest schema, §7), probes.md (P-04…P-07) |

**Risks.** (a) A template that changes the wiring's variable names would break an app in Hyprland:
templates are derived from Noctalia's own and checked in the nested session (GTK 3, kitty,
Ghostty). (b) FileView may not notice a swapped `current` symlink: probed in phase 5; fallback:
watch a stable file written by rename. (c) Python and JS colour maths must be byte-identical: a
test resolves every combination in both. (d) Exact restore of kdeglobals: tests over the real
file. (e) The guard must outlive Hyprland and never act on a foreign lease: tested with a real
child process named `Hyprland` and a real pidfd. (f) Time: 37 targets; the template translation is
mechanical and may go to a helper (sonnet, lower).

**Checks (end of S2).** `tests/run` green; exit-matrix tests (logout, SIGKILL, power-off, crash
mid-take, crash mid-release, user manager stop) end with every slot hash equal to the baseline;
scope-only with a fake Umbriel session; the refusal on a real HOME; each doctor check passes and
fails once; golden files; nested: `aptus-session start` takes the lease in the temporary HOME,
kitty/Ghostty/a GTK 3 app show aptus paint, `hyprctl configerrors` empty, killing the nested
Hyprland restores every slot.

### Phase 2 · structures (2026-11-09)

**Done.** Data structures only, no behaviour:
- `lease/journal.py` (`State`, `SlotStatus`, `Owner`, `SlotRecord`, `Journal`: 02 §5.2),
  `lease/slots.py` (`SlotSpec`: what the renderer hands the lease), `lease/ops.py` (the reports of
  take, update, release, status; added to the plan so the CLI and the session share them),
  `lease/kinds/` (`Snapshot`; ini `Block`/`Section`), `lease/system.py` (`ToolResult`, `Proc`),
  `lease/preflight.py` (`LoginSession`, `Preflight`), `lease/guard.py` (`GuardState`).
- `theme/inputs.py` (`Inputs`), `theme/targets.py` (`Mechanism`, `FileOut`, `ScopeSpec`, `Target`,
  `Manifest`, `Coverage`), `theme/noctalia.py` (`Enabled`), `theme/render.py` (`TemplateError`,
  `Generation`), `theme/hooks.py` (`Hook`, `HookResult`), `theme/apply.py` (`Report`).
- `doctor/isolation.py` (`Baseline`), `session.py` (`StartReport.notice`, `.generation`, `.guard`).
- `paths.py`: 23 new paths (templates, manifest, recovery unit, scope dirs, icons/fonts/themes,
  qt6ct, baseline, doctor stamp, bake queue, the test tool dir, the read-only Noctalia/Umbriel/
  greetd paths, tmux sockets) filled in `resolve()` (constructor arguments only, so every caller
  keeps working), `UnsafeHome`.
- `theme/targets.toml`: the full manifest, 36 entries (rows 1–37 of 02 §4 without Umbriel's
  row 32) plus the `[inert]` table; `systemd/aptus-recover.service`.
- `Lease.qml`: `state`, `journal`, `guard`, `mode`, `reasons`, `failedSlots`, `notice`, `warning`,
  `statusLine`. `Theme.qml`: `failed`, `generation`, `_pendingInputs`.

**Checked.** Every module imports; the manifest parses (36 targets, rows 1–37 except 32); paths
resolve in a test HOME (greetd and tmux paths inside it); `tests/run` green (97 unit, 159 QML),
qmllint 0 warnings.

### Review of phase 2 (fresh subagent, phase-2 diff only)

14 findings and 3 test-safety notes. The fixes went into the phase-3 commit, because phase 3 had
started on the same files.

**Fixed.**
1. Noctalia's post-hooks copy the paint elsewhere for fastfetch (merged into `config.jsonc`),
   Antigravity/Gemini (merged into `config.json`) and Brave (installed into
   `~/.local/share/noctalia` and Brave's preferences). The leased theme file alone paints
   nothing, and Brave's real target is Noctalia's own data. Checked against the fetched
   templates. On this machine `config.jsonc` has comments, so Noctalia's own merge fails, and it
   does not include the theme. All three are now `never` with a note. 02 §4 is updated in
   phase 7.
2. Vesktop: all six Noctalia outputs (midnight, material, system24; native and Flatpak).
3. Yazi: Noctalia writes `flavors/noctalia.yazi/{flavor.toml,tmtheme.xml}`, wired by `[flavor]`
   in `theme.toml`. The scope mirror now replaces the two flavor files and adds a `theme.toml`
   only when there is none (`missing_only`). `ScopeSpec.replace` is gone; each `FileOut` has an
   `at` path inside the mirror.
4. `FileOut.name` gives the slot id `<target>.<name>` (default `artifact`). A `*` slot appends
   `.<sha256(path)[:8]>`, so ids stay stable and safe as file names.
5. `SlotSpec.create`. A missing artifact is created only when its directory exists, so release
   deletes exactly what aptus created and never a directory. With `present`, a missing artifact
   is skipped.
6. `Target.requires` (dconf key → target): `icon-theme` is only recorded when `icons` was not
   applied, so GTK never falls back to hicolor.
7. `SlotRecord.reload`: release and recover do not depend on a manifest changed since the take.
8. `before` records `link` (readlink) for file and ini slots, and `mode` for ini.
9. Own destinations use `{config}`/`{state}`/`{cache}`/`{data}` placeholders (XDG bases, the same
   as `paths.py`). The unit uses `ConditionPathExists=%S/aptus/lease/journal.json`.
10. Partly: a `SlotKind` enum; `Status.state: State | None`, `Status.owner: Owner | None`;
    `Manifest` is not frozen.
12. `Coverage.kept` for Noctalia ids that a `never` target keeps on purpose.
13. The doctor stamp moved to `state/doctor-check` (not `lease/`), documented as the doctor's
    only write.
14. `recover_unit` and `scope_*` are derived from `systemd_user` and `scope`.
- Test safety: a `nvim_sockets` path (`runtime_home`, inside HOME in tests); the bat note says
  `--target` is `cache_bat` and never bat's shared cache. The Own-destination allowlist is a
  phase-6 invariant.

**Rejected.**
- 10, the rest. `apply.Report.mode` stays a string: `session` imports the theme package, so
  sharing `session.Mode` would be circular. Hook kinds and result states stay strings checked
  against a constant tuple, as `install.KINDS` does. Each layer encodes "record only" in its own
  way: TOML has no null (`""`), the spec has `value=None`, the journal has `write=False`. Each is
  the natural form for its layer. The `-1` sentinels stay, to match `resolve.js` (parity).
- 11. The spec updates (02 §4/§5.2, 07 §7, 08 §5) come with phase 7, when the structures are
  final, in one consistent edit. They are listed in the phase-1 plan.

### Phase 3 · signatures (2026-11-09)

**Done.** Signatures, docstrings and constants. Every body is `raise NotImplementedError`, or an
empty QML body marked "phase 7":
- lease: `system` (`TOOLS`, `tool`, `run`, `boot_id`, `comm`, `environ`, `processes`,
  `session_processes`, `signal_session`).
- lease kinds: one interface for all three kinds (`read`, `digest`, `before_digest`, `planned`,
  `write`, `restore`, `current`) plus `module` and `sha256`. ini adds `split`, `matches`,
  `extract`, `splice`, `sections_sha256`. dconf adds `KEYS`, `RECORD_ONLY`, `check_key`,
  `read_key`, `write_key`, `reset_key`.
- lease journal and ops: journal `load`/`save`/`archive`/`last_released`/`to_dict`/`from_dict`;
  ops `lock` (re-entrant within one process), `owner`, `take`, `update`, `release`, `status`,
  `held_by`, `save_conflict`.
- lease preflight, recover, guard and CLI:
  - preflight: `sessions`, `others`, `noctalia`, `check`, and the three notice texts.
  - recover: `socket_accepts`, `owner_alive`, `recover`.
  - guard: `write_state`, `pidfd`, `wait`, `release_if_ours`, `unset_environment`, `run`,
    `main`, `UNSET`.
  - `lease/cli.py`.
- theme: `palette` (port of colour.js), `resolve` (`ROLES`, `resolve`, `accent_for`,
  `ground_alpha`), `sun`, `inputs` (`setting`, `from_settings`, `from_json`, `to_dict`), and
  `targets` (`load`, `parse_target`, `expand`, `active`, `slots`, `coverage`).
- theme, continued: `noctalia` (`sources`, `merge`, `enabled`), `render` (`FILTERS`,
  `PLACEHOLDER`, `context`, `apply_filter`, `render_text`, `input_hash`, `current`, `render`,
  `prune`), `scope` (`mirror`, `marked`, `swap`), `own` (`write_files`, `icons`, `bat`, `record`)
  and `hooks` (`parse`, `run_all`, the four builtins, `bake`, `retry_queued`).
- theme apply and CLI: `apply` (`slot_specs`, `lease_mode`, `apply`, `report_json`) and
  `theme/cli.py`.
- elsewhere:
  - `paths.require_safe_home`.
  - `session`: `IMPORT_VARS`, `recover_step`, `render_step`, `lease_step`, `theme_step`,
    `import_environment`, `start_guard`, `stop_guard`.
  - `install`: `leased_paths`, `systemctl_user`, `WANTS_LINK`.
  - `doctor/isolation`: the eight `check_*`, `lease_periods`, `fingerprint`, `watched_files`,
    and the baseline functions.
  - Launchers `bin/aptus-{lease,guard,theme}`.
  - `shell/services/lease.js` (`parseGuard`, `failedSlots`, `summarize`); `Lease.refresh()`;
    `Theme.requestApply()`, `_inputs()`, `_applied()`.
- Not done: test skeletons. The tests are written with the implementation in phase 7. Extending
  `install.KINDS` waits for phase 7 too: an S1 test pins the tuple, and a kind without handling
  would pass `check_action`.

**Checked.** Every module of `lib/aptus` imports. `tests/run` is green (97 unit tests, the QML
tests) and qmllint reports 0 warnings.

### Review of phase 3 (fresh subagent, phase-3 diff only)

13 findings; the first reviewer died on the usage limit and was started again on the same diff.
The fixes went into the phase-4 commit (signatures and docstrings changed, bodies still
placeholders).

**Fixed.**
1. Import cycle ops ↔ recover. `recover()` moved into `ops`; `lease/recover.py` became
   `lease/liveness.py` with only `socket_accepts` and `owner_alive` (no import of ops).
2. Reloads without the manifest. `ReleaseReport.reloads` (target id → reload string) and
   `hooks.run_reloads(paths, reloads, signature)`; `run_all` delegates to it. The guard, recover
   and release reload from the journal's `SlotRecord.reload` alone.
3. Install interface for 02 §11. The four kinds are named now with their one path each:
   `enable-unit`, `disable-unit`, `baseline` (only when no baseline exists: a re-install never
   re-records, that would hide an aptus write), `release-lease`, and the order. The tuple itself
   grows in phase 7 with its handling, because an S1 test pins it and a kind without handling
   would pass `check_action`.
4. `scope/kitty` and `scope/yazi` as real directories. `install.plan` drops them (TODO);
   `scope.swap` documents the contract for directory and file targets (`starship.toml`) and
   moves an old real file aside.
5. Inputs of `slot_specs`. `Generation.inputs`; render writes the dconf values into
   `<gen>/<id>/dconf.json`; the bake opt-in comes from `inputs.bake_targets`.
6. `theme_step` duplicated apply. `apply.apply_generation(paths, manifest, gen, signature)` is
   shared by the session (after take) and `apply`; `lease_mode` is gone (`ops.held_by`).
7. Take after an incomplete recover. `take` raises `LeaseError` when a journal is still there
   after recover (live owner, failed slots, unparseable), so Noctalia's only `before` record is
   never overwritten; a leftover `released` journal is archived; `recover` lets `JournalError`
   through and `aptus-lease recover` exits 1 for it; a lock timeout raises `LeaseError`.
8. Locking. A theme lock of its own (`state/theme/lock`, `render.lock`) covers render, scope and
   Own; the lease flock is taken only inside ops, so `bat cache --build` never delays a release.
9. Guard. `release_if_ours` accepts every non-`released` state of the same owner;
   `unset_environment` runs only after our own release and unsets only variables that still hold
   aptus's value; `HYPRCURSOR_SIZE` is in `UNSET`.
10. The file kind never creates directories: a missing parent skips the slot.
11. Smaller items: one wording for who writes slots (the lease package, in-process; `aptus-lease`
    is its CLI); `render_step` falls back to `render.current`; `state/doctor-check`; "seven
    functions"; `read` records `link` and `mode`; `ini.planned` equals `digest` after a write;
    the vscode files have distinct `out`s (`vscode/code.json`, `codium.json`,
    `antigravity.json`); guard imports at the top.
12. Safety:
    - Preflight runs inside `ops.take` under the flock, so a manual `aptus-lease take` with
      Umbriel open takes nothing.
    - `targets.expand` raises `ManifestError` for a slot, dest or `at` outside HOME or inside
      Umbriel's config, Noctalia's state or `/etc`.
    - The kinds check `invariants.writable` on the resolved write path (phase 6).
    - `require_safe_home` compares realpaths.
13. One enforcement point each:
    - `require_safe_home` runs in `ops.lock` and `render.lock`, which every in-process caller
      (guard, theme, session) passes.
    - `own.write_files` refuses an existing dest that is not in own.json.
    - The guard starts before take: no guard, no lease.
    - `paths.sysroot` (`/`, or `$HOME/.aptus-test/root` under test) for `exists:` rules,
      Papirus and the system theme dirs.
    - The spec gap (Umbriel logging in on another VT mid-session) is closed by the guard: it
      polls `/run/systemd/users/<uid>` (`paths.logind_user`) once a second, releases at once when
      another graphical session appears and writes `scope-only` into guard.state; the shell's
      Lease service shows the notice. A window of about one second remains (open item).

**Deferred.** The spec updates (02 §4/§5/§7/§11, 07 §3/§7, 08 §5/§6) are made in phase 7 with the
implementation, as planned.

### Phase 4 · TODO markers (2026-11-09)

**Done.** A `# TODO(S2): …` line (or block) in every placeholder, naming the steps, the order and
the error cases:
- lease: `system`, `journal`, the three kinds, `ops`, `liveness`, `preflight`, `guard`, `cli`.
- theme: `palette` (port of colour.js), `resolve`, `sun`, `inputs`, `targets`, `noctalia`,
  `render`, `scope`, `own`, `hooks`, `apply`, `cli`.
- `doctor/isolation.py` (the eight checks and the baseline), `session.py` (the new start order:
  recover, render, guard, take, apply, import; `write_status`, `stop`), `paths.require_safe_home`.
- Integration spots: `install` (`KINDS`, `check_action`, `plan`, `plan_uninstall`, `apply`,
  `leased_paths`, `systemctl_user`), `cli.py` (theme/lease dispatch), `doctor/__init__`
  (isolation group), `Tokens.qml` (the `TODO(S2)` watch, now on `state/theme/resolved.json`),
  `Lease.qml`, `Theme.qml`, `lease.js`.
- Template fix: two fold markers removed from `templates/yazi/flavor.toml` (they would render as
  stray `{{`).

**Checked.** A script walks every function of `lib/aptus`: each one that raises
`NotImplementedError` carries a `TODO(S2)` (192 markers, 174 placeholders). Every module imports.
`tests/run` green (97 unit, 159 QML), qmllint 0 warnings.

### Phase 5 · probe (2026-11-09, thrown away)

**Done.** The risky parts were tried with throwaway code: drafts of the pure cores (palette,
resolve, sun, render, ini, journal, ops, release, guard, invariants) and probe scripts, all kept
outside the repo as the reference for phase 7. Every app probe ran in a nested Hyprland with a
temporary HOME. The probe results are in design/probes.md.

**Checked.**
- Parity: the drafted `palette`, `resolve` and `sun` against `colour.js`, `resolve.js` and
  `sun.js`, the JS run under node with the QML pragmas stripped.
  - resolve: 7,808 input combinations (mode × accent incl. wallpaper × contrast × glass ×
    wallpaper hue, chroma and lightness × current accent), **0 differences**.
  - sun: 138 cases (4 locations and none, 24 days, and the DST days at 00:30, 02:30 and 23:59),
    **0 differences**.
- Templates: all 36 rendered with the drafted render core for dark and light × the six accents
  (432 renders). No placeholder error. Every JSON and TOML output parses, and every Lua output
  compiles (`luajit -b`).
- ini-sections: a read-only copy of the real `kdeglobals` and 3,000 random files, checking
  identity, take→restore round trip, planned = digest, and foreign edits surviving a restore.
  The real file passed. The random files found two design faults (fixed in the draft, now
  2,993/3,000; the 7 left are a probe artefact, `[General]` at EOF without a newline):
  1. `planned != digest`: splice places sections by their anchors, so the file order can differ
     from the rendered order, and a section that lacked a final newline gets one. **Phase 7:**
     `sections_sha256` hashes the sections sorted by name, each ending in one newline.
  2. Round trip: a file without a final newline gets one when a section is appended after its
     last block, and restore cannot tell. **Phase 7:** `before` records `eof_newline`; restore
     drops the added newline when the file again ends in a non-leased block.
- dconf: every key of the target exists in the installed `org.gnome.desktop.interface` schema.
  Every `gnome` accent is in the `accent-color` enum. Every `papirus` folder colour has
  `folder-<colour>.svg` in Papirus.
- logind: `/run/systemd/users/1000` (`SESSIONS=3 2`) was last replaced at login. logind rewrites
  it by rename. **Phase 7:** the guard compares `(st_ino, st_mtime_ns)`, not the mtime alone, and
  on a change asks `loginctl` (preflight.sessions).
- P-04 (read-only pre-check): the user manager reports ready at basic.target, not at
  default.target. The recovery unit therefore races the session start, and it cannot move before
  basic.target (the dconf restore would deadlock). The designed fallback applies: 02 §7, the exit
  matrix row and the unit comment are updated, and Lenno's steps are in probes.md.
- P-05 (no: new windows only, fallback), P-06 (pass), P-07 (pass), FileView (a swapped symlink is
  not seen; Tokens watches `state/theme/resolved.json`). 02 §4 row 1 and the 08 reload table now
  carry the P-05 result.
- Not probed: yazi with `YAZI_CONFIG_HOME` and a mirror. A miss only means yazi keeps Noctalia's
  flavor inside aptus, which is no leak; e2e checks the mirror layout.

**Shapes phase 7:**
- `render` rounds HSL with `floor(x + 0.5)` (the draft used Python's banker's `round`).
- The two ini fixes and the guard's inode check above.

### Phase 6 · invariants (2026-11-09)

**Done.** Checks only. The placeholders keep their bodies after the checks, and no TODO was
removed.
- New `lease/invariants.py`. Each check raises `InvariantError("isolation invariant: …")`:
  - `transition(old, new)`: the journal state machine of 02 §5.3–§5.7 (`TRANSITIONS`).
  - `never_paths()`: Umbriel's config, Noctalia's state and config, the repo, the fonts dir, XDG
    autostart, user GTK themes, and `/etc` (also below `sysroot`).
  - `writable(paths, target, kind=lease|scope|own|state)`. The realpath, with every link
    followed, must be below HOME and outside every never-path. Then by kind:
    - lease: not inside aptus's own dirs;
    - scope: below `scope/`;
    - own: aptus's state or cache, the two qt6ct files, or `aptus-icons-{dark,light}`;
    - state: aptus's state, cache or runtime.
  - `check_spec`/`check_specs`:
    - the id is `<target>.<name>` and unique;
    - the fields fit the kind;
    - dconf keys come from the fixed set, and `gtk-theme` is never given a value;
    - the slot is writable.
  - `check_journal`:
    - version 1;
    - an owner unless released, and `released_at` exactly when released;
    - unique ids, and slot statuses that fit the state;
    - no record-only file or ini slot;
    - dconf keys from the set, and a written `gtk-theme` refused;
    - every file or ini slot writable.
  - `check_scope_name`: one plain path component.
  - `check_unset`: the guard unsets only aptus's variables.
- Implemented now, because they are themselves checks:
  - `dconf.check_key`.
  - `paths.require_safe_home`. Under `APTUS_TEST=1` HOME must be an existing directory whose
    realpath lies below the realpath of the temporary directory. It must not be, hold or lie
    inside the passwd home. The last rule keeps `TMPDIR=$HOME` from making the real home
    "temporary".
- Calls at the top of the placeholders:
  - `file`/`ini` `write` and `restore` → `writable(lease)`;
  - `journal.save` → `check_journal`;
  - `ops.lock` and `render.lock` → `require_safe_home`;
  - `ops.take`/`update` → `check_specs`;
  - `render.render` → `writable(state)`;
  - `scope.swap` → `check_scope_name` and `writable(scope)`;
  - `own.icons` → `writable(own)`;
  - `system.signal_session` and `hooks.builtin_hyprland` → `hypr.check_allowed`.
  - The guard's unset and ops' state changes name `check_unset` and `transition` in their TODOs
    (the values exist only once the body runs).
- Tests: `tests/unit/test_s2_invariants.py`, 80 cases, each check with passing and failing
  inputs. They include:
  - a symlink out of the temporary HOME, and one into Umbriel's config;
  - a stow-style directory link inside HOME, which is allowed;
  - the real home, a `/tmp` link to it, a missing dir, `/usr`, and `TMPDIR` inside the real home;
  - `ops.lock` and `render.lock` refusing the real home before they touch a file.

  An autouse fixture blocks `dconf`, `gsettings`, `loginctl`, `kitty`, `ghostty`, `tmux`, `nvim`
  and `bat` on `PATH`, on top of conftest's net.

**Checked.**
- Read-only: every non-glob slot of the manifest, resolved against the real HOME with realpath
  only (nothing opened), passes `writable(lease)`. That is 28 slots, 0 refused. Four resolve
  through stow links into `~/dotfiles` (btop, hyprtoolkit, nvim colors, matugen), which is
  inside HOME, so D-03 matters for them. The Steam slot resolves into `~/.local/share/Steam`.
- `tests/run` green: 177 unit (97 + 80), 159 QML. qmllint 0 warnings. Every module imports, and
  every placeholder still has its TODO.


### Review of phase 4 (fresh subagent, diff `2897e39..53a6125`; fixed in phase 7)

18 findings; the first reviewer died on the usage limit and was started again. Every placeholder
had its TODO and no behaviour had slipped in. The fixes are part of the phase-7 implementation.

**Fixed.**
1. Scope rebuild of the same generation deleted the live mirror: builds go to a unique
   `.<into>.<n>.<pid>` name, `swap` removes the old target only when it differs from the new one
   and is a build, and a real file or directory at `scope/<into>` is moved aside first.
2. `JournalError` and errors before `taking` escaped `take` and `start`: take converts them into
   `LeaseError`/`TakeReport.error`, `lease_step` catches everything and goes scope-only with the
   failure notice; `start` never raises.
3. The theme lock contradicted itself in four places: one model now, `render.lock` re-entrant
   within a process (like `ops.lock`); `render`, `apply_generation` and `apply` each take it;
   `ops.update` runs inside it (lock order: theme, then lease; the guard takes only the lease).
4. `update` order: `after_prev = after; after = planned; save; write; after_prev = None; save`.
5. Guard: its own session id comes from the journal's owner (the transient unit has no
   `XDG_SESSION_ID`); `sessions()` failing keeps the lease and logs; the post-wait steps are
   written out (release, reloads, unset, state, exit code).
6. `aptus-session stop` and `aptus-lease release` run the reloads and unset the environment after
   a release that acted, like the guard.
7. `aptus-lease take` refuses unless `aptus-guard.service` is active and loads the manifest.
8. `invariants.py` was committed in phase 6 with fixed signatures; writes check the realpath.
10. ini digest of "missing" and of "no leased sections" are the same value, so a restore of a
    file aptus created that KDE has since written to verifies.
11. Release saves `released` before archiving, reloads include conflict slots, `.before` data is
    passed only for file slots, and `release(expect=(signature, pid))` checks ownership under the
    flock (guard and stop).
12. `file.restore` verifies the `.before` copy against `before.sha256` before writing.
13. `run_one`/`bake` take `(target id, reload)` from the journal; `shlex` for commands; an
    unreachable Hyprland is next-start.
14. Session: the guard starts whatever the render result; no generation → no apply; the
    manifest is loaded once in `start`; recover passes the session's signature for reloads.
15. `rec.write = kind != dconf or spec.value is not None`; update never writes a record-only key.
16. `aptus-icons-*` dirs are recorded in own.json (before writing), rebuilt via rename-aside.
18. The small items: `paths` passed everywhere, `ops.lock` creates `lease/`, `leased_paths`
    lists every candidate, the preamble naming is documented, the doctor catches
    `JournalError`, `check_umbriel` reads bytes, `_pendingInputs`, the render steps complete.

**Rejected.**
- 9, partly: the spec updates are part of phase 7 as planned (done there). The wording "only
  aptus-lease writes a leased slot" is read as "only the lease package (whose CLI is
  `aptus-lease`)": session, theme and guard call it in-process. This is reported to the main
  session as a question for Lenno; CLAUDE.md is not this stage's file.
- 17, partly: `TMPDIR` is still honoured (tests may use another temp root), because phase 6
  already refuses any HOME that is, holds or lies inside the passwd home, which closes the hole.


### Review of phase 6 (fresh subagent, diff `49d04f9..f356b72`; fixed in phase 7)

11 findings. The phase rules were kept.

**Fixed.**
1. `writable(state)` refused the runtime dir, which is outside HOME in a normal session
   (`/run/user/<uid>/aptus`, for guard.state and the bake queue). State writes are now checked
   against aptus's state, cache and runtime dirs only. A test builds non-test paths.
2. `check_journal` checked every slot's path on every save, so one slot whose path changed (a
   re-stowed directory) would have stopped the whole release. Paths are now checked only while
   taking or held; during a release each slot is checked when it is restored, and only that slot
   fails.
3. Nothing protected the `before` record. Now:
   - `check_journal` requires a well-formed `before` for every slot not yet restored;
   - `journal.save` loads the journal on disk and calls `check_save`: a legal transition, no slot
     dropped, no `before` changed until released;
   - `archive` accepts only a released journal with every slot restored.
   Refusing to overwrite `slots/<id>.before` was rejected, see below.
4. `transition` now has its choke point in `journal.save`, through `check_save`.
5. Writers that skipped checks:
   - `restore` of file and ini, `update` (`check_specs`), the dconf functions (`check_key`) were
     already checked in phase 7;
   - added `writable(state)` for the journal, history, conflicts and `.before` copies;
   - `writable(own)` per Own dest, `writable(scope)` for the build;
   - `check_update`: an update writes a slot with the kind, path, key and sections it was taken
     with.
6. `require_safe_home` bypasses are closed:
   - (a) a temporary dir that is `/` or holds the passwd home is refused;
   - (b) every XDG base and aptus's state and cache dirs must resolve inside HOME;
   - (c) `APTUS_TEST=1` in the process environment counts even when a `Paths` says
     `test=False`;
   - `writable` re-checks it on every call.
7. `never_paths` gained these entries:
   - `~/dotfiles/umbriel` and `~/dotfiles/.git`, `~/.config/dconf`;
   - the user unit dir, `environment.d`, `hyprland.lua` and `hypr/hyprlock.conf`;
   - the Papirus dirs below `~/.local/share/icons`, and `color-schemes/noctalia.colors`;
   - under test, the whole sysroot and `$HOME/.aptus-test`.
8. The final link component:
   - the kinds write the realpath recorded at take, with `no_link=True`. A write path that has
     since become a symlink fails, so its link is never replaced by a file;
   - `scope_entry()` checks `scope/<into>` without following the link that `swap` replaces.
9. Ids follow `<target>.<name>` in the journal too, which also keeps them safe as filenames.
   Paths must be absolute, and no two slots may resolve to the same file (specs and journal).
10. Tests now cover:
    - the call sites firing (file write outside HOME and through a new link, `journal.save` as
      the choke point, `archive`, dconf keys never reaching the tool, signals refusing the real
      signature);
    - each failing journal case with a `match`;
    - the TMPDIR and XDG-link bypasses.

**Rejected.**
- 3(d), refusing to overwrite an existing `slots/<id>.before`:
  - take writes the copies only after recover, under the flock, and only when no journal exists,
    so no journal can reference an old copy;
  - an old copy is debris from a take that crashed before its journal was written;
  - refusing to overwrite it would block every later take for good.
- 11, the unreachable `RELEASED → TAKING` transition: harmless, kept for clarity.

### Phase 7 · implementation (2026-11-09/10)

**Done.** Every placeholder has its body, every `TODO(S2)` is gone, and the review fixes of
phases 4 and 6 are in (above).
- **Lease** (`lib/aptus/lease/`): the kinds `file`, `ini-sections` and `dconf`; the journal;
  take, update, release and recover under the flock, with preflight inside take after recover.
  `bin/aptus-lease take | update | release | recover | status`; take refuses unless the guard
  runs.
- **Guard** (`bin/aptus-guard`, `lease/guard.py`):
  - a pidfd on Hyprland, plus a self-pipe for SIGTERM, SIGINT and SIGHUP;
  - logind's user record checked every second: another session opens → release, `scope-only`
    with the notch message in `guard.state`, keep watching;
  - the bake queue retried every 30 s;
  - after the wait: release if this session owns the lease, the reload hooks, the environment
    unset (value-checked), `guard.state`.
- **Theme** (`lib/aptus/theme/`, `bin/aptus-theme render | apply | targets`):
  - the parts: inputs, Noctalia's enabled templates (read only), and the manifest (36 targets,
    `[inert]`);
  - render: generations with the input hash, `theme/lock`, `resolved.json`, `dconf.json`; scope
    builds the kitty and yazi mirrors and the starship block;
  - own: `own.json` recorded first, the icons, bat, qt6ct, generated.lua and hyprlock;
  - hooks: signal, exec, builtin and bake, in parallel with 3 s each; then apply;
  - a template for every target that is not `never`, and golden output for dark-jade and
    light-sky-high-glass.
- **Session** (`session.py`):
  - start runs recover → render → guard → take → environment import (lease only) → the
    generation's scope, Own and hooks;
  - `session.json` carries mode, reasons, notice, generation and guard;
  - stop stops the guard, or releases directly when no guard runs.
- **Doctor**: `aptus doctor isolation` with the eight checks of 02 §10, the doctor stamp, and
  the check-8 baseline.
- **Install**:
  - `systemd/aptus-recover.service`;
  - the kinds `enable-unit`, `disable-unit`, `baseline` and `release-lease`, and the approval
    group `recover`;
  - `check_action` refuses leased slots;
  - uninstall moves the scope mirrors and the Own files into `install/uninstalled-<date>/`.
- **Shell**:
  - `Lease` (read only; `lease.js` summarize);
  - `Theme`'s render requests: debounced 250 ms after the crossfade, one at a time, with a
    queue;
  - `Tokens` watches `theme/resolved.json` (marked spot only).

  Shared commits: `c54f7e6` (shell.qml binds `Tokens.ownRenderBusy` to `Theme.busy`) and
  `875c19e` (Ipc: a `lease` summary in `aptus msg shell state`).
- **Tests**:
  - `tests/unit/test_s2_{lease,guard,session,crash,doctor,theme,golden,invariants}.py`, with
    `s2_fakes.py`;
  - `tests/qml/tst_lease.qml`;
  - `tests/e2e/test_s2.py`, which uses its own fixtures and imports `Nested` without changing
    it.
- **Spec**: 02 §4–§7, §9, §11; 07 §1, §7, §9, §13; 08 §4–§8; probes.md (`builtin:hyprland`).
- **Found by the nested run with copies of the real slot files:** the two zen-chrome files
  shared the slot name `artifact`. The duplicate slot id made every take fail on this laptop.
  The manifest now names them, and `load` refuses a target whose slots share a name (with a
  test).

**Checked.**
- `tests/run` is green:
  - 319 unit tests, 222 of them S2's:
    - invariants 98, theme 64, lease 28, doctor 12, session 8, guard 7, golden 3, crash 2;
  - 167 QML tests (tst_lease 6);
  - qmllint: 122 files, 0 warnings.
- e2e: 16 passed, S1's 12 and S2's 4, in a nested Hyprland with a temporary HOME.
  - The slot fixtures are copies of the 22 real lease and bake slots (read only; never
    `~/.config/umbriel`, `~/.config/noctalia` or `~/.local/state/noctalia`).
  - The dconf fake starts from the real values (`dconf read`).
  - Each test asserts an empty `hyprctl -i <nested> configerrors`.
  - The tests and what they show:
    - logout through `aptus msg session logout`: the guard's pidfd releases, and every slot
      hash and dconf value is back;
    - `SIGKILL` to the nested Hyprland (pid checked: comm, HOME, not the real one): the guard
      releases;
    - power-off (guard and Hyprland `SIGKILL`ed, journal `held`), then the next login on the
      same HOME: recover, take again, logout, every hash back;
    - Umbriel open: scope-only, the shell's `Lease` shows `scope-only` with the notch message,
      no slot touched, Own targets themed.
  - The accent change through the shell reached Hyprland: the border equals generated.lua's
    accent, and the hook logged `applied`.
  - Screenshots: looked at all three, and they show the frame and the wallpaper.
- Unit round trip (real guard, fakes):
  - the endings: logout, Hyprland crash, power-off then the next login, power-off then the
    recover unit, Umbriel already open, Umbriel logging in mid-session, no guard, crash
    mid-take and mid-release (a child `SIGKILL`s itself on the second slot write or restore);
  - each compares every slot with the baseline;
  - `aptus-lease`, `aptus-theme`, `aptus-guard` and `aptus-session` refuse the real HOME and a
    `/tmp` link to it (exit 3, no log file).
- Coverage: every built-in template of the installed Noctalia 5.4.1 is covered, kept, inert or
  reported (test). Three are reported: `emacs`, `helix` and `wezterm`. Helix and WezTerm are not
  installed. Emacs is, but Noctalia's output (`~/.config/doom/themes/noctalia-theme.el`) does
  not exist, so its template is not enabled; the doctor would name it if it were. Every
  community template in the catalogue read in phase 1 is covered (checked against the manifest).

### Review of phase 7 (fresh subagent, diff `f356b72..e643563`; fixed in "phase 7: review fixes")

12 findings, none critical. The first reviewer died on the usage limit and was started again.

**Fixed.**
1. A failed slot skipped the environment unset, so Umbriel could get `QT_QPA_PLATFORMTHEME`.
   - `after_release` now unsets before it runs the hooks, also when slots failed.
   - The guard unsets **first**, while its session still holds the lease, so a guard killed
     half-way leaves no variable behind.
   - 02 §5.6 has the new order.
2. A release that raised killed the guard for the rest of the session. The causes were the lease
   lock busy for 10 s, a full disk, or the theme lock. `give_back` now tries 4 times, 2 s apart,
   then reports `failed`.
3. A reused generation forgot its failed targets. The next session start then failed the whole
   take on the missing output.
   - Each generation now has `failed.json`, which `current()` loads.
   - `slot_specs` leaves out a target whose output is missing.
   - `apply` re-applies an unchanged generation that this session's lease does not carry yet.
4. `is-active` (Type=exec) proved only that `execve` succeeded. Now:
   - the guard writes `ok` once its pidfd is open;
   - `aptus-session` removes the old `guard.state` and waits up to 5 s for `guard.ready`;
   - `aptus-lease take` checks the same.
5. The guard could use up a change in logind's record while nothing was held yet, or while
   `loginctl` failed. Now only a conclusive check (lease held, sessions listed) uses it up.
6. An environment import that landed after the guard released is unset again, and the session
   goes on scope-only (`environment_step`).
7. A failing recover, or any exception in `start`, could leave Hyprland without a shell. Now
   `recover_step` catches everything, and `main` writes `session.json` and starts the
   supervisor whatever happened.
8. Lease mode now means `held` (`ops.holds`); a half-released lease is the guard's to finish.
   The doctor's message for one with a live owner names the guard and `aptus-lease release`,
   not recover.
9. The guard's bake retry takes the theme lock without waiting (`LockBusy`) and skips that tick.
10. INI anchors now count repeated headers. The random round trip now includes repeated
    headers (400 files, byte-identical).
11. `load` accepts target ids only as `[a-z0-9-]` path components. The build-directory write
    pattern (private 0700 directory, one atomic rename) is written down in 08 §4.
12. `aptus-lease update` acts only for the session that holds the lease. `release` stays the
    manual escape hatch (and uninstall's `release-lease`), documented in 02 §5.6.

**Checked.** 16 new tests, one or more per finding:
- guard: 6;
- session: 4;
- theme: 3;
- lease: 2, and the INI round trip now has repeated headers;
- doctor: 1.

`tests/run` is green: 335 unit tests, 167 QML tests, and qmllint with 0 warnings on 122 files.
All 16 e2e tests pass again in the nested Hyprland.

**Rejected.** None.

### Wave-2 review fixes (2026-11-11)

The findings of `/code-review high` on the wave diff (items 1–10) and of the security review
(item 11), each checked against the code first. Every fix has a test that failed before it
and passes after it (each run against the old file once).

| # | Item | Verdict | Fix · test |
|---|---|---|---|
| 1 | `ops.update` keeps the planned `after` of a failed write; after two failed updates release reports a false conflict | Real | After a failed write `_settle` reads the slot: `after` is the paint it carries (the previous one, writes are atomic), `after_prev` is cleared. · `test_failed_updates_are_no_conflict_at_release` |
| 2 | dconf `icon-theme` is written when the `icons` target's `when` holds, not when the themes exist; a failed build leaves GTK without its icon theme | Real | A `requires` key is written only while its target's output exists (`own.in_place`: both `aptus-icons-*` with `index.theme`), else it is only recorded. The session applies the required Own targets before the take (`apply.apply_required`), so the first login still selects them. 08 §6 and the `targets.toml` header say so. · `test_slot_specs` (extended), `test_the_icon_theme_key_names_only_a_built_theme` |
| 3 | An outside render applied by `Tokens._external` fires `requestApply`, so the apps get Config's colours back | Real (reproduced in the nested shell: gen 3 with Config's accent right after the outside gen 2) | `Tokens.applyingExternal` is true while `_external` applies; Theme asks for no apply then. · `tst_theme::test_an_outside_render_requests_no_apply`, e2e `test_an_outside_render_is_not_answered` |
| 4 | `applying` is cleared only when stdout ended and the process exited; a program that cannot start leaves `applying`/`busy` true | Real. Probe (a `qs -p` scratch config, offscreen, Quickshell 0.3.2): a missing binary only emits `runningChanged` (running false), no `started`, no `exited`, no `streamFinished`; a normal run emits `exited` before `runningChanged` | `onRunningChanged`: running off without an exit ends the run as failed ("aptus-theme could not be started", never a stale stdout); `_run` clears `_done`. · `tst_theme::test_a_program_that_cannot_start_ends_the_run`, `…_either_order` |
| 5 | `from_settings` reduces motion only for `on`, ignoring `auto` with GNOME animations off | Real | `auto` reads `gsettings get org.gnome.desktop.interface enable-animations` as `Motion.reduced` does (`gsettings` added to `system.TOOLS`; a fake under test). 08 §2 lists the input. · `test_inputs_reduce_motion_auto_follows_gnome` |
| 6 | `give_back` retries the whole release when something after `ops.release` raises; the retry finds no journal and skips the hooks | Real | Only `release_if_ours` is retried; `after_release` runs once and never raises (each of its two steps is logged on failure, the next still runs). · `test_a_failure_after_the_release_still_runs_the_hooks` |
| 7 | Every login writes every slot twice (take, then `apply_generation`'s update) and runs `bat cache --build` | Real | `ops.update` skips a slot that carries the planned paint (`unchanged`); `apply_generation(taken=…)` does not update the slots the take just wrote (their hooks still run, 02 §5.3 step 8); Own files that hold the rendered bytes are not rewritten; `bat cache --build` runs only when `themes.bin` is missing or older than its source (`own.bat_stale`, so a failed build is retried). A lease target whose slots all carry the paint is reported `applied`, with no hook. 02 §5.4 and 08 §6 updated. · `test_update_skips_a_slot_that_carries_the_paint`, `test_a_login_writes_each_slot_once`, `test_an_apply_writes_only_what_changed`, `test_own_bat_builds_only_a_changed_source` |
| 8 | `check_update` raises `InvariantError` and aborts the update loop midway | Real | A spec that does not match its slot is that slot's failure (`failed[id]`); the other slots are written and the generation is recorded. The `invariants` docstring says so. · `test_update_with_a_mismatched_spec_fails_only_that_slot` |
| 9 | Two flock managers with different re-entry keying, three `_signature()` copies, `_guard_active` repeating `guard.ready` | Real (duplication) | `lease/locks.exclusive` (re-entrant per thread) behind `ops.lock` and `render.lock`; `ops.signature(env)` replaces the three copies; `guard.active` is the unit check, `guard.ready` = state `ok` and `active`, `aptus-lease take` uses `active` (same refusal as before). · `test_lease_and_theme_lock_share_one_flock_helper` (the lease lock used to let a second thread in), `test_lease_cli_take_needs_a_running_guard`; the existing lock tests pass unchanged |
| 10 | About 12 `wip` commits and `S2 shared:` commits instead of one commit per phase | Accepted deviation | No history rewrite (already merged into `v2`). The wip commits were asked for by brief rule 9: reboots wiped `/tmp` twice during the stage. This fix round has wip commits for the same reason. |
| 11 | `builtin_tmux` runs `tmux -S` for every socket in `${TMUX_TMPDIR:-/tmp}/tmux-<uid>/` without tmux's own directory check | Hardening (no reportable vulnerability) | `hooks.tmux_sockets`: the directory must be a real directory (lstat, no symlink) owned by `getuid()` with `mode & 0o077 == 0`; each socket is owned by `getuid()` and not a symlink; otherwise nothing runs and the target is "next start". 08 §7 updated. · `test_hook_tmux_only_in_a_private_socket_dir` (symlinked directory, mode 0755, symlinked socket, another uid) |

**Login path, measured.** `session.start` in a temporary HOME. It used the unit-test fakes for
systemd-run, systemctl and loginctl, a shell `dconf` fake (about 1 ms a call, like the real
one), the real `bat` (writing only into the temporary HOME) and the real Papirus through the
test sysroot. There were six logins per tree; after the first, the generation is reused. The
scratch script is `.scratch-s2/login_timing.py` in the S2 worktree (not committed).

| | `bedcdf1` (before) | after |
|---|---|---|
| first login | 2070 ms (`apply_generation` 1001 ms) | 1785 ms (572 ms: bat build, icon themes) |
| logins 2–6, median | 2232 ms (2117–2288) | 1328 ms (1237–1431) |
| `apply_generation` at logins 2–6 | 898–937 ms | 75–78 ms |
| journal saves per login | 43 | 16 |

With the Python `dconf` fake of the unit tests (about 35 ms a call), the median of logins 2–5 went
from 3584 ms (41 `dconf` calls) to 2336 ms (25). Logins 2–6 still spend about 750 ms in the take
in this HOME. That time goes to the Python fakes (`loginctl`, `systemctl is-active`) and to the
fsync of the journal after each slot (02 §5.3 step 6). Neither changed here. Real numbers need a
real login.

**Checked.**
- `tests/run`: 347 unit tests (12 new), 172 QML tests (`tst_theme`: 3 new), qmllint with 0
  warnings on 122 files.
- `pytest tests/e2e`: 17/17 in the nested Hyprland (1 new).
- Each new test fails against the file as it was before its fix.

---

## S3 · Bar and notch

### Phase 1 · plan (2026-11-09)

**Goal.** The bar and the notch of surfaces/bar.md and surfaces/notch.md, complete for S3: the
workspace strip, the active window, the tray, the status cluster, the notification server with
toasts, the held queue and history, events, the OSD, the hardware keys of 05 §6, media, the compact
live activities (media, progress; the other four come from S7–S9 through the same host) with their
cards, the bar's states (fullscreen leave M-31 with the hot edge; quiet collapse wired to
`Focus.quietBar`, its reveal is S8's), the notch's rest, morph and arbitration (notch.md §9), and
the hand-offs of the S1 simplify pass (Hypr title events, eager `windows`, Frame shadow box, one
`normalise()` per change). Services filled: `Hypr`, `Notifications`, `Progress`, `Media`, `Audio`,
`Brightness`, `Power`, `Network`, `Bt` (status), `Privacy`, `Apps`; each sets `available` when it
works. Probes P-17 and P-20.

**Architecture decisions** (not spelled out in the spec):

1. **Logic in pure JS again** (S1 decision 1): `shell/services/js/notifications.js` (interruption
   policy of 05 §8, toast timeout, stack window, history trim, held summary, body markup
   reduction), `media.js` (active-player rule, time format), `hypr.js` (workspace records for the
   strip: ids per monitor in `used`/`fixed` mode, MRU app classes, labels, urgent, special),
   `levels.js` (glyph by level for battery, volume, Wi-Fi, brightness; OSD payloads; step maths),
   `shell/surfaces/bar/js/bar.js` (strip collapse at 40 %, title throttle, tray overflow, status
   items and their order, narrow-monitor rules), `shell/surfaces/notch/js/notch.js` (compact
   slots by priority within 480 px, toast countdown with pause/resume ≥ 2 s, passive timers,
   bulge size per state, pager). qmltestrunner tests them directly: `tst_notifylogic`,
   `tst_medialogic`, `tst_hyprmodel`, `tst_levels`, `tst_barlogic`, `tst_notchlogic`, plus
   `tst_glyphs` (every glyph name S3 uses exists as a ligature in MaterialSymbolsRounded).
2. **Who posts what.** Services post passive content through `SurfaceManager.post` (they already
   own the decision): `Notifications` toasts (key `n:<id>` so `replaces_id` updates in place; the
   stack toast is the shown entry updated in place), `Audio`/`Brightness`/`Hypr` the OSD (key =
   OSD kind, one OSD per kind; skipped while the Deck is open on that monitor, notch.md §8),
   `Media` the event "Nothing to play", `Power` the battery toasts (warn once ≤ 15 %, crit until
   plugged, priority 2). The **Notch** is the presenter: it shows `passiveTop`, runs the toast
   countdown (pauses on hover and while an OSD or anything else covers it; resumes with ≥ 2 s),
   dismisses an OSD 1 200 ms after its last `born`, an event 1 600 ms after it shows, and a pinned
   card after 8 s without the pointer (the `rules.js` TODO moves into the Notch; `rules.js` only
   loses its TODO comment).
3. **Interruption policy lives in `Notifications`** (05 §8): low → Today + unread dot; normal →
   toast, unless DND, focus or a fullscreen window on the active monitor holds it (allowlisted apps
   override DND and focus); critical → toast with priority 2, no timeout; a progress hint → a
   `Progress` item until it completes (then a toast). Held notifications go to Today unread and are
   summarised in one toast when the holding condition ends ("7 notifications while you were
   focused" / "… during Do not disturb" / "… while in fullscreen"); the summary opens Today. The
   toast payload carries everything the Notch draws (`appName`, `appIcon`, `summary`, body reduced
   to bold/italic/links, `image`, `actions` ≤ 3, `critical`, `timeout`, `stack`), and the Notch calls
   back `Notifications.activate(id, action)`, `dismiss(id)`, `reply(id, text)`, `muteApp(app)`.
   History is plain records (newest first), persisted to `Paths.notificationsState` 2 s debounced,
   trimmed by `notifications.historyMax`/`historyDays`; live `Notification` objects stay tracked
   for actions while the record lives (`persistenceSupported`).
4. **Notch host.** One `Notch` per monitor (full monitor size, input via `maskItem`): the rest
   group (clock with `RollingDigits`, date after the clock, unread dot), compact slots left/right of
   the clock (shared element M-05), one bulge (`BulgeSpec`, dock `top`, centred, width/height on
   `spring.notch`, coves 0 → 14 over the first 120 ms) whose content is a crossfading stack of
   toast/OSD/event/card/mode content (old out 110 ms, new in from 60 ms; notch.md §10). Interactive
   modes load from `modeComponents` with `active`, `registerBack`/`unregisterBack`, `takesClock`,
   `clockRect` and the scrim. A pinned card closes on Esc (the shell's Esc ladder: `top` is the
   card), after 8 s without the pointer, and on a click outside: while a card is pinned the Notch's
   `maskItem` covers the monitor below the bar band and a catcher closes the card and replays focus
   to the window under the pointer (07 §5 keeps cards out of the shell-wide away catcher). Toasts
   and cards show on the active monitor only; compact activities on every monitor (05 §7).
5. **Bar.** `Bar` lays out the zones of bar.md §2 around `notchWidth`: `WorkspaceStrip`
   (`WorkspacePill` ×n, accent capsule M-02 with lead/trail edges and `spring.snappy` width, urgent
   nudge M-36, scratch pill, icon collapse at 40 %, interactions of §3), the overview button,
   `ActiveWindow` (M-03, 250 ms throttle above 4 changes/s, window menu, middle close, wheel
   cycle), `Tray`/`TrayItem` (overflow menu, DBusMenu through `QsMenuOpener` into the aptus `Menu`
   model, attention dot), `StatusCluster` with `StatusItem`s (M-04 width open/close, click → Deck
   `{section}`, or `{page}` when `deck.openPages`; wheel/middle/right actions of §6), tooltips via
   the component library. Quiet collapse (M-31b) follows `Focus.quietBar` (S8 sets it; the reveal
   on hover is S8's, marked `TODO(S8)`). Narrow monitors (< 1280 px): date hidden, title ≤ 240,
   tray ≤ 2.
6. **Hypr.** `windowtitle`/`windowtitlev2` no longer refresh; the title is patched from the
   `windowtitlev2` payload (`address,title`) into the window record. `windows` is rebuilt only when
   `toplevels` changes, cheaply (no per-window bindings). New: `workspaces` records `{ id, name,
   label, monitor, windows, apps, urgent, special, active, focused }`, `specialOpen` per monitor,
   `urgent` (from `urgent` events, cleared when the workspace is shown), `submap`, `screencast`,
   the focus history for MRU app order, workspace names from `Paths.workspacesState` applied with
   `renameWorkspace`, `activelayout` → layout OSD. The `fixed` strip follows
   `auto-workspace-monitors.sh`: eDP-1 alone holds 1–10; with an external monitor 1–5 are
   external, 6–10 eDP-1 (bar.md §3). The urgent toast "<app> needs attention on <ws>" goes to the
   active monitor when that workspace is not visible.
7. **Caps Lock OSD.** Hyprland has no Caps Lock event; the stubs show `hl.get_devices()` with
   `caps_lock` and that `hl.bind` takes a Lua function. A `Caps_Lock` bind (`locked`, `release`,
   `non_consuming`, `ignore_mods`) reads the main keyboard's state and dispatches
   `aptus:capslock-on`/`-off`, so no process forks per keypress. Shared change (binds.lua,
   Shortcuts.qml, 05/07/09 spec lines), checked in phase 5.
8. **Safety of hardware and buses** (brief): under `Paths.test` `Audio` never connects to
   PipeWire: it uses an in-memory sink/source double with the same shape (volume, muted, name)
   and `Privacy` reports nothing (screencast still from Hyprland); the PipeWire backend is a
   `Component` inside `Audio.qml` instantiated only outside tests, so nothing touches the real
   graph. `Brightness` reads `$APTUS_SYSFS` (default `/sys`) and, under `APTUS_TEST` without
   `APTUS_SYSFS`, has no backlight and no LED; it writes only through `brightnessctl` from `PATH`
   (`-d <device> set <n>`), and re-reads after its own write (sysfs has no inotify). The e2e tests
   build a fake sysfs tree and a fake `brightnessctl` in the test's own folder and start the
   nested Hyprland with them (`tests/e2e/test_s3*.py` builds them; `nested.py` gets a minimal
   `env` hook in a shared commit if it needs one). `Network`/`Bt` only read in tests (toggles
   refused under `Paths.test`). Media keys in tests act on `tests/e2e/fake_mpris.py` (system
   `python3` + `gi`), started inside the nested session (`Nested.exec`), so on its private bus.
9. **Frame** (hand-offs): no whole-frame opacity under a fullscreen window: the band and line
   slide out and fade, the bulges stay drawn so the notch (critical toast, OSD) shows above a
   fullscreen window; the drawer shadow blurs only the bodies' bounding box plus the blur radius;
   `bulge.js` gets `normalised` input so `framePath`/`bodiesPath` share one `normalise()` per
   change (`Bulge.qml` computes it once).

**Files** (new unless noted):

| Area | Files |
|---|---|
| bar | `shell/surfaces/bar/{Bar (filled),WorkspaceStrip,WorkspacePill,ActiveWindow,Tray,TrayItem,StatusCluster,StatusItem}.qml`, `bar/js/bar.js`, `bar/qmldir` |
| notch | `shell/surfaces/notch/{Notch (filled),RestGroup,CompactSlot,Toast,Osd,EventLine,MediaActivity (filled),MediaCompact,MediaCard,ProgressActivity (filled),ProgressCompact,ProgressCard}.qml`, `notch/js/notch.js`, `notch/qmldir` |
| frame | `shell/surfaces/frame/Frame.qml` (fullscreen fade, shadow box) |
| services | `Hypr`, `Notifications`, `Progress`, `Media`, `Audio`, `Brightness`, `Power`, `Network`, `Bt`, `Privacy`, `Apps` (filled); `shell/services/js/{notifications,media,hypr,levels}.js` |
| assets | `shell/assets/sounds/chime.oga` (for S8's timers and focus, if an encoder is installed; else noted) |
| tests | `tests/qml/tst_{notifylogic,medialogic,hyprmodel,levels,barlogic,notchlogic,glyphs}.qml`, `tests/e2e/test_s3_{bar,notch,keys,notifications,monitors}.py`, `tests/e2e/fake_mpris.py`, `tests/e2e/fakehw.py` (sysfs tree, `brightnessctl` fake) |
| probes | `design/probes.md` P-17, P-20 |

**Shared changes expected** (each its own `S3 shared: <file>: <why>` commit, smallest change):
`shell/windows/MonitorShell.qml` (Notch gets `hide: frame.hide` and the hot-edge reveal so it can
stay above a fullscreen window); `shell/components/Activity.qml` (`middleClick()` and
`menuTriggered(row)` hooks the notch calls, notch.md §4); `shell/core/js/rules.js` (TODO(S3)
comment removed: the pinned-card timeout lives in the Notch); `shell/core/js/bulge.js` +
`shell/components/Bulge.qml` (one `normalise()` per change); `hypr/binds.lua` +
`shell/registry/Shortcuts.qml` (Caps Lock OSD shortcuts) with 05/07/09; `shell/registry/Ipc.qml`
(S3 service summaries in `shell state` for the e2e tests); `shell/config/settings-schema.json` +
10-settings (`bar.clock.showDate` says "before the time"; bar.md and notch.md put the date after
the clock: the surfaces are right). Anything else found later is logged here.

**Risks.** (a) Material Symbols axis animation cost (P-17): measured; fallback is the crossfade
Glyph already does for name swaps. (b) Quickshell's `NotificationServer` and `replaces_id`: the
object is updated in place without a new signal, so the service listens to its property changes.
(c) The tray's DBusMenu in an aptus `Menu`: `QsMenuOpener` children are asynchronous; submenus
are opened lazily. (d) The bulge spring on every frame rebuilds the frame path (S1 risk a): frame
times measured under toasts and OSD bursts. (e) Two monitors: Notch instances per monitor share
the singletons; the active-monitor rules for toasts/cards are in `rules.js` already. (f) The fake
MPRIS player and `notify-send` need the nested bus address: they run through `Nested.exec`.
(g) Under a fullscreen window the frame no longer fades as a whole; the S1 Frame test and M-31
screenshots are re-checked.

**Checks (end of S3).** `tests/run` green (pytest, qmltestrunner incl. the new logic tests,
qmllint 0 warnings); `pytest tests/e2e` green incl. `test_s3_*`: keys → action + OSD (volume and
mute on the double, brightness on the fake sysfs, keyboard light, mic, Caps Lock, media on the fake
player, "Nothing to play"), notifications with `notify-send` on the nested bus (low/normal/critical,
replaces-id, stack, held under DND via the `Dnd` stub's state, history), Ipc `notch toast`,
fullscreen leave/hot edge, a headless output added and removed with a toast and a card open;
screenshots at 1920 × 1080 (bar dark and light, toast, OSD, compact activity and card) compared
with bar.md §2 and notch.md; budgets of 07 §12 (RSS, idle CPU and wakeups, frame times during
toast/OSD/card morphs) measured; `hyprctl configerrors` empty; no shell-log line above `info`.

### Phase 2 · structures (2026-11-09)

**Done** (types, properties, signals and record shapes only; nothing wired, nothing built):
- Record shapes as header comments of the new pure-JS libraries: `services/js/notifications.js`
  (history record, policy context, decision, toast payload, stack), `media.js` (player summary,
  the active-player rule), `hypr.js` (window, workspace and strip records; the `fixed`
  assignment of `auto-workspace-monitors.sh`, read-only from `~/.config/hypr/scripts`),
  `levels.js` (OSD payload, status glyph), `surfaces/bar/js/bar.js` (status item and input,
  title throttle), `surfaces/notch/js/notch.js` (layer, view, countdown, slot assignment).
- Bar types: `WorkspaceStrip`, `WorkspacePill` (scratch is a pill with `scratch`),
  `ActiveWindow`, `Tray`, `TrayItem`, `StatusCluster`, `StatusItem`; `Bar` gains `quiet` and
  `narrow`; `bar/qmldir` lists them.
- Notch types: `RestGroup`, `CompactSlot`, `NotchLayer` (one content in the bulge, the 110/60 ms
  crossfade), `Toast`, `Osd`, `EventLine`, `ActivityCard` (card frame + pager), `MediaCompact`,
  `MediaCard`, `ProgressCompact`, `ProgressCard`; `MediaActivity`/`ProgressActivity` get their
  id, slot and source properties; `Notch` gains `hide`, `view` and its private state (layers,
  hover card, countdowns, OSD/event timers, activity objects, slots, mode); `notch/qmldir`.
- `Frame`: `shape` (one normalised bulge set) and `shadowBox`.
- Services: `available` on Hypr, Progress, Media, Audio, Brightness, Power, Network, Privacy,
  Apps (Notifications had it; `Bt.available` keeps its S1 meaning "an adapter exists");
  Hypr `screencast`, `layout`, `workspaceNames` and the workspace record documented; Notifications
  `holding`, `muted` and its private maps; Audio `sourceName`, `testDouble`; Brightness `sysfs`,
  device names, `max`, `raw`; Power `pluggedIn` and the battery-toast state; Media `pausedSince`;
  Apps' class cache.
- Test fakes: `tests/e2e/fakehw.py` (`FakeHardware`), `tests/e2e/fake_mpris.py` (`PlayerState`).

**Changes to the plan found while writing.**
- `Audio`'s test flag is `testDouble` (`double` is a QML value-type name).
- The pinned/hover card frame is its own type (`ActivityCard`) so activity cards of other stages
  only draw their content; the host sets `monitorName`, `activity` and `pinned` on the card item
  when it has them (documented in phase 3 on `Activity.qml`'s `card`, a shared file).
- No shared file changes yet: shared changes are made complete in their own commits when they
  are needed (phase 5/7), not split over phases.

### Phase 3 · signatures (2026-11-09)

**Done** (placeholder bodies throw `not implemented` / `raise NotImplementedError`; nothing calls
them yet; existing S1 stub bodies untouched):
- `services/js/notifications.js`: urgency constants, `CRITICAL_PRIORITY`, `MUTE_MS`, fallbacks,
  `HELD_WHILE`, `KEEP_TAGS`; `makeRecord`, `decide`, `isAllowlisted`, `isMuted`, `toastTimeout`,
  `toastPayload`, `stackStep`, `stackPayload`, `heldPayload`, `reduceMarkup`, `plainText`,
  `progressOf`, history `addToHistory`/`trimHistory`/`markRead`/`markAllRead`/`removeRecord`,
  `unreadInfo`, `serialise`/`parse`.
- `media.js`: `pickActive`, `isIgnored` (time texts reuse `format.js` `clockDuration`).
- `hypr.js`: `INTERNAL`, `SCRATCH`; `fixedIds`, `workspaceRecords`, `appsOf`, `labelOf`,
  `stripFor`, `neighbour`, `parseTitleEvent`, `patchTitle`, `bumpFocus`, `isShown`.
- `levels.js`: glyph tables (`BATTERY` 8 steps, `WIFI` 4, `VOLUME`, `GLYPHS`); `batteryGlyph`,
  `volumeGlyph`, `networkGlyph`, `brightnessGlyph`, `step`, OSD payloads for volume, mic,
  brightness, keyboard light, Caps Lock, layout.
- `bar/js/bar.js` (imports `format.js`): `STATUS_ORDER`, `WINDOW_GLYPHS`; `statusItems`,
  `batteryTooltip`, `collapseLevel`, `noteTitleChange`/`titleDelay`, `trayLayout`, `deckArgs`,
  `workspaceTooltip`, `windowGlyphs`, `windowMenu`, `pillMenu`, `isNarrow`.
- `notch/js/notch.js` (imports `format.js`): `viewOf`, `keyOf`, `nextLayers`, `dropLayer`,
  `assignSlots`, `toastHeight`, `eventWidth`, countdown `Start`/`Pause`/`Resume`/`Left`,
  `pagerStep`, `longDate`.
- Services: Hypr (`stripFor`, `workspace`, `setWorkspaceName`, `moveWorkspaceToMonitor`,
  `closeWorkspaceWindows`, `togglePin`, `moveToMonitor`, `sendToScratch`, `cycleFocus`,
  `showCapsLock`, private `_onTitle`, `_onUrgent`, `_rebuildWindows`, `_rebuildWorkspaces`,
  `_loadNames`), Notifications (`activate`, `dismiss`, `reply`, `muteApp`, `markRead`,
  `markAllRead`, `remove`, `clearAll`, `toastGone`, private `_arrive`, `_receive`, `_toast`,
  `_releaseHeld`, `_changed`), Progress (`fromRecord`, `remove`), Media (`_rebuild`,
  `_noteState`), Audio (`_osd`), Brightness (`_read`, `_write`, `_osd`), Power
  (`_checkBattery`), Apps (`nameFor`, `entryFor`).
- Bar: WorkspaceStrip (`_go`, `_moveHere`, `_menu`, `_wheel`, `_placeCapsule`), WorkspacePill
  (`nudge`), ActiveWindow (`_changed`, `_show`, `_menu`, `_menuTriggered`), Tray
  (`_overflowMenu`), TrayItem (`openMenu`), StatusCluster (`_open`, `_wheel`, `_middle`,
  `_right`). Notch: Notch (`_sync`, `_layerGone`, `_openCard`, `_closeHoverCard`,
  `_dismissEntry`, `_toastActivated`/`Dismissed`/`Menu`, `_activityMenu`, `_countdownTick`,
  `_modeEntered`/`_modeLeft`), RestGroup (`_refresh`, `_menu`, `_menuTriggered`), Toast
  (`openReply`, `closeReply`), ActivityCard (`_setUp`), MediaActivity (`middleClick`,
  `menuTriggered`), ProgressActivity (`menuTriggered`).
- Python: `fakehw.BRIGHTNESSCTL`, `FakeHardware.build/backlight_value/kbd_value`;
  `fake_mpris.Player` (`metadata`, `call`, `get_property`, `changed`), `main`.
- Test skeletons (`skip("phase 7")`): `tests/qml/tst_{notifylogic,medialogic,hyprmodel,levels,
  barlogic,notchlogic,glyphs}.qml`, `tests/e2e/test_s3_{keys,notifications,bar,monitors}.py`
  (the planned `test_s3_notch` is folded into `bar` and `notifications`).

**Shared commits** (separate, see the final list): `S3 shared: shell/components/Activity.qml`
(`middleClick()` / `menuTriggered(row)` no-op hooks; the card contract comment: the Notch sets
`activity`, `monitorName`, `pinned` on the created item when it declares them; the Notch adds
"Open in Today" to every activity menu itself) and `S3 shared: shell/core/MonitorState.qml`
(the passive payload comment points at S3's toast and OSD shapes; found by the phase-2 review).

**Reported.** Reuse instead of new helpers: `format.js` already has `clockDuration` (media
times), `duration` (battery tooltip), `dateLong` + `isoWeek` (the clock tooltip), so
`formatTime`, `remainingText`, `durationText` and `isoWeek` were dropped from the new
libraries while writing. Every nested session needs the fake backlight (the brief's safety
rule, and e2e tests share one session per pytest run, so a per-module fixture would come too
late): planned as `S3 shared: tests/e2e/nested.py` (the harness builds `FakeHardware` into its
temporary root and passes `APTUS_SYSFS` and the fake `PATH` to the nested Hyprland).

### Review of phase 2 (fresh reviewer, diff `4278cdb..23e617c`)

It arrived while phase 3 was being written; the structure fixes follow phase-2 rules and are
committed separately ("phase 2: review fixes"), the fake player's fields went into phase 3's file
rewrite.

| # | Finding | Result |
|---|---|---|
| 1 | no logic, wiring or bodies in the phase | — |
| 2 | `NotchLayer.layer` shadows the FINAL `Item.layer` (qmllint, and Qt refuses to load it) | fixed: `record` |
| 3 | MonitorState's payload comment says `toast { notification }`, `osd { kind, value, label, device }` | fixed in `S3 shared: shell/core/MonitorState.qml` (points at the S3 shapes; the result-card variant stays and is notch.js view kind `result`) |
| 4 | `Notch._eventShown` is an `int` holding ms | fixed: `_eventId` (int) + `_eventShownAt` (real) |
| 5 | `Toast.replying` readonly but set by the toast itself | fixed: writable |
| 6 | bar.js battery input names differ from `Power` | fixed: the input uses the services' names |
| 7 | device-change detection specified twice (poster and `Osd._lastDevice`) | fixed: the poster owns it (`Audio._osdSink`/`_osdSource`), `Osd` only times the 1 s |
| 8 | `Bt.available` means "an adapter exists", unlike the other services | rejected: Ipc guards no Bt function, S5 builds on the S1 meaning; the bar reads `available && enabled` |
| 9 | Brightness has no monitor for the OSD | rejected: the brightness OSD goes to `hypr.js INTERNAL` (eDP-1) when it is connected, else the active monitor; no state needed |
| 10 | no `nameFor` for empty titles and tooltips | done in phase 3 (`Apps.nameFor`, `bar.js workspaceTooltip`) |
| 11 | nothing models `bar.title.show` | rejected: wiring (Bar shows the title only when the setting is on and not quiet), no structure |
| 12 | fake player lacks cover, shuffle/loop support, a no-metadata mode | fixed in phase 3 (`art_url`, `shuffle`/`loop_status` with `None` = unsupported, `bare`) |
| 13 | plan says `Bulge.qml` normalises once, structure puts `shape` on Frame | the structure holds: Frame computes `shape` once and both Bulge items take it through a new `shape` input (shared change, phase 7) |
| 14 | `Notch._osdBorn` repeats the entry's `born` | fixed: removed (the OSD timer runs from `born`) |
| 15 | `Notch._mode` repeats `monitor.notch` | fixed: comment says it is the mode whose back handler is registered, also while it fades out |
| 16 | duplicate placeholders (`pillRects`, `hovered`) | fixed: comments name the source (strip coordinates mapped by Bar; `Notch._bulgeHovered` drives timing) |
| 17 | right-click signals named three ways | fixed: `rightClicked(real x, real y)` everywhere |
| 18 | `Tray.maxItems: 3` duplicates the setting's default | fixed: `0`, the Bar binds `bar.tray.max` / `narrowTrayMax` |
| 19 | `RestGroup.unreadAccent` vs `Notifications.unreadAllowlisted` | fixed: `unreadAllowlisted` |

### Review of phase 3 (fresh reviewer, diff 23e617c..76dc96d)

| # | Finding | Result |
|---|---|---|
| 1 | Network, Bt, Privacy without signatures; no poster for the S3 events (Bluetooth device, Wi-Fi off, Charging) | Fixed: new `services/js/status.js` (`privacyKind`, `privacy`, `vpnFrom`, `btConnectedEvent`, `chargingEvent`, `wifiOffEvent`, `MIC_CLASS`, `CAMERA_CLASSES`, `EVENT_GLYPHS`) with `tst_statuslogic`; `Privacy._rebuild`, `Network._readVpn`/`_wifiChanged`, `Bt._deviceConnected`, `Power._pluggedChanged` |
| 2 | notch.js lacks the bulge size per state and the passive timers | Fixed: `bulgeSize(kind, payload, measured, tokens)` replaces `eventWidth`; `dueEntries(passive, shown, eventShownAt, pinnedSince, now, timing)` covers the OSD collapse (after `born`, shown or not, so an OSD posted under a mode never shows late), the event time and the pinned-card timeout; `Notch._expire()` runs it. The hover 300/400 ms stay with CompactSlot's rest timer and the Notch's leave timer (`_closeHoverCard`) |
| 3 | Menu trigger handlers missing | Fixed: `WorkspaceStrip._menuTriggered(record, row)`, `Tray._overflowTriggered(row)`, `TrayItem._rows(entries)` + `_menuTriggered(row)`, `Notch._toastMenuTriggered(entry, row)`, `Notch._activityMenuTriggered(activity, row)` |
| 4 | Hypr: no handlers for `activespecial`, `screencast`, `activelayout`, `activewindowv2`; layout OSD caller; scratch toggle; Rename… UI | Fixed: `_onActiveWindow`, `_onActiveSpecial`, `_onScreencast`, `_onLayout` (posts the layout OSD), `toggleScratch()`, `hypr.js splitEvent`. Rename…: the bar never takes the keyboard (05 §2), so the pill menu opens the overview with `{ workspace, rename: true }` for its F2 rename (S6 hand-off, noted in `_menuTriggered`) |
| 5a | Pinned card: click outside has no signature | Fixed: `Notch._outsideClicked(x, y)` |
| 5b | Hot edge without signature | Rejected: S1 built it in `MonitorShell` (`barInput`, 2 px, `pushTimer` with `fullscreen.hotEdgePush`, `revealed` until the pointer leaves); S3 only passes `hide` to the Notch (shared change listed in phase 1) and tests it (`test_hot_edge_reveal`) |
| 6 | Notifications: sender close, policy context, system toasts, window of an app | Fixed: `_senderClosed(id)`, `_context()`, `notifications.js systemToast(title, body, glyph, critical, timeout)`, `Hypr.windowForApp(desktopEntry, appName)`. The hold watch is wiring (`holding` binding → `_releaseHeld`, a phase-4 marker) |
| 7 | The "Deck open → no OSD" rule split over four posters | Partly: only volume, mic and brightness have Deck sliders (deck.md §4), so the rule concerns `Audio._osd` and `Brightness._osd`; `levels.js deckReplaces(kind)` holds which kinds, both ask it. Caps Lock, layout and keyboard light keep their OSD |
| 8 | Menu comments contradict the Activity contract; Cancel not in the progress menu | Fixed: MediaActivity's own row is Hide until it changes; ProgressActivity has no own rows (its `menuTriggered` signature removed, the base default stays); Cancel is on the card |
| 9 | `MUTE_MS` literal; `CRITICAL_PRIORITY` duplicates rules.js | Rejected: tokens.json holds the visual language and surface timings; the one hour is part of the menu text "Mute *App* for 1 hour" and belongs next to it. `rules.js` is shared and states the threshold in prose; `tst_notifylogic.test_critical_priority_passes_over_fullscreen` pins that a `CRITICAL_PRIORITY` toast passes `rules.arbitrate` over a fullscreen window |
| 10 | Media: ignore applied twice; card seek/shuffle/loop; lastActive on control | Fixed: `pickActive(players)` (ignored players never reach it; `_rebuild` filters with `isIgnored`); `Media.seek`, `toggleShuffle`, `cycleLoop`, `_touch(player)` |
| 11 | Superfluous: `hypr.js isShown`, `sendToScratch`, `bar.js isNarrow`, `notch.js eventWidth`, `batteryTooltip` | Fixed the first four (`isShown` → the record's `active`; `sendToScratch` → `moveToWorkspace(address, SCRATCH)`; `isNarrow` → `titleWidth(available, narrow, tokens)`, the bar.md §2/§9 title rule; `eventWidth` → `bulgeSize`). Rejected `batteryTooltip`: it is the one tooltip with logic (two durations, profile), tested on its own |
| 12 | Rule deviations: Activity `{}` defaults; `__main__`; empty `BRIGHTNESSCTL`; fake_mpris `set_property`/`Seeked` | Activity's `{}` bodies are the base defaults (a throw would break every activity without own handlers), so they are complete, not placeholders; `__main__` stays. Fixed: `fakehw.brightnessctl_script()` replaces the empty constant; `Player.set_property`, `Player.seeked` |
| 13 | Test skeletons missing (held under DND, privacy, no OSD under Deck/mode, budgets) | Fixed: `test_held_under_dnd_then_summary`, `test_sender_close_removes_the_toast`, `test_toast_ways_out`, `test_no_osd_while_the_deck_or_a_mode_is_open`, `test_hover_card_opens_and_collapses`, `test_privacy_reports_nothing_under_test`, new `test_s3_budgets.py`; QML `test_bulge_sizes`, `test_due_entries`, `test_split_event`, `test_title_width`, `test_deck_replaces`, `test_system_toast` |

Checked after the fixes: `tests/lint.sh` 146 files, 0 warnings. The notch states of the plan's
`test_s3_notch.py` live in `test_s3_bar.py` (one nested session for bar and notch states).

### Phase 4 · TODO markers (2026-11-09)

**Done.** `TODO(phase)` markers (94 in `shell/`) at every place of the owned code that changes:
the services (`Hypr`: eager `windows` and the title refresh of the S1 hand-off, the raw-event
routing to `_onTitle`, `_onUrgent`, `_onActiveSpecial`, `_onScreencast`, `_onLayout`,
`_onActiveWindow`, the names FileView and the first rebuild; `Notifications`: server, tracked
instantiator with replace and sender close, state file, `holding`, `inject`; `Progress`, `Media`,
`Audio` with its test double and the PipeWire backend behind a LazyLoader, `Brightness` with the
sysfs root and the brightnessctl writes, `Power`, `Network` with the nmcli read, `Bt`, `Privacy`,
`Apps`), `Frame` (one `shape`, `shadowBox`, no whole-frame opacity, the MultiEffect over the
box), `Bar` (zones, `quiet`, `narrow`, `pillRects`), every new bar and notch component (its
readonly bindings and its drawing), `Notch` (bulge, clock rect, rest width, mask item, view,
slots, the content tree and timers) and the two activities. The S1 markers `TODO(S3)` in
`Notch.qml` and `rules.js` stay until phase 7.

**Shared change points** (not marked in the shared files; each becomes its own `S3 shared:`
commit in phase 7, smallest change):

| File | Change |
|---|---|
| `shell/windows/MonitorShell.qml` | `Notch { hide: frame.hide }` |
| `shell/core/js/rules.js` | the `TODO(S3)` comment goes (the pinned-card timeout is the Notch's `dueEntries`) |
| `shell/core/js/bulge.js`, `shell/components/Bulge.qml` | a `shape` input (normalised once by Frame), so `framePath`/`bodiesPath` do not normalise again |
| `hypr/binds.lua`, `shell/registry/Shortcuts.qml` (+ 05 §6, 07, 09 lines) | Caps Lock bind with a Lua function → `aptus:capslock-on`/`-off`; routes `capslock-on`/`-off` → `Hypr.showCapsLock` (probe in phase 5) |
| `shell/registry/Ipc.qml` | S3 service summaries in `shell state` (audio, brightness, media, notifications, hypr workspaces) for the e2e tests |
| `shell/config/settings-schema.json` + `design/10-settings.md` | `bar.clock.showDate` "after the time" |
| `tests/e2e/nested.py` | build `FakeHardware` for every nested session (APTUS_SYSFS, PATH with the fake brightnessctl) |
| `design/probes.md` | P-17, P-20 |

**Checked.** `tests/lint.sh`: 146 files, 0 warnings. No body, type or signature changed in
this phase (the diff adds comments only).

### Review of phase 4 (fresh reviewer, diff d485811..55bf77e)

Gaps of earlier phases found by the review are filled with that phase's rules (structures and
signatures only, marked [2] / [3]); markers with phase-4 rules.

| # | Finding | Result |
|---|---|---|
| 1 | The inline reply cannot get the keyboard (`MonitorState.keyboard` is mode or pinned card only) | Fixed without touching rules.js: [2] `Notch.wantsKeyboard` (the shown toast's `replying`), shared change `MonitorShell` (`keyboardFocus` also while `notch.wantsKeyboard`); Esc is handled by the field itself, not the Esc ladder; spec fix 05 §2 (toasts never take the keyboard, except the open reply field) |
| 2 | No handler for `Toast.replied` | Fixed: [3] `Notch._toastReplied(entry, text)` |
| 3 | NotchLayer has no inputs for what it loads; no "result" kind | Fixed: [2] `monitorName`, `payload`, `component`, `args`, `activities`, `pinned`; the loader marker names result cards |
| 4 | Mode host and card contracts not wired | Fixed: markers for args/notchSerial, active, closeRequested, clockRect, takesClock (M-20), scrim, sizeSpring; result card closeRequested/hovered; ActivityCard picked |
| 5 | Unread dot colours wrong | Fixed: `ink.sec`, `accent` when allowlisted |
| 6 | `bar.clock.format` does not exist | Fixed: HH:mm via format.js time |
| 7 | Quiet and narrow do not reach the date; RestGroup has no introProgress | Fixed: [2] `Notch.quiet`, `Notch.narrow` (shared change MonitorShell passes the Bar's); showDate = setting && !narrow && !quiet; the Notch fades the rest group with introProgress |
| 8 | `notch.hoverExpand` ignored | Fixed in the CompactSlot wiring marker |
| 9 | Compact slots during a mode and under fullscreen | Fixed in the `_slots` marker (none under a mode; only recording under `hide`) |
| 10 | maskItem under `hide` would swallow clicks over a fullscreen window | Fixed in the marker |
| 11 | Refresh results update `lastIpcObject` in place; the model changes only on add/remove | Fixed: rebuild on `lastIpcObjectChanged`, coalesced (checked in phase 5) |
| 12 | PwNode has no state; camera "in use" undetectable | Fixed: a camera is in use while its Video/Source has an Active link group (`Pipewire.linkGroups`); status.js node field `linked` replaces `running` [2] |
| 13 | `extraHints ["value"]` needed for the progress hint | Fixed in the server marker |
| 14 | Images not cached | Fixed: [3] `Notifications._cacheImage(record, live)` into `Paths.notifCache` |
| 15 | `serverActive` has no source; doctor fallback | Marker: a one-shot GetServerInformation call. The doctor check is the P-20 fallback only; decided after the probe |
| 16 | Record has no hold reason | Fixed: [2] record field `held` |
| 17 | M-36 nudges the battery at critical | Fixed: [2] `StatusItem._nudge`, `_lastNudge`, [3] `nudge()`, marker in StatusCluster |
| 18 | Media fallbacks without metadata | Fixed: app icon on `raised`, the player's name as title |
| 19 | `_hiddenTrack` per monitor | Fixed: [2] `Media.hiddenTrack`, `Media.hidden`; [3] `Media.hideUntilChanged()`; removed from MediaActivity |
| 20 | "a key step unmutes" not in the spec | Fixed: dropped (the spec is the source) |
| 21 | "Nothing to play" only for XF86AudioPlay | Fixed: toggle only |
| 22 | RestGroup clockRect comment vs marker | Fixed: item coordinates, the Notch maps |
| 23 | Brightness is lazy; the first key finds no device | Accepted: shared change `shell/shell.qml` (Brightness in the eager services list) |
| 24 | Spec/shared list incomplete | Fixed: list below |
| 25 | Bar marker lacks window/fallback/introProgress/primary tray monitor | Fixed |
| 26 | WorkspaceStrip wiring incomplete | Fixed |
| 27 | `CompactSlot.hovered` marker | Fixed |
| 28 | `inject` without `Paths.test` guard | Fixed in the marker |
| 29 | UPower percentage 0..1 | Fixed in the marker |
| 30 | 100 ms polling; "40 %" literal; long markers | Fixed: single-shot timers at the deadline; `stripMaxWidthFraction`; Notch and Notifications markers split per change point |
| 31 | windowtitlev2 named twice in Hypr | Rejected: two change points (leave the refresh list, route to `_onTitle`) |
| 32 | `keepOnReload false` undecided | Decided: `true` (a dev reload keeps the server and the live objects, so actions of shown toasts keep working) |

**Shared change points, complete list after this review** (each its own `S3 shared:` commit):
`shell/windows/MonitorShell.qml` (Notch `hide`, `quiet`, `narrow`; `keyboardFocus` also while
`notch.wantsKeyboard`), `shell/shell.qml` (Brightness eager), `shell/core/js/rules.js` (TODO(S3)
comment), `shell/core/js/bulge.js` + `shell/components/Bulge.qml` (shape), `hypr/binds.lua` +
`shell/registry/Shortcuts.qml` (Caps Lock), `shell/registry/Ipc.qml` (summaries),
`shell/config/settings-schema.json` + `design/10-settings.md` (showDate wording),
`tests/e2e/nested.py` (fake hardware), `design/probes.md`. Spec lines: 05 §2 (reply field takes
the keyboard), 05 §6 / 07 / 09 / notch.md §11 (Caps Lock through a bind and `hl.get_devices()`,
no Keyboard service), 07 §6 (Brightness: `APTUS_SYSFS`, re-read after own writes, no watch),
bar.md §8 (`activespecialv2`; camera = a Video/Source with an active PipeWire link).

Checked after the fixes: `tests/lint.sh` 146 files, 0 warnings.

### Phase 5 · probe (2026-11-09/10)

**What was done.** The whole stage was implemented once on the throwaway branch `s3-probe`
(3fc86e6, kept as the reference for phase 7): the JS logic, all eleven services, every bar and
notch component, the Frame change, the MonitorShell and `shell.qml` wiring, the fake MPRIS player.
It ran in the nested session (one 931×1002 output plus a headless 1920×1080 one), driven over
`hyprctl -i`, `notify-send`/`gdbus` inside the session, the fake player and `grim`.

**How it was checked.** qmllint 0 warnings on the probe; a JS smoke test; screenshots of rest,
toast with actions, critical toast and OSD over a fullscreen window, event, compact media cover,
a 1080p bar with title, pill icons and date; `pw-dump` (read only) for PipeWire clients; per-thread
`/proc` counters for the idle budget; P-17 and P-20 (design/probes.md).

**Result.** Works end to end: notifications on the nested bus become toasts (markup, buttons,
stack, held, critical without timeout, sender close), keys step the test double and show the OSD
(the real volume is untouched), `media-toggle` reaches the fake player (`Pause` logged), "Nothing to
play" without a player, the strip, title, tray and status cluster draw, the date hides below
1280 px. No PipeWire client from the test shell. P-17 pass (axes at 60 fps), P-20 pass (no doctor
check needed).

**Budgets measured (07 §12, nested, two outputs):** CPU 0.20 % over 60 s at rest; main thread
1.5 wakeups/s (all threads 5–12/s, render and Wayland threads included); RSS 268–269 MB, over the
260 MB budget. The baseline against the phase-4 stubs was interrupted by a reboot; phase 7 measures
it to see what S3 adds.

**Gaps found, by phase** (filled in phase 7 from the probe code; none changes the design):

| Phase | Gap | Resolution |
|---|---|---|
| 2 | Notch: `_widths` (compact widths for `assignSlots`), `_pinnedSince`, `_currentLayer`/`_currentContent`, `_bulgeW`/`_bulgeH`/`_cove`, `_barNow`, a `ListModel` of layers (a Repeater over a JS array recreates its delegates) | added |
| 2 | services: Hypr `_workspaceEvents` + one coalescing rebuild timer + an Instantiator on `lastIpcObjectChanged`; Media `trackKey`; Brightness `_queue` (one brightnessctl at a time, newest value wins), `_scanned`; Network/Bt `_started` (no event for the state at start); Audio `_b` (the backend item, untyped); Bt `_bt`/`_adapter` (qmllint has no Bluetooth types) | added |
| 2 | bar: WorkspacePill `fullWidth`/`numberWidth` (the strip's collapse measures every pill at every level), WorkspaceStrip `_trailTo`/`_trailIsLeft` (M-02 trailing edge) | added |
| 3 | Notch `_noteWidth`, `_pickCurrent`, `_entry(id)`; ActivityCard `_step`; Notifications `_setToast`, `_closeToast`, `_drop`, `_monitorOf`, `_alive` (a toast entry can vanish through `rules.expire`) | added |
| 4 | `_slots` ↔ slot width formed a binding loop | width notes deferred with `Qt.callLater` |
| 4 | layer delegates anchored to a parent that is null while they are removed | x from the bulge width |
| 4 | Frame's whole-frame opacity took the notch body away under a fullscreen window (content floated without a body) | the frame fades out while a bodies-only copy fades in; the notch's bulge casts a shadow while hidden (no shared change) |
| 4 | a toast with buttons overflowed with two body lines | one body line when buttons show (the 104/132 heights fit one) |
| 4 | the critical warning glyph hid behind the fallback bell | shown for every critical notification (`nid` ≠ 0); system toasts keep their own glyph |
| 4 | surfaces lacked `import qs.services`; Network's `_wifi` property clashed with `_wifiChanged`; `Process.onExited` arrow parameters fail qmllint | import added; `_wifiDevice`; `onRunningChanged` |
| 4 | the media card's play/pause is an IconButton; notch.md §5 wants the 36 px round primary button | phase 7: a primary round button of `card.mediaPrimaryButtonSize` |
| 4 | image-data images (`image://qsimage`) cannot be copied to the cache | the toast shows the live image; the history keeps no image for them (today.md §6 note in phase 7) |
| 4 | tray submenus come from a nested `QsMenuOpener` read when the menu opens; DBusMenu may load children lazily | phase 7: checked with a real tray item; else the row opens the item's own menu |
| — | not probed yet: Caps Lock bind, a real tray item, output removal with surfaces open, the hot edge push, brightness on the fake sysfs (needs the nested.py change) | phase 7 |

**Catch-up (2026-11-10, after the phase-6 review).** The skill wants the gaps filled in phases
2–4 with their rules, before phase 6; the table above was first only carried to phase 7. Now done
in its own commit: a script compared every root-level declaration of the probe's 43 changed files
with the skeleton (82 missing: the private state, helpers and the two `activity`/`monitorName`
slot properties) and put them in, each documented, properties with neutral defaults and
`TODO(phase)` for their binding, functions with stub bodies; plus `TODO(phase)` markers at the
phase-4 change sites of the table (the layer `ListModel`, the `Qt.callLater` width notes, the
delegate x, Hypr's coalescing rebuild, the toast's single body line and critical glyph, the round
play button, image-data, tray submenus). qmllint 146 files, 0 warnings. Child objects (timers,
instantiators, models) stay `TODO(phase)` markers, as in phase 4.

### Phase 6 · invariants (2026-11-10)

**Done** (assertions only; the stubs keep their `throw`, no TODO removed, new `TODO(phase)` markers
for the postconditions):
- Every S3 JS library has an `invariant()` that throws "<lib> invariant: …", and every public
  function checks its input before the stub's throw. Rule: tokens, settings, internal state and
  the callers' arguments are checked; data from the hardware, Hyprland or D-Bus is clamped, never
  refused (a refused battery reading would break the bar).
  - `notch.js`: a legal notch state and passive top (`viewOf`); `checkLayers` (positive unique
    uids, a key and a layer kind each, never two current layers), `checkView` (the key is its
    identity, a card names a known activity, a mode a known mode, rest/hidden carry nothing), the
    serial ahead of every uid; `checkCandidates` (known activities once each, a side, a width) and
    `checkSlots` (two different activities, no candidate lost); toast heights ascending; a known
    bulge kind and an event width range; `checkPassive` (rules.js kinds, unique ids) and positive
    passive timings once entries exist (Motion gives 0 before tokens load); `checkCountdown` (one
    without a total never runs); pager ids once and a ±1 step; a real `Date`.
  - `notifications.js`: `checkRecord` (non-zero integer id, an app name, a freedesktop urgency, no
    `default`/`inline-reply` among the actions, progress −1 or 0–100, a known hold reason),
    `checkContext` (a known `notch.overFullscreen`), `checkDecision` (critical is never held or
    sent to Today; priority 2 exactly for critical toasts), `checkTiming`, `checkStack` (≤ 3
    icons, distinct apps), a stack toast only for ≥ 2 and a live passive id, a held summary only
    for ≥ 1 and a known reason, a system toast with a title and a timeout unless critical,
    strings into the markup functions, `checkHistory` (each id once), history limits ≥ 1.
  - `hypr.js`: unique monitor names, workspace ids and focus order; a name limit ≥ 2; the strip
    mode; a ±1 wheel step; `isAddress` ("0x" plus hex digits) for `bumpFocus` and `patchTitle`;
    `checkStrip` (pills once each, in id order, one active at most, no special workspace).
  - `levels.js`: battery thresholds 0 < crit < warn ≤ 100, a ±1 step of a positive size inside
    min < max, a keyboard level inside 1..max, finite OSD levels, known OSD kinds; `checkOsd`.
  - `media.js` (each player key once, a list for `media.ignore`), `status.js` (a node list, a
    string from nmcli), `bar.js` (`checkBarTokens`: thresholds and title widths in order; the
    `bar.battery.percent` / `bar.bluetooth` enums; strip widths ≥ 0; the throttle state; tray max
    a whole number ≥ 0; a Deck section; a window for the window menu, a normal workspace for the
    pill menu; `checkMenu`: an id and label per row, each id once, submenus too).
- QML guards (refuse and log, never throw): `Brightness._refused` (under APTUS_TEST only a tree
  from `APTUS_SYSFS` and only `aptus_test…` devices are written; `fakehw.py` now names its devices
  `aptus_test_backlight` and `aptus_test::kbd_backlight`, so a real `brightnessctl` that slipped
  onto PATH finds no such device: before, the fake used the real names `intel_backlight` and
  `tpacpi::kbd_backlight`), `Audio._refused` (under APTUS_TEST every setter writes the double,
  never PipeWire), `Notifications.inject` (refused outside the test).
- Tests: the S3 QML tests are now real (55 cases across levels, medialogic, statuslogic,
  hyprmodel, barlogic, notchlogic, notifylogic, glyphs) plus one `test_invariants_reject_broken_state`
  per library (7: the refused cases, and the `check*` helpers accepting good input) and
  `test_restart_ids_do_not_collide`: 63 in all. `tst_glyphs` shapes every glyph name S3 uses (the JS lists,
  the menus, the names written in the QML) with the bundled font and requires one icon-wide glyph.

**Checked.** On the branch: the 7 invariant tests pass against the stubs (each check fires before
the stub's throw); the other S3 cases fail with "not implemented" until phase 7 (56 cases);
unit 97 passed; qmllint 146 files, 0 warnings. Against the probe (scratch copy of `s3-probe` with
the checks inserted into its functions by script): every S3 test passes except
`test_restart_ids_do_not_collide`; the glyph test fails as it should when a bogus name is added.

**Found** (fixed in phase 7):
- Notification ids restart at 1 with every shell start, but read-back history records kept their
  old ids: the first new notification replaced (and `markRead`/`removeRecord` would hit) an
  unrelated old record. Read-back records get `ARCHIVE_ID − index` (`ARCHIVE_ID` = −1000000,
  below every server and injected id); the record comment says so.
- The probe's `Hypr._onActiveWindow` turns an empty `activewindowv2` (no window focused) into the
  address "0x" and bumps it into the focus order; `isAddress` refuses it, phase 7 ignores the
  empty event.
- The probe's `StatusCluster` passes `Config.get(...)` for the two bar enums, which is undefined
  until Config has loaded; the enum check would log at start. Phase 7 passes the schema defaults
  as fallbacks.
- The fake hardware used the real device names (above).
- From phase 5: the structural gaps of its table come over with the probe code in phase 7;
  nothing in it belongs to phase 6. (Wrong: see the review below and the phase-5 catch-up.)

### Review of phase 6 (fresh reviewer, diff 664e61d..26db87c)

The reviewer ran the seven invariant tests (pass) and read the diff against the skill's rules.
18 findings; all fixed but the alternative in 10:

| # | Finding | Response |
|---|---|---|
| 1 | The phase-5 catch-up was never done; its table said "added" | fixed: catch-up commit (phase 5 section above), then the invariants for it (Brightness `_queue`, Audio `_b`, below) |
| 2 | `test_persistence_round_trip` still expected the old ids [2, 1] | fixed: times [3000, 2000], ids `ARCHIVE_ID`, `ARCHIVE_ID − 1` |
| 3 | `checkOsd` and the `isFinite`/`level ≤ max` preconditions refuse hardware levels (a sink at 130 % from pavucontrol) | fixed: only the maximum is checked (`volumeOsd(level, muted, max, device)` now takes it from `osd.volumeMax`/`volumeBoostMax` instead of a boost flag); the level is clamped into 0..max, NaN is 0; tests for 130 %, NaN, a keyboard level above max |
| 4 | `hypr.js` refused duplicate workspace ids and monitor names (Hyprland data; a placeholder can repeat an id for a moment) | fixed: a later duplicate is dropped (TODO), a monitor listed twice counts once; test; `Hypr._onTitle` skips an event whose address is not one before `patchTitle` (phase 7) |
| 5 | A damaged state file could empty the history and the next save overwrite it | fixed: `parse` clamps `held`, drops a record failing `checkRecord` and a repeated id; test with `"held":"asleep"`, `"constructor"`, urgency 7 |
| 6 | Re-keying breaks the link to notifications the server still tracks after a reload with `keepOnReload` | fixed: `parse(…, keep)`; records whose id the server tracks at load keep it. P-23: a reload happens only with `APTUS_DEV` (file watching), a normal start is a new process with nothing tracked, so `keep` is empty there |
| 7 | The Audio guard was a tautology once `testDouble` = `Paths.test` | fixed: a write is refused while the PipeWire backend exists under APTUS_TEST (`_b`), and the backend appearing there is logged |
| 8 | `checkSlots` only counted | fixed: every candidate exactly once, each slot on its own side; tests |
| 9 | A critical progress notification had priority 0, so its fallback toast lost priority 2 | fixed: priority 2 exactly for critical, whatever it shows (`decide` too, phase 7) |
| 10 | The suite is red at the phase-6 commit (the behaviour cases fail on the stubs) | noted here: from phase 6 until the phase-7 commit `tests/run` is red by design (stubs keep their `throw`); the behaviour cases came in phase 6 because the checks were run against the probe with them (a check that refuses good input shows there). Keeping the skips instead: rejected for that reason |
| 11 | `HELD_WHILE[x] !== undefined` accepts "constructor" | fixed: `isHoldReason` (own keys only) |
| 12 | `systemToast` accepted a missing title | fixed: a non-empty string |
| 13 | `checkStack` without list checks; apps not bound by count; a test fixture with no apps | fixed: lists, 1 ≤ apps ≤ count; fixture fixed |
| 14 | `pillMenu` took a negative id for special; named workspaces have negative ids (−1337 down) | fixed: `special` alone; `workspaceRecords` tells special by the name (`special`, `special:…`); tests |
| 15 | No postconditions for `dropLayer` and `nextLayers` | fixed: `dropLayer` only drops a leaving layer; `checkNext` (one current layer with the view's key, none at rest/hidden, the serial never back) |
| 16 | Brightness compared the sysfs root with "/sys" only | fixed: under APTUS_TEST the tree must lie inside HOME (the Paths rule); the e2e fake hardware moves into the test HOME |
| 17 | `appsOf` re-checked the focus order per workspace | fixed: `workspaceRecords` checks it once |
| 18 | The `dropLayer` refusal test tripped the wrong check | fixed: one current layer, refused because it is current |

**Checked.** qmllint 146 files, 0 warnings; the 7 invariant tests pass against the stubs; the
behaviour cases fail with "not implemented" (finding 10).

### Phase 7 · implementation (2026-11-10/11)

**How.** The probe's code (`s3-probe`, 3fc86e6) was brought over file by file onto phase 6: the
JS libraries keep their phase-6 checks and gain the postconditions, the QML keeps the skeleton's
documentation and the phase-6 guards, every `TODO(phase)` is resolved (none left; the remaining
TODOs name their stage, e.g. `TODO(S8)` for the quiet-bar reveal). Then the stage was run in the
nested session until every acceptance row of the brief held, fixing what that showed:
- **Notch.** The expiry timer was stopped by an older `_expire` call (an event after an OSD
  stayed); the held summary was posted inside a SurfaceManager apply and lost; the hover card did
  not collapse (SurfaceManager applies the notch and the passive top one after the other, so
  `view` passed through "rest" and `_sync` cleared the stored card): the hover card is now derived
  from the MonitorState (a `card:` notch without `pinned`), the bulge and both compact slots are
  one hover area (`_pointerIn`), and `viewOf` takes only the monitor state (its hover and
  active-monitor arguments were unused and made `view` depend on fields `_sync` writes). An OSD no
  longer covers a toast whose reply field is open (`_replyEntry`; typing would lose the field),
  and the reply field takes the button row instead of growing the bulge below it.
- **Hypr.** The layout OSD only for a keyboard's own layout change (`_layouts` per keyboard;
  Hyprland's `error` for an unnamed keymap ignored): wtype's virtual keyboard showed "error", then
  the real layout. Malformed and empty events (no focused window) are ignored, titles are patched
  from `windowtitlev2`, the rebuild is coalesced (S1 hand-off).
- **Frame and bulge** (S1 hand-offs): the shadow blurs only the bodies' bounding box plus the blur
  radius; `bulge.js` draws from one normalised set (`framePathOf`, `bodiesPathOf`), `Bulge.qml`
  takes an optional `shape`, and Frame normalises once per change for its three Bulges and the
  shadow box (`shape`, `shadowShape`).
- **Idle.** A status item's tooltip text follows the item only while hovered (`_liveTip`/`_tip`):
  a hidden tooltip label still redrew the layer on every NetworkManager strength signal (~6 s) and
  battery-time change.
- **Tray.** Checked with a real StatusNotifierItem (`tests/e2e/fake_sni.py`, nested bus only,
  DBusMenu with a separator and a submenu): click activates, right click shows the DBusMenu as an
  aptus menu, a row triggers its event, submenus open (they come with the full layout),
  NeedsAttention draws the dot. A tooltip stayed over an open menu (under the menu's catcher the
  hover state is not updated): bar and notch tooltips hide while a menu is open on their monitor
  (`_menuOpen`, WorkspacePill `menuOpen`); the tray's submenu openers are freed at the next open
  (`_subOpeners`).
- **Look** (screenshots at 1920 × 1080, compared with bar.md §2 and notch.md): the rest date in
  `micro` / `ink.meta` (notch.md §3); the keyboard-light OSD marks the current state's dot instead
  of filling up to it (the payload was already state-shaped; levels.js comment fixed); the media
  card's play/pause is the 36 px round primary button; the compact cover (18 px, radius 4) and the
  card cover (88 px, radius 10) checked with a player that has art.
- **Assets.** `shell/assets/sounds/chime.oga`: a soft two-tone chime (A5, E6 after 120 ms, a faint
  A6), 1.5 s, mono 48 kHz Vorbis, peak −6 dBFS, 8 KB, made with sox from sine tones; for S8's
  timers and focus (`timers.sound`, `focus.sound`).
- **Tests.** The e2e suites replace the skips: `test_s3_bar` (8: the strip follows workspaces,
  fullscreen leave with a critical toast above, the hot edge, a pinned card's ways out, the hover
  card, the tray, privacy empty under test, screenshots), `test_s3_keys` (9: volume, mute and mic,
  brightness on the fake backlight, keyboard light, Caps Lock, media keys on the fake player,
  "Nothing to play", an event after an OSD leaves on time, no OSD while the Deck or a mode is open),
  `test_s3_notifications` (12: aptus owns the name, normal toast and history, low to Today only,
  critical without timeout, replaces-id, a burst as one stack toast, Ipc `notch toast`, held under
  fullscreen then the summary (planned as "under DND"; `Dnd` stays S8's stub with no way to
  switch it on, so DND holding is covered by `tst_notifylogic` only), sender close, a toast's ways out, the toast queued behind Spotlight,
  the inline reply: Esc keeps the toast, Enter sends `NotificationReplied`),
  `test_s3_monitors` (1: a headless output added and removed with a toast and a card open),
  `test_s3_budgets` (2), `test_s3_zlog` (1: no shell-log line above info after all others).
  Helpers: `fakehw.py` (sysfs tree and `brightnessctl` fake in the test HOME), `fake_mpris.py`
  (`--art=`), `fake_sni.py`, `s3bus.py` (nested-bus helpers, `FakePlayer`, `FakeTray`, pixel grabs).

**Spec, same stage** (shared commits): notch.md §6 (the reply field in the button row, not
covered by an OSD) and §11 (layout changes per keyboard), 05 §2 (the reply field takes the
keyboard) and §6 (Caps Lock and layout source), 09 §7 (the Caps Lock bind), settings-schema and
10-settings (`bar.clock.showDate` is after the time), bar.md (`activespecialv2`, camera), today.md
(image-data, archive ids), 07 (Brightness sources).

**Checked:**
- `tests/run` (2026-11-11, after the reboots): pytest 97 passed; qmltestrunner 241 passed (S3:
  notifylogic 17, notchlogic 10, hyprmodel 10, barlogic 10, levels 7, statuslogic 5, medialogic 5,
  glyphs 1; bulge 8 with the new shared-set case); qmllint 146 files, 0 warnings.
- `pytest tests/e2e` (45 tests: S1 12, S3 33) in a nested Hyprland. The last full run (2026-11-10)
  was 41/42, the one failure the idle-wakeup budget (3.33/s, fixed below); after the fixes the
  suites ran again on the changed code: notifications + keys 21/21, bar 8/8 (with the tray test,
  after the tooltip change), the budget re-measured on whole minutes. The final full run on the
  phase-7 commit could not be made: after the two reboots on 2026-11-11 the machine is in the
  Umbriel session, and the harness runs only inside Hyprland (it refuses without the real
  session's signature, by design). Open item below.
- Screenshots (rest dark and light, toast with actions, light toast, OSD volume and keyboard
  light, event, compact media with cover, media card, critical toast over a fullscreen window)
  looked at and compared; they were in the session scratchpad, which the reboot wiped, so none
  are kept under `tests/e2e/shots/` yet (`APTUS_SHOTS=<dir>` keeps the next run's).
- P-17 pass, P-20 pass (design/probes.md, 664e61d). `hyprctl configerrors` empty (test_s1) and no
  shell-log line above info (test_s3_zlog; the one known line, `qt.qpa.services … Failed to
  register with host portal`, is the nested session's portal notice) in the last full run.

**Budgets** (07 §12, nested session, shell process):

| Budget | Measured | Limit |
|---|---|---|
| RSS at rest | 251 MB | ≤ 260 MB |
| CPU at rest (60 s) | 0.20 % | < 0.3 % |
| Main-thread wakeups at rest (whole minutes, one clock roll each) | 1.62/s and 1.55/s (before the tooltip fix 2.22 and 3.10/s) | ≤ 2/s |
| CPU while animating (5 toasts, 20 volume steps) | 21.0 % of one core | < 50 % (frame-time stand-in; GPU side is P-21) |

At rest a fresh session wakes the main thread ~0.7 times a second; the clock's minute roll (M-34)
costs ~70–90 switches with the threaded render loop, ~46 with `QSG_RENDER_LOOP=basic`. The phase-5
RSS (268 MB) came down without a baseline run against the stubs; within budget, so not repeated.

**Found in phase 7** (structure the earlier phases did not have; each documented where it lives):
Notch `_replyEntry`, `_pointerIn`, `_hoverCard` (now derived, read-only), `viewOf(state)` without
its two other arguments; Hypr `_layouts`; Frame `shape`, `shadowShape`, `_specs(shadowOnly)`;
`Bulge.shape`, `bulge.js` `framePathOf`/`bodiesPathOf`; StatusItem `_liveTip`/`_tip`; TrayItem
`_subOpeners`; `_menuOpen` in TrayItem, Tray, ActiveWindow, WorkspaceStrip, RestGroup, and
WorkspacePill `menuOpen`; e2e `FakeTray`, `fake_sni.py`, `vpointer.py rclick`, `FakePlayer(art=)`.

**Shared commits of phase 7:** 178447f Ipc (S3 services in `shell state`), 213a3d7 Shortcuts and
cc32429 binds.lua (Caps Lock OSD), d652b73 test_binds_lua (function binds), 1257766 Button
(round), 2b3ce83 shell.qml (Brightness eager), eeea0f9 MonitorShell (notch keyboard, hide, quiet,
narrow), d8919fe notch.md (Caps Lock source), 1efbe02 07 (Brightness sources), 4a500b0 bar.md
(`activespecialv2`, camera), aea6740 today.md (image-data, archive ids), b6d1b40 rules.js (pinned
card timeout in the Notch), 184085b nested.py (fake hardware), 4f528fd bulge.js + Bulge.qml (one
normalise), 3a3fbc7 09 §7, a589dd8 05, af64e27 settings-schema, 4fd0972 10-settings, 2a074bb
notch.md (reply field, layout), e1cf6f3 vpointer.py (right button).

**Note.** One `hyprctl monitors -j` (read only) ran without `-i` against the real session while
looking for the nested output; nothing was changed. Every other call named the nested instance.

**Open:**
- The final full `pytest tests/e2e` on the phase-7 commit and the kept screenshots, in a Hyprland
  session: `APTUS_SHOTS=tests/e2e/shots /home/lenno/Code/Projekte/aptus/.venv/bin/python -m pytest
  -p no:anyio tests/e2e -q` from the worktree.
- Shell-wide: the basic render loop would halve the clock roll's cost (not S3's decision); the
  shared `Tooltip` redraws while hidden when its text changes (S3 freezes its texts; a central fix
  belongs to the components).
- Tray apps that load DBusMenu children lazily may show an empty submenu (Quickshell's
  `QsMenuOpener` reads the layout when the menu opens; it also sends "opened" at start).
- The lock-screen half of the hardware keys is checked again in S6; a real tray app on the laptop
  (only the fake item was tested) in the S3 hands-on round.

### Review of phase 7 (fresh reviewer, diff `1369d8a..4f531c6` without PHASES.md; fixed in "phase 7: review fixes")

The reviewer ran `tests/run` (green: pytest 97, qmltestrunner 241, qmllint 146 files 0 warnings)
and read the diff against the goal, the phase-7 rules and the spec. 32 findings: 1–28 and 30
fixed (9, 24, 25 and 30 in part, the rest of each rejected with its reason; M-31b of 23 deferred
to S8), 29 rejected, 31 in part (its e2e cases come with the final e2e run), 32 agreed.

| # | Finding | Response |
|---|---|---|
| 1 | `onPassiveChanged` ran `_expire` inside a SurfaceManager apply; a dismissal there was overwritten by the rest of the apply | fixed: deferred with `Qt.callLater`, like `_sync` |
| 2 | A replace or a stack join (SurfaceManager.update) did not restart the toast countdown (notch.md §6 rule 3); a stack toast could vanish just after a join | fixed: `_countdownPayloads` (entry id → payload the countdown started for); a new payload object restarts it (checked that QML keeps the payload's identity through `property var` and SurfaceManager's two-level compare) |
| 3 | `_countdowns` kept entries of toasts closed through Notifications | fixed: each tick keeps only entries still in the monitor's passive list |
| 4 | Battery warn and crit toasts shared the key "battery": the warn toast replaced the crit one (priority 0, 9 s) | fixed: keys `battery-low` / `battery-crit`; the crit toast also counts as warned |
| 5 | `_urgentToasted` never cleared; `urgent` never pruned of closed windows | fixed: a workspace leaves `_urgentToasted` once shown or without an urgent window; `_rebuildWindows` drops closed windows from `urgent` |
| 6 | `_cacheImage` copied any path a sender names (`/dev/zero`, a FIFO, huge files), copied again on every replace, never deleted copies | fixed: only a regular file of at most `IMAGE_MAX_BYTES` (8 MB), `timeout 5 cp`; `_setHistory` deletes the copy of a record that leaves (a replace, trim, removal) unless another record uses it, and only files directly in the cache (`_inCache`: a sender's `…/notif/../x` is neither kept nor deleted); copies older than `historyDays` go at start |
| 7 | Records trimmed from the history kept their live Notification | fixed: `_setHistory` dismisses and drops the live object of every record that leaves |
| 8 | `MediaActivity._pausedLong` not armed when created with a player already paused | fixed: `_armPaused()` also at `Component.onCompleted` |
| 9 | MediaCard `_position` stale after a player/track change while paused; `onCanceled` not handled; `interval: 1000` literal | fixed: `_readPosition()` on player, track (`postTrackChanged`), play state and visibility; `onCanceled` ends the drag. The literal: rejected, see 25 |
| 10 | `Qt.callLater(_noteWidth, …)` from both slots kept only the last call's arguments | fixed: widths collect in `_pendingWidths`, one `_flushWidths` later |
| 11 | Wheel handlers step once per event (touchpad, high-resolution, TrackPoint scrolling jump) | fixed: `bar.js wheelSteps` (one step per 120 of `angleDelta`, the rest carried, dropped when the direction turns; `tst_barlogic`); status items take every step, pills, strip and title at most one per event (Hyprland's state lags a second one) |
| 12 | `pillRects` and the pill menu anchor missed the pill box's x | fixed: rects add `content` and `pillBox`; the menu anchor maps from the pill |
| 13 | A pinned card under a toast kept the catcher, the whole-monitor mask and the keyboard | fixed: the Notch's `_pinnedShown` (catcher and mask only while the card shows) and rules.js `keyboard()` (shared, `tst_rules`) |
| 14 | A replace of a stacked notification joined the stack again (count + 1) | fixed: `_stackIds`; a replace of a member updates the stack toast's payload |
| 15 | The pinned-card catcher swallowed bar clicks | fixed: a press on the bar band closes the card and is not accepted, so the bar below gets it |
| 16 | Compact activities stayed while Overview or Capture is open (notch.md §9) | fixed: `_slots` empty then |
| 17 | The recording compact could not show above a fullscreen window (the whole centre row slid out) | fixed: each part of the centre group slides and fades on its own, a slot showing recording stays and keeps input; where it sits under a bulge is `TODO(S9)` |
| 18 | No in-place content crossfade; `NotchLayer.plain` was dead | fixed: the Toast crossfades its content in place (old out over `morphOutMs`, new in over `fade`; M-06 not replayed); `plain` and Toast `entrance` removed |
| 19 | The rest menu did not match notch.md §3 | fixed: Do not disturb ▸ (For 1 hour, Until tomorrow 08:00 as in deck.md, Until I turn it off; Turn off while on), Start focus ▸ (25, 50, 90 min), Open calendar settings (Settings page `today`). Found on the way: the toast menu opened the Settings page `notifications`, which does not exist; now `notch` (where `notifications.*` live) |
| 20 | Pills: no `raised` fill for used inactive pills, empty pills in `ink.sec` (bar.md §3) | fixed: `raised` fill, `ink.faint` for empty pills, "+n" in `ink.meta` |
| 21 | Type and ink deviations (toast and media titles `bodyStrong`, artist `ink.sec`, window glyphs `faint`); body 1 line with buttons vs "2 lines"; media title 1 line vs "two lines" | fixed: titles `title`, artist and window glyphs `ink.meta`. The lines: the 72 toast cut a second body line off (app line + title + one body line fill it), so one body line everywhere (`toast.bodyMaxLines` 1, shared) and notch.md §6/§12 say so (shared); the 132 media card has no room for a second title line |
| 22 | Tray overflow rows have no icons (bar.md §5) | fixed: Menu rows take an `icon` (shared, AppIcon in the lead place); the overflow passes the item's icon |
| 23 | M-35 dot not on `spring.snappy`; M-03 icon literal easing, no crossfade; M-31b instant toggles | fixed: M-35 `SnappySpring`; M-03 the old icon fades out while the new fades in from `title.iconScaleFrom` on the standard curve. M-31b: deferred to S8 (`TODO(S8)` in Bar.qml): `Focus.quietBar` is S8's and cannot be switched on before it, and the hover reveal S8 builds plays the same fade and collapse back |
| 24 | Hover/click cards open on whichever monitor's slot | fixed for hover (only on the active monitor); click: Hyprland makes the clicked monitor the active one (`misc:mouse_move_focuses_monitor`) |
| 25 | Literals: MediaCard 1000, RestGroup + 20 ms, StatusItem `* 3 / 4`, `/ 2` | fixed: `bar.statusOverlaySize`, `bar.statusExtraSize` (shared). Rejected: the 1000 ms is how often a position is re-read from MPRIS and the 20 ms keeps the minute timer from firing just before the boundary; neither is a design duration (the services' timers are literal for the same reason) |
| 26 | `pragma ComponentBehavior: Bound` missing in MediaActivity, ProgressActivity | fixed |
| 27 | CompactSlot `hoverLeft` and `leaveTimer` dead | fixed: removed |
| 28 | `markRead` guard never held (always a new array) | fixed: `N.markRead` returns the same array when nothing changes (`tst_notifylogic`) |
| 29 | `Notifications.available` always true | rejected: `available` gates the IPC path (`notch toast`, the policy, the history), which works without the bus name; owning the name is `serverActive` (P-20), with a warning in the log when another server has it |
| 30 | Volume-up above the maximum lowered it; unplugging at ≤ 15 % gave no warning; Brightness picks the first backlight; Frame normalises twice | fixed: `levels.step` never steps against its direction and `stepVolume` leaves the level alone then (`tst_levels`); unplugging checks the battery at once. Rejected: since Linux 6.1 the kernel registers one backlight per panel (acpi_video only where native does not work), this machine has `intel_backlight` only, and a type preference would be a guess; Frame normalises two different sets once each (all bulges; those with a shadow), and merging depends on neighbours, so the shadow set cannot be filtered from the full one |
| 31 | Missing coverage (progress, urgent, layout OSD, battery, quiet, wheel, ✕/menu, tray overflow, countdown restart); weak burst and monitors tests; privacy test reads PipeWire | in part: unit tests for the pure parts (wheel steps, step direction, markRead, keyboard under a toast). The e2e cases (progress activity from a `value` hint, urgent toast and its repeat, layout OSD, battery toasts, countdown restart on replace, burst count and apps, the monitors test's fixed 1–5 / 6–10 split, ✕ / middle click / toast menu, tray overflow, wheel) are written together with the final e2e run: none can run outside Hyprland now, and an unrun e2e test is not added. The privacy test: rejected, the brief allows reading the real PipeWire state (`pw-dump` only reads) |
| 32 | The final full e2e run and the screenshots are missing | agreed: a blocker before the wave merges (report) |

**Checked:** `tests/run` green after the fixes: pytest 97; qmltestrunner 242 (new cases in
barlogic, levels, notifylogic, rules); qmllint 146 files, 0 warnings. Not checked on screen: the
machine is in the Umbriel session (finding 32), so every fix that changes what the notch and bar
draw (the in-place crossfade, the recording slot under `hide`, the catcher on the bar band, pills,
titles, the rest menu, the M-03 icon) waits for the final e2e run and its screenshots.

**New since phase 7** (found in review): Notch `_countdownPayloads`, `_pinnedShown`,
`_pendingWidths` + `_flushWidths`; Toast `_p`, `_swap`, `_ready` (and no `entrance`); NotchLayer
without `plain`; Notifications `_setHistory`, `_inCache`, `_stackIds`, `N.IMAGE_MAX_BYTES`;
MediaActivity `_armPaused`; MediaCard `_readPosition`; `bar.js wheelSteps`, `WHEEL_UNIT`;
`_wheelCarry` in StatusItem, WorkspacePill, WorkspaceStrip, ActiveWindow; ActiveWindow `_oldIcon`,
`_oldAppName`, `_iconSwap`; Menu rows' `icon`; tokens `bar.statusOverlaySize`,
`bar.statusExtraSize`. CompactSlot loses `hoverLeft`.

**Shared commits of the review fixes:** 4621544 rules.js (keyboard under a covered card), 6dff347
tokens.json (one body line, status glyph sizes), 6300ab8 Menu.qml (row icons), 59d4cfd notch.md
(one body line, one title line).

### Wave-2 review (S3), 2026-11-11

The findings of `/code-review high db4d5fc..18a1af8` for S3 (items 1–10, the 07 note), the three
items the main session's full e2e run on `18a1af8` found (A–C), and the e2e cases phase 7's review
left open (finding 31). Each item was checked against the code first. Every fix has a test that
failed against the file as it was before the fix and passes after it.

| # | Item | Verdict | Fix · test |
|---|---|---|---|
| 1 | Osd shows the device name only from `onPayloadChanged`, which would not run for the first payload | Mechanism wrong: a change handler does run for a binding's first value at creation (checked on Qt 6.11, `tst_osd` loads the Osd as NotchLayer does). Related defect real: the label read `payload.device`, so the next press (no device) showed the value at once, and an OSD of another kind kept the flag | The Osd keeps the name and its kind for `osd.deviceNameMs`; another kind ends it. · `tst_osd` (3) |
| 2 | The strip's Repeater gets a fresh array on every rebuild, so all pills are recreated and the urgent nudge never runs | Real | A `ListModel` synced by workspace id (`bar.js syncIds`: remove, move, insert in place); each pill has `required property int wsId` and looks its record up, so updates reach the existing pill and the nudge fires on the urgent edge. Shared commit `cb4bb3c`: `qs.services` doubles (Hypr, Apps) in the QML mock. · `tst_workspacestrip::test_sync_ids_in_place`, `…_pills_survive_a_rebuild_and_nudge_on_the_urgent_edge` |
| 3 | `_layouts` empty at start: the first layout switch per keyboard shows no OSD | Real | `hyprctl -j devices` once at start (`hypr.js layoutsFromDevices`: every keyboard's `active_keymap`, the main keyboard's as `layout`); values from events win; no OSD at start. · `tst_hyprlayouts` (3), e2e `test_layout_osd_on_the_first_switch_after_the_start` |
| 4 | `decodeURIComponent` on a sender's `file://` URL throws out of `_receive` | Real | `notifications.js imagePath`: a URL that does not decode is no image; the notification arrives and stays live. Found by the full e2e run (`test_s3_zlog`): the toast still handed that URL to its Image, which logged a warning; the toast now shows from the live notification only image-data, icons and local files (`liveImage`). · `tst_notifications::test_a_malformed_image_url_is_no_image`, `tst_notifylogic::test_image_path_and_live_image`, e2e (the bad URL in `test_image_is_copied_once_for_its_replaces`, then `test_shell_log_has_no_warnings`) |
| 5 | `clearAll()` leaves toasts, Progress items and `held` | Real (all three) | `clearAll` closes the cleared records' toasts and the stack toast, removes their Progress items, dismisses the live objects and empties the held list. · `tst_notifications::test_clear_all_closes_toasts_progress_and_held` |
| 6 | The record gets the copy's path whether the copy worked or not; every replace copies again | Real | One copy job per source (a `Process`) prints "ok", the source's size and mtime and the copy; the record gets the image only then (no image when it fails); a replace with an unchanged source reuses the copy; a copy no record uses any more is deleted. Found by the e2e test on the way: Quickshell hands an `image-path` hint that is not a `file://` URL as `image://icon/<hint>`, so a plain path was never copied; `imagePath` takes the path out of it. · `tst_notifications::test_the_image_is_set_once_its_copy_is_confirmed`, `…_a_replace_reuses_the_copy`, `…_a_plain_image_path_hint_is_copied`, e2e `test_image_is_copied_once_for_its_replaces` (five replaces, one file) |
| 7 | The held reason is set once (focus → dnd keeps "focus") and never at a start with DND or Focus on | In part: the start case works (the handler runs for the first value, as in 1; `…_held_summary_when_focus_was_on_at_start` guards it). Focus → dnd: real | Each held record carries its reason; the summary names the reason that held most (`notifications.js heldReason`, ties: focus, dnd, fullscreen). · `tst_notifications::test_held_summary_follows_what_held_most` |
| 8 | `cancellable` matches "cancel" in any case, `cancel()` invokes exactly "cancel" | Real | Progress keeps the sender's own identifier (`cancelAction`) and invokes it. · `tst_notifications::test_progress_cancel_invokes_the_senders_own_action` |
| 9 | Brightness takes the first backlight (`ls \| head -n1`) | Rejected (main session; phase-7 review #30): since Linux 6.1 one backlight per panel, this machine has `intel_backlight` only | none |
| 10 | Literals: WorkspacePill `"transparent"`, MediaCard `interval: 1000` | Pill: real. MediaCard: stays (phase-7 review #25: a poll period, not a design duration) | The pill uses `Tokens.alpha(Tokens.accent, 0)`. · `tests/unit/test_s3_literals.py` (no colour literal in bar, notch or frame) |
| 07 | `Brightness` missing from 07 §3 step 3 | Real | Shared commit `86a0f6f`: step 3 lists it, with its reason (the backlight scan runs at start, so the first brightness key finds the device). · none (text) |
| A | `test_pinned_card_ways_out` fails after `test_fullscreen_leave_and_critical_above` | Shell wrong: `held` counted a held notification its sender had closed, so leaving fullscreen posted a stale "held" summary. That toast covered the next test's pinned card, which then has no keyboard (rules.js `keyboard`, by design), so Esc went to the window | `held` follows the history (`_heldIds`: a record that leaves the history leaves the count). The fullscreen test asserts no summary after leaving and ends drained; the pinned-card test starts drained. New: a pinned card while a toast arrives, then Esc (nothing closes while the toast is on top; Esc closes the card once it is gone). · `tst_notifications::test_a_held_notification_closed_by_its_sender_is_not_summarised`, e2e `test_held_then_closed_by_its_sender_is_not_summarised`, `test_pinned_card_under_a_toast_then_escape` |
| B | `test_hover_card_opens_and_collapses` fails | A consequence of A (the stale toast) | Passes in the full run below. |
| C | `WARN quickshell.service.sni.item: Unable to create pixmap for tray icon` | The fake item's fault: in `NeedsAttention` it had neither an attention icon nor a pixmap | `fake_sni.py` gives `IconPixmap`, `AttentionIconName` and `AttentionIconPixmap` (no whitelist). · `test_s3_zlog.py::test_shell_log_has_no_warnings` |

**E2e cases of phase 7's finding 31**, all run in the nested Hyprland:
`test_progress_activity_from_a_value_hint`, `test_urgent_toast_and_its_repeat` (an X11 kitty
rings its bell: Hyprland reports a Wayland kitty's or foot's bell in the nested session not as
`urgent`), `test_layout_osd_on_the_first_switch_after_the_start`, `test_battery_toasts` (the Power
service reads a battery double under `APTUS_TEST`, `fakehw.py battery`, never UPower),
`test_countdown_restarts_on_replace_and_stack_join`, the burst test now asserts count and apps,
`test_fixed_workspaces_split_one_to_five_and_six_to_ten` (a headless output named eDP-1),
`test_toast_close_button_middle_click_and_menu`, `test_tray_overflow`,
`test_wheel_on_the_strip_steps_through_used_workspaces`. Quiet bar (M-31b) stays with S8.
Helpers: `s3bus.py` (`wheel`, `setting` with `shell reloadConfig`, `passive`, `drained`,
`Window.to_workspace`, `BellWindow`), `fakehw.py battery`. Shared commits: `db3dddc` Ipc.qml
(progress items and the stack in `shell state`), `5253666` vpointer.py (middle button, wheel),
`b638c75` tests/e2e/hyprland.lua (layouts `de,us`: setting them at runtime emits `activelayout`,
which would fill the layouts before the test).

**Seen on the way, not fixed here** (S1's Config, outside this review): Config does not notice a
`settings.json` created after the shell started, nor any later write to it (probe in the nested
session: a plain write, a modify and an atomic replace all went unseen; apparently `FileView`
sets no watch on a file missing at start). The e2e helper `setting` therefore calls
`shell reloadConfig`. A hand-made `settings.json` on a fresh install needs a shell restart or
`aptus msg shell reloadConfig`.

**Checked.**
- `tests/run`: 348 unit tests (1 new: `test_s3_literals`), 281 QML tests (18 new: `tst_osd` 3,
  `tst_workspacestrip` 2, `tst_notifications` 9, `tst_hyprlayouts` 3, `tst_notifylogic` 1), qmllint
  147 files, 0 warnings.
- `pytest tests/e2e`: 62/62 in the nested Hyprland (12 new; A's two tests, B's hover card and C's
  log check pass). The first full run had 61/62: `test_shell_log_has_no_warnings` caught the
  toast's warning for the malformed URL (fixed in 4).
- Each fix has at least one test that failed against the file as it was before the fix; the others
  guard what already worked (`tst_osd` for a later device change and another kind, the start case
  of 7).

---

## Wave 2 · merge, review, simplify (main session, 2026-11-11)

### Merges
- S2 merged (`1bedebe`), its wave-2 review fixes (`b78f532`) merged as `b22861b`, plus `db4d5fc`
  (07 §3: the required Own targets before the take).
- S3 merged as `18a1af8`. Conflicts: PHASES.md and design/probes.md (both stages appended: S2's
  part first, then S3's), shell/registry/Ipc.qml (the lease summary and S3's service summaries
  both kept). Its wave-2 review fixes (`70b2dcd`, e2e cases `a51c112`) merged as `ebe794e`.
- The `S3 shared:` commits were read one by one at the merge; all accepted (each is the smallest
  change its reason needs; `hl.get_devices` and the `caps_lock`/`main` fields of the Caps Lock bind
  exist in `/usr/share/hypr/stubs/hl.meta.lua`).

### Reviews
- `/code-review high` on S2 (`41ed037..1bedebe`): 10 findings, plus 1 from the security review;
  fixed in S2's "Wave-2 review fixes" above.
- `/code-review high` on S3 (`db4d5fc..18a1af8`): 10 findings; 8 fixed in S3's "Wave-2 review"
  above. Rejected by the main session: the backlight choice (S3 phase-7 #30: one backlight per
  panel since Linux 6.1, this machine has only `intel_backlight`) and MediaCard's `interval: 1000`
  (S3 phase-7 #25: a poll period, not a design duration).

### Config misses a settings.json made after the start (found by the S3 review agent)
- **Reproduced** in a nested session: with no settings.json at start, none of an atomic replace,
  a second atomic replace or an in-place write was seen (the accent never changed); with the file
  present at start all three were seen. Quickshell's FileView watches only a file that existed
  when it loaded.
- **Fix:** Config writes the empty file (`{"v": 2}`) when it is missing and loads it again once
  saved (`onSaved`), which sets the watch. The FileView test double emits `saved` and reads its
  own written text on reload. 07 §8 says so.
- **Tests:** e2e `test_s1.py::test_outside_write_after_a_missing_file` (fails without the fix:
  timeout; passes with it); `tst_configsingleton::test_missing_file_is_written_empty`.

### e2e on merged v2, and its flakiness
- Final state: `tests/run` 348 unit, 282 QML, qmllint 0 on 147 files; e2e 63/63 (idle
  1.33 wakeups/s, cpu 0.07 %, rss 254 MB). Screenshots of the final run: `tests/e2e/shots/`.
- Two full runs (19:50, 20:40) failed 3–6 tests with timeouts while the laptop ran on battery at
  19 % (keys, tray, urgent, wheel); every failing file passed alone, and the same tree passed
  62/62 twice once on mains. One later full run measured 5.57 idle wakeups/s once (1.20–1.48 alone,
  1.33 on the rerun). Open: the e2e waits (mostly 2–3 s) are tight under a slow CPU; worth a
  common timeout factor in `nested.py` if it happens again.

### Wave-2 simplify: Python (S2)

Agent P, branch `worktree-agent-ad2eb40d4a0d9b29e` from `19575f5`; the findings of
`.claude/briefs/wave2-simplify.md` for the Python side. Each was checked against the code first;
isolation code keeps every invariant and safety gate.

| Item | Verdict | Change |
|---|---|---|
| 2 `held_by`/`holds` near-copies | real | `ops.owned_by(j, signature, pid=None, *, held=False)` on a loaded journal; `holds`/`held_by` load and call it; the guard's `other_session_opened` and `session.stop` use it on the journal they already loaded (`4987b89`) |
| 6 four "root or below" helpers, the scope-name rule twice | real | `paths.below(path, root, *, real)` (`paths.inside` = `real=True`) and `paths.plain_name`; install, own, targets and invariants use them with their old semantics and exception types (`e733c44`, `df02e6e`) |
| 11 `transition` right before `journal.save` | real | dropped in `_set_state` and `take`; `check_save` runs the same check against the file (`4987b89`) |
| 12 the doctor's rglob ×4, Umbriel files and font names twice | real | `_files(d)`, `_font_names(paths)` (`38c25d2`) |
| 13 = R4 the entry prologue ×4 | real | `log.setup_tool(name, *also, refusing="")`: `require_safe_home` before any log, the same messages (the guard keeps "refusing: "), exit 3 (`f7c8059`) |
| 15 (Python) dead code | real | `NEEDS_SIGNATURE` gone, `BUILTINS` is the dict `run_one` dispatches through; `import_environment` without its unused `env`; `targets.py`'s unused `Sequence`; `guard.pidfd`/`release_if_ours` inlined; the `apply_generation` docstring names `ops.holds` (`8dba15c`) |
| R3 tool success spelt out 15× | real | `ToolResult.ok` (`8dba15c`) |
| R7 `show-environment` parsed twice | real | `guard.user_environment(paths)`; each caller keeps its failure message (`38c25d2`) |
| R8 `aptus_values` parses tokens.json by hand | real | `resolve.load_tokens(paths)["cursor"]`, same errors (`38c25d2`) |
| R14 `lease_periods` copies the history loop | real | `journal.history(paths)` (newest first); `last_released` is its first (`38c25d2`) |
| `render._keep_previous` vs `apply._rendered` | real | `render.outputs(target)` for both (`38c25d2`) |
| R15 `hooks.hyprland_lua` repeats `look.lua`'s mapping | real | `hypr/paint.lua` maps generated.lua onto Hyprland's options; `look.lua` calls `require("aptus.paint")(gen)`, the hook evaluates `require("aptus.paint")(dofile(<generated.lua>))` (`0387d09`) |
| E1 fixed roots realpath'd per slot; journal re-read per save | real (first half) | `invariants.Roots` once per `check_journal`/`check_specs` (`df02e6e`). Skipped: keeping the last saved journal in `ops`; all journal loads of a login take 3 ms, and `check_save` keeps comparing with the file on disk |
| E2 ~25 `dconf` processes per take | real | the 9 befores from one `dconf dump` (same g_variant text, checked on this machine; unset keys absent; a failing dump falls back to `dconf read` per key); writes, read-backs and release unchanged (`1ec3d9e`) |
| E3 the guard wakes every second | real | inotify (`lease/inotify.py`, ctypes) on logind's record and the bake queue, by name in their directories; the 1 s poll only while a change waits for a check with the lease held or when inotify cannot watch; the 30 s tick only while the queue exists (`6feb3bd`) |
| A11 = E4 serial guard start, 50 ms sleep loop, `is-active` | real | `Type=notify`: the guard sends READY=1 right after guard.state `ok`; `systemd-run --property=TimeoutStartSec=5000ms` returns at READY=1 or fails; started in a thread before recover, waited for before take; `guard.ready` gone (`b1b8ac6`, `5a65f99`) |
| E8 /proc walked twice, again per signal hook | real | one walk in `preflight.noctalia`, one for all signal hooks in `run_reloads` (`5ef7fac`) |
| E9 `show-session` per session | real | one `loginctl show-session ID… -p …`; a missing block or a failing call still fails closed (`5ef7fac`) |
| E10 `slot_specs` built again after the take | real | `lease_step` returns `apply.Taken(specs, slots)`; `apply_generation` filters those specs by target (`7c9b407`) |
| E12 `render.current` twice, templates read twice | skipped | measured: `render.current` 0.13 ms, the template reads of `input_hash` 0.3 ms (36 files, 415 kB), out of a ~350 ms login; handing a Generation through `from_settings` and template bytes through `input_hash` would couple them for 0.4 ms |

**Checks.**
- Every commit ran the unit suite. The new isolation mechanisms (A11/E4, E3) have tests that
  fail against the old mechanism by construction: `test_the_guard_watches_when_systemd_run_returns`
  (Type=notify, `ok` on disk at return, an early exit fails at once),
  `test_the_guard_starts_alongside_recover_and_render` (recover waits for the guard's start),
  `test_a_guard_that_never_reports_ok_means_no_lease` (no READY=1: stopped after
  TimeoutStartSec, no lease), the notify tests with a fake socket (also refused outside the test
  HOME, relative and abstract names included: `5a65f99` fixed that gate after a re-read), the
  inotify watcher, `wait` woken only by the record's change, `next_check`, and the real guard with
  POLL an hour, woken by the bake queue and (through aptus-session) by Umbriel logging in;
  `test_without_inotify_the_guard_polls_logind` keeps the old path.
- The real `systemd-run --user` with harmless transient units: READY=1 after 0.5 s returns 0
  after 0.54 s; an exit before READY=1 returns 1; no READY=1 within TimeoutStartSec=1000ms returns
  1 after 1.09 s and the process is stopped. The systemd-run fake does the same.
- inotify can watch the real `/run/systemd/users` (read only).
- R15 in a nested Hyprland 0.57.1: `hyprctl eval` resolves `require("aptus.paint")`; the options
  after start are identical with the old and the new `look.lua`; the hook restores them after a
  foreign `hl.config`; `configerrors` empty (design/probes.md).
- E2 and E9 against the real tools: `dconf dump` prints the 9 keys as `dconf read` does;
  `loginctl show-session` (systemd 259) prints blank-line-separated blocks and fails for an
  unknown id.
- e2e `test_s2.py` gained `test_umbriel_logs_in_mid_session` (the guard, by inotify, releases;
  the shell shows scope-only with the notice) and `assert_paint` (the whole paint.lua mapping at
  start and after the accent change); its world now has logind's directory, so every nested
  guard runs with inotify.

**Tests.** `tests/run`: 369 unit, 282 QML, qmllint 0 warnings on 147 files. `pytest tests/e2e`:
64/64 in the nested Hyprland (4 min; 2 new: `test_umbriel_logs_in_mid_session` and the paint
checks in `test_logout`); `test_s2.py` 6/6 again on the final tree (`5a65f99` landed during the
full run).

**Login path** (`aptus-session start` in a temporary HOME with the unit-test fakes and a shell
`dconf` of about the real one's cost; 6 logins: the first renders, 2–6 reuse the generation;
medians of 2–6; the laptop was shared with another agent's tests, so the numbers are noisy):

| State | Login 1 | Logins 2–6 |
|---|---|---|
| `19575f5` (before), three runs interleaved with the final ones | 921 / 890 / 893 ms | 431 / 457 / 424 ms |
| final (`5a65f99`), the same three runs | 818 / 789 / 781 ms | 318 / 297 / 337 ms |

Per step (the third pair, medians of logins 2–6, before → after): take 208 → 155 ms,
`check_journal` 48 → 25 ms (E1), the guard 155 → 121 ms and now in a thread beside recover and
render (A11/E4), `apply_generation` 16 → 13 ms (E10); still 16 journal saves per login. Along the
way (single runs): E1 alone 462 → 422 ms, after E2 372 ms; A11/E4 alone, interleaved against its
parent: 373/403 → 321/354 ms (login 1: 865/825 → 760/779 ms).

**Spec changes.** 02 §7 (the guard's start: Type=notify, READY=1, TimeoutStartSec, in a thread
before recover; the guard's waits: inotify, the 1 s poll only while due, the tick only while the
queue exists), 07 §3 (the guard row of the start table), 07 §2 (paint.lua in the tree), 08 (the
Hyprland row: the hook's `require("aptus.paint")`), 09 §4 (`look.lua` and `paint.lua`),
design/probes.md (the R15 probe).

### Wave-2 simplify: shell (S3 + core)

Agent Q, branch `worktree-agent-a11c86adb5310cc8a` from v2 19575f5; the findings of
`.claude/briefs/wave2-simplify.md` for QML and the e2e helpers. Mechanism changes first (each with
a test), then the local simplifications, then the efficiency items. Behaviour stays the same;
where a change shows, the table says so.

| Item | Verdict | Change |
|---|---|---|
| A1 | done | SurfaceManager keeps the last rules.js result (`_state`) and snapshots from it; `_applySerial`: an apply a nested call overtook stops writing and still signals its effects. The Notch's passive subscriber lost its `callLater`. Kept: the Notch `_sync` deferral (it runs inside `view`'s notification, a binding loop) and the Notifications hold release (a hold can end as another begins). 07 §5. Test: a dismissal from inside a post's apply (fails before). |
| A2 | done | `replying` flag on the toast's passive entry (`setReplying`); `arbitrate` keeps a replying toast above an OSD, `keyboard()` includes it, `MonitorState.pinnedShown` comes from rules.js. The Notch drops `_replyEntry`, `wantsKeyboard`, its view override; MonitorShell uses `monitor.keyboard`. Seen difference: the reply now records `previousWindow` like every keyboard grab. 07 §5, notch.md §6; e2e checks the flag. |
| A3 | done (Power skipped) | rules.js `passiveGone` effect (dismiss, expire, keyed replace, monitor removed), `SurfaceManager.passiveGone` signal; Notifications and the Notch subscribe; `_alive`, `_monitorOf`, `toastGone` gone. Power not subscribed: it keeps the crit toast's id after a dismissal on purpose (clearing it would post the toast again at the next percentage, against 05 §8). `_toasts` stays (a dismiss by key would also close the stack toast). |
| A4, 5, R1 | done | MenuHost marks its window (`ComponentShared.markMenu`); Tooltip hides there and shows a `_text` frozen while hidden. The five `_menuOpen` copies, `WorkspacePill.menuOpen`, `StatusItem._tip/_liveTip` and their comments gone. Also covers Button/IconButton tooltips under a menu. 03. |
| A5 | done | `Tokens.resolved()` when the shell's own resolution changed the paint; `applyingExternal` gone; Theme listens to the one signal. |
| A6, E11 | done | `core/WatchedFile`: watches the nearest existing folder above a missing file and re-arms the view when it appears (probed FileView limits; a folder renamed away stays unseen); optional debounce. Config (no empty settings.json at start, 07 §8 row back), Tokens, Lease (journal debounced 150 ms, no cross-reloads), Power's test battery. New e2e `test_a_resolution_made_after_the_start` (fails with the old FileView). 07 §2/§7/§9. |
| A7, R11 | done | Audio `_b`, Power `_src` (UPower in a LazyLoader, never loaded under test); `Paths.sysfsOverride`; Brightness `_refused` tests `sysfs !== ""`. |
| A8 | done | `Activity.aboveFullscreen`, set by the recording activity; the Notch reads it. notch.md §4. |
| A9 | done | `rev` on passive entries (update and keyed replace bump it); countdowns restart on a changed rev; `_countdownPayloads` gone. 07, notch.md. |
| A10 | done | `core/Run` (one `finished(stdout, stderr, code)`, -1 cannot start) for Theme, Hypr devices, Network VPN, the server check, the image copies. Seen difference: a copy job that cannot start is a failed copy (it hung before). 07 §2/§6. |
| 1, R6 | done | notch.js `isCard`/`pinnedCard` (thin functions over rules.js, so qmllint sees them) at the six Notch sites, called as functions (a sibling binding can be stale inside `view`'s notification); `viewOf` drops `n && n !== "rest"`. `_sync` keeps "pinned card" (not `_pinnedShown`: a covered card's timeout must run on). |
| 3, R2 | done | `components/Nudge` (`scale`, `fire()`, `minInterval`) in StatusItem, WorkspacePill and CompactSlot (`minInterval: 0`). Test `test_nudge`. |
| 4 | done | `bar/WheelStepper` (`feed(delta): int`) in StatusItem, WorkspacePill, WorkspaceStrip, ActiveWindow. |
| 7 | done | inline `component Slot: CompactSlot` in the Notch, used twice. |
| 8, R5 | done | `components/NotchSpring` for both bulge Behaviors and the slot width. |
| 9 | done | record field `live` gone (notifications.js, `_arrive`, `_drop`, tests); liveness stays `id in _live`. |
| 10 | done | `bulgeSize` knows toast, osd, event and card; Toast and Osd use it; mode/result/rest/hidden refused (test). Doubled size comments in ActivityCard and EventLine gone. |
| 14, R10 | done | `_currentContent` bound to `_currentLayer`; maskArea reads `_pinnedShown`; Theme's inputs a local; Notifications `_recount()` (also at load); Toast/ActiveWindow `_iconFrom`. |
| 15, R13 | done | hypr.js `bumpFocus` dead guard gone; `H.address()` for `parseTitleEvent`, `_onUrgent`, `_onActiveWindow`; the bar.js title comment above `titleWidth`. |
| R12 | done | `H.primary(names)` in `fixedIds` and `Bar._primary`; Brightness uses `H.INTERNAL`. |
| E5, E13 | done | WorkspacePill `_iconKey`, ActiveWindow `_glyphKey`: string keys, so the Repeaters keep their delegates when nothing changed. |
| E6 | done | Hypr assigns `windows`/`workspaces` only on a JSON difference. 07 §6. |
| E7 | done | `activewindowv2` refreshes the toplevels only. 07 §6. |
| E14 | done | Brightness reloads only the level files; the maxima load once when the scan names the device. |
| `surfaces.notch.cardWidth` | done | removed from tokens.json (nothing read it; `surfaces.card.width` is the one). |
| `unique()` twice | skipped | three lines; sharing it would make hypr.js (which imports nothing) import a core library. |
| `Hypr.windowForApp` cache | done | `Apps.idFor(class)` from the `_byClass` cache; mock and test double updated. |
| s3bus pointer/wheel, `setting()` | done | `Nested.vpointer()` (refuses without a nested display) for click, pointer, wheel; `setting()` and `write_resolution` use `aptus.atomic.write_json`. |

Checks:
- After the mechanism changes: e2e 64/64.
- Final: `tests/run` 348 unit, 296 QML, qmllint 0 warnings on 152 files; e2e 64/64 (247 s).
- Idle budget (full run): cpu 0.08 %, main thread 1.35 wakeups/s, rss 250 MB (budget 0.3 %, 2/s,
  260 MB; the v2 run before this work: 0.07 %, 1.33/s, 254 MB). The budget file alone: 0.07 %,
  1.45/s, 220 MB. Under the animation load: shell cpu 22.8 % of one core (budget 50 %).
- Screenshots (`APTUS_SHOTS` in the worktree, not committed) against `tests/e2e/shots/`: no
  visual change. Eight shots differ only in the clock's time and date (taken a day later;
  elsewhere at most 5 levels of antialiasing). `fullscreen-critical.png` came out 931×494 instead
  of 931×1002 (the nested output's size follows the host window); in the shared area only the test
  terminal's prompt differs, the toast matches.

### Wave-2 simplify and the closing checks (main session, 2026-11-12)
- Four read-only reviewers (reuse, simplification, efficiency, altitude) found ~45 items after
  deduplication (`.claude/briefs/wave2-simplify.md`, not tracked); two worktree agents applied them
  (Python/S2 and shell/S3 + core, their subsections above), merged as `aa48edd` and `ba42b69`
  (conflict: PHASES.md only, both parts kept).
- `security-review` on the Python simplify diff (`19575f5..aa48edd`, lib/bin/hypr: guard
  `Type=notify` + `NOTIFY_SOCKET`, `lease/inotify.py`, `paths.below`/`plain_name` replacing four
  containment helpers, `log.setup_tool`, `dconf dump`, preflight, `hypr/paint.lua`): no finding at
  ≥ 8/10 confidence, none at Medium. The one semantic difference (a root resolving to `/` now
  counts every path as below it) needs a trusted variable or the user's own symlink.
- Final state of wave 2 on `v2`: `tests/run` 369 unit, 296 QML, qmllint 0 on 152 files; e2e 65/65
  in a nested Hyprland; idle 0.10 % cpu, 1.22 main-thread wakeups/s, 249 MB.
- Lenno's round trip, after `git switch v2` in Umbriel:
  1. `cd ~/Code/Projekte/aptus && ./install.sh` (the hyprland.lua diff is shown first).
  2. `systemctl --user is-enabled aptus-recover.service` → `enabled`.
  3. `python3 tests/e2e/slot_hashes.py > ~/aptus-before.txt`; `aptus doctor isolation` → all pass.
  4. Log out, log into Hyprland: `aptus lease status` → `state: held`; `hyprctl configerrors`
     empty; `python3 ~/Code/Projekte/aptus/tests/e2e/slot_hashes.py | diff ~/aptus-before.txt - |
     head` shows differences; look at kitty, Ghostty, a GTK app.
  5. `kill -9 $(pidof Hyprland)`, log into Umbriel: the slot_hashes diff prints nothing; `aptus
     lease status` → `state: none`; `aptus doctor isolation` passes; `systemctl --user
     show-environment | grep -E '^(APTUS_SESSION|QT_QPA_PLATFORMTHEME|XCURSOR_THEME|HYPRCURSOR_SIZE)='`
     prints nothing.
  6. Power-off variant: Hyprland, lease held, hold the power button ~10 s, boot, Umbriel, repeat 5;
     `journalctl --user -b -u aptus-recover.service` shows the recovery.
  7. P-04: steps 5–7 of P-04 in design/probes.md.

## S7 · Windows

### Phase 1 · plan (2026-11-13)

**Goal.** surfaces/overview.md complete: §1 the switcher (MRU from `activewindowv2`, the 150 ms
quick switch, cards with thumbnails captured once, app cycling, close, cancel, commit on Alt
release, click and Enter), §2 the overview (the bar's lower edge drops, the workspace pills morph
into the cards (M-14), live thumbnails, type-to-filter with "N matches on <monitor>", keyboard and
pointer interactions, drag to move a window (M-15), F2 rename with `workspaces.json`, the edge
cases), §3 the scratch terminal (special workspace `scratch`, its rule and animation, the bar's
scratch pill, `Super+Shift+minus`). Probes P-09 and P-10. Worktree note: the worktree was created
from `main` (v1); its branch was reset to `v2` at `fd00107` before any work (brief).

**What exists** (S1–S3): the stubs `Switcher` (service), `SwitcherStrip` (NotchMode, registered
in NotchModes), `Overview` (Drawer with `pillRects`, hosted by a DrawerSlot in MonitorShell with
the back handler registered); the Shortcuts routes `switcher-next/-prev/-commit` (to the service)
and `overview`, `overview-open`, `overview-close` (behind `notBuilt`); the binds of 09 §7
(`ALT + Tab`, `ALT + SHIFT + Tab`, the `ALT + Alt_L` release bind, `SUPER + Tab`,
`SUPER + minus`, `SUPER + SHIFT + minus`) and the gestures; the scratch window rule, the
`workspace.created` handler and the `specialWorkspace` animation; `rules.js` (Overview alone,
notch-mode morphs, the away catcher); `Hypr` (windows with geometry, workspace records, names in
`workspaces.json` through `setWorkspaceName`, `moveToWorkspace`, `focusWindow`, `closeWindow`,
`windowAt`, the scratch pill in the strip); `Bar.pillRects`; the tokens `surfaces.switcher.*`,
`surfaces.overview.*`, `motion.catalogue.overview` and `drag`; the setting `switcher.scope`;
the bar's pill menu opens the overview with `{ workspace, rename: true }`.

**Architecture decisions** (not spelled out in the spec):

1. **Logic in pure JS** (the S1/S3 pattern), tested by qmltestrunner:
   `shell/services/js/switcher.js` (the switcher's window list in MRU order for a monitor and
   `switcher.scope`, with the seed from Hyprland's `focusHistoryID` for windows the MRU has not
   seen; the selection steps (wrap), app cycling (next card of the same class), the selection
   after a card leaves (it moves right, the last one left), whether badges show (windows span
   workspaces), strip width (`cards × cardPitch + padding`, ≤ `maxWidth`) and the scroll that
   keeps the selection centred; the state machine idle → armed (150 ms) → shown with its
   transitions as a pure `step(state, event)` returning the next state and the effects
   (`open`, `close`, `focus`), so the Alt timing races are unit-tested) and
   `shell/surfaces/overview/js/overview.js` (cards of a monitor: used + active workspaces in id
   order, then "new"; the layout: card scale = monitor logical width × `cardScale`, the body
   height from `overview.drop`, field/cards/labels rows; a window's rectangle inside its card
   (radius `windowRadius × scale`, min 4), z-order (tiled, then floating by focus, fullscreen
   filling the card); reading order for ↑↓; the filter (title, class, workspace name; matches,
   first match, cards without a match, matches on other monitors); keyboard navigation over
   (card, window) selections; the first free workspace of this monitor for a drop on "new"
   (its fixed ids from `hypr.js fixedIds`, else the lowest unused id); the scroll that keeps the
   selected card visible (centred beyond 5); `lerpRect` for the pill → card morph). switcher.js
   reuses `hypr.js` (`bumpFocus`, `isAddress`) through `.import`.
2. **Switcher service** (`Switcher.qml`, thin): keeps `mru` from `Hyprland.rawEvent`
   `activewindowv2` (`H.bumpFocus`), holds `phase` ("idle" | "armed" | "shown"), `items` (the
   snapshot taken at the first Alt+Tab: window records), `index`, `monitor`; a 150 ms timer
   (`altThresholdMs`) moves armed → shown (`SurfaceManager.open("switcher")`); `commit()` focuses
   the selected window (`Hypr.focusWindow`, which switches workspace and monitor; the surface is
   closed first, as the away catcher does) or, armed, does it without any UI; `cancel()`;
   `select(i)`, `cycleApp()`, `closeSelected()` (`Hypr.closeWindow`; the card leaves when Hyprland
   drops the window, then the selection moves right). `surfaceClosed(…, "switcher")` from anyone
   else (another surface opened, the active monitor changed) returns it to idle without focusing.
   A commit while idle (every Alt release fires the transparent bind) does nothing.
3. **SwitcherStrip** (NotchMode): `bulgeWidth = min(n × cardPitch + padding, maxWidth)`, height
   card + the same outer margin as the sides; a horizontal ListView (model synced by address like
   `bar.js syncIds`, so a leaving card keeps its delegate): `SwitcherCard` (thumbnail 160 × 96 r 8:
   `ScreencopyView` of the toplevel, `live: false`, captured once on creation; app icon on `raised`
   when there is no content or the window is hidden; icon 20 + app `bodyStrong`; title `micro`
   `ink.meta`; workspace badge `micro` top-left when windows span workspaces, a `terminal` badge
   for scratch windows); the `current` wash as one highlight moving on `spring.snappy`, the
   selected thumbnail lifted `selectedLift`; cards stagger `staggerMs` on open; a leaving card
   fades and slides `dismiss.slide` (M-21 style), the others close the gap (`standard` 200); the
   strip scrolls past `maxWidth` with the selection centred. Keys while shown (exclusive): Tab /
   Shift+Tab / ← → step, `` ` ``/`^` (the key above Tab, by scan code, any layout) app cycling,
   Q close, Esc cancel, Enter commit; pointer: click selects and commits, middle click closes, hover
   wash.
4. **Overview** (Drawer, loaded only while open or closing): its `bulge` is dock `topFull`, height
   = `overview.drop − bar.height` on `spring.notch` when opening and `exit` 260 ms when closing;
   `busy` while that height is above 0; the morph progress of every card is that height over its
   target, so the cards, the frame's dropping edge and the pills move as one (M-14). Each card's
   rectangle is `lerpRect(pill rect, card slot, progress)` (its pill from `pillRects`; the "new"
   card and cards without a pill start at the strip's end), the pill's look (accent fill for the
   active one, `raised` for used ones, the label) crossfades into the card's (`raised`, windows,
   2 px accent ring on the active card); window thumbnails fade in from `thumbDelay`, the field
   from `fieldFadeDelayMs`. The content area below the drop is dimmed (`scrim` ×
   `backdropScrimAlpha`, rounded like the frame's inner corners); a click there goes through the
   away catcher (close + focus replay). Live `ScreencopyView`s (`live: true`) for every window
   while open (P-09 decides the fallback: captured on open, refreshed every 1 s). Keys: the
   field keeps the focus; the overview sees each key first (a `keyFilter` hook on Field) for
   ← → cards, ↑ ↓ windows (reading order), Enter / Shift+Enter, F2, Ctrl+Delete, digits while the
   field is empty; everything else types. Selection = (card, window or none); the selected card
   or window shows the focus-ring geometry in accent (03 §9 Thumb), the focused window a 1.5 px
   accent ring, filter matches a 1.5 px `ink.sec` ring, non-matches 25 %, cards without a match
   dim. "N matches on <monitor>" (the monitor with the most) shows below the field when nothing
   here matches; Enter closes this overview, focuses that monitor and opens its overview with the
   query. F2 turns the label into a Field (Enter saves through `Hypr.setWorkspaceName`, which
   writes `workspaces.json` and renames; Esc cancels through the back handler; empty removes);
   `args.rename` (the pill menu) starts it on `args.workspace`. Drag (threshold
   `Tokens.dragThreshold`): a proxy thumbnail lifts (`drag.liftScale`, shadow) and follows 1:1,
   the card under it gets `accentWash`; a drop moves the window (`Hypr.moveToWorkspace`, onto "new":
   the first free workspace of this monitor) and the new card's window flies from the drop point
   into its slot (`standard`, `drag.fly`); a drop elsewhere flies back. Click: card → workspace,
   window → window; middle click closes a window.
5. **Shared element M-14 needs the bar's pills hidden** while the overview is loaded (they are
   the cards then): MonitorShell passes `overview.item !== null` to the Bar, the strip fades its
   pills and capsule out (opacity, geometry kept, so `pillRects` stays valid). Shared commit.
6. **Observability for the e2e tests**: `OverviewState` (singleton in qs.surfaces.overview)
   holds per monitor { loaded, query, card, window, renaming, cards, elsewhere }, written by the
   Overview; Ipc's `shell state` lists it and the Switcher's { phase, index, items, monitor }.
7. **Scratch terminal**: the rule, binds, `close_special_on_empty` and the animation exist (S1);
   S7 checks them nested with ghostty (size 70 % × 60 %, x centred, top 8 px below the bar, the
   slide), checks that `Super+Shift+minus` into a scratch workspace that does not exist yet does
   not also start a terminal (the `workspace.created` handler sees `is_empty`), the scratch pill
   and the switcher's `terminal` badge; a defect found there is fixed in `hypr/` (shared commit,
   09 updated).

**Files** (new unless noted):

| Area | Files |
|---|---|
| switcher | `shell/services/Switcher.qml` (filled), `shell/services/js/switcher.js`, `shell/surfaces/switcher/{SwitcherStrip (filled),SwitcherCard}.qml`, `switcher/qmldir` |
| overview | `shell/surfaces/overview/{Overview (filled),OverviewCard,OverviewWindow,OverviewState}.qml`, `overview/js/overview.js`, `overview/qmldir` |
| tests | `tests/qml/tst_switcherlogic.qml`, `tests/qml/tst_overviewlogic.qml`, `tests/e2e/s7win.py` (test windows, typing, pointer drag), `tests/e2e/test_s7_switcher.py`, `test_s7_overview.py`, `test_s7_scratch.py`, `test_s7_monitors.py`, `test_s7_budgets.py` |
| probes | `design/probes.md` P-09, P-10 |

**Shared changes expected** (each its own `S7 shared: <file>: <why>` commit):
`shell/services/Hypr.qml` (`toplevel(address)`: the Wayland toplevel for `ScreencopyView`;
`refreshWindows()`: the clients once on open; `focusMonitor(name)`: the jump to another
monitor's matches); `shell/registry/Shortcuts.qml` (`overview` out of `notBuilt`);
`shell/registry/Ipc.qml` (switcher and overview summaries); `shell/windows/MonitorShell.qml` +
`shell/surfaces/bar/{Bar,WorkspaceStrip}.qml` (pills lent to the overview, decision 5);
`shell/components/Field.qml` (`keyFilter`, decision 4); `theme/tokens.json` (what the spec implies
but has no token for: the "new" card's width, the live-thumbnail limit and the refresh period of
P-09's fallback, the switcher card's inner layout if spacing tokens do not cover it);
`tests/e2e/vpointer.py` (a `drag` command: press, move, hold, release in one connection, for
M-15 and its screenshot); `hypr/*.lua` only if the scratch check finds a defect.

**Risks.** (a) `ScreencopyView` of toplevels in the nested session (protocol, `live: false`
capturing once): measured in phase 5; without content every surface shows the app icon (spec edge
case). (b) Full-size capture buffers per window (P-09's 40 MB). (c) The `ALT + Alt_L` release bind
while the shell holds the keyboard (P-10): nested only through `hl.dsp.global`; the physical part
is Lenno's. (d) `focuswindow` while the layer still holds the keyboard: the surface closes first,
then the focus is dispatched (as the away catcher); e2e checks the focused window. (e) The morph
when the strip changes while the overview is open (a drop creates a workspace): cards fly back to
the pill rects of the moment. (f) Removing an output with live `ScreencopyView`s open. (g) The
150 ms timer racing the release: one state machine decides, unit-tested. (h) `workspace.created`
with `is_empty` on a move into a new scratch workspace.

**Checks (end of S7).** `tests/run` green (pytest, qmltestrunner with the two logic tests,
qmllint 0); `pytest tests/e2e` green incl. `test_s7_*`: every switcher, overview, workspace and
scratch key of 05 §6 (binds listed in `hyprctl binds`, shortcuts through `hl.dsp.global`); ways
out (switcher: Esc, release, click, Enter; overview: Esc, Super+Tab, a click on the dimmed area
whose focus reaches the window under it, activation); multi-monitor (only this monitor's
workspaces; "N matches on <monitor>" with a headless second output; removing it with the overview
open); the overview unloads after its exit; P-09 numbers and the 07 §12 overview budgets;
screenshots at 1920 × 1080, dark and light (switcher with 5+ cards, overview with 3 workspaces and
a filter typed, a rename, a drag, the scratch terminal), compared with overview.md;
`hyprctl configerrors` empty; no shell-log line above `info`.

### Phase 2 · structures (2026-11-13)

**What.** The data shapes, no behaviour: `services/js/switcher.js` and
`surfaces/overview/js/overview.js` hold only their header (item, state, event, effect, geometry;
card, layout, window rect, selection, filter result, drop). Properties added: `Switcher.qml`
(`mru`, `phase`, `items`, `index`, `monitor`; the stub functions stay), `SwitcherStrip.qml`
(`items`, `index`, `badges`, `_geometry`, `_highlightX`, `_scroll`, `_model`, `_leaving`),
`Overview.qml` (`pillRects`, `query`, `selection`, `renaming`, `monitorRecord`, `layout`, `cards`,
`windowsByCard`, `filter`, `progress`, `_drop`, `_scroll`, `_drag`, `_flyFrom`, `_openedAt`).
New types, properties and signals only: `SwitcherCard`, `OverviewCard`, `OverviewWindow`,
`OverviewState` (singleton, `monitors`); both qmldirs list them. `tests/e2e/s7win.py`:
`CLASS_PREFIX` and the `S7Window` record (named so that pytest does not collect it as a test
class).

**Checked.** `tests/lint.sh`: 158 files, 0 warnings (the unused `qs.components` imports of the new
types dropped until phase 7 needs them); `s7win.py` parses.

### Phase 2 review (fresh subagent, the phase-2 diff only)

No must-fix; eight should-fix, six nits. All taken, in the phase-3 commit (the same files):
1. `Switcher.mru` duplicated Hypr's `_focusOrder` (same event, same `bumpFocus`): dropped; Hypr
   gets a readonly `focusOrder` (shared commit, phase 7).
2. `selection.card` was an index into `cards` while rename, drag and drop used workspace ids (a
   drop on "new" or an emptied workspace shifts indices): every card reference is now a workspace
   id, `NEW` (0) for "new", `NONE` (−1) for none.
3. Drawer → Choreographed fades and lifts the whole root from `contentDelay`, which breaks M-14
   (cards must leave the pills at t = 0): Overview sets `choreographed: false`, `opacity: 1`,
   `transform: []` and has its own `_fieldShown` / `_thumbShown`.
4. The monitor record's units: x, y logical, width, height physical, windows logical; the
   logical monitor size comes from the Overview item (rotation needs no handling). Header fixed.
5. Closing a window (Q, middle click) bypassed the state machine: event `close` and effect
   `closeWindow` added.
6. A leaving switcher card had no record once it left `Switcher.items`: switcher.js `rows`
   (`[{ address, item, leaving }]`, `rowsFor`, `dropRow`), the strip's `_rows`; `_leaving` gone.
7. `OverviewWindow.dragging` / `_dragging`: the public one is set from `Overview._drag.address`,
   the private one is `_pastThreshold`; `shown` / `thumbsShown` → `thumbShown` on both types.
8. `OverviewCard.cardWidth/cardHeight` duplicated the slot: dropped; the header defines the slot
   (the body, overview coordinates, scroll applied; the label below it).
9. Drag naming: `_drag.from` / `to` like a drop; −1 is "none" everywhere (`renaming` too).
10. `OverviewCard._nameNow` (a computing binding) and `renameCancelled` dropped: Esc reaches
    the overview's `back()`, which cancels a rename.
11. `SwitcherCard.index` (clashes with a delegate's `index`) → `position`; `badge` →
    `workspaceBadge`.
12. Item fields: `workspaceLabel` dropped (the badge shows the workspace number), `hidden` is
    Hyprland's flag only (capture failure is the card's `_hasThumb`), `fullscreen` dropped.
13. `OverviewState.loaded` dropped (an entry exists only while loaded); `selection.window` →
    `address`.
14. `next` / `prev` events always carry the snapshot candidates; step() uses them only when idle,
    so Switcher.qml never decides by phase.

### Phase 3 · signatures (2026-11-13)

**What.** Every function with its doc comment and a body that throws "not implemented":
- `switcher.js` (imports hypr.js): constants `PHASES`, `EVENTS`, `SCOPES`; `idle`, `itemsFor`,
  `spansWorkspaces`, `step`, `wrap`, `nextOfApp`, `without`, `rowsFor`, `dropRow`, `geometry`,
  `cardX`.
- `overview.js` (imports hypr.js): `NEW`, `NONE`, `DIRECTIONS`; `cardLabel`, `cardsFor`,
  `layoutFor`, `cardIndex`, `contentWidth`, `slotRect`, `scrollFor`, `windowRects`,
  `readingOrder`, `matches`, `filterFor`, `navigate`, `initialSelection`, `firstFree`,
  `dropTarget`, `digitWorkspace`, `lerpRect`, `pillRect`.
- `Switcher.qml`: `pick`, `cycleApp`, `closeWindow`, `summary`, `_apply`, `_snapshot`,
  `_onWindows` (next/previous/commit/cancel keep their stub bodies until phase 7, the shortcuts
  call them).
- `SwitcherStrip.qml`: `back`, `_onKey`, `_syncRows`, `_dropRow`, `_rowX`; `SwitcherCard`
  signal `exited` (qmllint: `left` shadows Item's final member).
- `Overview.qml`: `back`, `_activate`, `_moveFocusedHere`, `_goToWorkspace`, `_goToWindow`,
  `_jumpElsewhere`, `_startRename`, `_finishRename`, `_closeWindow`, `_onKey`, `_dragStart`,
  `_dragMove`, `_dragEnd`, `_publish`; `OverviewWindow._pressed/_moved/_released`;
  `OverviewState.set`.
- `tests/e2e/s7win.py`: `S7Window` (`client`, `address`, `workspace`, `focus`, `to_workspace`,
  `close`), `spawn`, `close_all`, `active`, `switcher`, `overview`, `surface_open`, `type_text`,
  `chord`, `drag`, `headless` (context manager), `shot`; `SHOT_MODE`, `SHOT_POSITION`.

**Shared signatures (written in phase 7, each its own `S7 shared` commit):** `Hypr.focusOrder`
(readonly, the MRU), `Hypr.toplevel(address)` (the `HyprlandToplevel` for `ScreencopyView`),
`Hypr.refreshWindows()` (the clients once on open), `Hypr.focusMonitor(name)`; `Field.keyFilter`
(`function(event): bool`, called before the TextInput handles a key); `Bar`/`WorkspaceStrip`
`lent: bool` (pills hidden while the overview is loaded); `bar.js syncIds(model, ids, key)` (the
key's name, default `wsId`; the switcher's rows sync by address); `Ipc` summaries `switcher`
(`Switcher.summary()`) and `overview` (`OverviewState.monitors`); `Shortcuts` (`overview` out of
`notBuilt`); `vpointer.py drag X0 Y0 X1 Y1 W H [HOLD_MS]`; tokens `surfaces.overview.newCardWidth`,
`liveThumbMax`, `thumbRefreshMs` (P-09's fallback).

**Planned tests:** `tst_switcherlogic.qml` (items and MRU, scope, scratch, badges, every state
transition incl. commit while idle, wrap, app cycling, without, rows, geometry and scroll),
`tst_overviewlogic.qml` (cards, labels, layout at 1920 × 1080, slots and scroll, window rects incl.
floating order, fullscreen and clamping, reading order, filter incl. elsewhere, navigation,
initial selection, firstFree in each monitor arrangement, drop target, digits, lerp, pill rects);
e2e `test_s7_switcher.py`, `test_s7_overview.py`, `test_s7_scratch.py`, `test_s7_monitors.py`,
`test_s7_budgets.py`.

**Checked.** `tests/lint.sh` 0 warnings; `s7win.py` parses.

### Phase 4 · TODO markers (2026-11-13)

**What.** `TODO(phase)` markers (27) at every place of the owned code that changes: the
Switcher's stub bodies, its timer and connections; the strip's derived properties, bulge size,
keys, content and key handling; the cards' look, entrance, leave and pointer handling; the
Overview's derived properties, bulge and `busy`, open/close sequence, dimmed area, field, card
row, drag proxy and fly, OverviewState publishing and perf log; OverviewCard's morph, window
layer, rings and rename field; OverviewWindow's capture, rings and press handling.

**Shared change points** (not marked in the shared files: a marker there would be a shared
change of its own and collide with the parallel S4 worktree; each becomes one `S7 shared`
commit in phase 7):

| File | Change |
|---|---|
| `shell/services/Hypr.qml` | readonly `focusOrder` (= `_focusOrder`); `toplevel(address)` (the `HyprlandToplevel` of a window, for `ScreencopyView.captureSource`); `refreshWindows()` (queue a toplevel refresh, `_refresh(["toplevels"])`, the overview's "once on open"); `focusMonitor(name)` (`hl.dsp.focus({ monitor = … })`) |
| `shell/components/Field.qml` | `keyFilter` (a function(event) → bool the TextInput's `Keys.onPressed` asks first; digits with no text, Ctrl+Delete) |
| `shell/surfaces/bar/Bar.qml`, `WorkspaceStrip.qml` | `lent: bool`: the pills and the capsule fade out (opacity, geometry kept) while the overview is loaded, since its cards are the pills then (M-14) |
| `shell/windows/MonitorShell.qml` | `Bar { lent: overview.item !== null }` |
| `shell/surfaces/bar/js/bar.js` | `syncIds(model, ids, key)`: the key's name (default `wsId`), so the switcher's rows sync by `address` |
| `shell/registry/Ipc.qml` | `switcher: Switcher.summary()` and `overview: OverviewState.monitors` in `serviceSummary` |
| `shell/registry/Shortcuts.qml` | `overview` out of `notBuilt` |
| `theme/tokens.json` (+ `tests/qml/mock` copy via mkmock) | `surfaces.overview.newCardWidth`, `liveThumbMax`, `thumbRefreshMs` |
| `tests/e2e/vpointer.py` | `drag X0 Y0 X1 Y1 W H [HOLD_MS]` (press, stepped motion, hold, release in one connection) |
| `design/probes.md`, `design/surfaces/overview.md`, `design/09-hyprland.md` | P-09 and P-10 results; spec updates where a fallback applies |
| `hypr/*.lua` | only if the scratch check finds a defect |

**Checked.** `tests/lint.sh` 0 warnings.

### Phase 3 review (fresh subagent, the phase-3 diff only; arrived after the phase-4 commit)

One must-fix, ten should-fix, nits. All taken (fixed under the rules of phases 2–4, one commit):
1. (must) OverviewCard had no way to hold or report its windows: it gets a default property
   `windows` (alias of its window layer); the Overview puts a Repeater of OverviewWindows into
   each card, binds their state and handles their signals itself (header says so).
2. `SurfaceManager.open` returns false also when the open is queued behind polkit; a late queued
   open would show the switcher while idle: event `opened` (from `surfaceOpened`), which closes a
   switcher that is not `shown`; `close` effects carry their monitor; `closed` carries the
   monitor too, so Switcher.qml forwards every event without deciding.
3. Re-entrancy: `_apply` writes the state before it runs the effects (documented in both
   files); the header lists the idle no-ops (commit from the release bind, a stale threshold,
   late closed/gone).
4. `without`: the selection stays on its window when another card left (index − 1 when that one
   was left of it); only when the selected card left does it move right.
5. New `reconcile(selection, previousCards, cards, order)`: a stale selection after Ctrl+Delete,
   a drop that empties a workspace, a window closed from outside; Overview `_previousCards` and a
   TODO.
6. `layoutFor` loses `count` (unused) and states the rule for tall monitors: the scale shrinks so
   the row fits above `drop`; the layout carries `width`, `height` and `top`.
7. `scrollFor` decides by "content wider than the row" (the token `maxCardsBeforeScroll` is what
   that means at 1920 px); `i = −1` keeps 0. `pillRect`'s fallback uses `layout.top`.
8. `SwitcherStrip._rowX` dropped: a card sits at `cardX(item index)`, a leaving card keeps its x
   (header and TODO say so).
9. The focused window comes from the moment the overview opened: `Overview._focused`
   (`Hypr.activeWindow`, else `Hypr.focusOrder[0]`), since Hyprland may report none while the
   overview holds the keyboard.
10. `Switcher.closeSelected()` (Q) beside `closeWindow(index)` (middle click): no −1 sentinel.
11. Nits: `_apply`'s effect list; `windowRects(…, monitorRecord, …)`; `initialSelection` args
    `{ workspace, rename, query }`; "new" → `firstFree` for Enter, click, digits; OverviewCard's
    default card id −1; OverviewWindow's signals in scene coordinates (= the overview's);
    `badges` in `Switcher.summary()`.
12. s7win.py: `S7Window.address` is a field cached at spawn; every wtype/grim call goes through
    `nested_env()` (refuses a missing or real display); `drag`'s hold is in seconds. Noted:
    `Nested.screenshot` (shared) has no such check; S7 does not call it.

### Phase 4 review (fresh subagent, the phase-4 diff; it ran before the phase-3 fixes landed)

3 must-fix, 11 should-fix, 3 nits. Fixed (markers 27 → 79, each one change point):
1. (must) A card's window slot: already the phase-3 fix (default property `windows`).
2. (must) The card row was "a clipped Item (layout.row)", but the cards start on the pills in
   the bar, outside the row: the clip now spans row.x to its right edge and y 0 to the row's
   bottom, the cards stay in overview coordinates.
3. (must) Clicks between the cards fell through to the away catcher (closing the overview and
   focusing a window under the body): a MouseArea over the dropped body eats them; the strip
   likewise over its padding.
4. The strip syncs its rows also in `Component.onCompleted` (the items exist before it does).
5. Markers for `_highlightX` (cardX(index), SnappySpring) and `_scroll` (standard, selectMs);
   `_geometry` counts the rows (a leaving card keeps its room); `_rowX` was already gone.
6. Delegate and signal wiring marked for SwitcherCard, OverviewCard, OverviewWindow ("new"
   clicked → the first free workspace).
7. Selection upkeep: query → `filter.first`; cards / order changes → `reconcile`, a vanished
   rename or drag target ends; a finished rename gives the field its focus back.
8. Publishing: `_entry` (new readonly property) binds everything OverviewState shows, its change
   publishes; the perf marker names its sources (first `frameSwapped`, all thumbnails in).
9. P-09's fallback has its place: `_live` (new readonly property: window count against
   `liveThumbMax`) and a refresh Timer per window (`thumbRefreshMs`).
10. Reduced motion (04 §7) marked in Overview and SwitcherCard.
11. The fly waits for the moved window in its new card; it stays hidden there until it lands.
12. Tokens: the dragged original fades to `filterDimAlpha` (no "faint" alpha); the card's icon
    is `surfaces.switcher.iconSize`, the overview's `appIcon.overview`; focused compares the
    address with `_focused`. OverviewCard gets `labelGap` / `labelHeight` from the layout.
13. Every marker is now one change point with at most two lines.
14. `_apply`'s doc: `closeWindow`, and a refused or queued open feeds `refused`.
15. The Switcher markers describe the calls instead of spelling out JS.
16. `bar.js syncIds(…, key)` stays a shared change (reuse over a second copy, rule 7).
17. The window layer clips to the card body (pill and slot differ in aspect during the morph).

### Phase 5 · probe (2026-11-13)

What was done: the whole stage written once quickly on the throwaway branch `s7-probe` (kept as
the phase-7 reference: switcher.js and overview.js bodies, Switcher, SwitcherStrip, SwitcherCard,
Overview, OverviewCard, OverviewWindow, OverviewState, the shared changes, and `probe/` with the
drive helper, the P-09 / P-10 scripts and the notes), then run in a nested Hyprland with kitty test
windows started inside it (5 on the nested window's output, 10–13 on a 1920 × 1080 headless output
created with `hyprctl -i <nested> output create headless`); binds driven with `hl.dsp.global`,
keys with wtype and the pointer with vpointer on the nested socket only. The machine rebooted in
between (the scratchpad and the first nested session gone); the probe branch was committed after
every step since.

How it was checked, and the result:
- Switcher: Alt+Tab arms, shows after 150 ms, Tab / ← move, commit focuses, a quick Alt+Tab
  switches without showing, Esc cancels, Q closes the window and its card leaves. Works.
- Overview: Super+Tab drops the edge to 330, pills grow into cards (grim burst during open and
  close), active ring, focused and selection rings, typing filters ("gam": 1 match, selected),
  F2 renames (workspaces.json in the temp HOME), a vpointer drag moves w9 to workspace 2, a click
  on the dimmed area closes and focuses the window under the pointer, "5 matches on S7SHOT ·
  Enter jumps there" jumps, removing the output with the overview open does not crash.
- Scratch: `toggle_special("scratch")` starts ghostty --class=aptus.scratch floating
  1344 × 648 at (288, 40) on 1920 × 1080 (70 %, 60 %, 8 px below the bar). Works as configured.
- P-09 and P-10: see design/probes.md (entered in phase 7): live 10 windows 60 fps held,
  +10 MB Pss cold / +0–1 MB warm; P-10 100/100 after the focus fix.

Gaps found and filled into phases 2–4 here (structures, signatures, markers; no bodies):
1. switcher.js: the MRU helper `rank(window, focusOrder)` was missing from the signatures.
2. The strip overflowed a 931 px monitor: geometry gets maxWidth lowered to the room inside the
   frame (marker).
3. ScreencopyView paints aspect-fit inside its own size: the switcher thumbnail sizes the view to
   cover (marker).
4. A capture ends when its window resizes meanwhile (tiling reflow; Quickshell logs "Ending
   recording due to screencopy failure", no `stopped`): SwitcherCard and OverviewWindow get
   `_paused`, `_retries`, `_restartCapture()` (restart on a size change and on `stopped`).
5. P-09's fallback changed: a `captureFrame()` per window every second cost ~300 ms/s CPU at
   ~40 fps (as much as live); without it 0 fps. The fallback now captures once (and after a
   resize) and keeps only the selected window live; `thumbRefreshMs` becomes `thumbRetryMs` (the
   delay of a repeated restart).
6. First frame 18–30 ms with the windows' captures starting in it; making the windows after the
   first `frameSwapped` gives 3–11 ms: `_windowsMade`, `_createdAt` (the log also shows
   created → frame), `_openedAt` set in onOpenChanged (args arrive after `open`).
7. `_flyFrom` carries `to`; the flying window is hidden through the delegate's `visible`.
8. The drop target's accentWash was hidden under its windows: they dim to filterDimAlpha.
9. The row clip ends at the dropped edge (the row's bottom cut the rename field).
10. The elsewhere line overlapped the row: centred in the padDrawer gap.
11. OverviewState kept a stale entry after an output's removal (monitorName already ""):
    `_publishedAs`.
12. Shared (phase-7 commits): Hypr.focusWindow is refused while the shell layer still holds the
    keyboard and the release refocuses the previous window (1/100 commits right; `Qt.callLater`
    does not help): it remembers the wanted window for 500 ms and re-dispatches once on the
    first activewindowv2 to another window (100/100); S3's Hypr.renameWorkspace sent `id =` but
    hl.dsp.workspace.rename wants `workspace =` ("'workspace' is required").
13. e2e: kitty with `-o remember_window_size=no` (a kitty opened after a full-size one closed came
    up maximized); vpointer coordinates span the layout's bounding box from its origin (4000 once
    the headless output sits at SHOT_POSITION): `layout_box` and `at` in s7win.py.
14. Quickshell's own WARN lines ("Ending recording due to screencopy failure") appear when a
    window resizes during a capture; they cannot be silenced from QML (noted for the clean-log
    check).

### Phase 6 · invariants (2026-11-13)

**Done** (checks only; the stubs keep their `throw`, no TODO removed, new `TODO(phase)` markers for
the postconditions):
- `switcher.js`: `invariant()` ("switcher invariant: …"), `checkState` (a known phase; idle holds
  no snapshot, selection or monitor; armed / shown hold a non-empty snapshot with unique
  addresses, the selection inside it and a monitor), `checkEvent` (a known kind with its fields:
  next/prev carry items and monitor, pick an index, close an optional integer index, gone an
  address, opened/closed a monitor), `checkItems`, `checkRows`, `checkTokens`. Every public
  function checks its arguments before the stub's throw; `step` checks state and event.
- `overview.js`: `invariant()` ("overview invariant: …"), `checkTokens`, `checkLayout` (positive
  sizes, the row inside the monitor, a dropped body), `checkCards` (workspaces ascending and once,
  exactly one "new" last), `checkSelection` (no window selected on "new" or none), `checkOrder`,
  `checkRect`. Every public function checks its arguments; Hyprland's records are clamped, not
  refused.
- QML: Switcher._apply gets the marker for a throwing step (logged, back to idle); OverviewState
  refuses an entry without a monitor; Overview notes that its selections come from
  reconcile / navigate only.
- Tests: `tests/qml/tst_switcherlogic.qml` and `tst_overviewlogic.qml`,
  `test_invariants_reject_broken_state` (19 + 20 refusals), run now and pass.

How it was checked: qmllint 0 warnings (158 files); both test files pass with qmltestrunner.

### Phase 6 review (fresh subagent, the phase-6 diff only)

The reviewer saw the goal, the phase-6 rules and `git show 50f9842`; it confirmed the scope
(checks, comments and markers only; every stub keeps its throw; no TODO removed) and that all 39
refusals hit the check they aim at. Findings and what was done:
1. *must* `geometry` refused `index ≥ count`, but the strip's rows follow the items a moment later
   (`geometry(0, 1)` on the first evaluation): only `index ≥ −1` is checked; phase 7 clamps.
2. *must* Hypr's focused monitor is `""` for a tick after a workspace or fullscreen change: a
   next/prev while idle with monitor `""` (or no items) stays idle (header + marker).
3. *should* `cardX(index)` while the strip leaves with index −1: the marker says `max(0, index)`.
4. *should* the strip's maxWidth is at least `cardPitch + padding` (a monitor not yet sized).
5. *should* `firstFree` no longer refuses a monitor missing from Hyprland's list (no fixed ids).
6. *should* `layoutFor` clamps degenerate sizes so its result always passes `checkLayout` (marker).
7. *should* `OverviewState.set("", null)` (an overview that never published) is a no-op.
8. *should* `navigate` checks that the selection names a card of `cards` and a window of its
   order (reconcile stays lenient).
9. *should* positive controls: `test_invariants_take_legal_calls` in both files (idle no-ops,
   next without items or monitor, empty lists, NONE with no cards, slotRect of one card, a
   spring overshoot in lerpRect, a portrait layout, an unknown monitor in firstFree).
10–13. *nits* `isInt` rejects Infinity; overview checks numbers with `isNum` (no coercion);
   `checkSelection` refuses a card below NONE; `checkRows` checks `item.address`.
14. tokens: `newCardWidth`, `liveThumbMax`, `thumbRetryMs` landed in the shared commit 3738300.

How it was checked: both logic tests pass (2 + 2 functions; 22 + 26 refusals, 12 + 11 accepted
calls); qmllint below.

### Phase 7 · implementation (2026-11-13 … 2026-11-16)

**Done:**
- `switcher.js` and `overview.js` bodies behind the phase-6 checks, with the postconditions
  implemented (step's state and effects via `done()`, `checkCards` / `checkLayout` results,
  reconcile / navigate selections, firstFree, scrollFor, windowRects inside the card).
  `layoutFor` clamps degenerate sizes; `geometry` clamps an index ahead of the rows.
- `Switcher.qml`: feeds step(), runs the effects; a throwing step is logged (`Log.error`) and
  the switcher drops to idle. `SwitcherStrip` / `SwitcherCard`: the strip (maxWidth capped to
  the monitor's room), cover-fit one-shot thumbnails, capture restart after a resize
  (`thumbRetryMs`), badges from tokens (`badge.pillHeight`, micro line height).
- Overview from the probe with the phase-5 decisions: windows made after the first frame;
  above `liveThumbMax` only the selected window live, no periodic refresh; capture restart on
  a size change; `_publishedAs` (the entry of a removed output goes); the elsewhere line centred
  in the field–row gap; the drop target's windows dim; the probe's fps counter removed; the fly
  timeout derived from `drag.fly`.
- Shared commits (each `S7 shared: …`): Hypr.qml ×3 (rename field, focusOrder / toplevel /
  refreshWindows / focusMonitor / focus replay, special workspace ids), Field.qml keyFilter,
  bar.js syncIds role, WorkspaceStrip/Bar/MonitorShell pill lending, tokens + specs + probes.md
  (P-09, P-10), vpointer.py drag, Ipc.qml state, Shortcuts.qml.
- Tests: `tst_switcherlogic` (10 functions) and `tst_overviewlogic` (11); `tests/e2e/s7win.py`
  and `test_s7_switcher` (6), `test_s7_overview` (6), `test_s7_monitors` (2), `test_s7_scratch`
  (2), `test_s7_shots` (1), `test_s7_zbudgets` (2: budgets, clean log).

**Found by the tests and fixed:**
1. Shift+Tab reached the strip as Tab with Shift held (wtype): both are "previous".
2. The first match was selected in `onQueryChanged`, while `filter` still held the previous
   query's result: now on the filter's change (`_appliedQuery`).
3. Hyprland 0.57 lists a client's special workspace without an id: every scratch window had
   workspace −1, so the bar's scratch pill never showed and the switcher left the scratch
   terminal out (shared fix in Hypr.qml; switcher.js takes −1 as a workspace when a record has
   that id, which is Quickshell's id for a special workspace).

**Numbers (nested, headless 1920 × 1080, 4 windows, warm opens):** overview first frame 1–2 ms
after the open (budget 16.7), thumbnails 18–26 ms (budget 120).

**Screenshots** (`tests/e2e/shots/`, 1920 × 1080, dark and light): `s7-switcher-*` (six cards,
workspace badges, cover-fit thumbnails), `s7-overview-filter-*` ("build": two matches ringed,
others dimmed, the first selected), `s7-overview-rename-*` (card 3's label a field with
"Code"), `s7-overview-drag-*` (the lifted proxy over card 4, its windows dimmed),
`s7-scratch-*` (ghostty floating 70 % × 60 %, 8 px under the bar, the bar's scratch pill).
Compared with overview.md §1–§3: layout, sizes, rings and badges as specified. Ghostty shows its
default dark colours in both modes (the test HOME has no terminal theme).

How it was checked: `APTUS_PYTEST=… bash tests/run e2e`: unit 369 passed, QML 318 passed,
qmllint 158 files 0 warnings, e2e 84 passed (all passed); `hyprctl configerrors` empty (checked
in test_s7_switcher / scratch / zbudgets); the shell log clean apart from Quickshell's own
screencopy warning on a resize and Qt's portal line (both listed in test_s7_zbudgets).

### Phase 7 review (fresh subagent, the phase-7 diff only)

The reviewer saw the goal, the phase-7 rules and `git diff bcd844c HEAD` (stage and shared
commits); no must-fix. Findings and what was done:
1. *should* A commit or cancel writes the idle state before the strip closes, so every card
   left and the wash vanished during the exit: the strip keeps the last snapshot while
   `Switcher.phase` is idle (`Binding … when`, `RestoreNone`).
2. *should* The entrance stagger read `position` set in the delegate's onCompleted (order
   undefined): `position` is now a binding, known before the card's onCompleted.
3. *should* The focus replay fired on any focus change within 500 ms: it now fires only when
   the focus goes back to the window focused at the dispatch (`_replayFrom`), which is what the
   layer release does (shared commit). The 500 ms stays a literal like the other services'
   protocol timeouts (not a motion duration), with a comment.
4. *should* Drag and fly raced: a new drag completes a running fly and stops its timeout; a
   finished fly clears only its own `_flyFrom` and starts a waiting one.
5. *should* A rename whose card went gives the keyboard back to the field.
6. *should* The budget test timed the first frame from `_openedAt` (after the Loader made the
   item): it now asserts on "created → frame" (4–15 ms, budget 16.7). Thumbnails count each
   window once (a restarted capture arrived twice).
7. *should* Sleeps in the e2e tests: OverviewState publishes `ready` (open, dropped, windows
   made, thumbnails shown) and `open_overview` waits for it; the Switcher summary carries
   `focused` (the MRU head) and `S7Window.focus()` waits for the shell to know; the badge test
   waits for the strip instead of a sleep. The settles left wait for Hyprland's own reflow
   animation before a pointer action.
8. *should* `test_s7_shots` started vpointer with a bare Popen: `s7win.drag_async` with the
   nested-display guard. `nested.py` (shared commit) refuses the real session's signature in
   `hyprctl` and the real `WAYLAND_DISPLAY` in `vpointer` and `screenshot`.
9. *nit* kept: the fly timeout is derived from `drag.fly` (named in a comment); the reading
   order's 4 px row tolerance is logic, not a drawn size.
10. *nit* captures stop being live once the close starts (`root.open && …`).
11. *nit* `_entry` reads `_dragAddress` (a string), not `_drag`, so a drag does not rewrite
   OverviewState on every pointer move.
12. *nit* no self-referential `rect` binding (a zero rect for a window leaving the card).
13. *nit* `switcher.scope` other than "all" means "monitor" (no throw outside `_apply`).
14. *nit* the click test reads cardPitch and padding from tokens.json.
15. *nit* test comments fixed; the workspaces.json path assertion says what it guards; the
   unused `id: win` removed.

How it was checked: qmllint 0 warnings; the S7 e2e files 19 passed (created → frame 14, 4,
15 ms; thumbnails 36, 17, 50 ms). Full `tests/run e2e`: unit 369, QML 318, qmllint 158 files 0
warnings, e2e 83 of 84: `test_s3_budgets::test_idle_rss_cpu_and_wakeups` measured 0.37 % cpu
(budget 0.3 %), and 2.63 main-thread wakeups/s (budget 2) when run alone, while the S4 agent
measured RSS in its own nested sessions on the same laptop. An A/B of that test on the stage
base (`fd00107`, extracted with `git archive`) and on HEAD, alternating, gave base 7.37 and
5.27 wakeups/s (0.38, 0.30 % cpu, 228–229 MB), HEAD 7.25 and 5.57 (0.33, 0.25 %, 221 MB): both
fail the same way, so the idle numbers are the shared machine, not S7 (nothing of S7 runs at
rest: no timer, the overview unloaded, the strip without cards). Open: rerun the idle test
when the laptop is quiet (it measured 1.2–1.5/s before).

### Wave-3 merge: the order-dependent overview failure (2026-11-16)

**What happened.** On merged v2 (`1d54c37`, merged into the stage branch), the overview test
sometimes failed after `test_s4_spotlight.py`. It failed at
`test_closing_windows_and_the_click_on_the_dimmed_area`: after the click on window two's
thumbnail, two never got focus. Two causes came out of temporary diagnostics:
- the `activewindowv2` sequence in the shell log
- `hyprctl` state at the click
- probe loops in the nested session
- `WAYLAND_DEBUG=client` on the shell

**Cause 1: focus (P-10).** The overview closes, and the focus dispatch arrives while its layer
still holds the keyboard, so Hyprland refuses it. The release then refocuses Hyprland's last
window. If the overview had just closed that window, nothing gets focus, and socket2 sends only
`activewindow>>,`. The replay only answered a refocus of the window focused before, so it never
fired. A probe loop of the test's case (the focused window closed in the overview, then a
thumbnail click) failed 2 of 6.

The coordinator's `1d54c37` (a closed window leaves the MRU order) fixes the variant where the
release refocused the window before, but not the variant where nothing gets focus. Fix
(`7e1252c`, `hypr.js replayStep` with tst_hyprmodel): "no window focused" while the replay runs
dispatches the focus again, at once and again at the end if still none. It does so only while
the focused monitor shows the workspace it showed at the dispatch. Probe loop: 18 of 18.

**Cause 2: shell crash (P-09).** The probe loops also showed this, and it is worse:
- **The crash.** Closing a live-captured window ended the shell 2 of 10 times. That held for a
  middle click in the overview and for a close from outside alike. The shell logged
  `wl_display#1: error 0: invalid object <n>` and the supervisor restarted it.
- **The trace.** A capture request for the window reached Hyprland 0.57.1 after the window
  went. `captureToplevel` then returns before it creates the frame and sends no `failed`, so
  Quickshell's later `destroy` of that frame is a protocol error. The v0.57.1 source was read
  for this.
- **The fix** (`dd62238`): Ctrl+Delete and the middle click null the window's capture source
  before the close is dispatched. Result: 0 of 40 crashes. test_s7_overview now asserts no new
  fatal error after its two closes.
- **Still open, upstream:** a live-captured window that closes on its own while the overview is
  open (3 of 50 crashes when closed by `hyprctl`).

**How it was checked.**
- qmllint 0 warnings (177 files); tst_hyprmodel 13 passed.
- Three combined runs (`test_s4_spotlight`, `test_s7_switcher`, `test_s7_overview`): 50 passed
  each, no shell restart in any log.
- The S7 e2e files alone: 19 passed, no shell restart.
- `tests/run` (unit 589, QML 416, qmllint 177 files 0 warnings): all passed.

---

## S4 · Spotlight

Worktree agent, branched from `v2` at `fd00107` (the worktree had been created from `main`; it was
moved to `fd00107` before any work, nothing was lost).

### Phase 1 · plan (2026-11-13)

**Goal.** Spotlight of surfaces/spotlight.md, complete: the notch mode (empty view with pinned
tiles and recent rows, results, preview with Quick Look, footer, action menu), the query grammar
of §4 with its scopes and plain-text patterns, every provider of §5 (apps and their open windows,
windows, the §5.1 action catalogue, settings, calculator, files, clipboard, emoji, jot, timers,
commands, workspaces, keys, web), ranking and frecency of §6 with its stability rules, the preview
of §7, motion M-09 … M-12 of §8, the backends of §9 (`aptus-calc`, `aptus-clipd` +
`aptus-clip-store`, recent files and file search, paste-back, launching, the frecency store), the
edge cases of §10, the Super tap route, probes P-02 and P-16.

**Architecture decisions** (not spelled out in the spec):

1. **Logic in pure JS** (as S1/S3): `surfaces/spotlight/js/query.js` (the §3/§4 grammar: scope
   prefixes and chips, plain-text patterns for calc/units/bases/dates/time zones, colours,
   durations, focus, URLs, paths, `ws`, `=`, web shortcuts, long or multi-line queries),
   `js/rank.js` (case- and diacritic-folded matching: exact, prefix, word start/acronym,
   substring, fuzzy with gap penalty, field factors; the §6 score; ties; the stability merge for
   late slow results), `js/providers.js` (row builders for every in-memory provider, the web row,
   the no-results rows, footer and menu entries per row type), `js/actions.js` (the §5.1
   catalogue as data with keywords, verbs, argument parsers, risk flags and alternatives);
   `services/js/frecency.js` (store shape, record, prune, the prefix and global boosts, recent
   ids), `services/js/files.js` (xbel parsing, plocate/fd argument lists, filtering by roots,
   excludes and hidden files, preview kind by name), `services/js/clip.js` (`cliphist list`
   lines, image entries, the code heuristic of §7, pins), `services/js/apps.js` (entry records,
   exec quoting for `sh -c` and Lua, terminal apps, `systemd-run --scope` unit names, private
   window flags, test tool paths). qmltestrunner tests them directly (`tst_spotlight_*`).
2. **One row shape** for every provider: `{ id, provider, type, title, subtitle, icon | glyph |
   emoji | swatch, ranges, match, score, preview, enter/shift/ctrl/alt actions with labels, risk,
   toggle, slow, data }`. Stable ids (`app:<desktop id>`, `win:<address>`, `action:<id>`,
   `setting:<key>`, `file:<path>`, `cmd:<text>`, `emoji:<char>`, `ws:<n>`, `key:<bind id>`,
   `calc:…`, `web:…`, `clip:<cliphist id>`) key the selection, frecency and stability.
3. **Execution** lives in `surfaces/spotlight/Execute.qml` (one object per Spotlight): it maps a
   row action to the services (Apps, Hypr, Files, Clipboard, Calc, Theme, Network, Bt, Audio,
   Brightness, NightLight, Idle, Power, Session, Dnd, Focus, Timers, Jot, Capture, Wallpaper,
   Binds, SurfaceManager) and says whether Spotlight closes. Actions whose service is still a
   stub (S5/S6/S8/S9) call the stub, which logs "not available yet"; the row stays.
4. **Services** (owned): `Apps` keeps S3's class lookup and adds entry records, aliases, running
   windows per app, `launch` (Hyprland `exec` through `Hypr.dispatch`, wrapped in
   `systemd-run --user --scope --slice=app.slice --unit=app-aptus-<id>-<random>` when
   `apps.launchInScopes`; terminal apps as `<terminal> -e`), `open` (xdg-open), terminal runs;
   `Frecency` (store, 2 s debounced atomic write, boosts, recent, command history, hidden ids);
   `Files` (recent from `recently-used.xbel` + files aptus opened, search with plocate then fd,
   120 ms debounce, SIGTERM on the next keystroke, previews' metadata); `Clipboard` (`cliphist`
   list on open and on `clip.changed`, copy, paste-back, pins, delete, image thumbnails); `Calc`
   (the persistent `aptus-calc` child, JSON lines with sequence numbers, stale answers dropped).
   Paste-back runs in `Clipboard` (a singleton): Spotlight is gone by the time focus returns.
5. **Data that outlives one Spotlight** (Spotlight is created on open, 04 §8): the emoji list in
   a module singleton `EmojiData` (loaded on first use of the emoji scope); the live instance's
   summary in `SpotlightState` (query, scope, rows, selection, preview, timings) for `aptus msg
   shell state` and the e2e tests.
6. **`aptus-calc`** (stdlib only, never `eval`): an `ast` walker with a fixed node list
   (numbers, + − × ÷ // % ^ **, unary, parentheses, a fixed function and constant table),
   `decimal` for exact results, limits on exponent size, digits, nesting depth and input length;
   units (length, mass, temperature, data, time, speed, area, volume), bases (`0x`, `0b`, `0o`,
   `in hex/bin/oct/dec`), percentages (`15% of 80`), dates (`days until 24 dec`, `today + 90
   days`, `week 12`), time zones (`zoneinfo`: `14:00 in tokyo`, `time in new york`). JSON lines:
   `{"seq", "q"}` → `{"seq", "kind", "title", "value", "copy", "expr", "detail": [...]}` or
   `{"seq", "kind": "none"}`. Colours are parsed in JS (core `colour.js`), they need no helper.
7. **Clipboard daemon.** `aptus-session start` runs, after the generation is applied and only
   while the guard runs, `systemd-run --user --unit=aptus-clipd --collect
   --property=BindsTo=aptus-guard.service --property=After=aptus-guard.service
   --setenv=WAYLAND_DISPLAY=… --setenv=HYPRLAND_INSTANCE_SIGNATURE=… wl-paste --watch
   <bin>/aptus-clip-store` (S2's mechanism; `system.run`, a fake under test). `aptus-clip-store`
   (`lib/aptus/clip/`): `log.setup_tool` prologue; skips `CLIPBOARD_STATE` other than `data`
   (wl-paste 2.2 reports `x-kde-passwordManagerHint` as `sensitive`; `--list-types` is the
   fallback check), empty or whitespace-only text, and copies made while the active window's class
   is in `clipboard.ignoreClasses` (Hyprland socket via `hypr.py`); then `cliphist -db-path
   <state>/clipboard.db -max-items <clipboard.maxItems> store`, re-stores pinned entries the store
   trimmed (decoded before the store, stored again after it, pin ids updated), keeps the db 0600,
   touches `<runtime>/clip.changed`.
8. **Under APTUS_TEST** the shell takes `systemd-run`, `xdg-open` and `gio` only from
   `$HOME/.aptus-test/bin` (07 §13; a missing fake makes the launch fail, never reach the real
   user manager or session); `wl-copy`, `wl-paste`, `wtype` and `cliphist` act on the nested
   display and the database in the test HOME; `plocate` reads the system database read-only and
   its results are filtered to `files.roots` (inside the test HOME); `fd` runs only over those
   roots. The e2e clipboard tests start `wl-paste --watch aptus-clip-store` inside the nested
   session themselves (the nested aptus-session has no real `systemd-run`).
9. **Opening and typing.** The Notch already creates the mode synchronously on `open`; the field
   takes focus in `Component.onCompleted`, so keys reach it from the first frame the layer has
   the keyboard. Results are computed synchronously per edit; Enter during a pending calculator
   answer for a calc-shaped query waits for it (§10 last row). Timings go to the `perf` log
   category and `SpotlightState`.
10. **Scope prefixes** (§3/§4): `/ : > + ?` engage their scope as the first character (the chip
    takes the prefix), `v` only as `v `; `=` and `ws ` and web shortcuts stay in the text and
    narrow the rows (no chip: §2 lists chips only for Files, Clipboard, Emoji, Run, Jot, Keys). A
    path typed after a bare `/` (files scope with a `/` in the query) offers the open-path row for
    `/<query>`, so `/etc/hosts` still opens. Space opens Quick Look only after the selection was
    moved by hand since the last edit (otherwise it types a space). Hidden results ("Hide from
    results") live in the frecency store (`hidden`). Each is written into spotlight.md.

**Files** (new unless noted):

| Area | Files |
|---|---|
| surface | `shell/surfaces/spotlight/{Spotlight (filled), SearchField, EmptyView, PinnedTile, ResultList, ResultRow, Footer, Preview, Execute, SpotlightState, EmojiData}.qml`, `js/{query,rank,providers,actions}.js`, `qmldir` |
| services | `shell/services/{Apps (extended), Calc, Clipboard, Files, Frecency}.qml` (filled), `shell/services/js/{apps,frecency,files,clip}.js` |
| tools | `bin/aptus-calc`, `bin/aptus-clip-store`, `lib/aptus/calc/{__init__,evaluate,units,dates,cli}.py`, `lib/aptus/clip/{__init__,store}.py` |
| data | `shell/assets/emoji.json` (CLDR 48 English annotations, symbols, kaomoji, skin-tone bases from `emoji-data.txt`), its generator `lib/aptus/emoji_data.py` |
| tests | `tests/qml/tst_spotlight_{query,rank,providers,actions,frecency,files,clip,apps}.qml`, `tests/unit/test_calc_{evaluate,units,dates,cli}.py`, `tests/unit/test_clip_store.py`, `tests/unit/test_s4_emoji.py`, `tests/e2e/test_s4_{spotlight,clipboard,launch,probes}.py` |
| probes | `design/probes.md` P-02, P-16 |

**Shared changes expected** (each its own `S4 shared: <file>: <why>` commit, smallest change):
`shell/registry/Shortcuts.qml` (`spotlight` leaves `notBuilt`); `shell/registry/Ipc.qml`
(Spotlight summary in `shell state`); `shell/core/Run.qml` (`stop()`: SIGTERM to the running
program, for the cancelled plocate/fd; tst_run case) with 07 §2/§6; `lib/aptus/session.py` (the
clipd step bound to the guard; isolation code, unit test, can be held back at the merge);
`lib/aptus/paths.py` (`clip_pins`, `clip_cache`); possibly `shell/surfaces/notch/Notch.qml` (the
mode's `sizeSpring` for size changes inside a mode, M-10/M-11, and the rest group fading for M-09)
— decided in phase 5. Spec edits (spotlight.md, 07, 02) go with the change they describe.

**Risks.** (a) First open: creating Spotlight's tree inside the shortcut's turn must stay within
one frame (07 §12); measured with `frameSwapped`. (b) Keys typed before Hyprland gives the layer
the keyboard reach the old window; measured in the nested session. (c) plocate's speed and the
`--limit` before root filtering (roots inside `~` on a system-wide db); measured. (d) Paste-back
timing per app (P-16), wtype's virtual keyboard keymap switch. (e) `ScreencopyView` of a
toplevel in the nested session. (f) RSS budget (S3 ended at ~250 MB of 260): emoji data loaded
only on use, Spotlight unloaded when closed; measured. (g) P-02 needs physical keys: virtual
keyboards do not fire binds (S0), so the tap/hold behaviour is Lenno's manual check.

**Checks (end of S4).** `tests/run` green (unit incl. calc and clip-store, QML incl. ≥ 20 ranking
cases, qmllint 0); `pytest tests/e2e` green incl. `test_s4_*`: every Spotlight key of 05 §6 via
`hl.dsp.global` and wtype, the scope prefixes, Ctrl+K, Tab, Enter/Shift/Ctrl/Alt per provider with
fakes, the Esc ladder, click outside with focus replay, Super+Space again, activation closes,
Spotlight over a fullscreen window, typing during the open, clipboard history with a text and an
image entry, paste-back into nested terminals; screenshots at 1920 × 1080 dark and light (empty
view, results with preview, action menu, clipboard scope with an image) compared with §2; the
07 §12 Spotlight budgets measured; `hyprctl configerrors` empty; no shell-log line above `info`.

### Phase 2 · structures (2026-11-13)

**Done** (types, properties, signals and record shapes only; nothing wired, nothing built):
- Record shapes as header comments of the pure-JS libraries: `surfaces/spotlight/js/query.js`
  (Scope, Parsed query, Patterns), `js/rank.js` (Match, Candidate, score parts, tie order, the
  stability merge), `js/providers.js` (the one Row shape with its stable ids, Action, footer
  action, menu row, Context), `js/actions.js` (catalogue entry, parsed argument);
  `services/js/apps.js` (App record, Launch, Lua quoting), `frecency.js` (the store with
  `hidden`, command history as `cmd:` results, weights), `files.js` (File record, xbel, preview
  kinds, search arguments), `clip.js` (cliphist lines, Clip entry, pins file, code heuristic).
- Surface types: `Spotlight` (query, scope, parsed, rows, selection, `selectionMoved`, `seq`,
  `editedAt`, `pendingEnter`, the destructive `confirmId`, `previewable`, `quickLook`, empty-view
  records, `previousWindow`, `typed`, the 07 §12 timings; `takesClock`, `sizeSpring`),
  `SearchField` (chip, placeholder, caret; `keyPressed(event)`, `edited`, `scopeRemoved`),
  `EmptyView`, `PinnedTile`, `ResultList`, `ResultRow`, `Footer`, `Preview` (its kinds),
  `Execute` (the Outcome record), singletons `SpotlightState` (the IPC/test summary and timings)
  and `EmojiData` (emoji.json shape); `spotlight/qmldir` lists them.
- Services: `Calc` (request and Answer shapes, `answer`, `asked`, `pending`, `answered`),
  `Clipboard` (`available`, `entries`, `pins`, `loaded`, `pasting`), `Files` (`recent`, `opened`,
  `searchSeq`, `results`, `searching`, `plocateUsable`, `searched`), `Frecency` (`store`,
  `loaded`, `revision`; S0's unused `scores` placeholder replaced), `Apps` (`entries` as App
  records, `byId`, `revision`; S3's lookup untouched).
- Python: `lib/aptus/calc/` (`Answer`, `CalcError`, `LimitError`, `Limits`; `Unit`, `Quantity`,
  `Conversion`; `Place`; the JSON-lines protocol in `cli.py`), `lib/aptus/clip/store.py`
  (`Verdict`, `Offer`, `Pins`, `Settings`), `lib/aptus/emoji_data.py` (`Item`, the sources).

**Changes to the plan found while writing.**
- The SearchField hands every key to Spotlight first (`keyPressed(event)`, the handler sets
  `accepted`), so navigation, Enter, Ctrl+K and the Esc ladder live in one place and the field
  keeps focus from the first frame.
- The empty view's selection spans tiles and rows (tiles first): Left/Right walk the tiles,
  Up/Down move between tiles and rows; Enter activates what is selected.
- Row ids gained `colour:`, `timer:`, `focus:`, `url:`, `path:`, `jot:` and `none:` for the
  pattern rows of §4 and the special rows of §10, so frecency and the selection key on them too.
- `clipboard.terminalClasses` in the schema (`ghostty`, `Alacritty`, `aptus.scratch`) differs from
  10-settings.md (also `kitty`, `foot`): noted for phase 4; the schema is shared.

### Phase 3 · signatures (2026-11-13)

**Done** (every function with its doc comment and a body that throws / raises
`NotImplementedError`; constants that are data):
- `js/query.js`: `SCOPES` (prefix, chip label and glyph, footer hint, placeholder), `PLACEHOLDER`,
  `scopeById`, `detectScope`, `parse`, the pattern parsers (`looksLikeCalc`, `parseColour`,
  `parseDuration`, `isStopwatch`, `parseFocus`, `parseUrl`, `parsePath`, `parseWeb`).
- `services/js/fold.js` (new): `fold`, `foldMap` (folded text plus the index map, so match ranges
  land on the original title). It lives in services because the frecency prefix needs it too
  (services may not import surfaces).
- `js/rank.js`: `TYPE_ORDER`, `matchText`, `matchCandidate`, `typeBias`, `context`, `score`,
  `compare`, `sortRows`, `mergeSlow`.
- `js/providers.js`: `ENGINES`, `search` (all in-memory providers of a scope), `emptyView`, a
  builder per provider, `patternRows`, `calcRow`, `webRow`, `noResultRows`, `longQueryRows`,
  `webUrl`, `countText`, `footerActions`, `menuFor`, `rowForId`; Context gained `home`,
  `focusedApp`, `catalogue` and the `frecency` accessors; the Sources record is documented.
- `js/actions.js`: `CATALOGUE`, `ACCENTS` (empty: the data is written with its tests in phase 7),
  `parseArg`, `candidates`, `byId`; the Candidate and the catalogue context records.
- `services/js/apps.js`: `TERMINAL`, `PRIVATE_FLAGS`, `record`, `records`, `stripFieldCodes`,
  `executable`, `shQuote`, `luaString`, `unitName`, `launchCommand`, `terminalCommand`,
  `privateFlag`, `resolveAlias`, `windowsOf`. `frecency.js`: `empty`, `normalise`, `prune`,
  `prefixKey`, `record`, `weightSum`, `boost`, `globalBoost`, `recentIds`, `topIds`, `hide`,
  `unhide`, `isHidden`. `files.js`: `IMAGE_EXT`, `TEXT_EXT`, `parseXbel`, `fileRecord`,
  `shortDir`, `expandRoots`, `underRoots`, `excluded`, `hidden`, `filter`, `plocateArgs`,
  `fdArgs`, `previewKind`, `mergeRecent`. `clip.js`: `parseList`, `parseImage`, `parsePins`,
  `pinsText`, `looksLikeCode`, `title`.
- Services: `Calc.start/ask/_line`; `Clipboard.refresh/decode/thumbnail/copy/copyText/paste/
  pasteText/typeText/pin/unpin/remove/clear/_whenFocused`; `Files.refreshRecent/search/open/
  openWith/showInFolder/openTerminal/copyFile/trash/emptyTrash/appsFor/preview/_noteOpened/_run`;
  `Frecency.record/boost/globalBoost/recent/topApps/commands/hide/hidden/flush/_changed`;
  `Apps.windowsOf/launch/exec/runInTerminal/runInBackground/runInScratch/openUrl/_rebuild/_tool`.
- Surface: `Spotlight.back/edit/setScope/handleKey/select/move/activate/openActions/_refresh/
  _slow/_apply/_sources/_context/_publish`; `SearchField.focusField/setText`;
  `EmptyView.count/rowAt/next/itemRect`; `ResultList.ensureVisible/rowRect`;
  `Preview.moveColour/copyColour/_load`; `Execute.query/run/menu/perform/_action`;
  `SpotlightState.summary`; `EmojiData.load/search`.
- Python: `calc/evaluate.py` (`DEFAULT_LIMITS`, `FUNCTIONS`, `CONSTANTS`, `normalise`,
  `evaluate`, `format_number`, `answer`), `calc/units.py` (`UNITS`, `CONNECTORS`, `find`,
  `parse_conversion`, `convert`, `answer`, `base_answer`), `calc/dates.py` (`CITIES`, `MONTHS`,
  `find_place`, `parse_date`, `answer`), `calc/cli.py` (`respond`, `handle`, `serve`, `main`),
  `clip/store.py` (`SENSITIVE_TYPE`, `read_offer`, `verdict`, `load_settings`, `focused_class`,
  `load_pins`, `save_pins`, `cliphist`, `store`, `main`), `emoji_data.py` (source paths,
  `KAOMOJI`, `parse_annotations`, `parse_emoji_data`, `build`, `write`, `main`);
  `bin/aptus-calc`, `bin/aptus-clip-store` (thin launchers as the other tools).

**Changes to the plan found while writing.**
- `fold` moved from rank.js to `services/js/fold.js` (module order, see above).
- Launching goes through one `Apps.exec(cmd, name)` (Hyprland exec, scoped or not); files, URLs
  and terminal runs use it too, so there is one place that decides scope wrapping and the
  APTUS_TEST tool rule.
- The terminal for terminal apps and `> cmd` is `ghostty` (as the scratch terminal of 09 §6);
  there is no terminal setting in 10-settings.

### Review of phase 2 (fresh reviewer, diff `e5eae57..e30166d`)

It arrived after phase 3 was committed; the fixes follow phase-2/3 rules and are committed
separately ("phase 2: review fixes").

| # | Finding | Result |
|---|---|---|
| 1 | `seq` restarts per Spotlight while Calc and Files outlive it: a stale answer can carry a new keystroke's number | fixed: `SpotlightState.lastSeq` + `nextSeq()`, monotonic for the shell's life |
| 2 | pattern rows (calc, colour, url, path, timer) cannot match their own title and have no provider | fixed: `Row.topHit` (match 1.0, first, still under the 120 ms rule); each pattern row belongs to a §5 provider (colour → calculator, url → web, path → files, durations → timers, focus → actions) |
| 3 | focus exists twice (pattern and catalogue), `minutes` cannot carry the intent | fixed: one home, the catalogue entry with `arg: "focus"`; `query.parseFocus` parses the argument; `focus:` ids and `Patterns.focus` gone |
| 4 | match kinds `word`/`fuzzy` do not match `matchScores.wordStart`/`fuzzyMin…Max` | fixed: `wordStart`, mapping documented |
| 5 | Ctrl+Delete / Ctrl+C / pin have no home; `Ctrl+P` pins in §5 but moves the selection in 05 §5; preview focus unmodelled | fixed: `Row.keys` (`ctrl+c`, `ctrl+delete`, `ctrl+s`); `Ctrl+P`/`Ctrl+N` move as everywhere and pin is `Ctrl+S` (spotlight.md §5 updated); `Spotlight.previewFocus` (Tab into the preview, Shift+Tab back) |
| 6 | `ResultList.listHeight` readonly but "animated" | fixed: it is the target; the bulge springs (sizeSpring) in one place |
| 7 | `ResultRow.index` plain property in a Bound delegate | fixed: `required property var modelData`, `required property int index`, `row` derived |
| 8 | `openedAt` set inside Spotlight misses the creation cost; `lostKeys` cannot be counted by the shell | fixed: `args.t0` (stamped where the shortcut / IPC call fires; a shared change) else creation time; `lostKeys` dropped (e2e compares typed text with the query); timings only in SpotlightState |
| 9 | `pendingEnter` has no deadline | fixed: `pendingEnterAt`; gives up after `enterEarlyBudgetMs` (in-memory) or when the calculator is not ready / silent for `slowResultStaleMs` |
| 10 | clip-pins.json has two writers; `Offer` lacks the active class | fixed: one writer, `aptus-clip-store` (`pin|unpin <id>` for the shell, `set_pinned`, flock); the class half rejected: `verdict(offer, focused_class, settings)` already takes it, so it is pure |
| 11 | raw `exec` keeps field codes; `.desktop` suffix of pinned/alias ids | fixed: App and its actions keep `command` (DesktopEntry.command) and launching quotes those words; ids normalised without `.desktop` |
| 12 | frecency would store typed text (`jot:`, `web:`, `calc:`); `hidden` changes the store format | fixed: `Row.frecency` (apps, actions, settings, files, commands, emoji, workspaces, keys only); spotlight.md §9 is updated with `hidden` when it is implemented (phase 7) |
| 13 | naming drift: Calc `error` kind, "type app", `confirmText` vs `confirm`, menu key format, `alt`/`⌥↵` without a source | fixed: no `error` kind; "provider apps"; `confirm`; menu rows use Menu.qml's text keys; `alt` dropped (Alt+Enter acts as Enter: spotlight.md defines none, the brief says "as spotlight.md says") |
| 14 | the phase-2 note on `clipboard.terminalClasses` is wrong: the schema equals 10-settings | agreed (an inspection filter hid `kitty` and `foot`); no shared change |
| 15 | Execute repeats Spotlight's monitor/previousWindow; timings twice | Execute binds to Spotlight's values (no own state); timings only in SpotlightState (see 8) |

### Phase 4 · TODO markers (2026-11-13)

**Done.** `TODO(phase): …` markers (how each piece will be built) above every placeholder and every
property that needs wiring in the owned files: the four spotlight libraries, `fold.js` and the four
service libraries, the five services, the eleven surface types, the calc package, the clip store
and the emoji generator (≈ 280 markers). Written with a small generator from per-file specs kept in
the worktree's ignored `.claude/s4/` (the scratchpad in /tmp was wiped during the pause).

**Shared change points** (no markers in shared files; each becomes its own `S4 shared:` commit
when phase 7 needs it):
1. `shell/registry/Shortcuts.qml`: `spotlight` leaves `notBuilt`; the spotlight routes pass
   `t0: Date.now()` in their args (07 §12 measurement start).
2. `shell/registry/Ipc.qml`: `spotlight open` passes `t0`; `serviceSummary()` gains
   `spotlight: SpotlightState.summary()`.
3. `shell/core/Run.qml`: `stop()` (SIGTERM to the running program; `finished` still comes once)
   with a `tst_run` case; 07 §2/§6 mention it.
4. `lib/aptus/session.py`: the `aptus-clipd` transient unit bound to the guard (02 §7), with a unit
   test; `lib/aptus/paths.py`: `clip_pins`, `clip_cache`.
5. `shell/surfaces/notch/Notch.qml` (S3's): whether M-09/M-10/M-11 need the mode's `sizeSpring`
   honoured and the rest group (date, compact activities) faded — decided by the phase-5 probe.
6. Stubs of other stages Spotlight calls, only if phase 5 shows a gap (e.g. `Timers` alarms and
   stopwatch, a shell-restart entry point outside the registry): smallest additions, logged.

**Tests to write in phase 7:** `tests/qml/tst_spotlight_{query,rank,providers,actions,frecency,
files,clip,apps}.qml`, `tests/unit/test_calc_{evaluate,units,dates,cli}.py`,
`tests/unit/test_clip_store.py`, `tests/unit/test_s4_emoji.py`,
`tests/e2e/test_s4_{spotlight,clipboard,launch,probes}.py`.

### Review of phase 3 (fresh reviewer, diff `e30166d..714d3f2`, f4c9ab2 read too)

The reviewer stopped at the usage limit and was resumed; its report arrived after phase 4 was
committed, so the fixes are committed separately ("phase 3: review fixes") with their TODOs.

| # | Finding | Result |
|---|---|---|
| 1 | Open with ▸ cannot launch: `launchCommand` has no file argument and `command` lost the field codes | fixed: `launchCommand(app, actionId, uris, opts)` places URIs at `%f %F %u %U` of the exec line, appends otherwise; `Files.openWith` uses it |
| 2 | the open-with list is asynchronous but the menu is synchronous; `ctx.openWith`/`ctx.pinned` undocumented | fixed: Spotlight asks `Files.appsFor` when a file row is selected (cached per mime type) and passes `ctx.openWith`; both documented in Context |
| 3 | the colour preview has no producer; core colour.js has no HSL | fixed: `query.colourFormats`, `hexToHsl`, `hslToHex` (query.js imports colour.js and fold.js) |
| 4 | `Timers` (S8 stub) has no alarm or stopwatch | accepted: a smallest `S4 shared:` stub addition (`alarm(at, label)`, `stopwatch(label)`) in phase 7 |
| 5 | catalogue sinks/sources lack Audio's `id`; `ACCENTS` duplicates `ctx.accents` | fixed: `{ id, label }`; `ACCENTS` removed |
| 6 | `candidates` gets only the folded query and lacks imports | fixed: `candidates(parsed, ctx)`; actions.js imports query.js and rank.js |
| 7 | destructive confirm returned by Execute but state lives in Spotlight | fixed: Spotlight decides before calling Execute; `Outcome.confirm` dropped |
| 8 | EmptyView emits rows, the list emits indices | fixed: EmptyView emits the index (tiles then rows) |
| 9 | emoji matching twice; no skin-tone helper | fixed: `sources.emoji` is `EmojiData.search` output (folded once); `providers.withTone(chars, tone)` for ZWJ sequences |
| 10 | calc `answer` contracts differ (raise vs None) | fixed: every `answer` returns `Answer | None`, only `LimitError` raises; `now` is timezone-aware |
| 11 | "Restart shell" needs the registry's restart flag | rejected the shared change: Execute runs `<repo>/bin/aptus msg shell restart`, the same path as the CLI |
| 12 | "Show desktop file" has no path (DesktopEntry exposes none: checked in the 0.3.2 qmltypes) | fixed: `Apps.desktopFile(id, done)` searches the XDG data dirs |
| 13 | minor: no `unhide` in the service, `alt` naming, Apps lacks `import qs.core`, store not testable without cliphist/socket, `filter` opts undocumented | fixed: `Frecency.unhide`; catalogue `shift`, `_action(…, shift)`; import added; `focused_class(sig)`, `store(…, run=)`; opts documented |

### Phase 5 · probe (2026-11-13)

Throwaway probes in the worktree's ignored `.claude/s4/probe/` (nothing of them is committed; the
findings go back into the TODOs of phases 2–4 in this commit).

| Probe | Result | Fed back |
|---|---|---|
| Rebuilding 50 result rows per keystroke (qmltestrunner, offscreen, the real components) | Repeater over the rows array: 16 ms avg, 158 ms worst (first creation) — over the 8 ms budget of 07 §12. ListView over the same array: 4.0 ms avg, 5 ms worst (only the visible rows are created); `reuseItems` gains nothing (4.3 / 16). Building 50 row records in JS: 0.05 ms | ResultList is a ListView with the rows array as model |
| emoji.json from the system CLDR (annotations + derived, no skin-tone sequences) | 2 307 items, 216 KB; read 6 ms + `JSON.parse` 31 ms + folding the keys 25 ms; a substring pass over all keys 1.4 ms per query | the generator stores the folded key (`s`); EmojiData loads 400 ms after open (after M-09) or at the first `:`; no fuzzy matching for emoji |
| plocate 1.1.25 (`--ignore-case --limit 200 --basename`) | 10–50 ms per query; `isol` → 40 of 200 hits under `~`, `md` → 140: the limit before root filtering leaves enough | none (fd stays the fallback below 5 hits) |
| cliphist 0.7.0 on a scratch database | ids grow; `-max-items` trims the oldest at store; `decode <id>` works; `delete` deletes the entry whose id starts the stdin line; images list as `[[ binary data 2 KiB png 44x48 ]]`; a new db is created 0644; it reads `~/.config/cliphist/config` unless `-config-path` points elsewhere | every cliphist call passes `-config-path <state>/cliphist.none` (never exists) and `-db-path`; the store chmods 0600 |
| Notch (S3) hosting a mode | the bulge always uses spring.notch (`NotchMode.sizeSpring` is declared but not honoured); `takesClock` fades only the clock, the date, the unread dot and the compact slots stay | two shared changes in phase 7: `NotchMode.hidesRest` (components) and Notch.qml using the mode's `sizeSpring` once the morph settled plus the M-09 rest fade (out 80 ms; back from 180 to 300 ms) |
| Quickshell 0.3.2 DesktopEntry (qmltypes) | no file path property; `command` and `execString` exist | `Apps.desktopFile(id, done)` (phase 3 review); whether `command` keeps field codes is checked in the nested session in phase 7 (launchCommand strips them in any case) |
| Timers (S8 stub) | only `add(label, ms)` | `S4 shared:` stub addition `alarm`, `stopwatch` in phase 7 |

**Not probed here** (needs the real shell in a nested session; done in phase 7 with the real
code): open → first frame and keystroke → rows in the running shell, typing during the open,
paste-back (P-16), the Super tap (P-02: virtual keyboards do not fire binds, S0, so its physical
check is Lenno's).

### Phase 6 · invariants (2026-11-13)

**Done.** Preconditions at the entry of the placeholders, so a caller bug fails loudly in tests
instead of ranking garbage:
- Every S4 JS library got `invariant(cond, message)` (throws "<lib> invariant: …", as S3's
  libraries): fold (strings), query (scope known, `opts.longChars`, absolute home, canonical hex,
  HSL range), rank (match scores sane, weights present, finite non-negative parts, row ids unique
  before sorting, slow rows of one provider), actions (Parsed query, catalogue context), providers
  (Parsed, sources, weights, `ctx.pinned`, calc answer, footer row with Enter, tone 0…5), apps
  (entry id, string quoting, hex unit suffix, a command to launch, systemd-run path when scoped),
  frecency (store shape, `<provider>:<…>` ids, half-life), files (absolute paths and roots; fd
  never without absolute roots, so it can never walk the whole disk), clip (pin ids are cliphist
  numbers).
- Python `_check(cond, message)` (AssertionError "<module> invariant: …"): calc (string input,
  precision ≥ shown digits, finite results, same-dimension conversions, timezone-aware `now`), clip
  store (bytes data, maxItems ≥ 50, numeric pin ids, and under APTUS_TEST the database must be
  inside the temporary HOME before any cliphist call or store), emoji generator (no empty or
  duplicate output).
- The QML safety rules are TODO-level in phase 4 already (Apps.exec refuses a program without a
  fake under APTUS_TEST; Clipboard and the store only touch `Paths.clipboardDb`); phase 7 makes them
  real and the tests check them.

### Review of phase 4 (fresh reviewer, diff `f4c9ab2..eb7b3e7`)

23 findings plus a list of open decisions left in markers. Most concern code that phase 7 writes,
so they are settled there; the table says where.

| # | Finding | Decision |
|---|---------|----------|
| 1 | `Apps._tool` needs a `Paths.testBin` and a synchronous exists() that QML lacks | fixed in phase 7: under APTUS_TEST `_tool(name)` is `$HOME/.aptus-test/bin/<name>` (computed in Apps.qml, Paths.qml unchanged); a missing fake fails with "not found" in the nested sh |
| 2 | the test-tool rule is applied unevenly (xdg-open, gio, gdbus, systemd-run; store.py's cliphist and wl-paste) | fixed: every program Spotlight's services start comes from `_tool()`; store.py resolves cliphist and wl-paste through `lease.system.tool` (unit test); the S4 e2e harness puts recording fakes and symlinks of the safe real tools into the test bin |
| 3 | `Clipboard.clear` and `available` run cliphist without `-db-path` (02 §9: Umbriel's history) | fixed: one argv builder (`Clipboard._cliphist`) always puts `-config-path`/`-db-path` first; global flags before the subcommand |
| 4 | `runInBackground` keeps all output (`> yes` would fill memory) | fixed: `set -o pipefail; { eval "$1"; } 2>&1 \| tail -n 1` |
| 5 | aptus-calc checks the length only in `normalise` | already fixed by the implementation: `respond` refuses `len(q) > max_input` before any family; Spotlight sends nothing longer |
| 6 | `fact(9999999)` and trig without a strategy | fixed: `fact` only for integers ≤ 1000; trig through float, domain errors become CalcError (hostile-input tests) |
| 7 | SyntaxError/TypeError/RecursionError would log as bugs | fixed: converted to CalcError inside `evaluate`; `respond` catches the rest |
| 8 | "days since 24 dec" negative | fixed: `parse_date(..., past=True)` for `since` |
| 9 | data units `b`/`B` | fixed: `B` byte, `b` bit (shown as `bit`), other case ignored, so `3 gib in mb` → MB (test) |
| 10 | `90 min in h` caught as a timer | already fixed in phase 7's query.js (a conversion word after the duration rejects it) |
| 11 | a bare `isolation.md` / `main.py` becomes a URL | already fixed: a bare host needs `/`, `www.` or a TLD from a short allowlist that holds no common file extension |
| 12 | `mergeSlow` drops the in-memory recent-file rows | fixed: only earlier *slow* rows of the provider are replaced; ids are deduplicated |
| 13 | folding every candidate text per keystroke misses the budgets | fixed: rank.js memoises fold maps (bounded cache, ASCII fast path); emoji.json carries the folded key; clipboard in the everything scope needs `clipboardEverythingMinChars` and no fuzzy match |
| 14 | ResultList as Column + Repeater | fixed: ListView over the JS rows array (phase 5 probe: about 4 ms against 16 ms/158 ms) |
| 15 | `shQuote` quote characters missing; `luaString` escapes not zero-padded | fixed in apps.js (tests) |
| 16 | pdftoppm `-singlefile`; fd's empty `--hidden` argument; gdbus quoting and `--timeout` | fixed in files.js / Files.qml |
| 17 | paste before the copy finished; a forked wl-copy keeps stdout open; `sh -c` `$0` | fixed in Clipboard.qml |
| 18 | store: pin trimming off by one, re-store order, id mapping, umask | partly rejected: the trim set `before[:maxItems-1]` is right (cliphist keeps the new entry plus the newest maxItems−1); ids are already mapped from the head of `list`; re-storing pins after the offer is kept, because pinned entries list first in the UI regardless of cliphist's order and the dedupe case (offer equal to a pin) stays simple. umask 077 adopted (chmod kept for older databases) |
| 19 | `runInScratch` opens on the current workspace | fixed: `hl.dsp.exec_cmd(cmd, { workspace = "special:scratch" })` (checked in the nested session) |
| 20 | launch: `Path=` ignored; `gio launch` bypasses Hyprland exec; desktop file path; who wraps in a scope | fixed: `cd <Path> &&` prefix; Open with goes through `launchCommand` with the file as URI; `Apps.desktopFile` searches the XDG data dirs; only `launchCommand` wraps (Apps.exec never does) |
| 21 | missing markers (slow answers, empty view, pendingEnter timer, "anything else cancels") | fixed in phase 7's Spotlight.qml |
| 22 | caller/callee mismatches (frecency recorded twice, Backspace twice, setScope flag, literals) | fixed: Execute records frecency once; Backspace only in `handleKey`; `edit(text, redetect)`; sizes from Tokens |
| 23 | shared change points missing from PHASES.md | the list in phase 7 is complete: no Paths.qml change (finding 1), e2e fakes live in the S4 e2e tests, the plocate age check is an open item (doctor is S10), Timers stubs are a `S4 shared:` commit |

### Review of phase 6 (fresh reviewer, diff `83a370d..8490b96`)

| # | Finding | Decision |
|---|---------|----------|
| 1 | `fdArgs`/`plocateArgs`: a query like `-Xrm` becomes an fd option (`--exec-batch rm`) — safety | fixed: `--` before the pattern and the words; invariant checks it; unit test with `-Xrm` |
| 2 | `sortRows` uniqueness check O(n²) | fixed: O(n) dedupe by id (best-ranked row kept) instead of an invariant |
| 3 | store.py's test-HOME checks protect nothing (derived paths) | fixed: `require_safe_home(paths)` in `cliphist()`, `store()`, `set_pinned()`; lexical check kept as a second line |
| 4 | `Apps.launch` with scopes on and no fake systemd-run throws | fixed: under APTUS_TEST the fake's path is always returned (review 4 #1); launch checks the chosen words, entries without a command are dropped by `records()` |
| 5 | `ctx.pinned` and `openWith` missing from the `_context` marker | fixed in Spotlight.qml |
| 6 | `fileRows` requires `seq` for in-memory rows | fixed: in-memory rows pass 0 |
| 7 | `files.roots: []` reaches fd | fixed: an empty root list means no search |
| 8 | units docstring promised CalcError across dimensions | fixed: documented as a precondition |
| 9 | duplicate ids (`> htop` in history, recent file also found) | fixed: commandRows skips the typed command; mergeSlow and sortRows dedupe |
| 10 | minor: `isdigit` accepts `²`; `utcoffset`; `Number.isFinite`; `ALLOWED_CHARS`; 8-hex random; `file://host/` in xbel; `parseArg` only with an arg kind; `Item.s` | fixed all; `ALLOWED_CHARS` already holds (normalise output is fullmatched before parsing); the emoji `s` key is written by the generator when it writes emoji.json (not an Item field) |

### Phase 7 · implementation (2026-11-13 … 2026-11-16)

**What was done** (commits `75a4fa9` … this one)

| Part | Content |
|---|---|
| `lib/aptus/calc/` | `aptus-calc`: an `ast` walker over a fixed node list (no `eval`), every family of §9 (arithmetic, units, bases, dates, time zones); one JSON answer per stdin line |
| `lib/aptus/clip/store.py` | `aptus-clip-store`: verdict, store, pins under an flock, `watch` (execs `wl-paste --watch`); cliphist and wl-paste only from the test bin under APTUS_TEST |
| `shell/surfaces/spotlight/js/` | `query.js` (scopes, patterns), `rank.js` (match kinds, score, sort, slow merge), `providers.js` (rows of every provider, menus, footer), `actions.js` (the §5.1 catalogue) |
| `shell/services/` | `Frecency`, `Calc`, `Apps` (launching), `Clipboard`, `Files` and their `js/` libraries |
| `shell/surfaces/spotlight/*.qml` | `Spotlight`, `SearchField`, `EmptyView`, `PinnedTile`, `ResultList`, `ResultRow`, `Preview`, `Footer`, `Execute`, `SpotlightState`, `EmojiData` |
| `S4 shared:` | `Run.qml` `stop()` (`129c9c9`), `Timers.qml` stubs (`e8109ad`), `Shortcuts.qml` + `Ipc.qml` (`f4411fc`), `session.py` aptus-clipd (`f7378c8`), `tokens.json` `collectAfterCloseMs` (`a71717e`), `Shortcuts.qml` current scope (`d7a2957`) |
| Tests | unit: calc (190), clip store (24), emoji, the clipd step; QML: `tst_spotlight_rank` (41, table of 32 ranking cases), `_query` (36), `_libs` (16), `tst_run`; e2e: `test_s4_spotlight.py` (34) with `s4env.py` |
| Spec | spotlight.md §6 (fuzzy from a word start, one-letter queries, descriptions from three letters), §9 (`hidden` in frecency.json); 07 (`Run.stop`); probes P-02, P-16 |

**How it was checked, and the results**

- `tests/run`: 590 unit tests, 390 QML tests, qmllint 171 files with 0 warnings: all pass.
- `tests/e2e/test_s4_spotlight.py` in its own nested Hyprland (the test bin of `s4env.py` in
  place before the shell starts): 34 tests pass, three runs in a row. They cover every Spotlight
  entry of 05 §6 that a nested session can fire (routes `spotlight`, `spotlight-emoji`,
  `spotlight-clipboard`, `super-tap`; the binds `Super+Space`, `Super+D`, `Super+period`,
  `Super+Shift+V`, `XF86Dictate`, `XF86EmojiPicker` and the Super release exist), the scope
  prefixes, Backspace, the Esc ladder, Up/Down/Ctrl+N/Ctrl+P/Tab, Enter, Shift+Enter, Ctrl+1…9,
  Ctrl+K, Ctrl+S, Ctrl+Delete, a click outside (focus reaches the window under it), the shortcut
  again, activation closing, Spotlight above a fullscreen window, typing right after the
  shortcut (three words, nothing lost), the §10 cases (no results, Enter before the calculator's
  answer, paste without a window), `hyprctl configerrors` empty and a clean shell log.
- **07 §12, measured** (nested, 8 opens and 32 keystrokes per run, three runs): shortcut → first
  frame median 2.5–5 ms, worst 5–12 ms (budget 16.7); keystroke → rows of the in-memory providers
  median 4 ms, p90 5–6 ms, worst 6–11 ms (budget 8: the median and p90 hold, single keystrokes
  can exceed it when a GC step of the engine lands in them); keystroke → the frame that shows
  the rows median 17–20 ms (the list builds its delegates; not a 07 §12 line). The first look
  measured 25–140 ms per keystroke; `93e3ee0` lists what changed. A bench outside the shell
  (qmltestrunner, the system's 116 apps and the real schema) gives 0.7–5 ms per query. The very
  first keystroke after a shell start still pays for folding every text once (about 60 ms).
- **Screenshots** `tests/e2e/shots/s4-{empty,results-preview,action-menu,clipboard-image}-{dark,light}.png`
  (1920×1080, headless output), compared with §2: field 52 high on `sunken`, tiles 64×72 with
  `micro` names, rows 44 with type labels and `⌃1` on the selection, footer with the count left
  and keycaps right, scope hints in the empty view, the chip in the clipboard scope, the preview
  card 320 wide at the right, the menu at the row's right edge. Differences seen: a tile row
  shows only installed apps of `spotlight.pinned` (6 of 8 in the test), and the action menu covers
  part of the preview while it is open.
- **Probes**: P-16 passes 20/20 in kitty, foot and Ghostty; P-02's route and binds pass, its
  physical half and P-16 in Zen/Electron are written as Lenno's steps (design/probes.md).

**Found while running it (all fixed)**: the Preview read a stale binding for a null row; Esc
cancelled a confirm and cleared the query at once; rows appearing under a resting pointer took
the selection; a slow file result moved a recent file's row; the xbel fixture had no `</bookmark>`.

**Known, not fixed**: Qt logs `qt.svg.draw: The requested buffer size is too big, ignoring` for
two Papirus app icons (winefile, FileRoller) when their rows show. It is Qt's SVG renderer, not
aptus; the S4 log test lists it as known. One slip of mine: one read-only `hyprctl binds -j`
went to the real session's signature (to see the JSON shape); nothing was changed.

### Phase 7 · the full e2e run and memory (2026-11-16)

**What happened.** The full `tests/e2e` run at `acf57b2` passed 98 of 99:
`test_s3_budgets.py::test_idle_rss_cpu_and_wakeups` failed on RSS (260.3 MB of 260). The earlier
test files open Spotlight in the same shell, so this is S4's memory. Rule 11, the file alone:
it failed twice more, once on CPU (0.40 %) and once at 0.27 % with 7.95 wakeups/s and 235 MB.
Both runs were noisy, because another stage's unit tests were using the machine (aptus-guard
at 100 %, coredumps).

**Analysis** (nested, alone, `/proc/<pid>/smaps` by mapping; probes in `.claude/s4/rss*.py`):

| Where | Cost | Cause |
|---|---|---|
| at rest | +7.5 MB against the base `fd00107` (228 → 236) | `shell state` touches `Apps` → `DesktopEntries` scans 335 desktop files. In a real session the bar does this as soon as one window shows. Without the `apps` line: 229 |
| first open | +4 MB | Spotlight's QML, its services |
| every open | +7.6 MB once (the session) | `emoji.json` parsed 400 ms after each open, although the plan said "on use" |
| first search | +17 to +20 MB | the selected row's glyph animated FILL through the axis. Every in-between value is a font instance, and they paged in 13 MB of the 15 MB icon font (P-17 note in probes.md) |
| searches | JS heap 4.4 → 11.3 MB, growing slowly | garbage that is collected only during the next open's keystrokes |

**Fixes** (`a71717e`, `81a257c`):
- emoji only when the emoji scope is first used;
- the row glyph cross-fades two faces, FILL 0 and FILL 1;
- one `gc()` `collectAfterCloseMs` after a close (4–7 ms, measured), cancelled by an open.

Effect, alone, after eight searches: 290 → 260 MB (rest 236), with no growth between searches.

**After the fixes**, an A/B run on the same machine within minutes, of S1 + S2 + S3_bar followed by the S3 idle check:
- RSS: base 255 / 257 MB, S4 259 / 267 MB.
- The base fails the idle CPU and wakeup checks in the busy first pair (0.37 %, 8.07 wakeups/s), the same as S4 (0.37 %, 8.67/s). In the quiet second pair it passes (0.12 %, 1.97/s); S4 shows 0.12 %, 2.25/s. Idle CPU and wakeups therefore depend on the machine and are not caused by S4.

The full run after the fixes measured 261 MB, 0.43 % and 10.1/s, during the same busy period.

**Open (a decision for the main session):** The e2e RSS check had only 3–5 MB of headroom when S4 started (base 255–257 MB after S1–S3), and Spotlight's first open keeps 4–10 MB (compiled QML, services). That check now fails by 0–7 MB depending on the run, and every later surface adds more.

The biggest single lever is outside S4: the bundled 15 MB `MaterialSymbolsRounded.ttf` (S1). A subset holding only the glyphs aptus names would keep the font's 2.4–6 MB of resident pages under 1 MB. The other options are a budget that matches what the e2e check measures (one monitor, after other tests), or both.

### Review of phase 7 (fresh reviewer, diff `8490b96..81a257c`)

| # | Finding | Decision |
|---|---------|----------|
| 1 | Shift/Ctrl+Enter skipped the confirm on destructive rows without a Shift/Ctrl action (Restart, Empty trash) | fixed: only the row's own other action skips it; e2e `test_shift_enter_does_not_skip_the_confirm` |
| 2 | "No results" rows stayed when a file hit came late | fixed: any slow provider's rows replace the `none` rows and sort as on time; e2e `test_a_file_hit_replaces_the_no_results_rows` |
| 3 | `_refreshKeep` dropped the slow rows (file hits) | fixed: they are merged back, a trashed row (`drop`) excepted; e2e `test_a_refresh_keeps_the_file_hits` |
| 4 | store.py: a second pin right behind a re-stored one was trimmed unsaved | fixed: every pin within `len(pins)` of the tail is decoded first, and the re-store repeats until no pin is missing; unit test (fails on the old code) |
| 5 | `> cmd &` / `> cmd # x` broke the terminal hold (`;`) | fixed: newline; QML test |
| 6 | Enter on a calc query ran the web row while the helper started; `pendingEnter` survived edits | fixed: Enter also waits for a starting helper; after the wait it runs only a real result, never "Search files" or the web row; an edit cancels it |
| 7 | emoji typed before Spotlight let go of the keyboard (uncertain) | confirmed and fixed. The new e2e `test_emoji_is_typed_into_the_previous_window` (5 rounds into foot) failed in round 2 when waiting only for the state to drop the keyboard (2 of 3 runs). Now `_whenFocused` does not look at once, and types only after two polls (15 ms apart) found no monitor holding the keyboard, so the layer has committed and Hyprland has given the keyboard back: 9 of 9 runs pass. P-16 is still 20/20 in all three terminals, median 124–128 ms |
| 8 | gc() could land in the next open's typing | fixed: an open cancels it |
| 9 | the preview reloaded on every keystroke for the same row | fixed: same id → kept |
| 10 | a late "Open with" answer opened a menu for a gone row | fixed: only while the same open shows the row and nothing was typed (checked through SpotlightState, safe after close) |
| 11 | search hits never folders; `file://` + raw path; Super+Shift+V compared the open-time scope | fixed: fd's trailing `/` marks folders (plocate's still count as files); `Paths.url`; `S4 shared: Shortcuts.qml` (`d7a2957`) compares `SpotlightState.scope` |
| 12 | decoded clipboard images never deleted; cache keyed by id only | fixed: deleted on Delete and Delete all (pins kept); named id + size |
| 13 | tests that did not prove their names | fixed: frecency test now needs frecency (Viewer over Editor on a tie); the typing test no longer waits for the keyboard. Keys typed 30 ms after the shortcut all arrive; at 0 ms "ter" of "terminal" was lost (plan risk b, now in the docstring) |
| 14 | spec deviations | image clips no longer match in the everything scope (fixed); out-of-order search hits stay, ranked low (fixed, QML test). Open: Ctrl+Enter opens the whole action menu instead of only desktop actions / Open with / skin tones; the 120 ms file debounce equals `slowResultStaleMs`, so file hits always merge as late in the everything scope; `enterEarlyBudgetMs`, `removedRowFadeMs`, `previewGrowMs` are unused (the removed-row fade and the preview grow are not built) |
| 15 | literals | chip scale → `Motion.iconSwapScale` (fixed). Kept: the 15 ms focus poll (P-16's measured method), Calc's 5 s restart limit and `PATH_MIN_CHARS` (spec §6 fixes it at three letters). These are service timings and a spec constant, not visual values, and making them tokens would mean more shared changes |

Checks after the fixes: `tests/run` 591 unit, 391 QML, qmllint 171 files, 0 warnings: all pass.
`test_s4_spotlight.py` 38/38 (open→frame median 5 ms, worst 9; key→rows median 4 ms, p90 5 ms, worst 9).

---

## Wave 3, part 1 · merge and review (main session, 2026-11-16)

- **Merges:** S7 `68d695c` → `cbbc610` (no conflicts), S4 `b92d97c` → `d89ca50` (PHASES.md and
  probes.md: both appended, S7 first; Ipc.qml: both summaries kept). All shared commits taken
  except S4's `f7378c8` (session.py starts `aptus-clipd` bound to the guard): isolation code, held
  back by `03bdecd` until Lenno's round trip (nothing depends on it; the e2e tests start
  `aptus-clip-store watch` themselves).
- **`/code-review high fd00107..03bdecd`:** 9 findings, all real, fixed in `e0fb31a`: a Spotlight
  close let a stopped plocate start an untracked fd; Move to trash kept the file's row; `/` among
  `files.roots` turned file search off; recent rows of actions recorded with an argument never
  resolved; frecency choices, prefixes and hides made before the load were lost; the command
  history was read on every keystroke; the switcher snapshotted on every press; the overview drag
  proxy scanned the toplevels per move; Preview had its own toplevel lookup. +2 QML tests.
- **Order-dependent e2e failure** (test_s7_overview after test_s4_spotlight, ~1 in 2): two causes,
  `1d54c37` (a closed window leaves Hypr's focus order) and, by the S7 agent, `7e1252c` (the focus
  replay also answers a layer release that leaves no window focused) and `dd62238` (the overview
  stops a window's capture before it closes it; a capture of a vanished window ended the shell,
  P-09). Details in the S7 section ("Wave-3 merge").
- **Checks on `0e42c50`:** `tests/run` 589 unit, 416 QML, qmllint 0 on 177 files; full e2e with
  shots 121/122. The failure is the idle RSS budget, 261 MB against 260 MB (open item for Lenno);
  idle CPU 0.13 %, 1.83 wakeups/s. An earlier full run (busy machine) failed the idle CPU and
  wakeups too; an A/B on `fd00107` failed the same way then, so those depend on the machine.
  Combined S4 + S7 runs 3/3 after the fixes. Screenshots of every S1–S7 surface committed with
  this section.

---

## S5 · Deck

### Phase 1 · plan (2026-11-16)

**Goal.** The Deck of surfaces/deck.md, complete: the drawer docked into the top-right corner
(§2, M-16, its bulge drawn by the frame, loaded only while open or closing), the eight toggle tiles
(§3, M-18), the three sliders (§4, M-19), the media card (§5), the power row (§6), the footer (§7)
and the pages Wi-Fi, Bluetooth, Sound, Display and Power (§8, M-17), opened from the bar's status
items with the matching pulse (§9), the services behind them (§10: `NightLight` filled; `Network`,
`Bt`, `Audio`, `Power` extended; DDC for external monitors) and the edge cases of §11. Keys of 05 §6
(`Super+C`, the status-item clicks, page keys, Esc pops a page first), the ways out of 05 §3, probe
P-13. Nothing in a test or experiment changes the laptop's real network, Bluetooth, sound,
brightness or power state.

**Architecture decisions** (not spelled out in the spec):

1. **Logic in pure JS again** (S1/S3 decision 1), tested by qmltestrunner:
   `shell/surfaces/deck/js/deck.js` (tile records from the services' state and `deck.tiles`,
   sections ↔ pages, the main view's keyboard model, slider and power-row texts, the DND, focus,
   capture and device menus, idle presets), `deck/js/pages.js` (Wi-Fi grouping: current, known in
   range, others by strength, hidden into "Other…"; Bluetooth grouping: connected, paired, nearby;
   sound sections; battery details; night-light texts), `deck/js/qr.js` (a QR encoder: byte mode,
   level M, versions 1–10, all eight masks; the Wi-Fi share payload), and on the service side
   `services/js/network.js` (security classes, failure reasons, nmcli arguments and parsers for
   details, the password, VPNs and hidden networks), `services/js/bluetooth.js` (device records,
   the `bluetoothctl` agent dialogue as a state machine over its output lines), `services/js/sound.js`
   (device kind from node properties, playing streams from link groups, profiles from `pw-dump`,
   `wpctl` arguments), `services/js/nightlight.js` (schedule: active at a time, the next change,
   manual override until the next change), `services/js/power.js` (profile cycle, daemon check).
2. **Each extended service gets a backend and a double.** The real backend adapts the Quickshell
   module and lives in its own file (`services/backends/{Network,Bt,Audio,Power}Backend.qml`),
   loaded by a `LazyLoader` that is never active under `APTUS_TEST`, so a test shell never even
   creates the `Networking`, `Bluetooth`, `Pipewire` or `UPower`/`PowerProfiles` singletons. Under
   `APTUS_TEST` the service uses a double (`services/doubles/*Double.qml`) with the same interface,
   whose "hardware" is a JSON file the e2e test writes (`$APTUS_SYSFS/aptus-test-<name>.json`, as
   S3's battery double) and whose actions change it in memory with the outcomes the file prescribes
   (the right password, a pairing that asks for a passkey, PipeWire away for a moment, no
   power-profiles daemon). The services keep their public API (S3's status properties, Spotlight's
   calls); S3's inline Audio double and PipeWire backend and Power's UPower loader move into those
   files unchanged in behaviour. External programs (nmcli, bluetoothctl, wpctl, pw-dump, ddcutil,
   busctl, nm-connection-editor, hyprctl) come from `Apps._tool` (the test bin under `APTUS_TEST`).
   The backends' action paths are tested in qmltestrunner against QML doubles of the Quickshell
   modules (`tests/qml/mock/Quickshell/{Networking,Bluetooth,Services/Pipewire,Services/UPower}`,
   a shared commit), the services' and the Deck's in the nested session against the doubles and
   fakes on the test bin.
3. **P-13 and what Networking lacks.** `Quickshell.Networking` 0.3.2 has devices, state, scan
   results (`networks`, `scannerEnabled`), `connectWithPsk`, `connect`, `disconnect`, `forget`,
   `connectionFailed(reason)` and `wifiHardwareEnabled` (rfkill); it has no IP address, link rate,
   hidden networks or VPNs. Those use `nmcli` (as deck.md §10 already says for forget, QR and VPN):
   `nmcli -g IP4.ADDRESS device show`, the rate from `nmcli -t -f IN-USE,SSID,RATE device wifi list
   --rescan no`, the password via `nmcli -s -g 802-11-wireless-security.psk connection show`, VPNs
   via `nmcli -t -f NAME,TYPE,ACTIVE connection show` and `connection up/down`, a hidden network via
   `nmcli device wifi connect <ssid> password <pw> hidden yes`. The probe reads the real
   NetworkManager only (state, devices, cached scan results); connect, forget and failures are
   tested with the double; Lenno's manual steps for a real wrong and right password go into
   probes.md.
4. **Bluetooth pairing needs an agent, which Quickshell has not.** `Quickshell.Bluetooth` pairs
   (`pair()`) but registers no BlueZ agent, so a passkey confirmation or PIN would fail. The Bt
   service pairs through `bluetoothctl` (one child per pairing, stdin open: `agent KeyboardDisplay`,
   `default-agent`, `pair <address>`), reads its agent prompts (`Confirm passkey 123456 (yes/no)`,
   `Enter PIN code`, `Enter passkey`, `Passkey: …`, `Pairing successful`, `Failed to pair: …`) with
   `bluetooth.js`, answers from the row's Confirm / Cancel or PIN field, then trusts and connects.
   A deviation from deck.md §10 (spec updated in phase 7 with the result). In the tests a fake
   `bluetoothctl` plays the prompts and marks the device paired in the double's file.
5. **The Deck surface.** `Deck` (a Drawer with its own choreography, like Overview: geometry and
   content of M-16, `bulge.dock: "topRight"`, width 400, height from the shown view, clamped to
   monitor − bar − edge − 48, coves 0 → 14 while opening, the shadow) hosts `DeckMain` and one page
   at a time (`DeckPage` slots with M-17's 24 px slide + fade, the height following on
   `spring.gentle`). Pages come from `MonitorState.deckPages`: the Deck opens a page with
   `SurfaceManager.open("deck", { page })` and pops with `back()`; page ids are the status
   sections where one exists (`network`, `bluetooth`, `sound`, `power`) plus `display`. Inside a
   page an expanded row (password, rename, PIN, QR) takes Esc first (the key is accepted there);
   otherwise Esc reaches the shell's ladder, which pops the page, then closes the Deck. Opening with
   `{ section }` scrolls that item into view and pulses it (`hover` wash, `deck.sectionPulseMs`)
   once the content has settled; `{ page }` opens on the page. The non-hero rule (04 §3 rule 8):
   a Deck closed by a notch mode leaves without its content fade.
6. **Keyboard.** The Deck takes the keyboard while open. Main view: `↑ ↓` between rows (tile rows,
   sliders, media, power row, footer), `← →` between tiles and footer buttons, on a slider by
   `audio.step`/`brightness.step` (`Shift`: 1), `Home`/`End`, `M` mutes the focused audio slider,
   `Space`/`Enter` toggles or activates, `Shift+Enter` the alternative (a tile's page or menu, a
   slider's page), `Tab`/`Shift+Tab` sections, `[`/`]` media players. Pages: `↑ ↓` rows, `Enter`
   activates, `Space` the header switch or a row's switch, `Shift+Enter` the row's menu. The focus
   ring shows after keyboard navigation only. `?` lists the keys (`keys`).
7. **Tiles** (§3): Wi-Fi, Bluetooth (gone without an adapter), Dark (`Theme.toggleMode`, chevron
   opens Settings → Appearance), DND and Focus (S8's services: their state and calls; disabled
   with "Not available yet" while `available` is false), Night light (`NightLight`), Keep awake
   (`Idle.keepAwake`/`setKeepAwake`, S6's service), Power (cycle; "Unavailable" and disabled
   without the daemon). The 88 px tile of 03 §9 does not fit four columns with the 8 px item gap
   into the 368 px inner width: tiles are 86 × 64 with 8 px gaps (deck.md §2 updated in phase 2).
8. **NightLight** (07 §6): `hyprctl -i <this session's signature> hyprsunset temperature N` /
   `identity`, refused when the signature is `APTUS_REAL_HYPRLAND_SIGNATURE`; sun times from
   `core/js/sun.js` and `weather.location`; `nightLight.schedule` off / sunset / custom with a
   minute tick only while a schedule is on; the tile's toggle is a manual override until the next
   scheduled change; `available` is false when hyprsunset does not answer (tile disabled: "Night
   light needs hyprsunset"). `aptus-sunset` (`hyprsunset -i` bound to the guard, 02 §7 step 6) is
   started by `aptus-session` in an `S5 shared: session.py` commit with a unit test. In the e2e
   tests a real `hyprsunset` runs inside the nested session only.
9. **DDC.** A new service `Ddc` (S5): `ddcutil detect --brief` when the Display page opens and an
   external monitor is connected, `getvcp 10` / `setvcp 10 N` per display; hidden when ddcutil is
   missing or finds nothing (deck.md §8). Tests: a fake `ddcutil`.
10. **DeckState** (as OverviewState/SpotlightState): what each monitor's Deck shows (open, view,
    focus, pulse, height, expanded row, password and pairing phases), read by `shell state` for the
    e2e tests; the Ipc summary also gets the S5 services (Ipc is shared: `S5 shared:` commit).

**Files** (new unless noted):

| Area | Files |
|---|---|
| deck | `shell/surfaces/deck/{Deck (filled), DeckMain, DeckTile, DeckSliderRow, DeckMedia, DeckPowerRow, DeckFooter, DeckPage, PageHeader, SectionLabel, WifiPage, NetworkRow, QrCode, BluetoothPage, DeviceRow, SoundPage, AudioDeviceRow, StreamRow, DisplayPage, PowerPage, StepperRow, DeckState}.qml`, `deck/js/{deck,pages,qr}.js`, `deck/qmldir` |
| services | `NightLight` (filled), `Network`, `Bt`, `Audio`, `Power` (extended), `Ddc` (new); `services/backends/{Network,Bt,Audio,Power}Backend.qml`, `services/doubles/{Network,Bt,Audio,Power,Ddc}Double.qml`; `services/js/{network,bluetooth,sound,nightlight,power}.js`; `services/qmldir` (Ddc) |
| tests | `tests/qml/tst_deck_{logic,pages,qr,glyphs}.qml`, `tst_s5_{network,bluetooth,sound,nightlight,power}.qml` (pure JS), `tst_s5_backends.qml` (backends against the module doubles); `tests/unit/test_s5_{literals,sunset}.py`; `tests/e2e/s5env.py` (test bin with fake nmcli, bluetoothctl, wpctl, pw-dump, ddcutil, nm-connection-editor; the double files), `tests/e2e/test_s5_{deck,pages,shots}.py` |
| spec | deck.md (tiles 86, page ids, the pairing agent, P-13 outcome), 07 §6 (Bt, Power, Ddc rows), probes.md P-13 |

**Shared changes expected** (each its own `S5 shared: <file>: <why>` commit): `shell/registry/
Shortcuts.qml` (deck leaves `notBuilt`); `shell/registry/Ipc.qml` (Deck and S5 services in `shell
state`); `shell/surfaces/bar/js/bar.js` (with `deck.openPages` a section without a page, DND and
privacy, opens the main view at that section instead of pushing a page that does not exist);
`lib/aptus/session.py` (aptus-sunset bound to the guard, with its unit test; isolation code, so it
can be held back at merge); `tests/qml/mkmock.py` / `tests/qml/mock/` (the Quickshell module
doubles); `theme/tokens.json` (Deck numbers the spec gives but the file lacks: QR module and
quiet zone, page row heights, the password row); design docs. Anything else is logged here.

**Risks.** (a) `bluetoothctl` reading its agent answers from a pipe (no tty): checked with the fake
in tests and, by hand, by Lenno with a real device (steps in the log); fallback: Quickshell's plain
`pair()` (Just Works devices only) with "Pair it in bluetoothctl" for others. (b) `connectWithPsk`
reports a wrong password as `NoSecrets`, a timeout as `WifiAuthTimeout`: the mapping is from the
NetworkManager reasons; Lenno's manual step confirms it. (c) hyprsunset in a nested Hyprland may
not support the CTM protocol: checked in phase 5; fallback: the e2e test asserts the `hyprctl`
calls through a recording wrapper. (d) The 15 MB icon font and memory: the Deck's glyphs change
state rarely (Glyph's axis animation is fine, P-17 note); the RSS while open is measured. (e) The
height spring and the bulge rebuild the frame path per frame (S1 risk a): frame times measured
while opening and pushing pages. (f) QR correctness without a decoder on the machine: the test
decodes the matrix back (unmask, read in placement order, Reed–Solomon syndromes zero, BCH of the
format and version bits), and Lenno scans one with a phone.

**Checks (end of S5).** `tests/run` green (pytest, qmltestrunner incl. the new tests, qmllint 0
warnings); the S5 e2e tests in a nested Hyprland: every Deck entry of 05 §6, the ways out (Esc
ladder, click outside with focus replay, `Super+C` again, activation closes), each page's flows
against the doubles incl. §11 (rfkill hard block, no adapter, PipeWire restart, tuned-ppd missing),
the Deck unloads after its exit and its bulge animates with the frame; screenshots at 1920 × 1080,
dark and light (main view, each page, the Wi-Fi password row, a Bluetooth passkey confirm),
compared with deck.md §2 and §8; budgets (open → first frame, RSS while open); `hyprctl
configerrors` empty; no shell-log line above info; P-13 in probes.md.

### Phase 2 · structures (2026-11-16 … 2026-11-17)

**Done** (types, properties, signals and record shapes only; nothing wired, nothing built):
- Record shapes as header comments of the pure-JS libraries: `surfaces/deck/js/deck.js` (tile
  ids and input, tile record, slider input and record, power row, the main view's rows and
  focus, section targets, menu rows and action ids, footer ids, geometry), `deck/js/pages.js`
  (page ids and record, Wi-Fi sections, rows and expansions, VPN rows, Bluetooth sections, rows,
  pairing view and menu, Sound page with device, stream and profile rows, night-light texts and
  DDC rows, battery details, idle steppers, a page's keyboard rows), `deck/js/qr.js` (the matrix,
  the Wi-Fi payload); `services/js/network.js` (Wi-Fi record, security classes, the module-shaped
  network and its enum map, attempt, failure reasons, details, VPN record, the double's file),
  `bluetooth.js` (device record, module-shaped device, adapter state, pairing, agent events, the
  double's file), `sound.js` (device and stream records, module-shaped node, profile, the
  double's file), `nightlight.js` (settings, sun, plan, override, state), `power.js` (profile
  ids and entries, battery details, the daemon's bus names, the double's files), `ddc.js`
  (display record, ddcutil's output).
- Surface types (`shell/surfaces/deck/`): `Deck` (pages from MonitorState, view, geometry,
  target height, the main view's records, focus, pulse, media index, M-16/M-17 progress, the
  pending section, perf-log and DeckState fields, its bulge `topRight`, `busy`, `keys`),
  `DeckState` (singleton), `DeckMain` (records in, clicks out as signals), `DeckSlider`,
  `DeckMedia`, `DeckPowerRow`, `DeckFooter`, `PulseWash` (the §9 pulse), `DeckPage` (the base:
  header, switch, note, keyboard rows, summary), `WifiPage`, `NetworkRow`, `QrCode`,
  `BluetoothPage`, `DeviceRow`, `SoundPage`, `StreamRow`, `DisplayPage`, `PowerPage`,
  `StepperRow`; `deck/qmldir` lists them.
- Services: `Network` (`hasWifi`, `wifiHardwareEnabled`, `scanning`, `attempt`, `details`,
  `testDouble`, `_b`, `_scanUsers`; the `networks`/`vpns` comments now point at network.js),
  `Bt` (`adapterState`, `blocked`, `discovering`, `pairing`, `testDouble`, `_b`,
  `_discoveryUsers`, `_agentBuffer`), `Audio` (`micVolume`, `defaultSinkId`,
  `defaultSourceId`, `profiles`), `Power` (`profilesAvailable`, `details`), `NightLight`
  (`available`, `schedule`, `plan`, `override`, the signatures, `_sent`, `_pending`; S0's five
  members kept for Spotlight), `Ddc` (new: `available`, `displays`, `detecting`, `_pending`).
- Backends and doubles with one interface each: `services/backends/{Network,Bt,Audio,Power}Backend.qml`
  (the Quickshell modules; never loaded under APTUS_TEST) and `services/doubles/{Network,Bt,
  Audio,Power}Double.qml` over `HardwareFile.qml` (a JSON file under `$APTUS_SYSFS` that the test,
  the double and the test bin's fakes all read and write).
- `tests/e2e/s5env.py`: the default documents of the double files (six Wi-Fi networks with each
  security class, two VPNs, a hidden network; five Bluetooth devices: connected, paired, and
  nearby ones that pair by passkey confirm, PIN and failure; three sinks, a source, streams
  playing and paused, profiles of the Bluetooth headphones; a battery with details; the profiles
  daemon; one DDC display).
- Shared: `609f3e0` `theme/tokens.json` (surfaces.deck: `tileWidth` 86, `pageHeaderHeight`,
  `qrModule`, `qrQuiet`, `writeThrottleMs`, `wifiConnectMaxMs`, `bluetoothPairMaxMs`,
  `temperatureStep`); `950849c` `shell/services/qmldir` (Ddc).
- Spec: deck.md §2 and §3 say 86 × 64 tiles and why (label room 50 px).

**Changes to the plan found while writing.**
- No QML doubles of the Quickshell modules (mkmock stays as it is): the backends stay thin and
  build their records through network.js / bluetooth.js / sound.js functions that take
  module-shaped objects and an enum map, so the mapping is tested in qmltestrunner with plain
  objects; the service logic runs unchanged against the file doubles in the e2e tests. The
  planned `tst_s5_backends.qml` is dropped.
- The doubles' file is the hardware: the double writes its changes back, so a fake tool that
  edits the same file (bluetoothctl after a pairing, nmcli after a VPN up or a hidden connect)
  and the double never undo each other. Lists in the pages use ListModels synced by id (bar.js
  `syncIds`, as the overview) so a rebuilt record list keeps the delegates and their state.
- Where a status section opens: "power" pulses the power row (the battery lives there),
  "privacy" the microphone slider; "network", "bluetooth", "dnd" their tiles; "sound" the volume
  slider.
- `NightLight.setTemperature` stores `nightLight.temperature` and turns the light on (Spotlight's
  "Night light 3500" expects to see it); slider writes are throttled (`deck.writeThrottleMs`).
- An expanded row's Esc is accepted by the Deck's own key handler, so SurfaceManager's ladder
  (which pops a page before it asks the back handler) needs no change. A shared `rules.js` change
  is still expected: opening the Deck with `{ section }` while a page shows should return to the
  main view (today it keeps the page).
- A Wi-Fi password that fails for a network that was not known leaves a saved profile with the
  wrong key in NetworkManager; the service forgets that profile after the failure (phase 7, to be
  confirmed by Lenno's manual P-13 steps).

### Phase 3 · signatures (2026-11-17)

**Done** (every new function with its doc comment and a body that throws / raises
`NotImplementedError`; constants that are data; existing bodies untouched):
- `deck/js/deck.js`: `TILES`, `LABELS`, `NAMES`, `PROFILE_GLYPHS`, `PROFILE_LABELS`, `FOOTER`,
  `SECTION_ITEMS`, `NO_FOCUS`; `tiles`, `tile`, `sliders`, `powerRow`, `rows`, `firstFocus`,
  `move`, `reconcile`, `rowOf`, `sectionTarget`, `dndMenu`, `focusMenu`, `captureMenu`,
  `geometry`, `bodyHeight`, `invariant`.
- `deck/js/pages.js`: `PAGES`, `WIFI_TITLES`, `BT_TITLES`, `IDLE_STEPS`, `SCHEDULES`,
  `LID_ACTIONS`; `page`, `wifiSections`, `wifiRow`, `wifiClick`, `vpnRows`, `btSections`,
  `btRow`, `btMenu`, `sound`, `profileMenu`, `nightLight`, `ddcRows`, `batteryRows`,
  `idleStepper`, `stepIdle`, `minutesText`, `moveFocus`, `reconcileFocus`, `invariant`.
- `deck/js/qr.js`: `M_BLOCKS` (level M, versions 1–10, checked against ISO 18004 table 9:
  total = blocks × (data + EC) for every version), `ALIGNMENT`, `EC_M_BITS`, `MAX_VERSION`;
  `encode`, `utf8`, `capacity`, `dataCodewords`, `reedSolomon`, `gfMul`, `interleave`, `base`,
  `placeData`, `maskBit`, `formatBits`, `versionBits`, `penalty`, `wifiPayload`, `escape`.
- `services/js/network.js`: `SECURITY_CLASS`, `FAILURE_TEXT`, `SECURITY_OF`, `REASON_OF`
  (WifiClientDisconnected counts as a wrong password: the supplicant drops a wrong key during the
  handshake; Lenno's manual P-13 step checks it), `STATE_OF`; `wifiRecord`, `records`,
  `enumName`, `securityOf`, `securityClass`, `reasonOf`, `failureText`, `connectivityOf`,
  `attempt`, `failed`, `splitTerse`, `detailsArgs`/`parseDetails`, `rateArgs`/`parseRate`,
  `activeArgs`/`parseActiveWifi`/`pskArgs`, `vpnListArgs`/`parseVpns`/`vpnUpArgs`/`vpnDownArgs`,
  `hiddenArgs`, `nmcliReason`. `bluetooth.js`: `GLYPHS`, `STATE_OF`, `ADAPTER_OF`, `PROMPTS`
  (the agent's prompt patterns); `deviceRecord`, `records`, `glyphOf`, `adapterStateOf`,
  `clean`, `parseAgent`, `step`, `startLines`, `answerLine`, `afterPairLines`, `validAddress`.
  `sound.js`: `GLYPHS`; `kindOf`, `deviceRecord`, `streamRecord`, `activeStreamIds`,
  `deviceIdOf`, `profilesOf`, `profileArgs`. `nightlight.js`: `MIN_K`, `MAX_K`; `parseTime`,
  `planAt`, `activeAt`, `overrideFor`, `holds`, `clampTemperature`, `hyprctlArgs`, `probeArgs`.
  `power.js`: `PROFILES`, `PROFILE_BUS_NAMES`, `STATE_OF`; `profileIds`, `next`, `entry`,
  `stateOf`, `detailsOf`, `ownerArgs`, `parseOwner`, `parseCycles`. `ddc.js`: `detectArgs`,
  `getArgs`, `setArgs`, `parseDetect`, `parseGet`, `connectorOf`.
- Services: `Network.setScanning/scan/connectHidden/disconnect/forget/refreshDetails/
  sharePayload/refreshVpns/openSettings/clearAttempt/_connectFailed/_connected/_nmcli`;
  `disconnectVpn(name: var)` (signature only: Spotlight still calls it without a name);
  `Bt.setDiscovering/forget/rename/setTrusted/pair/confirmPairing/enterPin/cancelPairing/
  _agentRead/_agentEvent/_agentWrite/_agentExited`; `Audio.setMicVolume/setDeviceVolume/
  setDeviceMuted/setStreamMuted/loadProfiles/setProfile`; `Power.cycleProfile/refreshDaemon`;
  `NightLight.setSchedule/setTimes/refresh/_update/_send/_refused` (S0's `setActive` and
  `setTemperature` keep their logging bodies, which phase 2 had dropped by rewriting the file:
  restored here); `Ddc.detect/setBrightness/_flush`.
- Backends and doubles: the same action methods on both sides of each interface
  (`NetworkBackend`/`NetworkDouble`: `setWifiEnabled`, `setScanning`, `connect`,
  `connectWithPsk`, `disconnect`, `forget`; `BtBackend`/`BtDouble`: `setEnabled`,
  `setDiscovering`, `connectDevice`, `disconnectDevice`, `forget`, `rename`, `setTrusted`;
  `AudioBackend`/`AudioDouble`: `setVolume`, `setMuted`, `setMicMuted`, `setMicVolume`,
  `setDefaultSink`, `setDefaultSource`, `setNodeVolume`, `setNodeMuted`; `PowerBackend`/
  `PowerDouble`: `setProfile`), the backends' module lookups (`_network`, `_device`, `_node`),
  the doubles' file helpers (`_begin`, `_finish`, `_setNetwork`, `_setDevice`,
  `_finishConnecting`, `_setNode`), `HardwareFile.write/update`.
- Surface: `Deck._onKey/_toggleTile/_tileAlternate/_sliderMoved/_sliderGlyph/_openPage/_media/
  _footer/_menuAction/_activateFocused/_begin/_end/_pagesChanged/_applySection/_publish/
  _tileInput/_sliderInput`; `DeckState.set`; `DeckMain.rowRect/itemRect`;
  `DeckFooter.buttonRect`; `DeckPage.handleKey/pageKey/ensureVisible/rowRect/openMenu` (pageKey
  and rowRect have neutral defaults the pages override); `WifiPage.pageKey/rowRect/_rowClicked/
  _connect/_share/_collapse/_vpnToggled`; `NetworkRow.focusField`; `BluetoothPage.pageKey/
  rowRect/_rowClicked/_menu/_menuAction`; `DeviceRow.focusField`; `SoundPage.pageKey/rowRect/
  _deviceMenu`; `DisplayPage.pageKey/rowRect/_timeEntered`; `PowerPage.pageKey/rowRect/
  _idleChanged`; `StepperRow.step`.
- `tests/e2e/s5env.py`: `FILES`, `FAKE_NAMES`, `WRAPPED`, `DEFAULTS`; `build`, `write`, `read`,
  `reset`, `calls`, `deck`, `service`, the module fixture `s5`.

**Changes to the plan found while writing.**
- The double files must exist before the shell starts, which starts with the nested Hyprland
  (the session block of the test config): `s5env.build` writes them into the FakeHardware sysfs
  folder before `Nested.start` (FakeHardware only rewrites the battery file, which the fixture
  writes again after the start).
- Wi-Fi details need no interface name: `nmcli -t -f GENERAL.TYPE,GENERAL.CONNECTION,IP4.ADDRESS
  device show` lists every device; the Wi-Fi block is picked. The QR password is the active Wi-Fi
  connection's (its name from `connection show --active`, then `-s -g
  802-11-wireless-security.psk connection show <name>`): Share exists only on the current network.

### Review of phase 2 (fresh reviewer, diff cd9a7bd..ffb45d0)

A fresh general-purpose agent read the goal, the phase rules and the diff (19 findings). Fixed
after phase 3 (the review came back while phase 3 ran), in the commit "phase 2: review fixes" and
the shared commit `455481d`:
1. `DeckPage`'s `default property alias content: column.data` pointed at a property, not an id
   (qmllint: unresolved alias). Fixed: a `Flickable` below the header (deck.pageHeaderHeight)
   holding `Column { id: column }`, scrolling past maxContentHeight.
2. NightLight's `setActive`/`setTemperature` had been dropped by the rewrite (Spotlight calls
   them). Already restored with their logging bodies in phase 3 (logged there); the phase-2 log's
   "five members kept" was wrong.
3. Plain record arrays as delegate models would recreate Tiles and sliders on every service
   change (no M-18 roll, a drag destroyed). Fixed: id ListModels synced with bar.js `syncIds`
   (`DeckMain.tileModel`/`sliderModel`, `SoundPage.outputModel`/`inputModel`/`appModel`,
   `DisplayPage.externalModel`), each delegate looking its record up by id.
4. `section` meant both a status item's main-view target and the Sound page's scroll target.
   Fixed: the mic slider's page args are `{ startAt: "inputs" }`; `section` is only the main view's.
5. The pairing view lacked the agent's `passkey` and `authorize` phases. Fixed in the pages.js
   record: one view per bluetooth.js phase; `pinEntered` carries a PIN or a passkey.
6. The idle steppers ignored the seconds unit and Config's order rule. Fixed: the stepper record
   has `steps`, the IDLE_STEPS values Config accepts given dimAfter < lockAfter ≤ screenOffAfter
   (`idleStepper(key, label, seconds, idle)`, `stepIdle(steps, minutes, direction)`); the page
   writes minutes × 60.
7. The double could write back a stale `data` over a fake's change. Fixed: `HardwareFile.update`
   reads the file again synchronously (`WatchedFile` with blockLoading) and changes that fresh
   document (read-modify-write in one JS turn); the writers never run at the same time otherwise
   (the fakes are the shell's children, the test writes between steps).
8. UPower's display device has no nativePath, capacity or cycles. Fixed: `PowerBackend._battery`,
   the first laptop battery of `UPower.devices`, for the details.
9. The QR colours (`ink.main` is light in the dark mode). Fixed without a token: the light mode's
   palette (`Tokens.raw.palettes[raw.modes.light]`: ink.main on its ground) in both modes.
10. Planned types missing. `AudioDeviceRow` added (radio, volume, mute, profile menu signals);
    `DeckPage.backRequested` (the chevron); `PowerPage.profileOptions`/`lidAction` and
    `pages.js profileOptions`; `DeckMain.maxHeight`/`naturalHeight`/`ensureVisible`; the DDC
    double is the fake ddcutil over `aptus-test-ddc.json` (`s5env.FILES["ddc"]`, ddc.js says so).
    PageHeader and SectionLabel stay folded into DeckPage (one header) and Label lines.
11. `pulse` held an item id, ambiguous for "power". Fixed: the pulse is the section target
    `{ row, item }` (Deck, DeckMain, DeckState); deck.js says "power" means the power row.
12. Two truths for the profiles daemon. Fixed: the power file's `daemon` only; the service asks
    the bus through busctl (Apps._tool) in tests too, the fake busctl reads the file;
    `PowerDouble.daemon` removed.
13. `"wifi:other"` could collide with an SSID "other". Fixed: the Other… row's id is `"hidden"`,
    kind `"hidden"`.
14. PulseWash as an opaque Wash would hide the item. Fixed: a translucent ink.main layer at the
    `hover` wash amount over the item; `radiusOf` removed.
16. Tokens: the page header is now 44 like the other drawer headers, and `scanNoteMaxMs` (item 18)
    is added (`455481d`, whose message also corrects 609f3e0's "the spec implies": those numbers
    are S5's choices). Row and field heights come from the components' tokens (listRow, field).
17. No structure for the non-hero exit. Fixed: `Deck._plainExit` (set in `_end` from
    MonitorState.hero / instant).
18. "Scanning" would show the whole time (`scannerEnabled` is not a running scan). Fixed:
    `Network.scanning` is the service's own, from a scan request until the list changes or
    deck.scanNoteMaxMs; the backend and double have no `scanning`; the file field is `scanner`.
19. Fixed: Focus tile input `paused`; the Ddc record's brightness is percent with `max` raw; the
    plan's next start is `nextStart`; the device record's BlueZ flag is `bluezPairing`;
    `Audio.deviceProfiles`; the keys list has Home/End and Shift+Tab; qr.js says a payload over
    213 bytes gives null ("Too long for a QR code"). ConnectionState.Unknown and the adapter-state
    map were already in phase 3.

Rejected:
- 15 (bindings in a structures phase): the bulge, `busy`, `pages` and the test-double switches are
  the types' shape, as S7's Overview declared its own; no behaviour runs before phase 7 (every body
  throws or the services keep their S3 bodies).
- 16, layering: the services' timeouts stay under `surfaces.deck` (the Deck is their only user;
  precedent `pipewireRestartMaxMs`).
- 19, SAE gets `T:WPA`: the Wi-Fi Alliance URI format uses WPA for every personal mode, and phone
  cameras that know no "SAE" still join.

Checked: `tests/lint.sh` 215 files, 0 warnings.

### Phase 4 · TODOs (2026-11-17)

**Done.** `TODO(phase)` markers at every place of existing S5-owned code that changes (the new
types' throwing bodies are their own markers):
- `Network.qml`: the status read through `_b` instead of the Networking singleton (the lookups
  move into NetworkBackend); `setWifiEnabled` through `_b`, refused while hard-blocked;
  `setAirplane`; `connectVpn`/`disconnectVpn`; `connect` starting an attempt; the VPN `Run` and
  `nmcli monitor` through `Apps._tool`; the backend loader, the scan timer, the attempt's limit.
- `Bt.qml`: status from `_b` (the singleton and the device Instantiator move into BtBackend);
  `setEnabled`, `connectDevice`, `disconnectDevice` through `_b`; `_deviceConnected` taking a
  record; the loader, the discovery limit, the agent Process and its limit.
- `Audio.qml`: `_b` becomes AudioDouble or the AudioBackend loader; the three S3 stubs
  (`setDefaultSink`, `setDefaultSource`, `setStreamVolume`) through `_b`; the inline double and
  the PipeWire loader move out unchanged in behaviour.
- `Power.qml`: `_src` becomes PowerDouble or the PowerBackend loader; `profile` from `_src` (a test
  shell never creates PowerProfiles); `setProfile`; the UPower loader and the file battery move out.
- `NightLight.qml`: `setActive`, `setTemperature`; the minute tick, the throttle, the settings
  watch, the start.

Shared places that change in phase 7, each in its own `S5 shared:` commit (not marked: the shared
files stay untouched until then):
- `shell/registry/Shortcuts.qml:24`: "deck" leaves `notBuilt`.
- `shell/registry/Ipc.qml:18-56` (`serviceSummary`): `deck: DeckState.monitors` and the summaries
  of network, bt, nightlight, ddc and power, audio's new fields; `import qs.surfaces.deck`.
- `shell/core/js/rules.js:229-232` (`doOpen` "deck"): `{ section }` on an open Deck returns to
  `["main"]`; `tests/qml/tst_rules.qml` gets the case.
- `shell/surfaces/bar/js/bar.js:123-126` (`deckArgs`): a page only for the sections that have one
  (network, bluetooth, sound, power), `{ section }` for dnd and privacy even with deck.openPages;
  `tests/qml/tst_barlogic.qml:82` gets the dnd case.
- `shell/shell.qml:115`: NightLight starts eagerly (its schedule runs without the Deck ever
  opening; singletons are lazy).
- `lib/aptus/session.py` (after `start_guard`, 02 §7 step 6): `start_sunset`, `systemd-run --user
  --unit=aptus-sunset --property=BindsTo=aptus-guard.service hyprsunset`, with its unit test.

Tests that change or must stay green: `tst_barlogic`, `tst_rules` (above); `test_s3_keys.py:181`
opens the Deck in a session without double files (it must load with empty doubles and log nothing
above info); S3's volume and battery e2e tests rely on the Audio double's defaults and the battery
file of fakehw.py, which AudioDouble and PowerDouble keep.

Docs that change in phase 7: deck.md (the pairing agent through bluetoothctl, the Wi-Fi details
through nmcli, "Scanning" from a request until results), 07 §6 (the S5 service rows: Network's
nmcli paths, Bt's agent, Ddc), probes.md P-13.

Checked: `grep -rn 'TODO(phase)' shell` lists the markers above; `tests/lint.sh` 0 warnings.

### Phase 5 · probe (2026-11-17)

**Done** (a throw-away Quickshell config and driver in the session scratchpad, run in a nested
Hyprland of `tests/e2e/nested.py`; read-only against the laptop; deleted with the scratchpad):
- P-13 read-only: the Networking and Bluetooth singletons fill ~30 ms after the first access
  (empty and "off" before); one WifiNetwork per SSID; with the scanner off only the current
  network is listed; `toString` of the enums gives display texts, so the maps go by value. The
  enum names of network.js and bluetooth.js match the 0.3.2 qmltypes. Results and Lenno's manual
  steps (a wrong, then the right password; details, Share, Forget) in design/probes.md.
- hyprsunset in the nested session: `hyprctl -i <nested> hyprsunset temperature N` / `identity`
  answer `ok`; the socket lives in the nested instance's runtime dir; without arguments
  hyprsunset starts at 6000 K (aptus-sunset uses `-i`); the temperature query keeps answering the
  last value after `identity`, so the service tracks what it sent and uses the query only for
  availability (a number: available; "Couldn't connect …": not).
- `SplitParser { splitMarker: "" }` delivers a prompt without a newline at once, and
  `Process.write` answers it on stdin: the bluetoothctl agent works as planned.
- Read-only formats for the parsers: `nmcli` device show / wifi list (the in-use AP marked `*`,
  an SSID once per AP) / the saved PSK readable without a prompt (only its length looked at);
  `ddcutil detect --brief` (here only the laptop panel, as an "Invalid display" block, which is
  skipped; detect takes seconds: only when the Display page opens); `busctl --system call
  org.freedesktop.DBus … NameHasOwner s <name>` → `b true` for both profile daemon names;
  `pw-dump` devices carry `EnumProfile` ({ index, name, description (localised), available
  "yes"/"no"/"unknown", priority }) and `Profile` (the current index), nodes link to them by
  `device.id`, with `device.form-factor`, `device.bus`, `device.icon-name`; `wpctl set-profile
  ID INDEX`; UPower's battery has `energyCapacity`, `changeRate`, `healthPercentage`,
  `nativePath` (BAT0), and the cycle count is only in sysfs (`cycle_count`, 112 here).

**Gaps filled.** `NetworkBackend.ready`/`BtBackend.ready` say what "ready" waits for (the fill
after first access). The Keep awake tile follows S6's coordination note: it calls
`Idle.setKeepAwake(!Idle.keepAwake)` and shows `Idle.keepAwake` (S6 builds the inhibitor in the
Idle service; the Deck has none of its own; deck.js's tile input says so).

**Path:** no fallback needed. The Wi-Fi failure reasons stay to be confirmed by Lenno's P-13
steps (a reason other than "Wrong password" for a wrong key would move that mapping).

### Phase 6 · invariants (2026-11-17)

**Done** (checks only; the placeholders keep their bodies after the checks; no TODO removed):
- Hardware safety, the stage's most important invariant: `Network._refused`, `Bt._refused`,
  `Power._refused` (as S3's `Audio._refused`): under APTUS_TEST with the real backend loaded a
  write is refused and logged; every write path and `Bt.pair` start with it in phase 7
  (`_realBackend` is the loader's item, null under the test). `NightLight._refused`: no
  signature, or under APTUS_TEST the real session's signature or none to compare, refuses and
  logs; `_send` and `refresh` start with it. The programs come from `Apps._tool`, which under
  APTUS_TEST only ever names the test bin (no fallback to the real program).
- Input that reaches another program: `bluetooth.js` `startLines`/`afterPairLines` take only a
  BlueZ address (`ADDRESS`, six hex pairs: no newline can smuggle a second bluetoothctl command);
  the new `pinLine(pin, kind)` takes a PIN of up to 16 letters and digits or a passkey 0..999999
  only; `answerLine` a bool; `step` known phases and events (`PHASES`, `EVENT_KINDS`).
  `nightlight.js` `hyprctlArgs`/`probeArgs`: a signature of `[A-Za-z0-9_]` only, 0 or
  2500..6000 K whole. `network.js`: SSIDs 1–32 characters, known failure reasons, names for
  VPN/PSK calls, no newline in a hidden network's password. `ddc.js` bus and VCP values,
  `sound.js` profile ids, `power.js` profile ids and the two daemon bus names.
- Shapes: `deck.js` `checkRows` (unique ids, known kinds, sections in order, a tile or slider in
  one row; "power" may be a tile and the power row) and `checkFocus` (NO_FOCUS or an item of a
  row), used by `move`/`reconcile`; `geometry` (a Deck not wider than its monitor), `bodyHeight`,
  `tiles` (a list order), `focusMenu`. `pages.js` `checkSections` (known sections in order, none
  empty, row ids once, at most one current network, the hidden row only in "more"), the idle
  stepper keys and whole seconds, ±1 steps. `qr.js` `checkTables` (every version's blocks add up
  to its total, group 2 one longer, alignment centres end at size − 7) and `checkMatrix` (size,
  mask, finder centres dark, separators light), range checks of version, mask, EC length, GF
  elements and the interleave length; `wifiPayload` (WPA/WEP/nopass; a password unless nopass).
- Not an invariant but validation (phase 7): a page id the Deck does not know (from `aptus msg
  surface open deck '{"page": "x"}'`) shows the main view with a warning.
- Test: `tests/qml/tst_s5_invariants.qml`, 7 tests, runs now and passes (each broken input is
  refused with its own message before any placeholder body).

**Found while writing:** the first interleave check read M_BLOCKS as [blocks, length] pairs; the
table is [total, EC per block, b1, d1, b2, d2]: fixed, and `checkTables` now proves the table
against itself (10/10 versions add up).

Checked: `tst_s5_invariants` 9/9 (with init and cleanup); `tests/lint.sh` 215 files, 0 warnings.

### Review of phase 3 (fresh reviewer, rerun after the usage limit, diff ffb45d0..8dac0ca)

The first review agent died at the usage limit without a result; a fresh one reviewed the diff
against HEAD 522f04e. Its findings, and what was done ("lib" = fixed in the libraries before the
phase-7 services, tested by the new tst_s5_* / tst_deck_* files; "phase 7" = built that way in
the services and surface; the phase-7 log confirms each):

1. bluetooth.js prompts misfire against bluetoothctl 5.88 — **fixed (lib)**, checked against the
   strings in /usr/bin/bluetoothctl: questions anchored at the line end (an echoed answer is no new
   question), `display` anchored to `[agent] Passkey: \d{6}` / `[agent] PIN code:` and read only
   from complete lines (a number cut at a chunk end waits in `rest`), bare "Failed to pair" and
   "No default controller available" are failures, lowercase addresses match, `clean()` drops
   readline's \x01/\x02, a repeated question gives an equal pairing and a finished pairing takes
   no events. The race on `pair`: a new event "ready" (Default agent request successful); the
   service writes `pairLine(address)` only then (`startLines()` registers the agent only).
2. `DynamicWep` → "enterprise" — **fixed (lib)**.
3. A hidden network's password on nmcli's command line — **fixed (lib)**: `hiddenAddArgs` adds the
   profile without its secret, `upArgs(uuid, true)` brings it up with `passwd-file /dev/stdin`,
   `secretLine` is what the service writes to nmcli's stdin, `deleteArgs` removes a failed new
   profile. Not tried against real hardware (s5.md forbids connects): added to Lenno's P-13 steps.
   DeckState never holds a password or the share payload (phase 7: only page ids, rows, focus).
4. `setScanning(on)` / `setDiscovering(on)` as bare counters — **phase 7**: `(owner, on)` with a
   set of owners (the monitor names), idempotent.
5. No `known` in the Wi-Fi row — **fixed (lib)**: `known` and `label` added, `wifiClick` uses it.
6. Missing signatures — **fixed**: `pairingView(pairing, address)` and `pageRows(hasSwitch,
   sections, tail)` (one tested builder for every page's keyboard rows) in pages.js; Bt gets
   `clearPairing()` (phase 7); the QR's hidden flag and WEP key come from `shareArgs`/`parseShare`
   (ssid, hidden, key-mgmt, psk, wep-key0; 802.1X or a missing secret gives null: "Not
   shareable"); NightLight sends at most one hyprctl at a time with the latest value pending
   (`_flush`, phase 7); the power row's input is built in Deck like the others (phase 7).
7. Duplicates — profile labels: **fixed** (deck.js and pages.js use power.js `PROFILES`; bar.js is
   S3's and stays); page titles: **fixed** (the pages take their title from `pages.js page()`,
   phase 7); `minutesText` is now `F.duration` plus "Never"; DND menu: **ids and labels aligned**
   with the notch's RestGroup ("dnd:1h" …), the code stays in each surface (RestGroup is S4's:
   sharing it is a cross-stage refactor for the wave's simplify pass); s5env on s4env: **phase 7**
   (s5env builds on s4env's bin and calls). Rejected: dropping the per-SSID dedupe in `records` —
   the row model's ids are "wifi:<ssid>" and ListModel sync needs them unique; the dedupe is the
   guarantee (the double and a second device can both list an SSID twice).
8. deck.md §6 "1 h 05 min" vs "1 h 5 min" — **docs (phase 7)**: deck.md follows F.duration.
   Record-shape changes of phase 3 (connectivity map, link-group shape, authorize text) are logged
   here now.
9. Names — **fixed**: `qr.escape` → `escapeField`; `Deck._openPage(id, pageArgs)`;
   `Audio.setDeviceProfile` / `loadDeviceProfiles`; StepperRow's `changed(int value)` →
   `stepped(int to)` (phase 7). Kept: nightlight.js takes Dates for the plan and ms for overrides
   (overrides are stored and compared as numbers; documented in its header).

### Review of phase 4 (fresh reviewer, diff 8dac0ca..e939c11)

1. HardwareFile's read-modify-write is not synchronous after the first load (FileView's
   `blockLoading` blocks only the first load; writes are asynchronous) — **phase 7**: the doubles
   keep their document in memory, write the whole document (no read before a write), and take a
   watched change of the file as the new document. A fake started right after a write reads the
   file the double wrote, because the double's write goes through `blockWrites: true` on its own
   FileView (HardwareFile no longer uses WatchedFile, which has no such property). Checked in the
   e2e flows (fake bluetoothctl / nmcli right after a double's write).
2. HardwareFile cannot tell "no file" from defaults — **phase 7**: `present: bool`; a double
   without its file never creates it (AudioDouble keeps S3's in-memory behaviour, so the S3 key
   tests are unchanged).
3. Clean logs in sessions without S5's fakes (`test_s3_zlog`, S7's, S4's
   `test_zz_shell_log_is_clean`) and the idle RSS budget — **phase 7**: a missing tool is an
   info line and the feature stays unavailable; nmcli monitor, busctl and the VPN list start only
   when the tool exists (`Apps._tool` checked with a one-shot `test -x`); the full e2e run and
   test_s3_budgets are part of the phase-7 checks.
4. session.py's sunset step — **phase 7**, following S4's clipd precedent (f7378c8, 03bdecd):
   `systemd-run --user --unit=aptus-sunset --collect --property=BindsTo=aptus-guard.service
   --property=After=aptus-guard.service --setenv=WAYLAND_DISPLAY=… --setenv=HYPRLAND_INSTANCE_SIGNATURE=…
   hyprsunset -i`, only when the guard runs, after apply; held back like clipd until Lenno's round
   trip (the function and its unit test exist, the call in `start()` waits), so in the real
   session the Night light tile says "hyprsunset is not running" until then. Logged as open item.
5. Media has no per-player control — **phase 7**: the Deck's pager makes the shown player the
   active one through a new `Media.choose(player)` (the existing `_touch`), then uses the existing
   toggle/next/previous. One added function in S3's Media.qml, logged.
6. `Network.airplane` is never derived — **phase 7**: `airplane = !wifiEnabled && (!Bt.available
   || !Bt.enabled)`; `setAirplane(on)` switches both radios.
7. Re-opening with the same args does nothing; a click on the pill's padding (`{}`) keeps a page —
   **phase 7, shared**: rules.js gives every open of the Deck a new `deckSerial`, and an open
   without a page goes to `["main"]` (bar.md: "open the Deck at the top"); tst_rules cases.
8. Docs — **phase 7**: 07 §3 (NightLight eager), 07 §5 and MonitorState's comment (page id
   "network"), 07 §6 Power and Audio rows, deck.md §10 Sound and battery rows, 05 §3 (an expanded
   row takes Esc before the page pops).
9. Other tests touching the Deck — **phase 7**: test_s1.py:97 and tst_surfacemanager.qml:128 run
   in the full suite. An expanded row collapses on a real Escape (the Deck's key handler asks the
   page first); `aptus msg surface back` pops the page (SurfaceManager.back pops pages before the
   handler) — accepted and documented in 05 §3; the e2e tests send real keys for rows.
10. DeckPage has no natural height; the Flickable steals slider drags — **phase 7**:
    `naturalHeight` on DeckPage, `interactive: contentHeight > height`, the sliders keep their
    grab (`preventStealing`).
11. `WifiPage.vpnRows` without an id model — **phase 7**: a ListModel synced by id like the others.
12. "Scanning" note blinks — **phase 7**: the note ends when the SSID set changes, or after
    `scanNoteMaxMs`.
13. Idle has no `available` flag — **noted**: the Keep awake tile is always enabled; until S6 merges,
    `Idle.setKeepAwake` logs "not available yet" (S6's stub). Open item for the merge.
14. The module imports in the services go once the backends move out — **phase 7**.

### Review of phase 6 (fresh reviewer, rerun after the usage limit, diff 40dec5d..522f04e)

1. `_refused` is defined but not wired, and Power's/Bt's tests can never fire — **phase 7**: every
   write path's choke point starts with `_refused` (Network `_nmcli` and the hidden-connect
   Process, Bt `_agentWrite` and the agent's start, NightLight `_send`/`refresh`, Power
   `setProfile`/`cycleProfile`, Audio as in S3); the check is an allowlist: under the test a write
   is refused unless the source is the double (`_b.isDouble`), so the module singletons used
   outside the backend can never be written from a test.
2. Wrong checks — **fixed (lib)**: `checkRows` refuses an unknown section and a kind in the wrong
   section; the maps use `Object.create(null)` / `own()` so prototype keys are neither found nor
   "twice"; SSIDs counted in UTF-8 bytes (already in the wip). `pinLine` stays an invariant; the
   row's field validates first (phase 7: DeviceRow's field takes `[0-9A-Za-z]{1,16}` for a PIN and
   six digits for a passkey, Confirm is disabled otherwise), so a typo never reaches it.
3. Header contradictions — **fixed (lib)**: power.js `entry` documents a known id; qr.js
   `wifiPayload` documents its security values and the mapping; `checkMatrix` checks that every
   module is a bool; `page(id)` and `sectionTarget` return null for any id that is not theirs (they
   get open args).
4. Missing checks — **fixed (lib)**: `placeData` checks the codeword count, `reconcile` checks the
   previous focus, `rows` takes whole columns; `dataCodewords` has its capacity check. **Phase 7**:
   `Bt.pair` refuses a second pairing and a bad address before anything starts; Network's
   failure handler ignores a failure for an SSID that is not the current attempt.
5. Cost — nothing to do.
6. Test gaps — **fixed**: tst_s5_invariants has `test_qr_matrix_check`, `test_valid_input_passes`
   (valid signatures, temperatures, multibyte SSIDs, PINs, upper-case addresses, geometry, payload)
   and `test_more_refusals` (unknown section, 34-byte SSID, unknown agent event, prototype keys and
   the other listed cases). The `_refused` e2e test (a shell whose real signature equals its own:
   "refused" logged, no hyprctl call at the fake) — **phase 7**.

### Phase 7 · implementation (2026-11-17 … 2026-11-18)

**Done** (b8f42a0 … the last S5 commit; an agent was interrupted at 22:11 on 11-18 with the main
view's e2e tests uncommitted; the resumed agent judged them sound and committed them as 59ea6c8):
- Libraries (b8f42a0, 405ec84): deck.js, pages.js, qr.js (byte mode, level M, versions 1–10,
  all masks; the test decodes the matrix back), network.js, bluetooth.js (the agent dialogue as a
  state machine), sound.js, nightlight.js, power.js, ddc.js; their tst_* files.
- Services (3aee9bd): Network, Bt, Audio, Power, NightLight, Ddc over their backends (the
  Quickshell modules, never loaded under APTUS_TEST) and file doubles (`HardwareFile`: synchronous
  reads and writes, `present`, never creates a file); every write starts with the allowlist
  `_refused`; tools through `Apps.tool` (sh: a missing tool exits 127 with one info line);
  `Media.choose(player)` for the pager (one function added to S3's Media.qml).
- The Deck (febece2): Deck (M-16 choreography, bulge `topRight`, height on spring.gentle, the
  open args' section pulse, the perf line), DeckMain, tiles, sliders, media card, power row,
  footer, DeckPage (M-17), the five pages, NetworkRow (password, hidden, details, share as a QR
  code, enterprise), DeviceRow (passkey confirm, PIN, rename), StepperRow, DeckState.
- Shared (each its own commit, listed in the final report): Shortcuts (Super+C), Ipc (Deck state,
  service summaries without secrets), rules.js (`deckSerial`; an open without a page shows the
  top), bar.js (`deck.openPages` only where a page exists), shell.qml (NightLight eager),
  session.py (`start_sunset`, not called from `start()` yet), Slider.qml, 07/05 docs.
- e2e (59ea6c8, c8864a1, bc7e80b and after): s5env (a test bin of fakes that record their argv:
  nmcli, bluetoothctl playing the agent prompts, pw-dump, wpctl, ddcutil, busctl,
  nm-connection-editor, nmtui; a hyprctl wrapper that refuses every signature but the nested one);
  test_s5_deck (main view, ways in and out, keys, the bar's four status items by real clicks,
  §11 cases), test_s5_pages (24 flows), test_s5_shots (16 shots, the bulge sampled while it grows),
  test_s5_zbudgets; each module ends with the clean-log check.

**Found by the e2e tests and fixed:**
1. The page delegates bound `record: … ? entry.record : device.record` (itself): undefined on a
   title row, so DeviceRow threw and the Nearby rows never got a height. Each delegate keeps the
   last record (`held`).
2. TextInput emits `accepted`, then ignores the Return key; the connect disables the field, so the
   key went on to the page as a row click and collapsed the password row at once. Every Deck field
   takes Enter in its `keyFilter` (NetworkRow, DeviceRow, the Display page's time fields).
3. Qt keeps active focus on a TextInput whose row hides: the next Esc went into the hidden field.
   The rows hand the keyboard back (`_releaseKeyboard`), and the Deck takes it back when it fell to
   a focus scope above it (a disabled field: DrawerSlot's Loader). A failed attempt refocuses the
   field ("keeps the field", §8).
4. The height dropped a target that changed before the open animation's first frame (Bluetooth's
   Nearby rows arrive as discovery starts): the Deck stayed short and never became ready.
5. Enter on an expanded enterprise row did nothing (it only collapsed): it opens the settings now.
   Esc in a night-light time field returns to the page.
6. Opening `{ page: "bluetooth" }` without an adapter showed the page (§11: it disappears): the
   main view now, logged at info.
7. Shell-log warnings: a binding loop in BtDouble (discovery a turn after the adapter change),
   StepperRow's steps arriving as a sequence (Array.from), NetworkRow's blank record lacking
   `label`, a details delegate without a parent, and Slider's value label reading its own
   implicitWidth in its width (shared fix: a TextMetrics).
8. From the screenshots: the idle steppers' labels sat against their buttons (left now); the
   fixture's PipeWire nodes lacked `node.name`, so HDMI showed a speaker (real nodes carry it).
9. StepperRow's signal is `stepped(int to)` (phase-3 review, item 9).

**Not done as planned, with the reason:** the phase-6 review's `_refused` e2e test (a shell whose
own signature is the "real" one) cannot be set up: the harness refuses such a session by design.
NightLight's check is `nightlight.js refused(signature, real, test)` with a QML test of every case;
the e2e test asserts that every recorded hyprsunset call names the nested instance, and the
test bin's hyprctl wrapper refuses any other.

**Checked:**
- `tests/run`: pytest 593 passed; qmltestrunner 506 passed (tst_s5_nightlight has the refusal
  cases); qmllint 215 files, 0 warnings.
- S5 e2e (nested, each module its own session): test_s5_deck 19, test_s5_pages 25,
  test_s5_shots 3, test_s5_zbudgets 2 — all pass; every module's last test finds no warning or
  error in the shell log and `hyprctl configerrors` empty.
- Full e2e run (2026-11-18, laptop on mains, the S6 agent's nested sessions running alongside):
  169 passed, 1 failed: `test_s7_switcher.py::test_the_strip_moves_and_commits_on_release`
  (a badge left on the switcher). Rerun alone: 6/6 pass; nothing of S5 touches the switcher, so
  it is S7's order/load-dependent case (rule 11), left to the main session. S3's idle check in that
  run: cpu 0.07 %, 1.55 wakeups/s, RSS 259 MB (budget 260). S7's overview budget held.
- M-16 from pixels: the frame's bulge sampled while the Deck opens: 0, 182, 308, 355, 376 of
  377 px; none left after the exit; the Deck's DeckState entry is gone after the exit (unloaded).
- Budgets (07 §12, test_s5_zbudgets, fresh session, warm opens): open → first frame 20–35 ms
  (median 21–33 over runs), created → first frame 30–48 ms. That is one to two frames, not the
  one frame Spotlight and the Overview have: the Deck is created per open (DrawerSlot) with its
  tiles, sliders, media card and footer. 07 §12 names no Deck row; open item for the main session.
  RSS: 234 MB at rest in the S5 session, 275 MB peak while the Deck and each page were open,
  268 MB after (+32 MB kept: 20 MB heap — compiled components and scene graph —, 5 MB icon-font
  pages, 2 MB JS heap; no growth over 15 more opens of one page). The shell's 260 MB rest budget
  (already at its edge since S4) is exceeded after the Deck has been used once; open item.
- Screenshots, 1920 × 1080 headless, dark and light, compared with deck.md §2 and §8
  (`tests/e2e/shots/s5-{main,network,network-password,bluetooth,bluetooth-passkey,sound,display,power}-{dark,light}.png`):
  width 400, coves at the bar and the right edge, the convex bottom-left corner, tiles 86 × 64 in
  two rows, sliders with values and chevrons, media card, power row, footer; the pages' headers
  with back chevron, title, quiet note and switch; the password row sunken with the eye; the six
  digits with Confirm / Cancel. Two differences fixed (steppers' labels, HDMI glyph).

### Review of phase 7 (fresh reviewer, diff 522f04e..453d8fc)

The first reviewer stopped at the usage limit without a result; a fresh one reviewed the diff
(9.3k lines, screenshots and PHASES.md left out). No high finding; no path from a test to real
hardware, no secret in argv. Findings and what was done:

- **M1 the bluetoothctl agent could be spoofed by a device name** — **fixed**: every pattern is
  anchored at the line's start after readline's prompt, `[NEW]`/`[CHG]`/`[DEL]` lines are never
  read; tst_s5_bluetooth `test_device_names_cannot_speak_for_the_agent`.
- **M2 the QR payload kept nmcli's `-g` escapes** (`pa:ss` → `pa\:ss`) — **fixed**: `--escape no`;
  the fake nmcli escapes unless told not to, the Home fixture's password has a colon, the e2e
  share test asserts the call and that the secret is in neither the log nor `shell state`.
- **M3 new and changed signatures not called out** — **logged** (below).
- **M4 night light not wired in the real session** — **kept as an open item**: `start_sunset` is
  held back with the isolation code until Lenno's S2 round trip (brief rule 10). The one-minute
  availability probe while hyprsunset is missing is one hyprctl call; kept. deck.md §11 now says
  what the tile shows then.
- **M5 Try again right after a failure could be failed by the old agent's exit** — **fixed**:
  `pair()` lets a running agent quit first and starts the new one from its exit.
- L1 `_answered` swallowing a second PIN prompt — **rejected**: BlueZ fails a wrong PIN
  (`AuthenticationFailed`) instead of asking again; the dedupe exists because bluetoothctl prints
  the open question again after asynchronous lines. L2 the passkey in `shell state` — **rejected**:
  it is on screen for the user anyway and the e2e tests assert it; the IPC socket is the user's.
  L3 the hidden secret kept on a throw — **fixed** (`finally`). L4 an over-long hidden SSID threw
  — **fixed**: Connect is disabled with "A network name has at most 32 bytes". L5 a scan that
  drops the expanded network collapses it — **rejected**: the row itself is gone then;
  NetworkManager keeps a network listed until it ages out. L6 handlers on a leaving row
  dereferenced a null record — **fixed** (the row's held record). L7 self-referencing record
  bindings left in DeckMain and SoundPage — **fixed** (the record assigned from the found one).
  L8 Display page keys acting while hyprsunset is missing — **fixed**. L9 a push during a pop's
  animation — **rejected**: M-17 restarts from the main view, the page that was leaving is out of
  the transition either way; the second half **fixed**: Esc over a page that does not show (unknown
  id, no adapter) closes the Deck as on the main view (e2e assert; popping it from `onPagesChanged`
  was tried first and made a binding loop on `pages`). L10 interval literals —
  **rejected**: clock and poll intervals, not motion; S3's MediaCard and services do the same.
  L11 a tick with nothing to do (schedule off, override "until changed") — **fixed**. L12 tests —
  **fixed**: rfkill asserts the live view and that the service was never asked; a missing ddcutil
  (exit 127) has its own test beside "no DDC display"; the night-light test skips only without
  hyprsunset; the share test as in M2. L13 deviations — **recorded** in deck.md §3, §4, §11
  ("Blocked" state texts, Focus starts `focus.default` with 50 as the fallback in code now,
  Space/Enter on a slider mutes, night light without hyprsunset).

**M3, the signatures phase 7 added or changed** (phases 2–4 did not have them): Network
`setScanning(owner, on)`, `shareInfo(done)` (was `sharePayload`), `clearAttempt`; Bt
`setDiscovering(owner, on)`, `clearPairing`, `_startAgent`; Audio `loadDeviceProfiles` /
`setDeviceProfile` (were `loadProfiles` / `setProfile`); Power and its backend/double `refresh`,
`refreshDaemon`; HardwareFile `present`; NightLight via nightlight.js `refused`, `answers`,
`dayAt`; network.js `shareArgs` (was `pskArgs`), `hiddenAddArgs`/`parseAdded`/`upArgs`/
`deleteArgs`/`secretLine` (was `hiddenArgs`); bluetooth.js `startLines()` + `pairLine(address)`
and the `ready` event; ddc.js `percentOf`/`valueOf`; bar.js `DECK_PAGES`; DeckPage `pageArgs`,
`naturalHeight`, `rowItem`, `openMenuAt`, `stepOption`, `isEnter`, `isShift`; NetworkRow
`buttonFocus`, `pressButton`, `_fieldKey`, `_releaseKeyboard`; DeviceRow `_releaseKeyboard`; Deck
`_pageShown`, `_focusLost`, `_reclaimFocus`; StreamRow `step`; StepperRow `stepped(int to)`;
`Apps.tool`/`toolCommand` and `Media.choose` (S3/S4 services, one function each). Removed:
WifiPage `password`/`hiddenSsid`, BluetoothPage `newName`, DisplayPage `fromText`/`toText` (the
fields hold their own text).
---

## S6 · Session

### Phase 1 · plan (2026-11-16)

**Goal.** surfaces/session.md complete: §1 the lock screen (look on the active and the other
monitors, M-25 lock and unlock with the frozen desktop and the `aptus-veil` handover, PAM through
the service `hyprlock`, PAM and faillock messages, fingerprint, the locked marker, the restart and
hyprlock fallbacks), §2 idle (dim, lock, screen off, locked screen off, inhibitors, Keep awake),
§3 lid (`power.lidAction`, the `aptus-lid` inhibitor unit, docked, `PrepareForSleep`), §4 the
session sheet with its countdowns, §5 the graceful end of session (closing windows, the "still
open" card, release, exit / reboot / poweroff), §6 the polkit prompt. Probes P-12, P-14, P-18,
P-19, P-22. Worktree note: created from `main` by mistake; the main session reset it to
`cfcc597` (v2) before any work.

**What exists** (S1–S4, S7): stubs `Session` (locked, canLock false, canPower false, lock(),
logout() = a bare Hyprland exit, reboot/poweroff/suspend), `Idle` (keepAwake, dimmed,
setKeepAwake), `Lock` (a Scope instantiated in shell.qml), `SessionSheet` and `PolkitPrompt`
(NotchModes, registered), `StillOpenCard` (NotchCard, registered as card `stillOpen`); the start
check in shell.qml (locked marker → `Session.lock()` at once); `SurfaceManager.locked` bound to
`Session.locked` (rules.js: open refused while locked, only OSD posts; menus and capture close);
`polkitMonitor` and the queue behind polkit in rules.js; Ipc `session` (lock answers "error" while
`!canLock`, so the bind's `|| hyprlock -c …` fallback runs; reboot/poweroff "not yet");
Shortcuts `session` (behind `notBuilt`), `lock`, `logout`; the binds (`Super+L`, `XF86ScreenSaver`,
`Super+X`, `Super+M`, hardware keys `locked = true`); `misc.allow_session_lock_restore = true`;
the idle_inhibit fullscreen rule; the supervisor's crash-limit fallback (`hyprlock -c
<state>/aptus/hyprlock.conf` when the marker exists); the hyprlock target (row 36) with a plain
template; `aptus-session stop` (stops the guard, which releases; releases directly without a
guard); tokens `surfaces.lock/session/polkit`, `motion.catalogue.lock/sessionRing/scrim`; the
settings `idle.*`, `power.*`, `session.closeTimeout`, `lock.*`; `Scrim` and `NotchMode.scrim`
(drawn nowhere yet); `Field` (password mode, keyFilter), `Ring`, `Keycap`, `Tile`, `Segmented`.

**Facts read while planning** (read-only):
- `/etc/pam.d/hyprlock` = `auth include login` → `system-auth`: `pam_faildelay delay=2000000`,
  `pam_fprintd sufficient`, `pam_unix nullok`, `pam_deny`. **No `pam_faillock`** in the stack, so
  faillock messages cannot occur on this machine as configured (P-18 records it); a wrong password
  answers after 2 s (faildelay). `pam_fprintd` sits *before* `pam_unix`: with a finger enrolled,
  PAM itself asks for the finger first (P-22). `fprintd-list`: one reader, no finger enrolled.
- `org.freedesktop.login1.inhibit-delay-sleep`: implicit any/inactive/active yes (the shell's own
  `systemd-inhibit --mode=delay` child needs no prompt); P-14's first half passed in S0.
- Hyprland 0.57.1 Lua: `hl.dsp.dpms(...)`, `hl.dsp.exit()`, `hl.dsp.window.close/kill`,
  `hl.monitor({ output, disabled })`; the dpms argument spelling is probed nested (phase 5).
  `misc.lockdead_screen_delay`, `session_lock_xray` exist; `above_lock` stays unused (07 §4).
- Locale `de_DE.UTF-8`: PAM's own prompts and messages arrive in German. The pill never shows
  PAM's password prompt (its own placeholder instead); info and error messages are relayed as
  PAM sends them (D-19 covers aptus's own text; PAM's are the system's). Faillock's English
  "(N minutes left to unlock)" is recognised and shown as "Account locked for N min".

**Architecture decisions** (not spelled out in the spec):

1. **Logic in pure JS** (the S1/S3/S7 pattern): `shell/services/js/session.js`, tested by
   `tests/qml/tst_sessionlogic.qml`: the lock phases as a `step(state, event) → { state, effects }`
   machine (`unlocked → capturing → locking → locked → unlocking → veil → unlocked`, plus
   `fallback`; events request, captured, captureTimeout, secure, refused, authOk, contentGone,
   veilReady, handoverTimeout, veilDone, fallbackExit), the sheet's keys and countdown
   (`sheetKey(state, key) → { state, act }`), the graceful end as a machine (`closing → waiting →
   blocked | releasing → acting`), PAM message mapping (`pamLine`, faillock), logind line parsing
   (`gdbus monitor` lines → lid / sleep events), the idle decisions (which timers run, the dim
   targets), `uptimeText`, `stillOpenText` ("Zen and 1 other window are still open").
2. **Session service** (state, no UI): `lockPhase`, `locked` (true from the request until the
   lock is released), `secure`, PAM (`PamContext`: production `config: "hyprlock"` with the
   default `/etc/pam.d`; under `APTUS_TEST` only, `configDirectory` = `$HOME/.aptus-test/pam`,
   `config: "aptus-test"`, a stack the tests write: `pam_exec.so expose_authtok stdout` with a
   script that compares to a fixed test password and can print faillock's text; never
   `pam_unix`, never Lenno's account), `authMessage`/`authError`/`authBusy`, `submit(text)`,
   fingerprint (`fprintd-list` once per lock; `fprintd-verify` in parallel only when
   `lock.fingerprint`, a finger is enrolled and the stack has no `pam_fprintd`; with it, PAM's
   finger prompt shows under the pill), the locked marker (written at the request, removed after
   the release), the instant re-lock (the marker existed at start: no capture, no intro). The lock
   is driven from `Lock` (it reports `captured`, `secure`, `refused`, `veilReady`, `veilDone`);
   `Session` never touches UI.
3. **Lock surface** (`shell/surfaces/lock/`): `Lock.qml` (Scope) holds the `WlSessionLock`
   (`locked` bound to Session's phase), `FreezeWindow`s (one per screen while capturing: a
   `ScreencopyView` of the output, `live: false`, then `grabToImage` → an in-memory url; the lock
   is requested when every screen has its image or after `surfaces.lock.captureMaxWaitMs`, never
   later), `LockSurface` (per monitor: frozen image → blurred + dimmed wallpaper crossfade 0→420,
   clock 38 % rising 12 px 160→460, pill 62 % at 300 on the active monitor only, PAM line, Caps
   Lock line, bottom row with counts / media / battery and network; the OSD of SurfaceManager's
   passive top renders here for media keys while locked), `LockPill` (Field password mode,
   shake ±8 × 3 over 320, glyph → check), `Veil` (input-less Overlay `aptus-veil` per monitor,
   created at unlock 0, the same blurred dimmed wallpaper; Session releases the lock at 160 when
   every veil swapped a frame, else after `veilHandoverMaxMs` more and the fade is skipped; 160→440
   opacity 1→0 on `exit`, blur 48→0), `DimOverlay` (idle dim on external monitors: an input-less
   overlay window, `shadow` role at `idleExternalDimAlpha`), `KeepAwake` (a hidden 1 px surface
   holding the Wayland `IdleInhibitor` while Keep awake is on; deck.md §4 row).
4. **Fail closed**: a refused lock (`WlSessionLock.locked` falls back to false while the phase
   wants it) → `hyprlock -c <state>/aptus/hyprlock.conf` (or plain `hyprlock` when the file is
   missing) through `Run`, phase `fallback` until it exits; a lock surface whose content fails to
   load shows a minimal built-in pill (plain rectangle, Field, PAM) instead: the lock object is
   never released without a successful PAM or fingerprint result; there is no IPC or shortcut
   that unlocks. Every path is tested nested where it can be reached (a test switch that breaks
   the content Loader under `APTUS_TEST`).
5. **Idle** (`Idle.qml`): four `IdleMonitor`s (`respectInhibitors: true`): dim (eDP-1 brightness
   to `idleDimFraction` of the current value over `idleDimMs` through `Brightness.set`, the value
   kept and restored over `idleRestoreMs`; externals through `DimOverlay`), lock (`Session.lock`),
   screen off (`hl.dsp.dpms` off, on at input), locked screen off (only while locked). A value of
   0 is "never"; Keep awake = the `IdleInhibitor` + a `systemd-inhibit --what=idle` child. Under
   `APTUS_TEST` the seconds may come from `$HOME/.aptus-test/session.json` (the schema minimums
   are 30–60 s; the tests need 2–6 s). Never suspends.
6. **Lid and sleep**: `gdbus monitor --system --dest org.freedesktop.login1` (a `Run`; under test
   a fake that tails a file the test writes) for `LidClosed` and `PrepareForSleep`; the first
   value through `gdbus call … Properties.Get`. Lid closed with the `aptus-lid` inhibitor held:
   lock, eDP-1 dpms off; docked (`power.lidDocked = disable-internal` and an external monitor):
   eDP-1 disabled, re-enabled on open. Without the inhibitor (lidAction suspend, scope-only mode, or
   the unit held back): logind's policy; the shell always holds a `sleep` delay inhibitor
   (`systemd-inhibit --what=sleep --mode=delay` child) and locks on `PrepareForSleep(true)` before
   it lets the child go (restarted on resume), so the machine always wakes locked (also a manual
   suspend with `lidAction = lock`).
7. **The `aptus-lid` unit** (isolation code: `S6 shared:` commits with unit tests, holdable):
   `lib/aptus/lid/` (`start`: `systemd-run --user --unit=aptus-lid --collect
   --property=BindsTo=aptus-guard.service --property=After=aptus-guard.service systemd-inhibit
   --what=handle-lid-switch --mode=block --who=aptus --why=… sleep infinity`; `stop`; `status`),
   `aptus lid start|stop|status` (cli.py), and `session.py` starting it after the guard when
   `power.lidAction = lock`. The shell starts/stops it when the setting changes and reads
   `aptus lid status`; without these commits the status answers "not held" and the shell runs
   the suspend path (logged once at info).
8. **Session sheet** (NotchMode, `scrim: true`): four tiles (+ Suspend when `power.allowSuspend`),
   keycaps, ← → + Enter, L O R S U; Lock acts at once (the sheet closes first); risk actions arm
   a `sessionRing.countdown` ring on their tile ("Restarting in 3…", the line "Enter to restart
   now · Esc to cancel"), the same key or Enter acts now, Esc or another key cancels; "Up 3 h 12 min
   · 7 windows open" from `/proc/uptime` and `Hypr.windows`. Scrim (M-27) is drawn by MonitorShell
   behind the notch while the current mode asks for it (shared commit).
9. **Graceful end** (Session): every shell surface closes first (the overview's live captures
   stop before any window closes, P-09), a keyed toast "Closing 7 windows…", `Hypr.closeWindow`
   for each window in focus order (topmost first), wait until they unmap or `session.closeTimeout`;
   leftovers → the `stillOpen` card (Show = focus the first through `Hypr.focusWindow` and end the
   flow; Close anyway = `Hypr.killWindow` each, continue; Cancel), the card takes the keyboard
   (`replying`); all gone → release (`aptus-session stop`: the guard releases and the bound units
   stop; its own `S6 shared:` commit, without it the flow logs that the guard releases at exit) →
   `hl.dsp.exit()` / `systemctl reboot` / `systemctl poweroff` / `systemctl suspend` (no closing
   for suspend: it locks, then suspends). Under `APTUS_TEST` systemctl/loginctl come only from
   `$HOME/.aptus-test/bin` (fakes that record), never from PATH.
10. **Polkit**: the real `PolkitAgent` only outside `APTUS_TEST` (a nested session shares
    `XDG_SESSION_ID` with the real one: registering there could take Lenno's prompts). Under test
    a double with the same API (message, actionId, identities, isResponseRequired, inputPrompt,
    submit, cancelAuthenticationRequest, signals) fed by `$HOME/.aptus-test/polkit-request.json`
    and writing its answers to `polkit-log.jsonl`. A request opens the prompt on the active monitor;
    while locked the open is refused (rules.js), so the request waits and opens on unlock (spec
    gap: 07 §5 row updated). Wrong password: shake + the agent's message, the flow stays open.
    Several identities: `Segmented`. Esc / Cancel: `cancelAuthenticationRequest`. Registration
    failure (`!isRegistered` after start): a toast; `aptus doctor` names candidate agents
    (processes with a known polkit-agent name in this Hyprland session) if time allows.

**Files** (new unless noted):

| Area | Files |
|---|---|
| services | `shell/services/{Session,Idle}.qml` (filled), `shell/services/js/session.js` |
| lock | `shell/surfaces/lock/{Lock (filled),LockSurface,LockPill,LockStatus,FreezeWindow,Veil,DimOverlay,KeepAwake}.qml`, `lock/qmldir` |
| sheet, card | `shell/surfaces/session/{SessionSheet (filled),SessionTile,StillOpenCard (filled)}.qml`, `session/qmldir` |
| polkit | `shell/surfaces/polkit/PolkitPrompt.qml` (filled) |
| lid | `lib/aptus/lid/__init__.py` (shared commit, isolation) |
| tests | `tests/qml/tst_sessionlogic.qml`, `tests/unit/test_lid.py`, `tests/unit/test_lid_session.py`, `tests/e2e/s6env.py` (fakes: gdbus, systemctl, loginctl, systemd-run, systemd-inhibit, fprintd-*, the PAM stack, the polkit double's request file), `tests/e2e/test_s6_{lock,idle,lid,sheet,end,polkit,shots}.py` |
| probes | `design/probes.md` P-12, P-14 (second half: steps for Lenno), P-18, P-19, P-22 |

**Shared changes expected** (each its own `S6 shared: <file>: <why>` commit):
`shell/windows/MonitorShell.qml` + `shell/surfaces/notch/Notch.qml` (the scrim behind a mode that
asks for it, M-27); `shell/registry/Shortcuts.qml` (`session` out of `notBuilt`);
`shell/registry/Ipc.qml` (Session and Idle summaries in `shell state`); `shell/services/Hypr.qml`
(`capsLock`: the state the Caps Lock bind reports, for the lock's "Caps Lock is on");
`theme/tokens.json` (what the spec implies without a token: capture wait, secure timeout, the
lock's bottom row and message spacing, fingerprint retries, the polkit prompt's heights);
`lib/aptus/lid/` + `lib/aptus/cli.py` and `lib/aptus/session.py` (decision 7, isolation);
`Session.qml`'s release step (decision 9, isolation); `theme/templates/hyprlock/hyprlock.conf` +
golden files (the fallback looks like the lock: clock at 38 %, pill at 62 %, "Password for
$USER", "Wrong password"); the spec files where reality differs (session.md, 07 §5).

**Risks.** (a) `ScreencopyView` + `grabToImage` of outputs before the lock (timing, memory of a
3840 × 2400 image): measured in phase 5; without an image the lock starts from the blurred
wallpaper. (b) What `WlSessionLock` does on refusal and on destruction (must never unlock):
probed nested. (c) The veil's frame timing (frameSwapped of a new layer window under the lock).
(d) wtype into a lock surface (virtual keyboard while locked) for the e2e unlocks. (e) PamContext
with a `configDirectory` and `pam_exec` as the user. (f) Hyprland's IdleInhibitor for a layer
surface (fallback: Keep awake disables the monitors). (g) The 260 MB idle RSS budget is already
at 261 MB: every S6 window is lazy (created only while locked, capturing, unlocking, dimmed or
Keep awake). (h) A logout test ends its nested Hyprland: those tests start their own session.

**Checks (end of S6).** `tests/run` green (unit, QML incl. `tst_sessionlogic`, qmllint 0);
`pytest tests/e2e` incl. `test_s6_*`: lock/unlock 50× with the test PAM stack; P-12 10/10;
wrong password (shake, PAM message); faillock text relayed; media keys and OSD while locked;
logout with a window that refuses (Show, Close anyway, Cancel); release then exit in this order
(fakes); reboot/poweroff call the fake systemctl; every lock, session and locked hardware key of
05 §6; sheet and polkit ways out (Esc ladder, click outside, own key); idle timers shortened,
inhibitors (fullscreen rule, Keep awake); lid events (lock, dpms, docked); screenshots at
1920 × 1080 dark and light (lock main + second monitor, wrong password, sheet with countdown,
still-open card, polkit prompt) compared with session.md; `hyprctl configerrors` empty; no
shell-log line above info.

### Phase 2 · structures (2026-11-16)

**What.** The data shapes, no behaviour: `services/js/session.js` holds only its header (the lock
state, events and effects; the PAM line; the idle timers; logind events; the sheet's tile, state,
keys and result; the graceful end's state, events, effects and the card payload). Properties
added: `Session.qml` (lock: `lockPhase`, `lockInstant`, `lockScreens`, `lockCaptured`, `veilFade`,
`secure`, `_markerAtStart`; auth: `authBusy`, `authMessage`, `authError`, `wrongCount`,
`_pamWaiting`, `_pending`, `fingerprint`, `_fingerTries`; lid: `lidInhibitor`,
`internalDisabled`, `sleepInhibitor`; `end`; polkit: `polkitFlow`, `polkitRegistered`,
`polkitWrongCount`, `_polkitWaiting`; `testConfig`; the stub functions stay), `Idle.qml`
(`screenOff`, `timers`, `_dimFrom`). New types, properties only: `LockBackground`, `LockSurface`,
`LockPill`, `LockStatus`, `FreezeWindow`, `Veil`, `DimOverlay`, `KeepAwake` (lock qmldir),
`SessionTile` (session qmldir); filled with properties: `Lock` (`images`, `_grabs`, `_veilsReady`,
`_contentGone`, `_veilsDone`), `SessionSheet` (`tiles`, `sheet`, `countdown`, `uptime`),
`StillOpenCard` (`replying`, `focusIndex`), `PolkitPrompt` (`flow`, `details`, `identity`,
`wrongCount`, `_shake`). `tests/e2e/s6env.py`: the `S6World` record. The isolation pieces
(`lib/aptus/lid`, the session.py hook, the release step) get their structures in their own
`S6 shared:` commits in phase 7 (holdable as a whole).

**Checked.** `tests/lint.sh`: 187 files, 0 warnings; `s6env.py` parses.

### Phase 3 · signatures (2026-11-16)

**What.** Every function with its doc comment and a body that throws "not implemented":
- `session.js`: constants `LOCK_PHASES`, `LOCK_EVENTS`, `END_PHASES`, `END_EVENTS`, `END_ACTIONS`,
  `SHEET_ACTIONS`; `lockIdle`, `lockStep`, `isLocked`, `holdsLock`, `pamLine`, `resultLine`,
  `idleTimers`, `dimTarget`, `logindEvent`, `lidFromGet`, `tiles`, `sheetIdle`, `sheetStep`,
  `armedLabel`, `armedLine`, `uptimeText`, `sheetLine`, `endIdle`, `endStep`, `closingText`,
  `stillOpenText`.
- `Session.qml`: `lockEvent`, `submit`, `_applyLock`, `_runLockEffect`, `_marker`, `_startAuth`,
  `_stopAuth`, `_pamCompleted`, `_pamMessage`, `_fingersListed`, `_fingerVerified`,
  `_startFallback`, `_logindLine`, `_lid`, `_sleep`, `_lidStatus`, `_applyLidAction`, `_dpms`,
  `_internal`, `internalMonitor`, `_startEnd`, `showStillOpen`, `closeAnyway`, `cancelEnd`,
  `_applyEnd`, `_runEndEffect`, `_release`, `_act`, `_tool`, `_polkitRequest`, `_openPolkit`,
  `polkitSubmit`, `polkitCancel`, `polkitIdentity`, `_polkitDone`, `_loadTestConfig`, `summary`
  (lock, logout, reboot, poweroff, suspend keep their stub bodies until phase 7: callers exist).
- `Idle.qml`: `_retime`, `_dim`, `_undim`, `_screenOff`, `_screenOn`, `summary`.
- Lock: `Lock._grabbed`, `_surfaceGone`, `_veilReady`, `_veilFaded`, `_freeImages`,
  `_screenNames`; `FreezeWindow` signal `grabbed(monitor, result)`, `_grab`; `Veil` signals
  `ready(monitor)`, `faded(monitor)`; `LockSurface` signal `contentGone(monitor)`, `focusPill`;
  `LockPill` signal `submitted(password)`, `forceFocus`, `clear`.
- Sheet, card, prompt: `SessionSheet.back`, `_step`, `_act`; `SessionTile` signal `activated`;
  `StillOpenCard._press`; `PolkitPrompt.back`, `_submit`.
- `tests/e2e/s6env.py`: `TEST_PASSWORD`, `FAILLOCK_TEXT`, `FAKE_TOOLS`; `S6World.tool_calls`,
  `set_config`, `lid`, `sleep`, `lockout`, `fingers`, `session`, `idle`, `lock`,
  `type_password`, `unlock`, `polkit_request`, `polkit_log`, `shell_pid`; `prepare`, `pam_stack`,
  `fake_tool`, `world` (context manager), `shot`.

**Shared signatures (written in phase 7, each its own `S6 shared:` commit):** `Hypr.capsLock`
(readonly bool: the last state the Caps Lock bind reported, first from `hyprctl devices`);
`Notch.scrim` (readonly bool: the current mode asks for the scrim) and a `Scrim` in MonitorShell
behind the notch; Ipc `serviceSummary` `session: Session.summary()`, `idle: Idle.summary()`;
Shortcuts `session` out of `notBuilt`; tokens `surfaces.lock.captureMaxWaitMs`,
`secureTimeoutMs`, `fingerprintTries`, the bottom row's inset and the message gap,
`surfaces.polkit` heights; `lib/aptus/lid` (`UNIT`, `start(paths)`, `stop(paths)`,
`status(paths) -> bool`, `main(argv)`), `aptus lid start|stop|status` (cli.py),
`session.py lid_step(paths, report)` (after the guard, when `power.lidAction = lock`);
`Session._release`'s body (`aptus-session stop`); the hyprlock.conf template.

**Planned tests:** `tst_sessionlogic.qml` (every lock transition incl. refused in each phase,
late authOk, handover timeout, instant; PAM lines incl. the hidden prompt and faillock; idle
timers incl. locked, Keep awake, dim ≥ lock, test override; dimTarget floor; logind lines and
Get answers; tiles with and without suspend; every sheet key incl. arming, same key, Enter,
other key, Esc twice, elapsed, clicks; labels; uptime; every end transition incl. a window that
closes during "surfaces", timeout, show, closeAnyway → all gone, cancel in each phase, released
failure; texts); `test_lid.py`, `test_lid_session.py`; e2e `test_s6_lock.py`, `test_s6_idle.py`,
`test_s6_lid.py`, `test_s6_sheet.py`, `test_s6_end.py`, `test_s6_polkit.py`, `test_s6_shots.py`.

**Checked.** `tests/lint.sh` 187 files, 0 warnings; `s6env.py` parses.

### Phase 4 · TODO markers (2026-11-16)

**What.** `TODO(phase)` markers (22) at every place of the owned code that changes: Session's
`locked`, `canLock`, `canPower`, the stub bodies of lock / logout / reboot / poweroff / suspend
and its children (PAM, the Runs, the logind monitor, FileViews, timers, the polkit agent or its
double, Connections); Idle's `setKeepAwake` and children (IdleMonitors, the inhibitor child,
Connections); Lock's children (freeze windows, WlSessionLock and its surfaces, veils, dim
overlays, Keep awake); the content of LockBackground, LockSurface (incl. the fail-closed fallback
pill), LockPill, LockStatus, FreezeWindow, Veil, DimOverlay, KeepAwake, SessionSheet, SessionTile,
StillOpenCard and PolkitPrompt.

**Shared change points** (not marked in the shared files: a marker there would be a shared change
of its own and collide with the parallel S5 worktree; each becomes one `S6 shared:` commit in
phase 7):

| File | Change |
|---|---|
| `shell/services/Hypr.qml` | `capsLock` (set by `showCapsLock(on)`; first value from the devices JSON `_loadLayouts` already reads: the main keyboard's `capsLock`) |
| `shell/surfaces/notch/Notch.qml` | `readonly property bool scrim`: the current mode layer's content asks for it (`scrim === true`) |
| `shell/windows/MonitorShell.qml` | `Scrim { anchors.fill: parent; shown: notch.scrim }` between the bar and the notch (M-27) |
| `shell/registry/Ipc.qml` | `session: Session.summary()`, `idle: Idle.summary()` in `serviceSummary` |
| `shell/registry/Shortcuts.qml` | `session` out of `notBuilt` |
| `theme/tokens.json` (+ the QML mock copy via mkmock) | `surfaces.lock.captureMaxWaitMs`, `secureTimeoutMs`, `fingerprintTries`, `bottomInset`, `messageGap`; `surfaces.polkit` heights |
| `lib/aptus/lid/__init__.py`, `lib/aptus/cli.py` | the `aptus-lid` unit: `start`, `stop`, `status`, `aptus lid …` (isolation; with `tests/unit/test_lid.py`) |
| `lib/aptus/session.py` | `lid_step` after the guard when `power.lidAction = lock` (isolation; `tests/unit/test_lid_session.py`) |
| `shell/services/Session.qml` `_release` | `aptus-session stop` (isolation; its own commit; the base body logs that the guard releases at exit and answers `released`) |
| `theme/templates/hyprlock/hyprlock.conf`, `tests/golden/*/hyprlock/hyprlock.conf` | the fallback in the lock's layout and words |
| `design/surfaces/session.md`, `design/07-architecture.md`, `design/probes.md` | P-12/14/18/19/22 results; the fingerprint path with `pam_fprintd` in the stack; polkit while locked; the sleep inhibitor in both lid modes |

**Checked.** `tests/lint.sh` 187 files, 0 warnings.

### Review of phase 2 (2026-11-17)

A fresh general-purpose subagent saw the goal, the phase-2 rules and the diff of 1a0b56f (the first
run died at the usage limit; rerun after the reset). Its verdict: phase 2 adds no logic; 8 findings
and nits.

| # | Finding | Decision |
|---|---|---|
| 1 | must: "locking" waits for `secure` forever; `fallbackExit` ≠ 0 unspecified | taken: event `secureTimeout` + effect `armSecure` (token `secureTimeoutMs`); a non-zero exit restarts hyprlock up to `FALLBACK_TRIES` (3), then the phase stays "fallback" and logs an error: nothing ever unlocks on a failure |
| 2 | `StillOpenCard.replying: true` never reaches the Notch (it forwards only a change) | taken: default false, turned on after creation |
| 3 | sleep: nothing ties `PrepareForSleep` to "release the delay inhibitor once secure"; capture could exceed logind's delay | taken: a sleep request is `instant` (header), `_sleepPending` keeps the inhibitor until secure or fallback |
| 4 | lid and dpms have no single owner; hotplug with the lid closed not modelled | taken: Session owns the internal monitor while the lid is closed (Idle's screen-on skips it), `_monitorsChanged` for docking/undocking with the lid closed |
| 5 | faillock singular "(1 minute left …)"; spec still says "10 s" | taken: header handles minute(s), reads "Account locked for N min"; session.md updated in phase 5 |
| 6 | `pam_fprintd` in system-auth makes PAM wait for the finger; "off" cannot say so | taken: `fingerprint` "pam" (a finger enrolled and pam_fprintd in the stack); the typed password waits in `_pending`; session.md updated in phase 5 |
| 7 | AuthFlow has no "program"; `polkitRegistered` untestable | taken: Details shows the action id (designed fallback, session.md §6 in phase 5); `testConfig.polkitRegisterFails` |
| 8 | s6env writes a second format into calls.jsonl | taken: s4env's FAKE template and `calls()` (one `[name, *args]` list) |
| nits | `frozen` should be `url`; `secure`, `_pamWaiting`, `PolkitPrompt.identity` duplicate state; `captured` aggregated in Session, the rest in Lock; `_pending` lifetime; stray comma; unclear `instant` rule; KeepAwake "hidden" | taken: `url`; the three removed (`flow.selectedIdentity`, `PamContext.responseRequired`, phase "locked"); Lock aggregates every per-monitor report (`lockScreens`, `lockCaptured` gone); `_pending` cleared when sent, by stopAuth and at unlock, never in `summary()`; comma and `instant` rewritten; KeepAwake removed (phase 5) |
| nit | `Session.fingerprint` string vs `LockPill.fingerprint` bool | rejected: the pill only shows a glyph; Session's three-way mode decides what runs |
| nit | `loggingOut` = `end.phase !== "idle"` | kept as a binding (marker): Ipc and Shortcuts read a plain name |

### Review of phase 3 (2026-11-17)

The same reviewer, the phase-3 rules and the diff of a96ed77. One rule breach (a data shape changed
in phase 3), the rest gaps.

| # | Finding | Decision |
|---|---|---|
| 1 | must: no `secureTimeout`; `PamContext.error(PamError)` unhandled (StartFailed would leave the pill waiting) | taken: `secureTimeout`, `_pamError(error)`; PamError counts as result "error" |
| 2 | `stillOpenText` adds `name` to the remaining record (shape change in phase 3) | taken: the end window `{ address, class, title, name }` is in the header; `_endWindows()` builds it |
| 3 | `act` has no result; the phase after "show" unspecified | taken: event `acted { ok }`, effect `failed` (a toast); after show and cancel the end is idle |
| 4 | Esc owned twice (`back()` and sheetStep's "Escape") | taken: Esc reaches the sheet only through `back()`, which feeds the "Escape" input; "close" is back()'s false |
| 5 | missing fakes and switches (aptus, aptus-session, fprintd-verify's result, hyprlock's exit, polkit registration, a window that refuses to close) | taken: all in `FAKE_TOOLS` / `S6World` / `refusing_window` (kitty with `confirm_os_window_close=1`) |
| 6 | `prepare()` cannot work with the started session fixture | taken: `build(home)` before `Nested.start` as s4env; `world()` is a module fixture's context manager |
| 7 | no signature for the registration toast and monitor hotplug | taken: `_polkitRegistration`, `_monitorsChanged` |
| nits | `_act` incl. suspend vs END_ACTIONS; tile fields and functions share names; result strings undocumented; dimTarget's floor; §3 → §5 | taken: SessionSheet's `_act` → `_run`; fields `counting`/`verb`, functions `countdownText`/`countdownLine`; `PAM_RESULTS` + header; the floor is 05 §6's 1 %; fixed |
| nit | tokens `fingerprintTries`, `captureMaxWaitMs` do not exist yet | rejected: planned shared token additions (phase 4 table), written in phase 7 |
| nit | helper duplicates (`_tool`, `shot`, `type_password`, `shell_pid`) | taken: `shot` gone (s7win.shot), `type_password` uses s7win.type_text; `shell_pid` stays as a filter over `test_processes` (the qs among them); `Session.tool` public (Idle needs it); moving it into Paths rejected (a shared file for a two-line helper) |
| nit | `lockEvent` vs `_applyLock`; signals declared in phase 3 | rejected: `lockEvent` is Lock's entry point, `_applyLock` the internal one; signals are interface (borderline, kept) |

### Review of phase 4 (2026-11-17)

A fresh subagent, the phase-4 rules and the diff of 6bb7c3a. 14 findings.

| # | Finding | Decision |
|---|---|---|
| 1 | must: 14 markers longer than two lines | taken: split; now 30 markers, none longer than two lines; the details live in the file headers and the phase-4 log |
| 2 | must: Lock needs a signal to drop the frozen images | taken differently: Lock drops them itself when every surface reports `settled` (intro crossfade done) or the phase is unlocked; no effect, no signal |
| 3 | must: `secureTimeoutMs` without event or timer | taken (review 2 #1) |
| 4 | must: a polkit request must be cancelled on every close, not only Esc | taken: `Session._polkitClosed` on SurfaceManager's `surfaceClosed` for polkit, unless the prompt moved to another monitor |
| 5 | the OSD is refused while an interactive mode or the overview stays open under the lock (rules.js `blocksPassive`) | taken: shared change in `rules.js` `post` (an OSD is not refused for a blocking surface while locked); the lock surface draws the newest OSD of its monitor's passive list and dismisses it |
| 6 | a running hyprlock (the supervisor's) is not detected; its unlock leaves the marker | taken: `_startFallback` asks `pgrep -x hyprlock` first and waits for that one; shared change point `bin/aptus-supervise` removes the marker after its hyprlock exits 0 |
| 7 | `canLock` false in fallback makes the bind start a second hyprlock | taken: `canLock` true in every phase |
| 8 | the end's "surfaces" phase can hit P-09 (overview captures while windows close; settings window) | taken: closeSurfaces closes every notch mode, Deck, overview and the settings window; `surfacesClosed` comes after SurfaceManager reports them closed plus one frame |
| 9 | the recording stop is not awaited | rejected for S6: Capture is S9's stub (synchronous `stop()`); open item for S9 (a `saved` signal the lock waits for, bounded) |
| 10 | no doctor check names another polkit agent (spec §6) | taken: shared change point `lib/aptus/doctor` (running polkit agents other than the shell) |
| 11 | the marker is read twice, the first lock has no flag | taken: `_lockedOnce`; Session's own FileView decides `instant`, shell.qml's start check only calls `lock()` |
| 12 | `replying` default contradicts its marker | taken (review 2 #2) |
| 13 | Idle cannot use the private `_tool` | taken: `Session.tool` |
| 14 | Ipc's `canPower` checks become dead code | taken: part of the Ipc shared commit in phase 7 |

### Review fixes (2026-11-17)

**What.** Applied under the rules of their phases (shapes, signatures, markers; no behaviour):
`session.js` header rewritten (lock state with `contentGone`, `veilReady`, `fallbackTries`; events
`secureTimeout`; effects `armSecure`, no `freeImages`; PAM lines collected per attempt, PamError;
idle without an inhibitor surface; end window, `acted`, `failed`; sheet inputs and Esc), new
constants `FALLBACK_TRIES`, `PAM_RESULTS`, functions `pamSummary`, `countdownText`,
`countdownLine`; Session (`lockState`, `_lockedOnce`, `_pamLines`, `_sleepPending`; removed
`lockScreens`, `lockCaptured`, `secure`, `_pamWaiting`; signatures `_pamError`, `_fallbackCheck`,
`_monitorsChanged`, `dpms` public, `_endWindows`, `tool` public, `_polkitClosed`,
`_polkitRegistration`); Idle (Keep awake stops the timers itself); Lock (`_reported`, `_report`;
signal `settled` on LockSurface); `frozen` as `url`; `KeepAwake.qml` removed; SessionSheet
(`_run`, Esc only through `back()`); StillOpenCard `replying: false`; PolkitPrompt without
`identity`; `s6env.py` on s4env's call format with the new switches and `refusing_window`. New
shared change points for phase 7: `shell/core/js/rules.js` (OSD while locked), `bin/aptus-supervise`
(marker after hyprlock), `lib/aptus/doctor` (other polkit agent), the Ipc `canPower` cleanup.

**Checked.** `tests/lint.sh`: 186 files, 0 warnings (KeepAwake gone); no stale name of the old
signatures in the code (`grep`).

### Phase 5 · probe (2026-11-16/17)

**What.** A standalone Quickshell config outside the repo (scratchpad: an IpcHandler `probe` with
capture, lock, unlock, veil, destroy, recreate, PAM start/respond, idle and inhibitor switches),
run in nested Hyprland sessions of the e2e harness (temporary HOME, APTUS_TEST, every hyprctl with
`-i`, wtype and grim on the nested socket; PAM only against a test stack in the temporary HOME).
Nothing in the repo was changed, so nothing had to be reset.

**Results.**

| Question | Result |
|---|---|
| capture before the lock (ScreencopyView in an input-less overlay, then `grabToImage`) | works: window 0 ms, frame 34 ms, image 58 ms (an `itemgrabber:#1` url); the lock surface shows it (`captureMaxWaitMs` ≈ 250 is ample) |
| WlSessionLock timings | `locked` after 7 ms, `secure` after ≈ 36 ms |
| destroying a locked WlSessionLock | the session stays locked (fail closed, Hyprland shows its "lock dead" screen), and the same process can never lock again ("Failed to acquire session lock", `locked` flips back to false): the lock object must be a permanent child, never in a Loader; a refusal shows as `locked` turning false |
| a second locker while one holds the lock (P-12 mechanics) | Hyprland lets a second process lock; killing the first leaves the second holding it |
| PAM with `configDirectory` as the user | works; the prompt is "Passwort: " (de_DE, responseRequired, not visible); a pam_exec helper exiting non-zero gives PAM_SYSTEM_ERR, so the test stack is `[success=done default=ignore] pam_exec` + `pam_deny`; faillock-style text arrives as two `pamMessage` lines, then `message` is cleared before `completed`: lines are collected per attempt |
| typing into the lock surface | wtype on the nested socket reaches the focused lock surface |
| the veil's readiness | `frameSwapped` of the window through an item's `Window.window` arrives ≈ 40 ms after creation |
| dpms | `hl.dsp.dpms({ action = "off" \| "on", monitor = "<name>" })`; the string form toggles |
| IdleMonitor | fires at its timeout; pointer input resets it |
| IdleInhibitor on a 1 × 1 layer surface (background and overlay layer) | **not honoured** by Hyprland 0.57.1: Keep awake switches the timers off itself and holds a logind `idle` inhibitor (session.md §2; deck.md and 07 §6 in their own shared commits) |
| the `idle_inhibit fullscreen` rule | honoured |
| nested facts | the output is `WAYLAND-1` (the test's internal monitor); `WlSessionLockSurface.screen` is null at creation (bind, do not read once); hyprctl has no lock status |

**Gaps found, mapped to their phases** (applied in "Review fixes" above, under the rules of the
phase they belong to): lock state `contentGone`, `veilReady`, `fallbackTries` and the refusal as
`locked` turning false (phase 2); `_pamLines` and `pamSummary` (phases 2, 3); `_pamMessage` as the
handler of `pamMessage` (phase 3); KeepAwake removed, Keep awake through the timers (phases 2, 4);
the lock object never in a loader (phase 4 marker in Lock).

**Spec updated in this commit** (session.md): PAM lines (faillock in minutes, the hidden prompt),
the fingerprint path with `pam_fprintd` in the stack, the permanent lock object and the
refused-lock fallback, Keep awake without an inhibitor surface, the sleep delay inhibitor in both
lid modes and docking with the lid closed, polkit while locked, the action id instead of the
program, every close cancels.

**Checked.** The probe's screenshots (frozen desktop under the lock, veil, unlocked, destroyed,
relocked, second locker) looked at; its log lines as quoted.

Shared spec commits from the probe: `design/surfaces/deck.md` (the Keep awake row) and
`design/07-architecture.md` (Idle's row without `IdleInhibitor`), one each.

### Phase 6 · invariants (2026-11-17)

**What** (checks only; the stubs keep their throw, no TODO removed, new `TODO(phase)` markers for
the postconditions and the failure handling):
- `session.js`: `invariant()` ("session invariant: …"), constants `LOCK_EFFECTS`, `END_EFFECTS`,
  `TIMER_KEYS`; `checkLockState` (a known phase; boolean flags; unlock reports only in
  "unlocking"; `veilFade` false only in "veil"; `fallbackTries` 1..3 exactly in "fallback";
  "unlocked" never instant), `checkLockEvent`, `checkEffects` (known kinds with their fields, for
  both machines), `checkLines`, `checkTimers` (settings complete and ≥ 0; a test override any
  subset, each > 0), `checkTile` / `checkTiles` (known, unique actions and single upper-case
  keys; a risk tile has its countdown words), `checkSheetState` (selection inside the tiles; armed
  only a risk tile), `checkSheetInput`, `checkWindows` (unique, non-empty addresses), `checkEndState`
  (idle holds nothing; other phases an end action; blocked has windows; releasing and acting none),
  `checkEndEvent`. Every public function checks its arguments before the stub's throw; markers
  ask lockStep, sheetStep, endStep, tiles and idleTimers to check their results in phase 7.
- QML markers: `Session._applyLock` (a throwing step is logged and the state stays: fail closed),
  `_runLockEffect`, `_applyEnd` (a throwing step stops the end with a critical toast, no release
  and no action after it), `_loadTestConfig` (APTUS_TEST only, a broken file leaves {}),
  `Idle._retime`, `SessionSheet._step` (a broken countdown disarms, never acts), `Lock._report` (a
  monitor that goes counts as reported).
- Tests: `tests/qml/tst_sessionlogic.qml`: `test_invariants_accept_good_input` (21 calls reach
  the stub, not an invariant) and `test_invariants_reject_broken_state` (54 refusals).

**Checked.** qmllint 0 warnings (186 files); `tst_sessionlogic` passes with qmltestrunner (2
tests).

### Review of phase 6 (2026-11-17)

A fresh subagent saw the goal, the phase-6 rules and `git show 97fab68`. It confirmed the scope
(checks only, every stub keeps its throw, no TODO removed, markers ≤ 2 lines) and, by running
session.js and the test helpers in node, that all 54 refusals hit the invariant they aim at and
all 21 accepted calls reach the stub. Findings (fixed in the first phase-7 commit, where session.js
got its bodies):

| # | Finding | Decision |
|---|---|---|
| 1 | must: "a throwing step keeps the state" is not fail closed for a lock request while unlocked | taken: a throwing request while not locked starts the hyprlock fallback directly (`Session._applyLock`) |
| 2 | `idleTimers` accepts only `null`, but `testConfig.idle` is `undefined` outside tests: idle would be off silently | taken: null or undefined; a throwing `_retime` falls back to the settings without the override |
| 3 | `counting` / `verb` not type-checked; a safe tile with words passes | taken: strings, and risk ⇔ words |
| 4 | the checks enforce resting flag values the header never states | taken: the header states them; every step leaves unused flags at rest (`lockIdle`'s values) |
| 5 | an emptied "blocked" and `windows` in releasing/acting unspecified | taken: header (blocked, closing, killing → releasing when the last window goes; windows ignored in idle, releasing, acting) |
| 6 | `accepts` passes on any non-invariant throw | taken: now that the bodies exist, `accepts` requires no throw at all |
| 7 | `checkEffects` untested; more refusal gaps | taken: 16 more refusals (70) |
| 8–11 | capturing with instant; `isFinite("3")`; `> 0` for the override; asked unique and empty in "surfaces" | taken |
| 12 | is the selection on the armed tile? any other key name? | taken: the selection follows the armed tile (checked); the header lists "any other key" |
| 13 | no postcondition markers on the idle constructors | rejected: implemented with the bodies and covered by the tests (`lockIdle` compared field by field) |
| 14 | `_applyEnd`'s marker wrong after the release ran | taken: a throw from "releasing" on still acts (the lease is gone) |


### Phase 7 · implementation (2026-11-17 … 2026-11-19)

**What** (commits `6cb0021` … `c6668e5`; the session was interrupted twice, at 22:11 on 11-18 and
by a usage limit; work resumed from the commits each time):
- `session.js` bodies (lock, PAM lines, idle timers, logind lines, sheet, end) with their result
  checks; `tst_sessionlogic` (24 tests, 70 refusals).
- `Session` (PAM through `hyprlock`, a test stack under `APTUS_TEST`; fprintd; the hyprlock
  fallback; logind's lid and `PrepareForSleep` with the sleep delay inhibitor; the `aptus-lid`
  unit through `aptus lid`; the graceful end; the polkit agent, a double under `APTUS_TEST`),
  `Idle` (four IdleMonitors, the dim, Keep awake), `Lock` (one permanent `WlSessionLock`, freeze
  windows, veils, dim overlays; the content in its own file with a built-in pill behind it), the
  sheet, the card, the polkit prompt.
- Shared commits: `rules.js` (the OSD while locked over an open mode), `Hypr.qml` (capsLock),
  `tokens.json` (twice), `Notch.qml` + `MonitorShell.qml` (the M-27 scrim), `Ipc.qml` (session and
  idle summaries), `Shortcuts.qml` (Super+X built), `lib/aptus/lid` + `cli.py` (isolation),
  `supervise.py` (the fallback hyprlock test-safe, the marker cleared after it), `Session.qml`'s
  release step (isolation), the hyprlock template.
- e2e: `s6env.py` (fakes for gdbus, systemctl, loginctl, systemd-run, systemd-inhibit,
  fprintd-list/-verify, hyprlock, pgrep, aptus, aptus-session; the test PAM stack; session.json)
  and `test_s6_{lock,idle,lid,sheet,end,polkit,keys,shots}.py`.
- Probes recorded in `design/probes.md`: P-12 pass 10/10 (relock 1.26–1.36 s), P-18 pass with the
  test stack, P-19 pass with the double, P-14 and P-22 nested halves pass; the real halves are
  Lenno's (exact steps there). Also the phase-5 findings (IdleInhibitor ignored on a layer
  surface; IdleMonitor timeouts set while disabled; a destroyed lock stays locked).

**Found nested and fixed** (each in its commit message): the marker not rewritten after its
removal (FileView skips an unchanged text); the start check racing the marker's FileView (read
synchronously); lock content and token reads before tokens.json loaded; the card without a bulge
size, its `replying` set before the Notch listened and cleared by the progress toast's leaving
layer; a polkit request at the shell's start refused once and left waiting; IdleMonitor ignoring a
timeout changed while enabled; `hl.monitor` is no dispatcher and re-enabling needs
`disabled = false`; WlSessionLock signals no `locked` change when we release it ourselves (a
binding on it kept `true`).

**Spec gaps found and applied** (phase 7 did not need new structures beyond these, listed as the
phase rule asks): `02-isolation` §7 step 6, the shell runs `aptus lid start|stop` (not
`aptus-session`), `lid.status` prints `held`; tokens `fallbackSettleMs`, `fallbackRetryMs`,
`busyPulseOpacity` (not planned) and the planned `bottomInset`/`messageGap`/polkit heights not
needed (existing spacing tokens); `Notch.scrimShown` instead of `scrim`; Lock's `_report`,
`_check`, `_follow`, `_lockStateChanged` instead of the planned per-kind handlers;
`supervise.hyprlock_command`/`clear_marker_after`; testConfig `refuseLock`, `brokenContent`,
`captureMaxWaitMs`, `fakes`; Session `ownLockHeld`, `_requestPending`, `_hyprlockStarted`,
`_externalHyprlock`, `_internalDark`; `S6World.calls`/`polkit`; `session.py` keeps no lid step.

**Checked.**
- `tests/run`: unit 600 passed, QML 441 passed, qmllint 187 files 0 warnings.
- S6 e2e after the review fixes: `test_s6_lock` 10 passed (50 cycles, P-12 10/10, wrong
  password and faillock, OSD while locked, fingerprint beside PAM and hidden, built-in pill,
  refused lock → hyprlock), the other S6 files 39 passed (idle 7, lid 5, keys 7, end 5, sheet 7,
  polkit 8).
- Full e2e run before the review fixes (11-18, on mains): 168 passed, 4 failed. Rule 11, each file
  alone: `test_s6_idle::test_locked_screen_off` was a race in the test (it read the watched timers
  right after writing them; fixed, the file then passed twice); `test_s3_budgets` passed alone
  (232 MB, 0.05 % CPU, 1.5 wakeups/s; 264 MB in the full run after the earlier files);
  `test_s4_spotlight::test_typing_while_it_opens_is_not_lost` and `…resting_pointer…` are
  flaky on the base too (`cfcc597`: 2 of 4 runs of the typing test failed there), not S6's.
  The final full run after the fixes (`cc026ce`, 11-19 03:04, on mains, load ≈ 2.5 with the
  parallel stage's agent): 161 passed, 5 failed, 6 errors, every S6 test passed. Rule 11, alone:
  `test_s2.py` 6 passed (its power-off test had timed out in the full run; the only quickshell
  coredump of the run, 03:07, is that test's compositor going away); `test_s3_budgets` +
  `test_s3_zlog` 3 passed (the full run's 263 MB and an MPRIS `Position` warning from the fake
  player did not recur); all `test_s7_*` together 19 passed (the full run's switcher errors were
  "no aptus shell is running" in the shared session; `test_s7_zbudgets`' overview first-frame
  check fails when run without the S7 files before it, the order dependence logged at the wave-3
  merge).
- Look: `tests/e2e/shots/s6-*.png` (1920 × 1080, dark and light: lock main and second monitor,
  wrong password, sheet with countdown, still-open card, polkit prompt; the hyprlock fallback)
  compared with session.md: clock at 38 %, pill at 62 %, the second monitor without the pill,
  the PAM line in crit, the countdown ring and its hint line, the card's three buttons, the
  prompt with action id and Details, the scrim behind sheet and prompt. The card names an app
  without a desktop entry by its class (the test kitty's `aptus.e2e.s6.editordark`).
- Memory (nested, one monitor, `VmRSS` of the shell): at rest 232 MB on `cfcc597` and 232 MB with
  S6 (no S6 window exists at rest). The first lock adds 27–31 MB that stay (265–272 MB after 10
  cycles, within ±4 MB after 20: a plateau, no leak); a `gc()` after the unlock did not change
  it (tried, reverted). Open item below.
- `hyprctl configerrors` empty and no shell-log line above info except the known portal line and
  the refused-lock test's own warnings (every S6 module's `test_zz_shell_log_is_clean`).

**Open items.** (1) RSS after the first lock is above the 260 MB at-rest budget by 5–12 MB (the
lock surfaces' compiled QML, the blur and the image buffers Qt keeps); the budget question S4
raised applies here too. (2) The S6 halves of P-14, P-18, P-19, P-22 need Lenno (probes.md).
(3) Once in this work a nested lock never got `secure` within 3 s (no reproduction in 108 more
cycles with diagnostics); the fallback now handles it (the late `secure`, or hyprlock refused
while ours holds, ends in "locked" with our pill).

### Review of phase 7 (fresh subagent, diff `97fab68..HEAD` without PHASES.md and images)

The reviewer ran `tests/run` (green) and read the diff adversarially; it ran nothing nested.
Fixes in `c6668e5` (and the tokens in `c935d76`).

| # | Finding | Decision |
|---|---|---|
| 1 | must: the fallback treats hyprlock's exit 0 as an unlock even when our own lock holds (hyprlock refused) | taken: fallbackExit carries `held`; with it, or on a late `secure`, the phase goes to "locked" with our pill; an exit 0 before `fallbackSettleMs` is a crash; timer fallbacks no longer 0 |
| 2 | must: after three tries the fallback gives up | taken: retried every `fallbackRetryMs` for as long as it lasts |
| 3 | `pgrep -x hyprlock` matches any user's | taken: `pgrep -u <user>`; another session of the same user is not told apart (rare; noted) |
| 4 | sleep let go before the fallback is confirmed | taken: only after `secure`, or hyprlock has run `fallbackSettleMs` |
| 5 | a lock request while unlocking is dropped | taken: it follows the release, instant |
| 6 | unlocking and veil have no watchdog | taken: contentGone / veilDone forced `secureTimeoutMs` after the fades (PAM already said yes) |
| 7 | the marker's rm can race the next write | taken: written again when the rm ends during a lock |
| 8 | one throwing effect skips the rest | taken: each effect in its own try |
| 9 | empty `$USER`; a visible PAM prompt gets the password | taken: `$LOGNAME` fallback; a visible prompt stops the attempt |
| 10 | fprintd-verify judged by its exit code | taken: also "verify-match" (the fake prints it) |
| 11 | plain hyprlock may read a grace period | taken in Session (`--grace 0`); `supervise.py` and the bind's `\|\| hyprlock` are S1/S2 files: open item for the main session |
| 12 | Lock does not follow a phase set before it exists | taken |
| 13 | the keys test could start the real hyprlock | taken: its lock command falls through only to the fake |
| 14 | the real refusal path untested | partly: lockStep tests for `held` and the late `secure`; a nested compositor always confirms, so the e2e keeps the `refuseLock` hook |
| 15 | P-12's docstring claims more than it checks | taken: it says what is checked |
| 16 | the docked lid locks (contradicting P-14's steps); the start value locks | taken: docked no lock, the start value never locks (session.md §3) |
| 17 | a lock during the end leaves it blocked without a card | taken: a lock cancels an end before its release |
| 18 | the card re-posts on every window change | taken: only when the set changes |
| 19 | "surfaces" has no timeout | taken: the close timeout, then the windows are asked |
| 20 | a failed action after the release says nothing about the lease | taken: the toast says the theme is released and to log out and in |
| 21 | logout's "acting" has no timeout | rejected: Hyprland's exit ends the shell; nothing could act on it |
| 22 | the pill is not cleared after a PAM error; Enter during "locking" dropped | rejected: an error is not a wrong password (retrying the same text is right); the pill takes input only from "locked" (by design) |
| 23 | the polkit prompt ignores `iconName` | taken: the app's icon when the theme has it |
| 24 | the toast names `aptus doctor`, which does not list other agents | rejected for S6: `lib/aptus/doctor` is S2's; open item |
| 25 | faillock's rewrite matches English only | rejected: no `pam_faillock` on this machine; the raw text is shown otherwise |
| 26 | the lid lock depends on logind's PropertiesChanged | noted: P-14 step 2 checks it on hardware; a `switch:` bind is the fallback if it fails |
| 27 | literals | taken: busy pulse (token), the countdown (catalogue); rejected: `\|\|` defaults before tokens load, the minute timer's 20 ms slack, the hyprlock template's sizes (the renderer exposes no token values; the comment names their tokens) |
| 28 | dead code | taken: `loggingOut`, `LockPill.length`; `canLock`/`canPower` stay (Ipc's contract) |
| 29 | phase-7 deviations unreported | taken: listed in the phase-7 log above |
| 30 | two shared commits touch more than their titles | noted: the extra files belong to the same change (spec, goldens, screenshots); listed in the final report |
| 31 | holding back `2da8918` breaks `test_s6_end` | rejected: the test accepts both (it checks the order only when `aptus-session` was called) |

## Wave 3, part 2 · merge, review, simplify (main session, 2026-11-19 – 2026-11-26)

- **Merge:** S5 `adc910f`, S6 `878047d`; the isolation commits (S5 `session.py`, S6 `2da8918`,
  `7e5c9f4`) held back by `7d1a498` / `64804cf` until Lenno's S2 round trip passes.
- **Review:** `/code-review high cfcc597..HEAD` fixed in `ab1299f`; `security-review` (lock, PAM,
  polkit, Deck secrets): no finding ≥ 8; hardening `109883b` (a pairing is trusted only once BlueZ
  reports it paired, with a spoofing test).
- **Simplify** (4 reviewers, ~50 findings, two fixers; reports `simplify-a.md`, `simplify-b.md`):
  A = Spotlight, Overview, Switcher, Hypr (P-09 close guard in `Hypr.captureSource`,
  `WindowCapture`, `FirstFrameLog`, `Hypr.focusedAddress`); B = Deck, Session, Lock, services
  (`IdModel`, `Shake`, `BackendSwitch`, `MinuteClock`, `SectionTitle`, one `cliphist list`, Idle
  writes a changed backlight step only, Audio `pw-dump <id>`). Skipped: NightLight 60 s probe (it
  enables the tile), B's item 7 (Field focus drop, `closeAll`, lock-aware predicate: needs new
  tests and live focus). The Ddc "detect once per monitor set" cache was **reverted** (`a21f60b`):
  an empty first result would outlive a display that was not ready, and the e2e tests swap the fake.
  Still open: Overview/Switcher call sites to `IdModel`/`isInt`, Deck's first-frame probe on
  `FirstFrameLog`, Idle on `StandardAnimation`.
- **Checks:** `tests/run`: 539 QML, pytest, qmllint 233 files 0 warnings. Full e2e: 220/223; two
  Ddc failures fixed by the revert (S5 pages 27/27), `test_lock_unlock_50_times` and the
  fileview warning in `test_zz_shell_log_is_clean` passed alone twice (load flake, not reproduced).
