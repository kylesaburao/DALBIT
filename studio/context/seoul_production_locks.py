#!/usr/bin/env python3
"""The production section's structural lock (docs/ops/gates.md "Structural lock", the director's call for the Seoul
sections): every part the section writes is locked (seoul_rows.FLAG_STRUCTURAL), lights included, because DalbitSeoul
is generated: a hand edit is lost at the next regeneration, and an unlocked part outlines the whole model on hover.
Locked only stops Studio's viewport selection, so the moving fixtures' heads, lenses, clamps, the rams and the gates
lock too; the runtime still moves them by CFrame. The section holds no planting.

The table
- PIECES, the section's part writers: PIECE_COMPOUNDS (seoul_production_compounds), PIECE_RIG (seoul_production_rig's
  frame, its rams, laser posts and underside lines), PIECE_FIXTURES (seoul_production_fixtures and its heads' and
  lasers' builders, the sensors and monitors too) and PIECE_STRIPS (seoul_production_strips). PIECE_FLAGS: the flags
  every part of a piece carries at least, LOCKED for each.

API
    required_flags(piece) -> str: the flags every part of piece carries at least: PIECE_FLAGS[piece]. ValueError on a
        piece outside PIECES.
    Writer(rs, piece): the section's writer for one piece, over a seoul_rows.RowWriter rs. box, wedge, cyl, ball and
        member refuse a part whose flags miss required_flags (ValueError naming the piece, the finish, the part's role
        and the missing flags) before rs writes it; meta records each Meta index's component; every other attribute is
        rs's. So no piece writes an unlocked part.
    misflagged(decoded) -> [(Parts index, reason)]: the rule on the written rows, as the section's check reads it: every
        part without LOCKED (decoded a RowWriter's or RowReader's decoded()).

The suite: python3 studio/context/tests/seoul_production_locks_test.py
"""
from __future__ import annotations

import os
import sys
from types import MappingProxyType
from typing import Any, Mapping

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import seoul_rows as sr  # noqa: E402

LOCKED = sr.FLAG_STRUCTURAL

PIECE_COMPOUNDS = "compounds"
PIECE_RIG = "rig"
PIECE_FIXTURES = "fixtures"
PIECE_STRIPS = "strips"
PIECES = (PIECE_COMPOUNDS, PIECE_RIG, PIECE_FIXTURES, PIECE_STRIPS)
PIECE_FLAGS = MappingProxyType({piece: LOCKED for piece in PIECES})

_SHAPES = ("box", "wedge", "cyl", "ball", "member")   # the RowWriter calls that write a part
_P = {c: i for i, c in enumerate(sr.FIELDS[sr.KEY_PARTS])}
_M = {c: i for i, c in enumerate(sr.FIELDS[sr.KEY_META])}
NO_ROLE = ""   # a part without Meta


def required_flags(piece: str) -> str:
    """The module docstring's required_flags."""
    if piece not in PIECE_FLAGS:
        raise ValueError("seoul_production_locks.required_flags: unknown piece %r (PIECES)" % (piece,))
    return PIECE_FLAGS[piece]


class Writer:
    """The module docstring's Writer."""

    def __init__(self, rs: Any, piece: str):
        self._rs, self._piece = rs, piece
        self._required = required_flags(piece)
        self._roles: dict[int, str] = {}

    def __getattr__(self, name: str) -> Any:
        if name in _SHAPES:
            write = getattr(self._rs, name)
            return lambda *args, **kw: self._checked(write, args, kw)
        return getattr(self._rs, name)

    def meta(self, source_id: str, group: str, component: str, placement: str) -> int:
        index = self._rs.meta(source_id, group, component, placement)
        self._roles[index] = component
        return index

    def _checked(self, write: Any, args: tuple, kw: dict) -> int:
        finish, flags = kw["finish"], kw.get("flags", "")
        role = self._roles.get(kw.get("meta", 0), NO_ROLE)
        missing = [f for f in self._required if f not in flags]
        if missing:
            raise ValueError("seoul_production_locks: a %s part %r in %s has flags %r, without %r (every part in "
                             "DalbitSeoul is locked, lights included)" % (self._piece, role, finish, flags,
                                                                          "".join(missing)))
        return write(*args, **kw)


def misflagged(decoded: Mapping[str, list]) -> list[tuple[int, str]]:
    """The module docstring's misflagged."""
    meta = decoded[sr.KEY_META]
    out = []
    for i, row in enumerate(decoded[sr.KEY_PARTS], 1):
        if LOCKED in row[_P["flags"]]:
            continue
        m = row[_P["meta"]]
        role = meta[m - 1][_M["component"]] if m > 0 else NO_ROLE
        out.append((i, "%r in %s is not locked" % (role, row[_P["finish"]])))
    return out
