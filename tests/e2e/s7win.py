"""Test windows and state readers for the S7 e2e tests (switcher, overview, scratch terminal).

Every window here is a kitty started inside the nested session with a class of its own
(`aptus.e2e.s7.<name>`) and a title of its own; the tests focus, move, rename and close only
these windows and the nested session's workspaces (brief: never a window of the real session).
The scratch terminal's ghostty is started by the nested session's own handler, never from here.
"""
from __future__ import annotations

from dataclasses import dataclass

from nested import Nested

# Every S7 test window's class starts with this (a test cleans up what matches it).
CLASS_PREFIX = "aptus.e2e.s7."


@dataclass
class S7Window:
    """One kitty in the nested session: its class (CLASS_PREFIX + name), its title, and the
    nested session it lives in."""

    nested: Nested
    name: str
    title: str

    @property
    def cls(self) -> str:
        return CLASS_PREFIX + self.name
