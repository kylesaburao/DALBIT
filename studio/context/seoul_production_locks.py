#!/usr/bin/env python3
"""The production section's structural lock (docs/ops/gates.md "Structural lock", the director's call for the Seoul
sections): every part the section writes is locked (seoul_rows.FLAG_STRUCTURAL) but the parts that give light, which
stay editable. Locked only stops Studio's viewport selection, so the moving fixtures' housings, yokes, clamps, the rams
and the gates lock too; the runtime still moves them by CFrame. The section holds no planting.

The table
- PIECES, the section's part writers: PIECE_COMPOUNDS (seoul_production_compounds), PIECE_RIG (seoul_production_rig's
  frame, its rams, laser posts and underside lines), PIECE_FIXTURES (seoul_production_fixtures and its heads' and
  lasers' builders, the sensors and monitors too) and PIECE_STRIPS (seoul_production_strips). PIECE_FLAGS: the flags
  every part of a piece carries at least, LOCKED for each.
- Light, editable in any piece and needing none: a part in one of EDITABLE_FINISHES (keys into the Production table's
  Finish: the lenses and screens, the Tower white lines, the LED strips), or a part whose Meta component is one of its
  piece's EDITABLE_ROLES (a part carrying an emitter in a body finish: the haze unit's outlet).

API
    editable_finishes(finish) -> frozenset of finish strings: EDITABLE_FINISHES resolved through finish (the Production
        table's Finish), those it holds (the Tower white key is optional).
    required_flags(piece, finish, role, editable) -> str: the flags a part of piece in finish (a resolved finish
        string) with Meta component role carries at least: PIECE_FLAGS[piece], or none when finish is in editable
        (editable_finishes' set) or role is one of the piece's EDITABLE_ROLES. ValueError on a piece outside PIECES.
    Writer(rs, piece, finish): the section's writer for one piece, over a seoul_rows.RowWriter rs. box, wedge, cyl,
        ball and member refuse a part whose flags miss required_flags (ValueError naming the piece, the finish, the
        part's role and the missing flags) before rs writes it; meta records each Meta index's component; every other
        attribute is rs's. So no piece writes an unlocked part that doesn't give light.
    carriers(decoded) -> set of Parts indices: the parts carrying a Light, an emitter, a beam end or a show strip's
        domain or sample (decoded a RowWriter's or RowReader's decoded()).
    misflagged(decoded, finish) -> [(Parts index, reason)]: the rule on the written rows, as the section's check reads
        it: a part locked exactly when it gives no light (its finish isn't editable and it carries none).

The suite: python3 studio/context/tests/seoul_production_locks_test.py
"""
from __future__ import annotations

import os
import sys
from types import MappingProxyType
from typing import Any, Iterable, Mapping

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import seoul_rows as sr  # noqa: E402
import seoul_production_fixtures as fixtures  # noqa: E402
import seoul_production_rig as rig  # noqa: E402
import seoul_production_strips as strips  # noqa: E402

LOCKED = sr.FLAG_STRUCTURAL

PIECE_COMPOUNDS = "compounds"
PIECE_RIG = "rig"
PIECE_FIXTURES = "fixtures"
PIECE_STRIPS = "strips"
PIECES = (PIECE_COMPOUNDS, PIECE_RIG, PIECE_FIXTURES, PIECE_STRIPS)
PIECE_FLAGS = MappingProxyType({piece: LOCKED for piece in PIECES})

# light: the lenses, displays and monitors' screens; the Tower white lines; the show-driven LED strips
EDITABLE_FINISHES = (fixtures.FINISH_LENS, rig.FINISH_LIT, strips.FINISH_LED)
# light carriers in a body finish, by piece: the haze unit's outlet holds its emitter
EDITABLE_ROLES = MappingProxyType({PIECE_FIXTURES: frozenset((fixtures.PART["OUTLET"],))})

_SHAPES = ("box", "wedge", "cyl", "ball", "member")   # the RowWriter calls that write a part
_P = {c: i for i, c in enumerate(sr.FIELDS[sr.KEY_PARTS])}
_M = {c: i for i, c in enumerate(sr.FIELDS[sr.KEY_META])}
_SHOW_ATTRS = (sr.ATTR_SHOW_DOMAIN, sr.ATTR_SHOW_SAMPLE)
NO_ROLE = ""   # a part without Meta


def editable_finishes(finish: Mapping[str, str]) -> frozenset[str]:
    """The module docstring's editable_finishes."""
    return frozenset(finish[key] for key in EDITABLE_FINISHES if key in finish)


def required_flags(piece: str, finish: str, role: str, editable: Iterable[str]) -> str:
    """The module docstring's required_flags."""
    if piece not in PIECE_FLAGS:
        raise ValueError("seoul_production_locks.required_flags: unknown piece %r (PIECES)" % (piece,))
    if finish in editable or role in EDITABLE_ROLES.get(piece, ()):
        return ""
    return PIECE_FLAGS[piece]


class Writer:
    """The module docstring's Writer."""

    def __init__(self, rs: Any, piece: str, finish: Mapping[str, str]):
        if piece not in PIECE_FLAGS:
            raise ValueError("seoul_production_locks.Writer: unknown piece %r (PIECES)" % (piece,))
        self._rs, self._piece = rs, piece
        self._editable = editable_finishes(finish)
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
        missing = [f for f in required_flags(self._piece, finish, role, self._editable) if f not in flags]
        if missing:
            raise ValueError("seoul_production_locks: a %s part %r in %s has flags %r, without %r (it gives no light, "
                             "so it is locked)" % (self._piece, role, finish, flags, "".join(missing)))
        return write(*args, **kw)


def carriers(decoded: Mapping[str, list]) -> set[int]:
    """The module docstring's carriers."""
    out = {row[0] for key in (sr.KEY_LIGHTS, sr.KEY_EMITTERS) for row in decoded[key]}
    for row in decoded[sr.KEY_BEAMS]:
        out |= {row[0], row[2]}
    out |= {row[0] for row in decoded[sr.KEY_PART_ATTRS] if row[1] in _SHOW_ATTRS}
    return out


def misflagged(decoded: Mapping[str, list], finish: Mapping[str, str]) -> list[tuple[int, str]]:
    """The module docstring's misflagged."""
    editable, lit = editable_finishes(finish), carriers(decoded)
    meta = decoded[sr.KEY_META]
    out = []
    for i, row in enumerate(decoded[sr.KEY_PARTS], 1):
        m = row[_P["meta"]]
        role = meta[m - 1][_M["component"]] if m > 0 else NO_ROLE
        light = row[_P["finish"]] in editable or i in lit
        locked = LOCKED in row[_P["flags"]]
        if light == locked:
            out.append((i, "%s %r in %s is %s" % ("a light" if light else "a part giving no light", role,
                                                    row[_P["finish"]], "locked" if locked else "not locked")))
    return out
