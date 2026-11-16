"""S4 acceptance in a nested Hyprland (surfaces/spotlight.md, 05 §6, 07 §12): the shortcuts and
scopes, the Esc ladder and the other ways out, Spotlight above a fullscreen window, typing while
it opens, launching, the calculator, files, the action menu, the clipboard scope with paste-back's
copy, the destructive confirm, the 07 §12 timings, and the screenshots for the visual review.

Its own nested session: the test bin of s4env.py is in place before the shell starts, so nothing
reaches the real session (launches, xdg-open and gio are recorded; wl-copy, wl-paste, wtype and
cliphist act on the nested display and the test HOME's database).
"""
from __future__ import annotations

import os
import re
import shutil
import statistics
import subprocess
import time
from collections.abc import Iterator
from pathlib import Path

import pytest

import s4env
from nested import REPO, Nested, real_signature
from s3bus import Window, distance, grab, mean, pointer, setting, settle

# Qt's own lines, not aptus': the portal's app ID (as in S1/S3), and Qt's SVG renderer skipping a
# filter of a Papirus app icon (winefile, FileRoller) it finds too big.
KNOWN = [re.compile(r"qt\.qpa\.services.*Failed to register with host portal"),
         re.compile(r"qt\.svg\.draw.*requested buffer size is too big")]


@pytest.fixture(scope="module")
def s4(tmp_path_factory: pytest.TempPathFactory) -> Iterator[Nested]:
    if not os.environ.get("APTUS_REAL_HYPRLAND_SIGNATURE"):
        pytest.skip("not inside a Hyprland session")
    real_signature()
    root = tmp_path_factory.mktemp("s4")
    n = Nested(root=root, home=root / "home")
    try:
        s4env.build(n.home)
        n.start()
        n.start_shell(timeout=30)
        n.exec(f"{REPO}/bin/aptus-clip-store watch")       # what aptus-clipd runs (no guard in tests)
        settle(1.0)
        yield n
    finally:
        n.stop()
        (root / "harness.log").write_text("\n".join(n.log))


def env_of(n: Nested) -> dict[str, str]:
    assert n.wayland_display and n.wayland_display != os.environ.get("WAYLAND_DISPLAY")
    return dict(os.environ, WAYLAND_DISPLAY=n.wayland_display, HOME=str(n.home), APTUS_TEST="1")


def spot(n: Nested) -> dict:
    return n.state()["services"]["spotlight"]


def mon_state(n: Nested) -> dict:
    st = n.state()
    return st["monitors"][st["global"]["activeMonitor"]]


def typed(n: Nested, text: str) -> None:
    subprocess.run(["wtype", text], env=env_of(n), check=True, timeout=10)


def chord(n: Nested, mod: str, key: str) -> None:
    subprocess.run(["wtype", "-M", mod, "-k", key, "-m", mod], env=env_of(n), check=True, timeout=10)


def is_open(n: Nested) -> bool:
    return mon_state(n)["notch"] == "spotlight"


def open_spotlight(n: Nested, scope: str = "", query: str = "") -> None:
    assert n.msg("spotlight", "open", query, scope) == "ok"
    n.wait_for(lambda: spot(n)["open"], 3)


def close_spotlight(n: Nested) -> None:
    n.msg("surface", "close", "spotlight")
    n.wait_for(lambda: not is_open(n) and not spot(n)["open"], 3)


def ids(n: Nested) -> list[str]:
    return [r["id"] for r in spot(n)["rows"]]


def wait_query(n: Nested, query: str, scope: str | None = None) -> None:
    n.wait_for(lambda: spot(n)["query"] == query and (scope is None or spot(n)["scope"] == scope), 3)


@pytest.fixture(autouse=True)
def closed(s4: Nested) -> Iterator[None]:
    yield
    if is_open(s4) or spot(s4)["open"]:
        close_spotlight(s4)
    s4env.clear_calls(s4.home)


