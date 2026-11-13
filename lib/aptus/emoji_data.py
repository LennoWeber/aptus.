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


@dataclass(frozen=True)
class Item:
    """One entry of emoji.json."""
    c: str                         # the character sequence
    n: str                         # the CLDR short name
    k: tuple[str, ...] = field(default=())    # keywords (without the name itself)
    g: str = "emoji"               # "emoji" | "symbol" | "kaomoji"
    t: bool = False                # takes a skin-tone modifier
