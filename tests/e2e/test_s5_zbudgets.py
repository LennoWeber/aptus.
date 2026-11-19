"""S5 budgets (07 §12 as it applies to the Deck) in a fresh nested session of their own: the
first frame of warm opens (from the open and from the item's creation: DrawerSlot loads the Deck
per open) and the shell's RSS at rest, while the Deck and each page are open, and after. Reported
in PHASES.md; the test fails beyond three frames to the first frame (it measured 20–35 ms, more under load). RSS is reported only: the whole
shell's 260 MB rest budget is S3's check (test_s3_budgets), already at its edge before S5."""
from __future__ import annotations

import re
import statistics
import time

import s5env
from nested import Nested
from s3bus import shell_pid
from s5env import close_deck, open_deck, s5  # noqa: F401


def rss_mb(pid: int) -> float:
    return next((int(l.split()[1]) / 1024 for l in open(f"/proc/{pid}/status") if l.startswith("VmRSS:")), 0.0)


def test_first_frame_and_memory(s5: Nested, record_property) -> None:
    pid = shell_pid(s5)
    log = s5.home / "aptus-shell.log"
    time.sleep(5)                                             # let the start settle
    rest = rss_mb(pid)
    opened, created, peak = [], [], rest
    for run in range(6):
        mark = len(log.read_text(errors="replace"))
        open_deck(s5)
        m = s5.wait_for(lambda: re.search(r"perf: first frame (\d+) ms \(created → frame (\d+) ms\)",
                                          log.read_text(errors="replace")[mark:]), 3)
        if run > 0:                                           # the first open compiles the components
            opened.append(int(m.group(1)))
            created.append(int(m.group(2)))
        peak = max(peak, rss_mb(pid))
        close_deck(s5)
    for view in ("network", "bluetooth", "sound", "display", "power"):
        open_deck(s5, {"page": view}, view=view)
        time.sleep(0.5)
        peak = max(peak, rss_mb(pid))
        close_deck(s5)
    time.sleep(2)
    after = rss_mb(pid)
    for k, v in (("open_to_frame_ms", statistics.median(opened)), ("created_to_frame_ms", statistics.median(created)),
                 ("rss_rest_mb", rest), ("rss_peak_open_mb", peak), ("rss_after_mb", after)):
        record_property(k, v)
    print(f"S5 budgets: open → first frame {opened} ms, created → first frame {created} ms; "
          f"rss rest {rest:.0f} MB, peak while open {peak:.0f} MB, after {after:.0f} MB")
    assert statistics.median(opened) <= 3 * 16.7, opened


def test_zz_shell_log_is_clean(s5: Nested) -> None:
    s5env.assert_clean_log(s5)