def test_shortcuts_open_switch_and_close(s4: Nested) -> None:
    """05 §6: Super+Space / Super+D / the MX key (route spotlight), Super+period (emoji),
    Super+Shift+V (clipboard), the Super tap; the same shortcut again closes, another switches."""
    s4.shortcut("spotlight")
    s4.wait_for(lambda: spot(s4)["open"] and spot(s4)["scope"] == "", 3)
    assert mon_state(s4)["keyboard"] is True
    s4.shortcut("spotlight-emoji")
    s4.wait_for(lambda: spot(s4)["scope"] == "emoji", 3)
    s4.shortcut("spotlight-clipboard")
    s4.wait_for(lambda: spot(s4)["scope"] == "clipboard", 3)
    s4.shortcut("spotlight-clipboard")
    s4.wait_for(lambda: not spot(s4)["open"], 3)
    s4.shortcut("super-tap")
    s4.wait_for(lambda: spot(s4)["open"] and spot(s4)["scope"] == "", 3)
    s4.shortcut("spotlight")
    s4.wait_for(lambda: not spot(s4)["open"], 3)
    binds = s4.hyprctl("binds", as_json=True)
    have = {(b["modmask"], b["key"].lower(), b["release"]) for b in binds}      # 64 = Super, 65 = Super+Shift
    for want in ((64, "space", False), (64, "d", False), (64, "period", False), (65, "v", False),
                 (0, "xf86dictate", False), (0, "xf86emojipicker", False), (64, "super_l", True)):
        assert want in have, want
    assert s4.hyprctl("configerrors").strip() in ("", "no errors")


@pytest.mark.parametrize("prefix,scope", [("/", "files"), (":", "emoji"), (">", "run"), ("+", "jot"), ("?", "keys"),
                                          ("v ", "clipboard")])
def test_scope_prefixes_and_backspace(s4: Nested, prefix: str, scope: str) -> None:
    open_spotlight(s4)
    typed(s4, prefix)
    wait_query(s4, "", scope)
    typed(s4, "ab")
    wait_query(s4, "ab", scope)
    for _ in range(2):
        s4.key("BackSpace")
    wait_query(s4, "", scope)
    s4.key("BackSpace")                                  # on an empty query: leaves the scope
    wait_query(s4, "", "")
    assert spot(s4)["open"]


def test_esc_ladder(s4: Nested) -> None:
    open_spotlight(s4)
    typed(s4, ":smile")
    wait_query(s4, "smile", "emoji")
    assert ids(s4) and ids(s4)[0].startswith("emoji:")
    s4.key("Escape")
    wait_query(s4, "", "emoji")
    s4.key("Escape")
    wait_query(s4, "", "")
    assert spot(s4)["open"]
    s4.key("Escape")
    s4.wait_for(lambda: not is_open(s4), 3)


def test_typing_while_it_opens_is_not_lost(s4: Nested) -> None:
    """Text typed 30 ms after the shortcut, without waiting for the layer's keyboard, arrives in
    full (a hand needs longer from Super+Space to the first letter). Keys within the first ~20 ms
    reach whatever had the keyboard before (measured in phase 7: "ter" of "terminal" was lost)."""
    for word in ("firefox", "terminal", "settings"):
        s4.shortcut("spotlight")
        time.sleep(0.03)
        typed(s4, word)
        wait_query(s4, word)
        close_spotlight(s4)


def test_navigation_enter_and_ctrl_number(s4: Nested) -> None:
    open_spotlight(s4)
    typed(s4, "test")
    s4.wait_for(lambda: "app:aptus-test-editor" in ids(s4) and "app:aptus-test-viewer" in ids(s4), 3)
    rows = ids(s4)
    assert spot(s4)["selected"] == 0
    s4.key("Down")
    s4.wait_for(lambda: spot(s4)["selected"] == 1, 2)
    s4.key("Up")
    s4.wait_for(lambda: spot(s4)["selected"] == 0, 2)
    chord(s4, "ctrl", "n")
    s4.wait_for(lambda: spot(s4)["selected"] == 1, 2)
    chord(s4, "ctrl", "p")
    s4.wait_for(lambda: spot(s4)["selected"] == 0, 2)
    s4.key("Tab")                                        # no preview here: Tab does nothing
    assert spot(s4)["selected"] == 0 and spot(s4)["open"]
    n = rows.index("app:aptus-test-viewer")
    assert n < 9
    chord(s4, "ctrl", str(n + 1))                        # Ctrl+<n> opens that row; activation closes
    s4.wait_for(lambda: not is_open(s4), 3)
    s4.wait_for(lambda: s4env.calls(s4.home, "systemd-run"), 3)
    call = s4env.calls(s4.home, "systemd-run")[-1]
    assert "--scope" in call and "--slice=app.slice" in call and call[-1] == "aptus-test-viewer"
    assert any(a.startswith("--unit=app-aptus-") for a in call)


