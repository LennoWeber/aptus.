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

# TODO(phase): ≈ 40 kaomoji: shrug ¯\_(ツ)_/¯, table flip (╯°□°)╯︵ ┻━┻, lenny ( ͡° ͜ʖ ͡°), happy
#   (◕‿◕), …
# Kaomoji with their names (searchable like emoji).
KAOMOJI: tuple[tuple[str, str, tuple[str, ...]], ...] = ()


# TODO(phase): xml.etree: <annotation cp=… type=tts> → name; without type → keywords split on ' |
#   '.
def parse_annotations(xml_text: str) -> dict[str, tuple[str, tuple[str, ...]]]:
    """CLDR annotations: character sequence → (short name, keywords)."""
    raise NotImplementedError


# TODO(phase): lines 'XXXX..YYYY ; Property # …' → expand ranges; Emoji_Presentation ∪
#   Extended_Pictographic → emoji; Emoji_Modifier_Base → bases.
def parse_emoji_data(text: str) -> tuple[set[str], set[str]]:
    """emoji-data.txt: (characters with Emoji_Presentation or Extended_Pictographic emoji,
    Emoji_Modifier_Base characters)."""
    raise NotImplementedError


# TODO(phase): version from <identity><version> (the system files say $Revision$: fall back to
#   the package version of the path or 'system'); annotations then derived (2 307 items without
#   skin-tone sequences, phase 5); skip sequences with U+1F3FB…1F3FF; g emoji|symbol by emoji-
#   data.txt; t for modifier bases; s = the folded search key (name + keywords, as
#   services/js/fold.js); kaomoji last.
def build(annotations: Path, derived: Path, emoji_data: Path) -> tuple[str, list[Item]]:
    """(CLDR version, the items in CLDR order: annotations, then derived sequences, then
    kaomoji); skin-tone variants (sequences with a modifier) are left out, their bases get t."""
    raise NotImplementedError


# TODO(phase): json, one item per line, ensure_ascii False, atomic.write_text.
def write(version: str, items: list[Item], path: Path) -> None:
    """emoji.json, compact (one item per line), atomically."""
    _check(items, "no items")
    _check(len({i.c for i in items}) == len(items), "an item twice")
    raise NotImplementedError


# TODO(phase): out = argv[0] or paths.shell / 'assets/emoji.json'; build; write; print the count.
def main(argv: list[str]) -> int:
    """python3 -m aptus.emoji_data [out]: rebuild shell/assets/emoji.json."""
    raise NotImplementedError


def _check(cond: object, message: str) -> None:
    """Invariants (phase 6): a broken one is a bug, never user input."""
    if not cond:
        raise AssertionError(f"emoji_data invariant: {message}")
