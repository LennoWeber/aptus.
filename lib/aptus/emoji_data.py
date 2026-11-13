"""Build shell/assets/emoji.json (the Spotlight emoji scope, surfaces/spotlight.md §5 Emoji) from the
system's CLDR and Unicode data (a development tool; the generated file is committed):

- /usr/share/unicode/cldr/common/annotations/en.xml and annotationsDerived/en.xml: the English
  short names (type="tts") and keywords of every emoji and many symbols;
- /usr/share/unicode/ucd/emoji/emoji-data.txt: Emoji_Modifier_Base (takes a skin tone) and which
  characters are emoji (the rest of the annotated characters are symbols);
- a short built-in kaomoji list.

Output: {"v": 1, "cldr": "<version>", "items": [{"c", "n", "k", "g", "t"?, "s"}, …]} in CLDR order
(shell/surfaces/spotlight/EmojiData.qml).
"""
from __future__ import annotations

import json
import sys
import unicodedata
import xml.etree.ElementTree as ET
from dataclasses import dataclass, field
from pathlib import Path

from . import atomic, paths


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
KAOMOJI: tuple[tuple[str, str, tuple[str, ...]], ...] = (
    ("¯\\_(ツ)_/¯", "shrug", ("shrug", "whatever", "idk", "dunno", "shrugging")),
    ("(╯°□°)╯︵ ┻━┻", "table flip", ("table", "flip", "angry", "rage", "flipping")),
    ("┬─┬ ノ( ゜-゜ノ)", "table unflip", ("table", "calm", "put back", "unflip")),
    ("( ͡° ͜ʖ ͡°)", "lenny face", ("lenny", "smirk", "suggestive", "meme")),
    ("(◕‿◕)", "happy face", ("happy", "smile", "cute")),
    ("ʕ•ᴥ•ʔ", "bear face", ("bear", "cute", "animal")),
    ("(ಠ_ಠ)", "disapproval", ("disapproval", "look", "stare", "unimpressed", "judging")),
    ("ಠ‿ಠ", "knowing look", ("knowing", "smug", "look", "suspicious")),
    ("(づ。◕‿‿◕。)づ", "hug", ("hug", "embrace", "cute")),
    ("(っ◕‿◕)っ", "hug me", ("hug", "embrace", "cute")),
    ("(ノಠ益ಠ)ノ彡┻━┻", "angry table flip", ("table", "flip", "rage", "furious")),
    ("(ง'̀-'́)ง", "fight", ("fight", "ready", "determined", "fists")),
    ("(☞゚ヮ゚)☞", "pointing right", ("point", "you", "this", "finger gun")),
    ("☜(゚ヮ゚☜)", "pointing left", ("point", "you", "this", "finger gun")),
    ("(｡•́︿•̀｡)", "sad face", ("sad", "cry", "unhappy", "upset")),
    ("(T_T)", "crying", ("cry", "sad", "tears", "weeping")),
    ("(;_;)", "tearful", ("cry", "sad", "tears", "sobbing")),
    ("(＾▽＾)", "joy", ("joy", "happy", "laugh", "smile")),
    ("(^_^)", "smiling", ("smile", "happy", "cheerful")),
    ("(^_−)☆", "wink", ("wink", "flirt", "playful")),
    ("(⌐■_■)", "deal with it", ("sunglasses", "cool", "deal with it", "swag")),
    ("(•_•) ( •_•)>⌐■-■ (⌐■_■)", "deal with it sunglasses", ("sunglasses", "cool", "meme")),
    ("(ʘ‿ʘ)", "wide eyes", ("eyes", "surprised", "innocent", "stare")),
    ("(⊙_⊙)", "shocked", ("shock", "surprised", "wow", "stunned")),
    ("(°o°)", "surprised", ("surprise", "oh", "wow", "gasp")),
    ("(¬_¬)", "side eye", ("side eye", "unimpressed", "suspicious", "annoyed")),
    ("(눈_눈)", "glare", ("glare", "annoyed", "stare")),
    ("(╬ಠ益ಠ)", "furious", ("angry", "furious", "rage", "mad")),
    ("(҂◡_◡)", "ready to fight", ("fight", "angry", "ready")),
    ("(ᵔᴥᵔ)", "puppy", ("dog", "puppy", "cute", "animal")),
    ("=^..^=", "cat", ("cat", "kitty", "whiskers", "animal")),
    ("(=^･ω･^=)", "kitten", ("cat", "kitten", "cute", "animal")),
    ("ʕっ•ᴥ•ʔっ", "bear hug", ("bear", "hug", "cute")),
    ("(｡♥‿♥｡)", "in love", ("love", "heart eyes", "crush", "adore")),
    ("(♥‿♥)", "heart eyes", ("love", "heart", "crush")),
    ("♪┏(・o･)┛♪", "dancing", ("dance", "music", "party", "happy")),
    ("┏(-_-)┛┗(-_-)┓", "dance moves", ("dance", "party", "moves")),
    ("\\(^o^)/", "hooray", ("hooray", "cheer", "celebrate", "yay", "arms up")),
    ("(¬‿¬)", "smirk", ("smirk", "sly", "naughty", "suggestive")),
    ("(._.)", "dejected", ("sad", "meh", "dejected", "down")),
    ("(-_-)zzz", "sleeping", ("sleep", "zzz", "tired", "bored")),
    ("ლ(ಠ益ಠლ)", "why", ("why", "angry", "frustrated", "rage")),
    ("(ㆆ_ㆆ)", "suspicious", ("suspicious", "sus", "stare", "unsure")),
    ("༼ つ ◕_◕ ༽つ", "give", ("give", "take", "gimme", "raise")),
    ("(☉_☉)", "stunned", ("stunned", "stare", "wide eyes")),
)