def test_a_resting_pointer_does_not_steal_the_selection(s4: Nested) -> None:
    """Rows that appear under a pointer that does not move keep the first row selected; moving
    the pointer selects the row under it."""
    m = next(x for x in s4.hyprctl("monitors", as_json=True) if x["focused"])
    x, y = m["x"] + m["width"] // 2, m["y"] + 300
    pointer(s4, "move", x, y)
    try:
        open_spotlight(s4)
        typed(s4, "se")
        s4.wait_for(lambda: len(ids(s4)) >= 8, 3)
        settle(0.8)
        assert spot(s4)["selected"] == 0
        pointer(s4, "move", x + 6, y + 4)
        s4.wait_for(lambda: spot(s4)["selected"] > 0, 3)
    finally:
        close_spotlight(s4)
        pointer(s4, "move", m["x"] + 40, m["y"] + m["height"] - 40)


def test_enter_launches_and_frecency_learns(s4: Nested) -> None:
    """"te" matches Test Editor and Test Viewer equally, and a tie goes to the title (Editor
    first): only what frecency learned puts the Viewer first."""
    for _ in range(2):
        open_spotlight(s4)
        typed(s4, "test v")
        s4.wait_for(lambda: ids(s4)[:1] == ["app:aptus-test-viewer"], 3)
        s4.key("Return")
        s4.wait_for(lambda: not is_open(s4), 3)
    s4.wait_for(lambda: len([c for c in s4env.calls(s4.home, "systemd-run") if c[-1] == "aptus-test-viewer"]) >= 2, 3)
    open_spotlight(s4)                                   # the empty view: a tile and a recent row
    s4.wait_for(lambda: "app:aptus-test-viewer" in ids(s4), 3)
    typed(s4, "te")                                      # the learned prefix lifts it to the top
    s4.wait_for(lambda: ids(s4)[:1] == ["app:aptus-test-viewer"], 3)
    s4.wait_for(lambda: (s4.home / ".local/state/aptus/frecency.json").exists(), 5)


def test_shift_enter_opens_a_new_window(s4: Nested) -> None:
    open_spotlight(s4)
    typed(s4, "test editor")
    s4.wait_for(lambda: ids(s4)[:1] == ["app:aptus-test-editor"], 3)
    chord(s4, "shift", "Return")
    s4.wait_for(lambda: not is_open(s4), 3)
    s4.wait_for(lambda: s4env.calls(s4.home, "systemd-run"), 3)


