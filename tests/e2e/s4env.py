"""The S4 e2e environment (surfaces/spotlight.md; .claude briefs: nothing reaches the real session,
the real clipboard or the real user manager).

Under APTUS_TEST the shell takes every external program from $HOME/.aptus-test/bin (Apps._tool).
This module fills that directory before the nested session starts:
  - recording fakes (each appends its argv to $HOME/.aptus-test/calls.jsonl): systemd-run (refuses
    the guard and clipd units, so aptus-session stays scope-only as without fakes, and launches
    nothing), xdg-open, xdg-settings, gdbus (no file manager answers), ghostty, xdg-mime and gio
    (canned answers for Open with; `gio trash` only records);
  - recording wrappers around safe real tools (they record, then exec the real one): wl-copy,
    wtype. The shell runs inside the nested session, so they act on the nested display only;
  - links to safe real tools: cliphist (always with the test HOME's db, Clipboard._cliphist),
    wl-paste, fd (roots inside the test HOME), plocate (reads the system db).
and the test HOME's fixture files: a few documents, an image, a folder, recently-used.xbel.
"""
from __future__ import annotations

import json
import shutil
import time
import struct
import zlib
from pathlib import Path

FAKE = """#!/usr/bin/python3 -I
import json, os, sys
base = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
name = os.path.basename(sys.argv[0])
args = sys.argv[1:]
with open(os.path.join(base, "calls.jsonl"), "a") as f:
    f.write(json.dumps([name] + args) + "\\n")
code = 0
{body}
sys.exit(code)
"""

WRAP = """#!/usr/bin/python3 -I
import json, os, sys
base = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
with open(os.path.join(base, "calls.jsonl"), "a") as f:
    f.write(json.dumps([os.path.basename(sys.argv[0])] + sys.argv[1:]) + "\\n")
os.execv({real!r}, [{real!r}] + sys.argv[1:])
"""

BODIES = {
    "systemd-run": 'code = 1 if any(a in ("--unit=aptus-guard", "--unit=aptus-clipd") for a in args) else 0',
    "xdg-open": "",
    "xdg-settings": 'if args[:2] == ["get", "default-web-browser"]: print("firefox.desktop")',
    "gdbus": "code = 1",
    "ghostty": "",
    "xdg-mime": ('import mimetypes\n'
                 'if args[:2] == ["query", "filetype"]:\n'
                 '    print(mimetypes.guess_type(args[2])[0] or "application/octet-stream")'),
    "gio": ('if args[:1] == ["mime"]:\n'
            '    print("Default application for “%s”: aptus-test-editor.desktop\\n'
            'Registered applications:\\n\\taptus-test-editor.desktop\\n\\taptus-test-viewer.desktop" % args[1])'),
}
WRAPPED = ("wl-copy", "wtype")
LINKED = ("cliphist", "wl-paste", "fd", "plocate")

# Two desktop entries of the test HOME (Open with ▸, a pinned tile, launching).
DESKTOP = {
    "aptus-test-editor": ("Test Editor", "accessories-text-editor", "aptus-test-editor %F", "text/plain;text/markdown;"),
    "aptus-test-viewer": ("Test Viewer", "image-viewer", "aptus-test-viewer %U", "image/png;"),
}


def build(home: Path) -> Path:
    """The test bin and fixture files of `home` (call before Nested.start)."""
    bindir = home / ".aptus-test" / "bin"
    bindir.mkdir(parents=True, exist_ok=True)
    for name, body in BODIES.items():
        _script(bindir / name, FAKE.format(body=body))
    for name in WRAPPED:
        real = shutil.which(name)
        if real:
            _script(bindir / name, WRAP.format(real=real))
    for name in LINKED:
        real = shutil.which(name)
        link = bindir / name
        if real and not link.exists():
            link.symlink_to(real)
    apps = home / ".local" / "share" / "applications"
    apps.mkdir(parents=True, exist_ok=True)
    for id_, (name, icon, exec_, mime) in DESKTOP.items():
        (apps / f"{id_}.desktop").write_text(
            f"[Desktop Entry]\nType=Application\nName={name}\nIcon={icon}\nExec={exec_}\nMimeType={mime}\n")
    docs = home / "Documents"
    docs.mkdir(parents=True, exist_ok=True)
    notes = docs / "spotlight-notes.md"
    notes.write_text("# Spotlight notes\n\n" + "".join(f"- line {i}: the quick brown fox\n" for i in range(1, 60)))
    (docs / "budget-2026.txt").write_text("rent 900\nfood 400\n")
    project = home / "Projects" / "aptus-demo"
    project.mkdir(parents=True, exist_ok=True)
    for n in ("README.md", "main.py", "notes.txt"):
        (project / n).write_text(f"{n}\n")
    pics = home / "Pictures"
    pics.mkdir(parents=True, exist_ok=True)
    photo = pics / "sunset-photo.png"
    _png(photo, 640, 400)
    xbel = home / ".local" / "share" / "recently-used.xbel"
    mimes = {notes: "text/markdown", photo: "image/png", project: "inode/directory"}
    stamp = time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())
    entries = "".join(
        f'  <bookmark href="file://{p}" added="{stamp}" modified="{stamp}" visited="{stamp}">\n'
        f'    <info><metadata owner="http://freedesktop.org">\n'
        f'      <mime:mime-type type="{mimes[p]}"/>\n'
        f'    </metadata></info>\n  </bookmark>\n'
        for p in (notes, photo, project))
    xbel.write_text(f'<?xml version="1.0" encoding="UTF-8"?>\n<xbel version="1.0">\n{entries}</xbel>\n')
    return bindir


def calls(home: Path, name: str | None = None) -> list[list[str]]:
    """The recorded calls (argv with the program's name first), oldest first."""
    f = home / ".aptus-test" / "calls.jsonl"
    if not f.exists():
        return []
    rows = [json.loads(line) for line in f.read_text().splitlines() if line.strip()]
    return [r for r in rows if name is None or r[0] == name]


def clear_calls(home: Path) -> None:
    (home / ".aptus-test" / "calls.jsonl").unlink(missing_ok=True)


def _script(path: Path, text: str) -> None:
    path.write_text(text)
    path.chmod(0o755)


def _png(path: Path, width: int, height: int) -> None:
    path.write_bytes(png_bytes(width, height, warm=True))


def png_bytes(width: int = 320, height: int = 200, warm: bool = False) -> bytes:
    """A gradient PNG (stdlib only): warm for the fixture photo, cool for a clipboard image."""
    rows = []
    for y in range(height):
        row = bytearray([0])
        for x in range(width):
            row += (bytes((230 - y * 120 // height, 120 + x * 60 // width, 60 + y * 140 // height)) if warm
                    else bytes((40 + x * 180 // width, 90, 200 - y * 120 // height)))
        rows.append(bytes(row))

    def chunk(kind: bytes, data: bytes) -> bytes:
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(b"".join(rows), 6)) + chunk(b"IEND", b""))
