#!/usr/bin/env python3
"""The shared tower kit's junction (brief 60 items 12 and 15, and "GUST's junction is one structural unit with block
4"; docs/detail-notes/60-towers/kit.md "Pieces" 16): MOONLIGHT's full storey inside GUST's block 4, behind its skin.
Block 4's piers run through the storey; the skin's screen zone (seoul_towerkit_skin.ScreenZone, built by the tower
from zone()) leaves every second pier out over the opening and glazes the openings flush; this piece builds what
MOONLIGHT shows of itself there: its slab edges as spandrels across the openings, and its slabs behind the skin. Pure
Python 3 over the shared row writer; writes through a seoul_towerkit_sink.Sink (piece PIECE_JUNCTION).

Units: plan studs; z is above the street. Outlines are counter-clockwise.

MOONLIGHT's levels, its plan frame placed so its deck bottom is the storey's z0 (plans/render_plan.py's Z_DECK_BOT,
Z_LOWER, Z_LOWER_CEIL, Z_MAIN, Z_SOFFIT, Z_DECK_TOP, read once by seoul_towers_layout as RP; levels()):
- the floor deck, z0 to MOONLIGHT's lower floor;
- the main-floor slab, its lower ceiling to its main floor;
- the ceiling deck, its soffit to z1.
z1 - z0 must be MOONLIGHT's storey (deck bottom to deck top), else ValueError.

What it builds, all SLAB_EDGE:
- the spandrels: across each slot opening the caller passes (the skin's SkinOut.slots on block 4's faces), at each
  level the opening's height reaches, from the opening's a to b (pier reveal to pier reveal), SPANDREL_D deep with its
  face SET behind the pier face. The zone's glass sits GLASS_SET behind the pier face, SET behind the spandrels, so
  no face is coplanar. A slot's opening line is where its spandrels stand at every height, so the faces must be
  plumb (block 4 is a prism).
- the slabs: each level as a plate over the outline inset SLAB_INSET (behind the skin's pocket and piers, RECESS deep,
  by SET), so no slab touches the skin.

API
    SET: Kit.Detail.COPLANAR_SET. SPANDREL_D: a spandrel's depth, MOONLIGHT's sill and head depth
        (Kit.Detail.MULLION_D). GLASS_SET: the zone's glass set, SET behind the spandrels' backs. SLAB_INSET: the
        slabs' inset from the outline. STOREY: MOONLIGHT's deck bottom to deck top.
    Levels(floor, main, ceiling): each a (bottom, top); levels(z0) -> Levels for a storey from z0.
    opening(z0) -> (o0, o1): where the zone leaves the piers out: the floor deck's top to the ceiling deck's bottom.
    zone(z0, z1, pattern, role, keep_every) -> seoul_towerkit_skin.ScreenZone: the storey's screen zone, its glass
        GLASS_SET and its opening opening(z0); pattern None for no lattice.
    junction(sink, outline, z0, z1, *, slots=()) -> JunctionOut: outline block 4's CCW outline, z0 and z1 the storey,
        slots the openings to span. ValueError on a clockwise outline or a storey that isn't MOONLIGHT's.
    JunctionOut(slab_line, levels, spandrels, parts): the slabs' outline, the Levels, the spandrel part indices, and
        every part index junction wrote.
    ROLE_SLAB, ROLE_SPANDREL: the Meta roles (and components) of the slabs and spandrels.

The suite: python3 studio/context/tests/seoul_towerkit_junction_test.py
"""
from __future__ import annotations

import math
import sys
from dataclasses import dataclass
from pathlib import Path
from typing import Any, NamedTuple, Optional

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_rows as SR  # noqa: E402
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_sink as SK  # noqa: E402
import seoul_towerkit_skin as KS  # noqa: E402
import seoul_towerkit_values as V  # noqa: E402
import seoul_towers_layout as TL  # noqa: E402
import seoul_towers_values as TV  # noqa: E402

# MOONLIGHT's heights in its plan frame (plans/render_plan.py, loaded once by seoul_towers_layout as RP)
Z_DECK_BOT, Z_LOWER, Z_LOWER_CEIL = TL.RP["Z_DECK_BOT"], TL.RP["Z_LOWER"], TL.RP["Z_LOWER_CEIL"]
Z_MAIN, Z_SOFFIT, Z_DECK_TOP = TL.RP["Z_MAIN"], TL.RP["Z_SOFFIT"], TL.RP["Z_DECK_TOP"]
STOREY = Z_DECK_TOP - Z_DECK_BOT                 # the junction's height: MOONLIGHT's full storey

SET = TV.SET                                     # Kit.Detail.COPLANAR_SET
SPANDREL_D = TV.MULLION_D                        # MOONLIGHT's sill and head depth (Kit.Detail.MULLION_D)
GLASS_SET = SET + SPANDREL_D + SET               # the zone's glass: SET behind the spandrels' backs
SLAB_INSET = KS.RECESS + SET                     # the slabs: behind the skin's pocket and piers
LOCKED = SR.FLAG_STRUCTURAL
HALF = 0.5