def test_click_outside_closes_and_focus_reaches_the_window(s4: Nested) -> None:
    w = Window(s4, "aptus.e2e.s4click")
    try:
        open_spotlight(s4)
        m = next(x for x in s4.hyprctl("monitors", as_json=True) if x["focused"])
        pointer(s4, "click", m["x"] + m["width"] // 2, m["y"] + m["height"] - 80)
        s4.wait_for(lambda: not is_open(s4), 3)
        s4.wait_for(lambda: (s4.hyprctl("activewindow", as_json=True) or {}).get("class") == w.cls, 3)
    finally:
        w.close()


def test_above_a_fullscreen_window(s4: Nested) -> None:
    w = Window(s4, "aptus.e2e.s4full")
    try:
        w.fullscreen()
        s4.wait_for(lambda: mon_state(s4)["fullscreen"], 3)
        m = next(x for x in s4.hyprctl("monitors", as_json=True) if x["focused"])
        box = (m["x"] + m["width"] // 2 - 150, m["y"] + 50, 300, 30)
        before = mean(grab(s4, *box))
        open_spotlight(s4)
        typed(s4, "test")
        s4.wait_for(lambda: len(ids(s4)) > 1, 3)
        settle(0.8)
        assert is_open(s4) and (w.client() or {}).get("fullscreen")
        assert distance(before, mean(grab(s4, *box))) > 8      # the field is drawn above the window
        s4.key("Escape")
        s4.key("Escape")
        s4.wait_for(lambda: not is_open(s4), 3)
        s4.wait_for(lambda: (s4.hyprctl("activewindow", as_json=True) or {}).get("class") == w.cls, 3)
    finally:
        if (w.client() or {}).get("fullscreen"):
            w.leave()
        w.close()


def test_calculator_row_and_enter_copies(s4: Nested) -> None:
    open_spotlight(s4)
    typed(s4, "2+2*3")
    s4.wait_for(lambda: ids(s4)[:1] and ids(s4)[0].startswith("calc:"), 5)
    assert spot(s4)["rows"][0]["title"] == "= 8"
    s4.key("Return")
    s4.wait_for(lambda: not is_open(s4), 3)
    s4.wait_for(lambda: s4env.calls(s4.home, "wl-copy"), 3)
    out = subprocess.run(["wl-paste", "--no-newline"], env=env_of(s4), capture_output=True, text=True, timeout=5).stdout
    assert out == "8"


def test_enter_right_after_arithmetic_waits_for_the_answer(s4: Nested) -> None:
    """§10: Enter before the calculator's row exists runs it once it is there."""
    open_spotlight(s4)
    subprocess.run(["wtype", "17*3", "-k", "Return"], env=env_of(s4), check=True, timeout=10)
    s4.wait_for(lambda: not is_open(s4), 3)
    s4.wait_for(lambda: s4env.calls(s4.home, "wl-copy"), 3)
    out = subprocess.run(["wl-paste", "--no-newline"], env=env_of(s4), capture_output=True, text=True, timeout=5).stdout
    assert out == "51"


def test_files_scope_preview_and_open(s4: Nested) -> None:
    path = str(s4.home / "Documents" / "spotlight-notes.md")
    open_spotlight(s4)
    typed(s4, "/spotlight-notes")
    s4.wait_for(lambda: f"file:{path}" in ids(s4), 5)
    s4.wait_for(lambda: spot(s4)["preview"] is True, 3)
    s4.wait_for(lambda: spot(s4)["selectedId"] == f"file:{path}", 3)
    s4.key("Return")
    s4.wait_for(lambda: not is_open(s4), 3)
    s4.wait_for(lambda: s4env.calls(s4.home, "xdg-open"), 3)
    assert s4env.calls(s4.home, "xdg-open")[-1][-1] == path


def test_file_search_finds_a_file_that_is_not_recent(s4: Nested) -> None:
    """fd over the roots inside the test HOME (plocate's system db does not know it)."""
    path = str(s4.home / "Documents" / "budget-2026.txt")
    open_spotlight(s4)
    typed(s4, "/budget-20")
    s4.wait_for(lambda: f"file:{path}" in ids(s4), 8)


def test_a_file_hit_replaces_the_no_results_rows(s4: Nested) -> None:
    """Everything scope, nothing in memory: the file search's hit takes the place of "No results"
    and is selected (review of phase 7, #2)."""
    path = str(s4.home / "Documents" / "budget-2026.txt")
    open_spotlight(s4)
    typed(s4, "budget-2026")
    s4.wait_for(lambda: f"file:{path}" in ids(s4), 8)
    settle(0.3)
    assert not any(i.startswith("none:") for i in ids(s4))
    assert spot(s4)["selectedId"] == f"file:{path}"
    close_spotlight(s4)


def test_a_refresh_keeps_the_file_hits(s4: Nested) -> None:
    """A change from outside (a setting here; a pin or a trashed row works the same way) refreshes
    the rows without losing the file search's hits (review of phase 7, #3)."""
    path = str(s4.home / "Documents" / "budget-2026.txt")
    open_spotlight(s4, "files", "budget-20")
    s4.wait_for(lambda: f"file:{path}" in ids(s4), 8)
    try:
        setting(s4, "spotlight.providers.apps.boost", 1)
        settle(0.5)
        assert f"file:{path}" in ids(s4)
    finally:
        setting(s4, "spotlight.providers.apps.boost", None)
        close_spotlight(s4)


def test_no_results_rows(s4: Nested) -> None:
    open_spotlight(s4)
    typed(s4, "qqzzxxyy")
    s4.wait_for(lambda: ids(s4)[:1] == ["none:qqzzxxyy"], 3)
    assert ids(s4)[-1].startswith("web:")
    s4.wait_for(lambda: spot(s4)["selectedId"] != "none:qqzzxxyy", 2)   # not selectable


def test_action_menu_with_ctrl_k(s4: Nested) -> None:
    open_spotlight(s4)
    typed(s4, "test editor")
    s4.wait_for(lambda: ids(s4)[:1] == ["app:aptus-test-editor"], 3)
    chord(s4, "ctrl", "k")
    s4.wait_for(lambda: (mon_state(s4)["menu"] or {}).get("owner") == "spotlight", 3)
    s4.key("Escape")                                     # the ladder: the menu first
    s4.wait_for(lambda: not mon_state(s4)["menu"], 3)
    assert spot(s4)["open"] and spot(s4)["query"] == "test editor"


def test_destructive_action_needs_two_enters(s4: Nested) -> None:
    open_spotlight(s4)
    typed(s4, "empty trash")
    s4.wait_for(lambda: ids(s4)[:1] == ["action:empty-trash"], 3)
    s4.key("Return")
    s4.wait_for(lambda: spot(s4)["confirmId"] == "action:empty-trash", 2)
    assert spot(s4)["open"] and not s4env.calls(s4.home, "gio")
    s4.key("Escape")                                     # cancels the confirm, keeps the query
    s4.wait_for(lambda: spot(s4)["confirmId"] == "", 2)
    assert spot(s4)["query"] == "empty trash"
    s4.key("Return")
    s4.wait_for(lambda: spot(s4)["confirmId"] == "action:empty-trash", 2)
    s4.key("Return")
    s4.wait_for(lambda: s4env.calls(s4.home, "gio") == [["gio", "trash", "--empty"]], 3)


def test_shift_enter_does_not_skip_the_confirm(s4: Nested) -> None:
    """A destructive row without a Shift action: Shift+Enter is Enter and asks first (review of
    phase 7, #1)."""
    open_spotlight(s4)
    typed(s4, "empty trash")
    s4.wait_for(lambda: ids(s4)[:1] == ["action:empty-trash"], 3)
    before = len(s4env.calls(s4.home, "gio"))
    chord(s4, "shift", "Return")
    s4.wait_for(lambda: spot(s4)["confirmId"] == "action:empty-trash", 2)
    settle(0.3)
    assert spot(s4)["open"] and len(s4env.calls(s4.home, "gio")) == before
    close_spotlight(s4)


def test_setting_toggle_stays_open(s4: Nested) -> None:
    open_spotlight(s4)
    typed(s4, "show window title")
    s4.wait_for(lambda: ids(s4)[:1] and ids(s4)[0].startswith("setting:"), 3)
    key = ids(s4)[0].split(":", 1)[1]
    try:
        chord(s4, "shift", "Return")                     # the alternative: toggle in place
        s4.wait_for(lambda: key in (s4.paths.settings.read_text() if s4.paths.settings.exists() else ""), 3)
        assert spot(s4)["open"]
    finally:
        setting(s4, key, None)


def test_clipboard_scope_text_and_image(s4: Nested) -> None:
    """The watcher stores what is copied on the nested display into the test HOME's database;
    the scope lists it newest first; Enter copies it back (paste-back needs a window: P-16)."""
    db = s4.home / ".local/state/aptus/clipboard.db"
    subprocess.run(["wl-copy", "hello from the s4 test"], env=env_of(s4), check=True, timeout=10)
    s4.wait_for(lambda: db.exists(), 5)
    assert (db.stat().st_mode & 0o777) == 0o600
    settle(0.3)
    subprocess.run(["wl-copy", "--type", "image/png"], input=s4env.png_bytes(), env=env_of(s4), check=True, timeout=10)
    settle(0.6)                                          # (the service reads the history on open)
    s4.shortcut("spotlight-clipboard")
    s4.wait_for(lambda: spot(s4)["scope"] == "clipboard" and len(ids(s4)) >= 2, 3)
    rows = spot(s4)["rows"]
    assert rows[1]["title"] == "hello from the s4 test"
    assert spot(s4)["preview"] is True                   # the image's preview
    typed(s4, "hello")
    s4.wait_for(lambda: len(ids(s4)) == 1, 3)
    s4env.clear_calls(s4.home)
    s4.key("Return")
    s4.wait_for(lambda: not is_open(s4), 3)
    s4.wait_for(lambda: s4env.calls(s4.home, "wl-copy"), 3)
    out = subprocess.run(["wl-paste", "--no-newline"], env=env_of(s4), capture_output=True, text=True, timeout=5).stdout
    assert out == "hello from the s4 test"


def test_clipboard_pin_and_delete(s4: Nested) -> None:
    subprocess.run(["wl-copy", "pin me s4"], env=env_of(s4), check=True, timeout=10)
    settle(0.4)
    subprocess.run(["wl-copy", "newer than the pin"], env=env_of(s4), check=True, timeout=10)
    settle(0.5)
    open_spotlight(s4, "clipboard", "pin me")
    s4.wait_for(lambda: len(ids(s4)) == 1, 3)
    pinned_id = ids(s4)[0]
    chord(s4, "ctrl", "s")
    s4.wait_for(lambda: s4.state()["services"]["clipboard"]["pins"] == 1, 3)
    for _ in range(6):
        s4.key("BackSpace")
    s4.wait_for(lambda: spot(s4)["query"] == "" and ids(s4)[:1] == [pinned_id], 3)      # pinned first
    before = s4.state()["services"]["clipboard"]["entries"]
    chord(s4, "ctrl", "Delete")
    s4.wait_for(lambda: s4.state()["services"]["clipboard"]["entries"] == before - 1, 3)
    assert spot(s4)["open"] and pinned_id not in ids(s4)


@pytest.mark.parametrize("cls,command", [
    ("kitty", "kitty --class kitty"),
    ("foot", "foot --app-id foot"),
    ("com.mitchellh.ghostty", "ghostty -e"),
])
def test_paste_back_into_the_previous_window(s4: Nested, cls: str, command: str) -> None:
    """P-16: Shift+Enter on a clipboard row copies it, Spotlight closes, and once the previous
    window has focus again wtype sends its paste chord. 20 rounds per terminal; the terminal runs
    `cat` in raw mode into a file, so every paste is seen."""
    exe = command.split()[0]
    if not shutil.which(exe):
        pytest.skip(f"{exe} is not installed")
    out = s4.home / f"pasted-{exe}.txt"
    script = s4.home / f"paste-{exe}.sh"
    script.write_text(f"#!/bin/sh\nstty raw -echo\nexec cat > '{out}'\n")
    script.chmod(0o755)
    s4.exec(f"{command} {script}")
    s4.wait_for(lambda: any(c["class"] == cls for c in s4.hyprctl("clients", as_json=True) or []), 20)
    s4.hyprctl("dispatch", f'hl.dsp.focus({{ window = "class:^{cls}$" }})')
    s4.wait_for(lambda: (s4.hyprctl("activewindow", as_json=True) or {}).get("class") == cls, 5)
    settle(1.0)
    rounds, waits = 20, []
    try:
        for i in range(rounds):
            text = f"p16-{exe}-{i:02d};"
            subprocess.run(["wl-copy", text], env=env_of(s4), check=True, timeout=10)
            settle(0.25)
            open_spotlight(s4, "clipboard", text[:-1])
            s4.wait_for(lambda: len(ids(s4)) == 1, 3)
            t = time.monotonic()
            chord(s4, "shift", "Return")
            s4.wait_for(lambda: not is_open(s4), 3)
            want = "".join(f"p16-{exe}-{k:02d};" for k in range(i + 1))
            s4.wait_for(lambda: out.exists() and out.read_text(errors="replace") == want, 4)
            waits.append(round((time.monotonic() - t) * 1000))
        print(f"P-16 {exe}: {rounds}/{rounds} pastes; Shift+Enter → text in the terminal: median "
              f"{statistics.median(waits)} ms, worst {max(waits)} ms")
    finally:
        s4.hyprctl("dispatch", f'hl.dsp.window.kill({{ window = "class:^{cls}$" }})')      # (close would ask: cat runs)
        s4.wait_for(lambda: not any(c["class"] == cls for c in s4.hyprctl("clients", as_json=True) or []), 10)


def test_emoji_is_typed_into_the_previous_window(s4: Nested) -> None:
    """§5 Emoji: Enter types the emoji into the window that had focus, after Spotlight let go of
    the keyboard (review of phase 7, #7). 5 rounds into foot running `cat`."""
    if not shutil.which("foot"):
        pytest.skip("foot is not installed")
    out = s4.home / "typed-emoji.txt"
    script = s4.home / "type-emoji.sh"
    script.write_text(f"#!/bin/sh\nstty raw -echo\nexec cat > '{out}'\n")
    script.chmod(0o755)
    s4.exec(f"foot --app-id aptus-e2e-emoji {script}")
    s4.wait_for(lambda: any(c["class"] == "aptus-e2e-emoji" for c in s4.hyprctl("clients", as_json=True) or []), 20)
    s4.hyprctl("dispatch", 'hl.dsp.focus({ window = "class:^aptus-e2e-emoji$" })')
    s4.wait_for(lambda: (s4.hyprctl("activewindow", as_json=True) or {}).get("class") == "aptus-e2e-emoji", 5)
    settle(1.0)
    try:
        for i in range(1, 6):
            open_spotlight(s4, "emoji", "thumbs up")
            s4.wait_for(lambda: ids(s4)[:1] and spot(s4)["selected"] == 0, 3)
            s4.key("Return")
            s4.wait_for(lambda: not is_open(s4), 3)
            s4.wait_for(lambda: out.exists() and out.read_text(errors="replace").count("👍") == i, 4)
    finally:
        s4.hyprctl("dispatch", 'hl.dsp.window.kill({ window = "class:^aptus-e2e-emoji$" })')
        s4.wait_for(lambda: not any(c["class"] == "aptus-e2e-emoji" for c in s4.hyprctl("clients", as_json=True) or []), 10)


def test_paste_back_without_its_window_only_copies(s4: Nested) -> None:
    """§10: the previous window is gone (none here): copy only and the "Copied" event."""
    subprocess.run(["wl-copy", "nowhere to paste"], env=env_of(s4), check=True, timeout=10)
    settle(0.4)
    open_spotlight(s4, "clipboard", "nowhere")
    s4.wait_for(lambda: len(ids(s4)) == 1, 3)
    s4env.clear_calls(s4.home)
    chord(s4, "shift", "Return")
    s4.wait_for(lambda: not is_open(s4), 3)
    s4.wait_for(lambda: s4env.calls(s4.home, "wl-copy"), 3)
    s4.wait_for(lambda: any(e["kind"] == "event" for e in mon_state(s4)["passive"]), 3)
    assert not s4env.calls(s4.home, "wtype")


def test_run_scope_runs_in_the_terminal(s4: Nested) -> None:
    open_spotlight(s4)
    typed(s4, ">echo hi")
    s4.wait_for(lambda: ids(s4)[:1] == ["cmd:echo hi"], 3)
    s4.key("Return")
    s4.wait_for(lambda: not is_open(s4), 3)
    s4.wait_for(lambda: s4env.calls(s4.home, "ghostty"), 3)
    assert "echo hi" in " ".join(s4env.calls(s4.home, "ghostty")[-1])


def test_web_row_opens_the_search(s4: Nested) -> None:
    open_spotlight(s4)
    typed(s4, "gh aptus shell")
    s4.wait_for(lambda: ids(s4) and ids(s4)[-1].startswith("web:"), 3)
    while spot(s4)["selectedId"] != ids(s4)[-1]:
        s4.key("Down")
    s4.key("Return")
    s4.wait_for(lambda: s4env.calls(s4.home, "xdg-open"), 3)
    assert s4env.calls(s4.home, "xdg-open")[-1][-1] == "https://github.com/search?q=aptus%20shell"


def test_timings(s4: Nested, record_property) -> None:
    """07 §12: shortcut → first frame ≤ 16.7 ms; keystroke → rows of the in-memory providers
    ≤ 8 ms. Medians are asserted; the worst values are reported (a GC step or the first run of a
    function after start can land in one keystroke)."""
    opens, rows, frames = [], [], []
    for word in ("fire", "term", "sett", "dark", "wifi", "test", "volu", "lock"):
        s4.shortcut("spotlight")
        s4.wait_for(lambda: spot(s4)["open"] and spot(s4)["openToFrameMs"] >= 0, 3)
        opens.append(spot(s4)["openToFrameMs"])
        for i, ch in enumerate(word):
            typed(s4, ch)
            wait_query(s4, word[:i + 1])
            settle(0.12)
            st = spot(s4)
            rows.append(st["keyToRowsMs"])
            frames.append(st["keyToFrameMs"])
        s4.shortcut("spotlight")
        s4.wait_for(lambda: not spot(s4)["open"], 3)
        settle(0.3)
    summary = {"open_to_frame_ms": (statistics.median(opens), max(opens)),
               "key_to_rows_ms": (statistics.median(rows), sorted(rows)[int(len(rows) * 0.9)], max(rows)),
               "key_to_frame_ms": (statistics.median(frames), max(frames))}
    for k, v in summary.items():
        record_property(k, v)
    print(f"S4 timings: open→frame median {summary['open_to_frame_ms'][0]} ms, worst {summary['open_to_frame_ms'][1]} ms "
          f"({len(opens)} opens); key→rows median {summary['key_to_rows_ms'][0]} ms, p90 {summary['key_to_rows_ms'][1]} ms, "
          f"worst {summary['key_to_rows_ms'][2]} ms ({len(rows)} keys); key→frame median {summary['key_to_frame_ms'][0]} ms, "
          f"worst {summary['key_to_frame_ms'][1]} ms")
    (s4.root / "timings.txt").write_text(repr(summary) + f"\nopens={opens}\nrows={rows}\nframes={frames}\n")
    out = os.environ.get("APTUS_SHOTS")
    if out:
        (Path(out) / "s4-timings.txt").write_text(repr(summary) + f"\nopens={opens}\nrows={rows}\nframes={frames}\n")
    assert statistics.median(opens) <= 16.7
    assert statistics.median(rows) <= 8


def test_screenshots(s4: Nested) -> None:
    """Empty view, results with preview, action menu, clipboard scope with an image: dark and
    light, on a 1920×1080 headless output (spotlight.md §2)."""
    name = "S4SHOT"
    out = Path(os.environ.get("APTUS_SHOTS") or s4.root / "shots")
    out.mkdir(parents=True, exist_ok=True)
    env = dict(os.environ, WAYLAND_DISPLAY=s4.wayland_display)
    subprocess.run(["wl-copy", "git log --oneline v2"], env=env_of(s4), check=True, timeout=10)
    settle(0.4)
    subprocess.run(["wl-copy", "--type", "image/png"], input=s4env.png_bytes(), env=env_of(s4), check=True, timeout=10)
    settle(0.6)
    setting(s4, "spotlight.pinned", ["aptus-test-editor", "aptus-test-viewer", "org.mozilla.firefox", "kitty", "foot",
                                     "org.gnome.Nautilus", "com.mitchellh.ghostty", "org.gnome.Settings"])
    s4.hyprctl("output", "create", "headless", name)
    s4.hyprctl("dispatch", 'hl.monitor({ output = "' + name + '", mode = "1920x1080@60", position = "4000x0", scale = 1 })')
    made = []
    try:
        s4.wait_for(lambda: name in s4.state()["monitors"], 10)
        s4.hyprctl("dispatch", f'hl.dsp.focus({{ monitor = "{name}" }})')
        s4.wait_for(lambda: s4.state()["global"]["activeMonitor"] == name, 5)

        def shot(tag: str) -> None:
            settle(1.2)
            subprocess.run(["grim", "-o", name, str(out / f"{tag}.png")], env=env, check=True, timeout=10)
            made.append(tag)

        for mode in ("dark", "light"):
            assert s4.msg("theme", "mode", mode) == "ok"
            settle(0.8)
            open_spotlight(s4)
            shot(f"s4-empty-{mode}")
            typed(s4, "spotlight")
            s4.wait_for(lambda: spot(s4)["preview"] is True and spot(s4)["selectedId"].startswith("file:"), 5)
            shot(f"s4-results-preview-{mode}")
            chord(s4, "ctrl", "k")
            s4.wait_for(lambda: (s4.state()["monitors"][name]["menu"] or {}).get("owner") == "spotlight", 3)
            shot(f"s4-action-menu-{mode}")
            s4.key("Escape")
            close_spotlight(s4)
            open_spotlight(s4, "clipboard")
            s4.wait_for(lambda: len(ids(s4)) >= 2 and spot(s4)["preview"] is True, 6)
            shot(f"s4-clipboard-image-{mode}")
            close_spotlight(s4)
        for tag in made:
            head = (out / f"{tag}.png").read_bytes()[16:24]
            assert int.from_bytes(head[:4], "big") == 1920 and int.from_bytes(head[4:], "big") == 1080
        assert len(made) == 8
    finally:
        s4.msg("theme", "mode", "dark")
        setting(s4, "spotlight.pinned", None)
        s4.hyprctl("output", "remove", name)


def test_zz_shell_log_is_clean(s4: Nested) -> None:
    """After every test above: no warning, error or invariant in the shell's log."""
    log = (s4.home / "aptus-shell.log").read_text(errors="replace")
    bad = [line for line in log.splitlines()
           if re.search(r"\b(WARN|ERROR|CRIT|FATAL)\b|invariant", line) and not any(k.search(line) for k in KNOWN)]
    assert not bad, "\n".join(bad[:20])
    assert s4.hyprctl("configerrors").strip() in ("", "no errors")
