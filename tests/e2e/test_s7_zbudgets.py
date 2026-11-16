"""S7 budgets (07 §12, P-09) from the shell's perf log, and the clean log: the overview's first
frame within 16.7 ms and its thumbnails within 120 ms (warm opens, a 1920 × 1080 headless output,
four windows), and no warning or error in the shell log after every S7 test (this file sorts
last). Two warnings are Quickshell's own: a capture that ends because its window resized
(probes.md P-09), and Qt's portal registration in the nested session."""
from __future__ import annotations

import re
import statistics

import s7win
from nested import Nested

OUT = "S7BUD"
KNOWN = [re.compile(r"qt\.qpa\.services.*Failed to register with host portal"),
         re.compile(r"Ending recording due to screencopy failure"),
         re.compile(r"Cannot capture frame, as no recording context is ready")]


def test_overview_first_frame_and_thumbnails(nested: Nested) -> None:
    with s7win.headless(nested, OUT):
        try:
            for i in range(4):
                s7win.spawn(nested, f"bud{i}", f"bud{i}")
            s7win.settle(1.0)
            frames, thumbs = [], []
            for run in range(4):
                mark = len(s7win.shell_log(nested))
                nested.shortcut("overview")
                nested.wait_for(lambda: "perf: thumbnails" in s7win.shell_log(nested)[mark:], 5)
                log = s7win.shell_log(nested)[mark:]
                if run > 0:                                  # the first open compiles the components
                    # from the item's creation (the Loader's cost included) to its first frame
                    frames.append(int(re.search(r"perf: first frame \d+ ms \(created → frame (\d+) ms\)", log).group(1)))
                    thumbs.append(int(re.search(r"perf: thumbnails (\d+) ms", log).group(1)))
                assert "live true" in log
                nested.key("Escape")
                nested.wait_for(lambda: s7win.overview(nested, OUT) is None, 5)
                s7win.settle(0.3)
            print(f"S7 budgets: created → first frame {frames} ms, thumbnails {thumbs} ms")
            assert statistics.median(frames) <= 16.7, frames
            assert statistics.median(thumbs) <= 120, thumbs
        finally:
            s7win.close_all(nested)


def test_shell_log_has_no_warnings(nested: Nested) -> None:
    bad = [line for line in s7win.shell_log(nested).splitlines()
           if re.search(r"\b(WARN|ERROR|CRIT|FATAL)\b|invariant", line) and not any(k.search(line) for k in KNOWN)]
    assert not bad, "\n".join(bad[:20])
    assert nested.hyprctl("configerrors").strip() in ("", "no errors")