ROLE_SLAB = "junction_slab"
ROLE_SPANDREL = "junction_spandrel"


class Levels(NamedTuple):
    floor: tuple[float, float]
    main: tuple[float, float]
    ceiling: tuple[float, float]


@dataclass(frozen=True)
class JunctionOut:
    slab_line: F.Outline
    levels: Levels
    spandrels: list[int]
    parts: list[int]


class _PieceRows:
    """seoul_towers_layout.plate's writer: its box and wedge calls go through the sink as PIECE_JUNCTION (the sink
    picks the chunk, so a model argument is never passed on)."""

    def __init__(self, sink: SK.Sink) -> None:
        self.sink = sink

    def box(self, *args: Any, **kw: Any) -> int:
        return self.sink.box(V.PIECE_JUNCTION, *args, **kw)

    def wedge(self, *args: Any, **kw: Any) -> int:
        return self.sink.wedge(V.PIECE_JUNCTION, *args, **kw)


# ---------------------------------------------------------------------------------------------------- pure
def levels(z0: float) -> Levels:
    """MOONLIGHT's slabs for a storey from z0 (its deck bottom)."""
    base = z0 - Z_DECK_BOT                           # MOONLIGHT's plan z 0 in the tower's z
    return Levels((z0, base + Z_LOWER), (base + Z_LOWER_CEIL, base + Z_MAIN), (base + Z_SOFFIT, base + Z_DECK_TOP))


def opening(z0: float) -> tuple[float, float]:
    """Where the zone leaves the piers out: the floor deck's top to the ceiling deck's bottom."""
    lv = levels(z0)
    return lv.floor[1], lv.ceiling[0]


def zone(z0: float, z1: float, pattern: Optional[str], role: str, keep_every: int) -> KS.ScreenZone:
    """The storey's screen zone for the skin (module docstring)."""
    return KS.ScreenZone(z0, z1, pattern, role, glass_set=GLASS_SET, keep_every=keep_every, opening=opening(z0))


def _longest_yaw(outline: F.Outline) -> float:
    n = len(outline)
    a, b = max(((outline[k], outline[(k + 1) % n]) for k in range(n)), key=lambda e: math.dist(e[0], e[1]))
    return math.degrees(math.atan2(b[1] - a[1], b[0] - a[0]))


def _check(outline: F.Outline, z0: float, z1: float) -> None:
    if F.signed_area(outline) <= 0:
        raise ValueError("seoul_towerkit_junction: the outline isn't counter-clockwise")
    if z1 - z0 != STOREY:
        raise ValueError("seoul_towerkit_junction: the storey %r to %r isn't MOONLIGHT's %r (deck bottom to deck top)"
                         % (z0, z1, STOREY))


# ---------------------------------------------------------------------------------------------------- the writes
def _slabs(sink: SK.Sink, line: F.Outline, lv: Levels) -> list[int]:
    meta, yaw, out = sink.meta(ROLE_SLAB, ROLE_SLAB), _longest_yaw(line), []
    for bottom, top in lv:
        out += TL.plate(_PieceRows(sink), list(line), bottom, top, yaw, finish=V.SLAB_EDGE, meta=meta, flags=LOCKED)
    return out


def _spandrels(sink: SK.Sink, slots: tuple[KS.Slot, ...], lv: Levels) -> list[int]:
    """Each level's strip across each slot opening its height reaches."""
    meta, out = sink.meta(ROLE_SPANDREL, ROLE_SPANDREL), []
    back = SET + SPANDREL_D * HALF                   # the strips' centre plane behind the pier face
    for slot in slots:
        n = slot.normal
        a = (slot.a[0] - n[0] * back, slot.a[1] - n[1] * back)
        b = (slot.b[0] - n[0] * back, slot.b[1] - n[1] * back)
        for bottom, top in lv:
            z0, z1 = max(bottom, slot.z0), min(top, slot.z1)
            if z1 - z0 < V.MIN_SIZE:
                continue
            zc = (z0 + z1) * HALF
            out.append(sink.member(V.PIECE_JUNCTION, (a[0], a[1], zc), (b[0], b[1], zc), z1 - z0, SPANDREL_D,
                                   finish=V.SLAB_EDGE, meta=meta, flags=LOCKED, up=(n[0], n[1], 0.0)))
    return out


def junction(sink: SK.Sink, outline: F.Outline, z0: float, z1: float, *,
             slots: tuple[KS.Slot, ...] = ()) -> JunctionOut:
    """MOONLIGHT's slabs and spandrels in the storey z0 to z1 (module docstring)."""
    _check(outline, z0, z1)
    lv = levels(z0)
    line = tuple(TL.inset(list(outline), SLAB_INSET))
    parts = _slabs(sink, line, lv)
    spandrels = _spandrels(sink, slots, lv)
    return JunctionOut(line, lv, spandrels, parts + spandrels)
