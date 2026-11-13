"""Build shell/assets/emoji.json (the Spotlight emoji scope, surfaces/spotlight.md §5 Emoji) from the
system's CLDR and Unicode data (a development tool; the generated file is committed):

- /usr/share/unicode/cldr/common/annotations/en.xml and annotationsDerived/en.xml: the English
  short names (type="tts") and keywords of every emoji and many symbols;
- /usr/share/unicode/ucd/emoji/emoji-data.txt: Emoji_Modifier_Base (takes a skin tone) and which
  characters are emoji (the rest of the annotated characters are symbols);
- a short built-in kaomoji list.

Output: {"v": 1, "cldr": "<version>", "items": [{"c", "n", "k", "g", "t"?}, …]} in CLDR order
(shell/surfaces/spotlight/EmojiData.qml).
"""
from __future__ import annotations

from dataclasses import dataclass, field
from pathlib import Path


@dataclass(frozen=True)
class Item:
    """One entry of emoji.json."""
    c: str                         # the character sequence
    n: str                         # the CLDR short name
    k: tuple[str, ...] = field(default=())    # keywords (without the name itself)
    g: str = "emoji"               # "emoji" | "symbol" | "kaomoji"
    t: bool = False                # takes a skin-tone modifier


CLDR_ANNOTATIONS = Path("/usr/share/unicode/cldr/common/annotations/en.xml")
CLDR_DERIVED = Path("/usr/share/unicode/cldr/common/annotationsDerived/en.xml")
EMOJI_DATA = Path("/usr/share/unicode/ucd/emoji/emoji-data.txt")

# Kaomoji with their names (searchable like emoji).
KAOMOJI: tuple[tuple[str, str, tuple[str, ...]], ...] = ()


def parse_annotations(xml_text: str) -> dict[str, tuple[str, tuple[str, ...]]]:
    """CLDR annotations: character sequence → (short name, keywords)."""
    raise NotImplementedError


def parse_emoji_data(text: str) -> tuple[set[str], set[str]]:
    """emoji-data.txt: (characters with Emoji_Presentation or Extended_Pictographic emoji,
    Emoji_Modifier_Base characters)."""
    raise NotImplementedError


def build(annotations: Path, derived: Path, emoji_data: Path) -> tuple[str, list[Item]]:
    """(CLDR version, the items in CLDR order: annotations, then derived sequences, then
    kaomoji); skin-tone variants (sequences with a modifier) are left out, their bases get t."""
    raise NotImplementedError


def write(version: str, items: list[Item], path: Path) -> None:
    """emoji.json, compact (one item per line), atomically."""
    raise NotImplementedError


def main(argv: list[str]) -> int:
    """python3 -m aptus.emoji_data [out]: rebuild shell/assets/emoji.json."""
    raise NotImplementedError
