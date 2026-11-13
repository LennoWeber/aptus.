"""S4: the emoji.json generator (lib/aptus/emoji_data.py) and the committed shell/assets/emoji.json."""
from __future__ import annotations

import json
from pathlib import Path

from aptus import emoji_data

REPO = Path(__file__).resolve().parents[2]

XML = """<?xml version="1.0" encoding="UTF-8" ?>
<ldml><identity><version number="$Revision$"/></identity><annotations>
<annotation cp="👍">+1 | good | hand | thumb</annotation>
<annotation cp="👍" type="tts">thumbs up</annotation>
<annotation cp="👍🏽" type="tts">thumbs up: medium skin tone</annotation>
<annotation cp="é">accent</annotation>
<annotation cp="é" type="tts">Café “Ünï” – ß</annotation>
</annotations></ldml>"""
DERIVED = """<ldml><identity><version number="$Revision$"/></identity><annotations>
<annotation cp="👍" type="tts">duplicate</annotation>
<annotation cp="🇩🇪" type="tts">flag: Germany</annotation>
</annotations></ldml>"""
DATA = """# comment
1F44D          ; Emoji_Presentation  # E0.6 thumbs
1F44D          ; Emoji_Modifier_Base # E0.6 thumbs
1F1E6..1F1FF   ; Extended_Pictographic # range
"""


def test_parse_annotations():
    got = emoji_data.parse_annotations(XML)
    assert list(got) == ["👍", "👍🏽", "é"]
    assert got["👍"] == ("thumbs up", ("+1", "good", "hand", "thumb"))
    assert got["👍🏽"] == ("thumbs up: medium skin tone", ())


def test_parse_emoji_data():
    emoji, bases = emoji_data.parse_emoji_data(DATA)
    assert "👍" in emoji and "\U0001F1E6" in emoji and "\U0001F1FF" in emoji
    assert bases == {"👍"}


def test_fold():
    assert emoji_data.fold("Café “Ünï” – ß ’") == "cafe \"uni\" - ss '"


def test_build_and_write(tmp_path: Path):
    a, d, e = tmp_path / "a.xml", tmp_path / "d.xml", tmp_path / "e.txt"
    a.write_text(XML)
    d.write_text(DERIVED)
    e.write_text(DATA)
    version, items = emoji_data.build(a, d, e)
    assert version == "system"
    cs = [i.c for i in items]
    assert cs[:3] == ["👍", "é", "🇩🇪"]            # tone sequence skipped, duplicate dropped
    assert cs[3:] == [k[0] for k in emoji_data.KAOMOJI]
    thumbs, cafe = items[0], items[1]
    assert thumbs.g == "emoji" and thumbs.t and thumbs.k == ("+1", "good", "hand", "thumb")
    assert cafe.g == "symbol" and not cafe.t
    assert items[-1].g == "kaomoji"
    out = tmp_path / "out" / "emoji.json"
    emoji_data.write(version, items, out)
    data = json.loads(out.read_text(encoding="utf-8"))
    assert data["v"] == 1 and len(data["items"]) == len(items)
    assert data["items"][1]["s"] == "cafe \"uni\" - ss accent"
    assert "t" not in data["items"][1] and data["items"][0]["t"] is True
    assert len(out.read_text(encoding="utf-8").splitlines()) == len(items) + 2


def test_committed_emoji_json():
    data = json.loads((REPO / "shell" / "assets" / "emoji.json").read_text(encoding="utf-8"))
    items = data["items"]
    assert data["v"] == 1 and len(items) > 2000
    assert len({i["c"] for i in items}) == len(items)
    assert all(i["n"] and i["s"] for i in items)
    thumbs = next(i for i in items if i["c"] == "👍")
    assert "thumbs up" in thumbs["n"] and thumbs["t"] is True
