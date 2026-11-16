.pragma library
// The session of surfaces/session.md as pure functions: the lock's phases (M-25 and the
// fallbacks of §1), the idle timers (§2), logind's lid and sleep lines (§3), the session sheet's
// keys and countdown (§4), the graceful end (§5) and the PAM lines under the pill. Session.qml
// feeds it what happened (Lock's reports, PamContext, timers, Hyprland, logind) and runs the
// effects; the lock surface, the sheet, the card and the polkit prompt draw what comes out.
//
// ── The lock ──────────────────────────────────────────────────────────────────────────────────
// The state (Session.qml keeps its fields as properties; Lock.qml draws from `phase`):
//   { phase: "unlocked"     no lock; the lock objects do not exist,
//            "capturing"    the request came: every output is captured (FreezeWindow, a
//                           ScreencopyView then grabToImage); nothing is locked yet, at most
//                           surfaces.lock.captureMaxWaitMs long,
//            "locking"      the session lock is requested (WlSessionLock.locked = true), its
//                           surfaces show the frozen desktop crossfading into the blurred
//                           wallpaper; waiting for the compositor's `secure`,
//            "locked"       secure; PAM (and the fingerprint) runs,
//            "unlocking"    PAM said yes: clock and pill fade out (0 → 160), the veil windows are
//                           created under the lock (still locked),
//            "veil"         the lock is released; the veil fades 1 → 0 (160 → 440) or, when it
//                           was not ready in time, is dropped without a fade,
//            "fallback"     the session lock was refused: hyprlock (aptus's hyprlock.conf, else
//                           plain) holds the session until it exits,
//     instant: bool         no capture and no intro (the restart after a crash while locked: the
//                           marker existed when the shell started; also every request while the
//                           lock is not yet drawn),
//     screens: [string]     the monitors to capture (capturing only; [] otherwise),
//     captured: [string]    the monitors whose frozen image is ready,
//     veilFade: bool        veil only: fade (true) or drop at once (the handover took too long) }
//
// An event (what happened; Session.qml translates without looking at the state):
//   { kind: "request"          lock now (Super+L, IPC, idle, lid, PrepareForSleep, the start
//                              check); instant?: bool, screens?: [string],
//           "captured"         a FreezeWindow has its image: monitor,
//           "captureTimeout"   captureMaxWaitMs passed while capturing,
//           "secure"           WlSessionLock.secure turned true,
//           "refused"          WlSessionLock.locked turned false while the phase wanted it locked
//                              (another locker, the compositor refused, the surfaces failed),
//           "authOk"           PAM's Success, or fprintd-verify matched,
//           "contentGone"      the unlock fade (0 → 160) ended on every lock surface,
//           "veilReady"        every veil window swapped its first frame,
//           "handoverTimeout"  surfaces.lock.veilHandoverMaxMs passed after contentGone without
//                              veilReady,
//           "veilDone"         the veil's fade ended (or it was dropped),
//           "fallbackExit"     hyprlock exited: code (0: it unlocked),
//     monitor?: string, instant?: bool, screens?: [string], code?: int }
// A request while already locking or locked changes nothing; "authOk" counts only while
// "locked" (a late PAM answer after the unlock is ignored); "refused" in "unlocking" or "veil"
// is the release we asked for, not a refusal.
//
// A step's result: { state, effects: [effect] }, an effect being
//   { kind: "stopRecording" }   a running recording stops and saves before the lock surface
//                               appears (session.md §1 Robustness),
//   { kind: "marker", on }      write / remove ~/.local/state/aptus/locked,
//   { kind: "armCapture" }      start the capture timer (captureMaxWaitMs),
//   { kind: "startAuth" }       start PAM (and the fingerprint when it applies),
//   { kind: "stopAuth" }        abort PAM, stop fprintd-verify,
//   { kind: "armHandover" }     start the handover timer (veilHandoverMaxMs),
//   { kind: "fallback" }        start hyprlock,
//   { kind: "freeImages" }      drop the frozen images (after the lock has settled or ended)
// Lock.qml follows `phase` itself (freeze windows while capturing; the session lock from locking
// through unlocking; veils in unlocking and veil), so drawing needs no effect.
//
// ── PAM ───────────────────────────────────────────────────────────────────────────────────────
// A PAM line under the pill: { text: string, error: bool } (text "" shows nothing). PAM's own
// password prompt is never shown (the pill has its placeholder); its info and error messages are
// relayed; faillock's "(N minutes left to unlock)" reads "Account locked for N min".
//
// ── Idle ──────────────────────────────────────────────────────────────────────────────────────
// The timers (seconds, 0 = off; Idle.qml's IdleMonitors take them):
//   { dim, lock, screenOff, lockedScreenOff }
// from the settings idle.dimAfter, idle.lockAfter, idle.screenOffAfter, idle.lockedScreenOffAfter
// (0 means never for the first three), or under APTUS_TEST from $HOME/.aptus-test/session.json
// `idle` (same keys, any positive number). While locked only lockedScreenOff runs; while Keep
// awake is on none does. A dim timer at or after the lock timer never dims.
//
// ── logind ────────────────────────────────────────────────────────────────────────────────────
// A line of `gdbus monitor --system --dest org.freedesktop.login1 --object-path
// /org/freedesktop/login1`, or the answer of `gdbus call … Properties.Get … LidClosed`, as an
// event: { kind: "lid", closed: bool } | { kind: "sleep", start: bool } | null (anything else).
//
// ── The session sheet ─────────────────────────────────────────────────────────────────────────
// A tile: { action: "lock" | "logout" | "reboot" | "poweroff" | "suspend", label, glyph,
//           key: "L" | "O" | "R" | "S" | "U", risk: bool, armedLabel: "Logging out in" |
//           "Restarting in" | "Shutting down in" | "", lineVerb: "log out" | "restart" |
//           "shut down" | "" }
// The tiles: Lock, Log out, Restart, Shut down, plus Suspend when power.allowSuspend.
// The sheet's state: { selected: int (tile index), armed: "" | action (a risk tile counting
//   down), }
// A key: { kind: "key", key: Qt key name ("Left", "Right", "Return", "Escape", a letter) } |
//        { kind: "click", index } | { kind: "elapsed" } (the countdown ran out)
// The result: { state, act: "" | action | "close" } ("close": Esc on a sheet with nothing armed;
// Esc while armed only cancels the countdown).
//
// ── The graceful end ─────────────────────────────────────────────────────────────────────────
// The state (Session.qml keeps it as `end`):
//   { phase: "idle"         nothing running,
//            "surfaces"     the shell's own surfaces are closing (the overview's live captures
//                           stop before any window closes, P-09),
//            "closing"      closewindow was sent to every window, topmost first; waiting until
//                           they unmap or session.closeTimeout passes,
//            "blocked"      windows remain: the stillOpen card shows (Show, Close anyway, Cancel),
//            "killing"      Close anyway: their processes were killed; waiting for the unmaps
//                           (the same timeout),
//            "releasing"    every window is gone: the guard is told to release the lease,
//            "acting"       exit / systemctl reboot / systemctl poweroff was run,
//     action: "logout" | "reboot" | "poweroff",
//     asked: [address]      the windows asked to close,
//     remaining: [{ address, class, title }]  what is still open (blocked, killing) }
// An event:
//   { kind: "start", action, windows: [Hypr window record] (the windows in focus order, most
//       recent first), surfacesOpen: bool }
//   { kind: "surfacesClosed" }   the shell's surfaces have finished closing,
//   { kind: "windows", windows: [Hypr window record] }   Hypr's list changed,
//   { kind: "timeout" }          session.closeTimeout passed,
//   { kind: "show" } | { kind: "closeAnyway" } | { kind: "cancel" }   the card's buttons,
//   { kind: "released", ok: bool }   the release step ended
// Effects:
//   { kind: "closeSurfaces" }    close every open shell surface,
//   { kind: "closeWindow", address } | { kind: "killWindow", address },
//   { kind: "armTimeout" } | { kind: "disarm" },
//   { kind: "progress", count }  the notch's "Closing N windows…" toast (keyed, updated),
//   { kind: "card", remaining }  the stillOpen card (keyed; replaces the progress toast),
//   { kind: "dismiss" }          the toast or card goes,
//   { kind: "focus", address }   Show: focus the first remaining window (Hypr.focusWindow),
//   { kind: "release" }          aptus-session stop (the guard releases; bound units stop),
//   { kind: "act", action }      Hyprland exit / systemctl reboot / systemctl poweroff
// The stillOpen card's payload: { card: "stillOpen", text: "Zen and 1 other window are still
//   open", remaining: [{ address, class, title }], action }