_TONES = range(0x1F3FB, 0x1F3FF + 1)
_SPECIAL = str.maketrans({"ß": "ss", "ẞ": "ss", "‘": "'", "’": "'", "‚": "'", "“": '"', "”": '"',
                          "„": '"', "–": "-", "—": "-", "‐": "-", "‑": "-"})


def fold(text: str) -> str:
    """The search key form: lower case, diacritics removed, ß → ss, typographic quotes and
    dashes to ASCII (as shell/services/js/fold.js)."""
    text = text.lower().translate(_SPECIAL)
    return "".join(ch for ch in unicodedata.normalize("NFD", text) if not unicodedata.combining(ch))


def parse_annotations(xml_text: str) -> dict[str, tuple[str, tuple[str, ...]]]:
    """CLDR annotations: character sequence → (short name, keywords), in file order."""
    names: dict[str, str] = {}
    keywords: dict[str, tuple[str, ...]] = {}
    order: list[str] = []
    for a in ET.fromstring(xml_text).iter("annotation"):
        cp = a.get("cp")
        if not cp:
            continue
        if cp not in names and cp not in keywords:
            order.append(cp)
        text = (a.text or "").strip()
        if a.get("type") == "tts":
            names[cp] = text
        else:
            keywords[cp] = tuple(k.strip() for k in text.split("|") if k.strip())
    return {cp: (names.get(cp, ""), keywords.get(cp, ())) for cp in order}


def parse_emoji_data(text: str) -> tuple[set[str], set[str]]:
    """emoji-data.txt: (characters with Emoji_Presentation or Extended_Pictographic emoji,
    Emoji_Modifier_Base characters)."""
    emoji: set[str] = set()
    bases: set[str] = set()
    for line in text.splitlines():
        line = line.split("#", 1)[0].strip()
        if ";" not in line:
            continue
        span, prop = (part.strip() for part in line.split(";", 1))
        lo, _, hi = span.partition("..")
        chars = {chr(c) for c in range(int(lo, 16), int(hi or lo, 16) + 1)}
        if prop in ("Emoji_Presentation", "Extended_Pictographic"):
            emoji |= chars
        elif prop == "Emoji_Modifier_Base":
            bases |= chars
    return emoji, bases


def _version(xml_text: str) -> str:
    number = ET.fromstring(xml_text).find("./identity/version")
    value = number.get("number", "") if number is not None else ""
    return value if value and not value.startswith("$") else "system"


def build(annotations: Path, derived: Path, emoji_data: Path) -> tuple[str, list[Item]]:
    """(CLDR version, the items in CLDR order: annotations, then derived sequences, then
    kaomoji); skin-tone variants (sequences with a modifier) are left out, their bases get t."""
    main_xml = annotations.read_text(encoding="utf-8")
    emoji, bases = parse_emoji_data(emoji_data.read_text(encoding="utf-8"))
    items: list[Item] = []
    seen: set[str] = set()
    for xml_text in (main_xml, derived.read_text(encoding="utf-8")):
        for c, (name, kws) in parse_annotations(xml_text).items():
            if c in seen or not name or any(ord(ch) in _TONES for ch in c):
                continue
            seen.add(c)
            items.append(Item(c=c, n=name, k=tuple(k for k in kws if k != name),
                              g="emoji" if c[0] in emoji else "symbol", t=c[0] in bases))
    for c, name, kws in KAOMOJI:
        if c not in seen:
            seen.add(c)
            items.append(Item(c=c, n=name, k=kws, g="kaomoji"))
    return _version(main_xml), items


def _entry(item: Item) -> str:
    d: dict[str, object] = {"c": item.c, "n": item.n, "k": list(item.k), "g": item.g}
    if item.t:
        d["t"] = True
    d["s"] = fold(item.n + " " + " ".join(item.k))
    return json.dumps(d, ensure_ascii=False, separators=(",", ":"))


def write(version: str, items: list[Item], path: Path) -> None:
    """emoji.json, compact (one item per line), atomically."""
    _check(items, "no items")
    _check(len({i.c for i in items}) == len(items), "an item twice")
    body = ",\n".join(_entry(i) for i in items)
    path.parent.mkdir(parents=True, exist_ok=True)
    atomic.write_text(path, f'{{"v":1,"cldr":{json.dumps(version)},"items":[\n{body}\n]}}\n')


def main(argv: list[str]) -> int:
    """python3 -m aptus.emoji_data [out]: rebuild shell/assets/emoji.json."""
    out = Path(argv[0]) if argv else paths.get().shell / "assets" / "emoji.json"
    version, items = build(CLDR_ANNOTATIONS, CLDR_DERIVED, EMOJI_DATA)
    write(version, items, out)
    print(f"{len(items)} items -> {out}")
    return 0


def _check(cond: object, message: str) -> None:
    """Invariants (phase 6): a broken one is a bug, never user input."""
    if not cond:
        raise AssertionError(f"emoji_data invariant: {message}")


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
