#!/usr/bin/env python3
"""The shared tower kit's junction shell (brief 60 items 12 and 15; docs/detail-notes/60-towers/kit.md "Pieces" 16):
GUST's storey between its third and fourth blocks, MOONLIGHT's full storey, built as an empty shell. Pure Python 3
over the shared row writer; writes through a seoul_towerkit_sink.Sink (its own parts as piece PIECE_JUNCTION; the
band and caps through their pieces).

Units: plan studs; z is above the street. Outlines are counter-clockwise.

What it builds, in the storey z0 to z1 (the caller's levels; the kit types none):
- MOONLIGHT's two mega-decks, its plan frame placed so its deck bottom is z0: the floor deck from z0 to the floor top
  (MOONLIGHT's lower floor level) and the ceiling deck from the soffit to z1, their depths and offsets MOONLIGHT's own
  heights (plans/render_plan.py's Z_DECK_BOT, Z_LOWER, Z_SOFFIT, Z_DECK_TOP). Each fills the glazing outline; their
  edges stand in the glass line, exposed as MOONLIGHT's are. The ceiling deck is SOFFIT (the layered palette's
  undersides: its underside is the storey's ceiling); the floor deck is MOONLIGHT's concrete (DECK), its underside
  showing nowhere (it sits on block 3, inside the cap's ring). z1 - z0 must be MOONLIGHT's storey (deck bottom to deck
  top), else ValueError.
- The glazing on the junction block's faces: the outline of the block below (lower) moved JUNCTION_INSET inward, so
  it turns with lower (GUST's form carries the same outline as the junction's own Block). One pane per side, centred
  on the glass line from the floor top to the soffit; a corner post on each vertex, square to its bisector, and
  mullions between the bays. Each side splits into the whole number of equal bays nearest JUNCTION_BAY wide (one at
  least). Glass and mullion sections are the house's (Kit.Detail, through seoul_towers_values).
- The bronze X accents (BRONZE): one X per bay, outside the glass, its back on the glass's outer face, both
  diagonals inscribed corner to corner in the bay's clear rectangle (mullion or post face to face along the side,
  floor top to soffit). The section is the stadium forks' branch (seoul_stadium_wall_dims.BRANCH_SECTION: across, deep). One diagonal
  runs through; the other is COPLANAR_SET shallower on each face, so the two cross in one plane with no coplanar faces.
- The stone, through the kit's pieces: the band round lower with its top at z0 (band); block 3's top from lower to the
  glass line, from z0 to z0 + CAP_T (cap, STONE); block 4's underside outside the glass line, from z1 - CAP_T to z1
  (cap, soffit, SOFFIT), so the decks' edges show between them. The caps' stone lies in the storey, outside the glass
  line.

API
    junction(sink, lower, upper, z0, z1, *, accent) -> JunctionOut: lower and upper CCW convex outlines (block 3's top
        and block 4's bottom), z0 and z1 the storey; accent, the tower's accent metal (the band's edge,
        seoul_towerkit_values.accent_metal). ValueError on a clockwise outline, a storey that isn't MOONLIGHT's, or a
        bay too small for its X.
    JunctionOut(glazing, floor_deck, ceiling_deck, band, bays, parts): the glass line (an Outline), each deck's
        (bottom, top), the band's BandOut (its eave_line is the show polyline), each Bay (side index into glazing, the
        clear rectangle's s0 and s1 along that side from its first vertex; it spans the floor deck's top to the ceiling
        deck's bottom), and the Parts indices junction wrote itself (the band's and caps' are their pieces').
    ROLE_DECK, ROLE_GLASS, ROLE_MULLION, ROLE_ACCENT: the Meta roles (and components) of junction's own parts.
    accent_diagonal(width, height, across) -> (angle, length): the member `across` wide that fits a width x height
        rectangle corner to corner, centred: its angle above the horizontal (radians) and its length. Pure.

The suite: python3 studio/context/tests/seoul_towerkit_junction_test.py
"""
from __future__ import annotations

import math
import sys
from dataclasses import dataclass
from pathlib import Path
from typing import Any, NamedTuple

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_rows as SR  # noqa: E402
import seoul_stadium_wall_dims as WD  # noqa: E402
import seoul_towerkit_band as B  # noqa: E402
import seoul_towerkit_cap as C  # noqa: E402
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_sink as SK  # noqa: E402
import seoul_towerkit_values as V  # noqa: E402
import seoul_towers_layout as TL  # noqa: E402
import seoul_towers_values as TV  # noqa: E402

# MOONLIGHT's heights in its plan frame (plans/render_plan.py, loaded once by seoul_towers_layout as RP)
Z_DECK_BOT, Z_LOWER = TL.RP["Z_DECK_BOT"], TL.RP["Z_LOWER"]
Z_SOFFIT, Z_DECK_TOP = TL.RP["Z_SOFFIT"], TL.RP["Z_DECK_TOP"]
STOREY = Z_DECK_TOP - Z_DECK_BOT                 # the junction's height: MOONLIGHT's full storey

ACCENT_W, ACCENT_D = WD.BRANCH_SECTION           # the X's section: across the glazing, deep off it
GLASS_T, MULLION_W, MULLION_D = TV.KIT_GLASS_T, TV.MULLION_W, TV.MULLION_D
COPLANAR_SET = TV.SET                            # Kit.Detail.COPLANAR_SET: the crossing diagonal's set-in per face
DECK = TV.FIN_CONCRETE                           # the floor deck: MOONLIGHT's raw concrete
CEILING = V.SOFFIT                               # the ceiling deck: an underside
LOCKED = SR.FLAG_STRUCTURAL

ROLE_DECK = "junction_deck"
ROLE_GLASS = "junction_glass"
ROLE_MULLION = "junction_mullion"
ROLE_ACCENT = "junction_accent"

SOLVE_STEPS = 64             # accent_diagonal's bisection halvings: the quarter-turn bracket to double precision


class Bay(NamedTuple):
    side: int        # index into the glazing: the side from vertex side to side + 1
    s0: float        # the clear rectangle along the side, from its first vertex
    s1: float


@dataclass(frozen=True)
class JunctionOut:
    glazing: F.Outline
    floor_deck: tuple[float, float]
    ceiling_deck: tuple[float, float]
    band: B.BandOut
    bays: tuple[Bay, ...]
    parts: list[int]


class _Side(NamedTuple):
    a: F.Point2
    t: F.Point2      # unit, along the side
    out: F.Point2    # unit, outward
    length: float


class _PieceRows:
    """seoul_towers_layout.plate's writer: its box and wedge calls go through the sink as PIECE_JUNCTION (the sink
    picks the chunk, so a model argument is never passed on)."""

    def __init__(self, sink: SK.Sink) -> None:
        self.sink = sink

    def box(self, *args: Any, **kw: Any) -> int:
        return self.sink.box(V.PIECE_JUNCTION, *args, **kw)

    def wedge(self, *args: Any, **kw: Any) -> int:
        return self.sink.wedge(V.PIECE_JUNCTION, *args, **kw)


# ---------------------------------------------------------------------------------------------------- pure geometry
def _sides(outline: F.Outline) -> list[_Side]:
    n = len(outline)
    out = []
    for k in range(n):
        a, b = outline[k], outline[(k + 1) % n]
        out.append(_Side(a, TL.vunit((b[0] - a[0], b[1] - a[1])), F.edge_normal(a, b),
                         math.hypot(b[0] - a[0], b[1] - a[1])))
    return out


def _post_axes(sides: list[_Side], k: int) -> tuple[F.Point2, F.Point2]:
    """Vertex k's corner post: its depth axis (the outward bisector) and its width axis (square to it)."""
    p, q = sides[k - 1].out, sides[k].out
    n = TL.vunit((p[0] + q[0], p[1] + q[1]))
    return n, (-n[1], n[0])


def _post_reach(sides: list[_Side], k: int, side: _Side) -> float:
    """How far vertex k's corner post reaches along `side` from the vertex: its plan box projected on the side."""
    n, u = _post_axes(sides, k)
    return MULLION_W / 2 * abs(TL.vdot(side.t, u)) + MULLION_D / 2 * abs(TL.vdot(side.t, n))


def _bay_count(length: float) -> int:
    return max(1, round(length / V.JUNCTION_BAY))


def _bays(sides: list[_Side]) -> list[Bay]:
    n = len(sides)
    out = []
    for k, side in enumerate(sides):
        count = _bay_count(side.length)
        pitch = side.length / count
        for i in range(count):
            lo = _post_reach(sides, k, side) if i == 0 else MULLION_W / 2
            hi = _post_reach(sides, (k + 1) % n, side) if i == count - 1 else MULLION_W / 2
            out.append(Bay(k, i * pitch + lo, (i + 1) * pitch - hi))
    return out


def accent_diagonal(width: float, height: float, across: float) -> tuple[float, float]:
    """Solves width sin(a) - height cos(a) + across cos(2a) = 0 (both corner pairs touching) by bisection."""
    if width <= across or height <= across:
        raise ValueError("seoul_towerkit_junction: a %.3f x %.3f bay can't take an X %.3f across"
                         % (width, height, across))

    def miss(a: float) -> float:
        return width * math.sin(a) - height * math.cos(a) + across * math.cos(2 * a)

    lo, hi = 0.0, math.pi / 2
    for _ in range(SOLVE_STEPS):
        mid = (lo + hi) / 2
        if miss(mid) < 0:
            lo = mid
        else:
            hi = mid
    angle = (lo + hi) / 2
    return angle, (width - across * math.sin(angle)) / math.cos(angle)


def _longest_yaw(outline: F.Outline) -> float:
    side = max(_sides(outline), key=lambda s: s.length)
    return math.degrees(math.atan2(side.t[1], side.t[0]))


def _at(side: _Side, s: float, off: float, z: float) -> F.Point3:
    return (side.a[0] + side.t[0] * s + side.out[0] * off, side.a[1] + side.t[1] * s + side.out[1] * off, z)


# ---------------------------------------------------------------------------------------------------- the writes
def _decks(sink: SK.Sink, glazing: F.Outline, levels: list[tuple[tuple[float, float], str]]) -> list[int]:
    """Each deck (bottom, top) and its finish, filling the glazing."""
    meta, yaw, out = sink.meta(ROLE_DECK, ROLE_DECK), _longest_yaw(glazing), []
    for (bottom, top), finish in levels:
        out += TL.plate(_PieceRows(sink), list(glazing), bottom, top, yaw, finish=finish, meta=meta, flags=LOCKED)
    return out


def _glazing(sink: SK.Sink, sides: list[_Side], z0: float, z1: float) -> list[int]:
    zc, h, out = (z0 + z1) / 2, z1 - z0, []
    glass, mullion = sink.meta(ROLE_GLASS, ROLE_GLASS), sink.meta(ROLE_MULLION, ROLE_MULLION)
    for k, side in enumerate(sides):
        out3 = (side.out[0], side.out[1], 0.0)
        out.append(sink.member(V.PIECE_JUNCTION, _at(side, 0, 0, zc), _at(side, side.length, 0, zc), h, GLASS_T,
                               finish=V.GLASS, meta=glass, flags=LOCKED, up=out3))
        n, _ = _post_axes(sides, k)
        out.append(sink.member(V.PIECE_JUNCTION, (side.a[0], side.a[1], z0), (side.a[0], side.a[1], z1), MULLION_W,
                               MULLION_D, finish=V.BRONZE, meta=mullion, flags=LOCKED, up=(n[0], n[1], 0.0)))
        count = _bay_count(side.length)
        for i in range(1, count):
            s = side.length * i / count
            out.append(sink.member(V.PIECE_JUNCTION, _at(side, s, 0, z0), _at(side, s, 0, z1), MULLION_W, MULLION_D,
                                   finish=V.BRONZE, meta=mullion, flags=LOCKED, up=out3))
    return out


def _accents(sink: SK.Sink, sides: list[_Side], bays: list[Bay], z0: float, z1: float) -> list[int]:
    off, zc, out = GLASS_T / 2 + ACCENT_D / 2, (z0 + z1) / 2, []
    meta = sink.meta(ROLE_ACCENT, ROLE_ACCENT)
    for bay in bays:
        side = sides[bay.side]
        angle, length = accent_diagonal(bay.s1 - bay.s0, z1 - z0, ACCENT_W)
        ds, dz = length / 2 * math.cos(angle), length / 2 * math.sin(angle)
        sc = (bay.s0 + bay.s1) / 2
        up = (side.out[0], side.out[1], 0.0)
        for sign, depth in ((1, ACCENT_D), (-1, ACCENT_D - 2 * COPLANAR_SET)):
            out.append(sink.member(V.PIECE_JUNCTION, _at(side, sc - sign * ds, off, zc - dz),
                                   _at(side, sc + sign * ds, off, zc + dz), ACCENT_W, depth, finish=V.BRONZE, meta=meta,
                                   flags=LOCKED, up=up))
    return out


def _check(lower: F.Outline, upper: F.Outline, z0: float, z1: float) -> None:
    for name, outline in (("lower", lower), ("upper", upper)):
        if F.signed_area(outline) <= 0:
            raise ValueError("seoul_towerkit_junction: the %s outline isn't counter-clockwise" % name)
    if z1 - z0 != STOREY:
        raise ValueError("seoul_towerkit_junction: the storey %r to %r isn't MOONLIGHT's %r (deck bottom to deck top)"
                         % (z0, z1, STOREY))


def junction(sink: SK.Sink, lower: F.Outline, upper: F.Outline, z0: float, z1: float, *, accent: str) -> JunctionOut:
    _check(lower, upper, z0, z1)
    base = z0 - Z_DECK_BOT                           # MOONLIGHT's plan z 0 in the tower's z
    floor_deck, ceiling_deck = (z0, base + Z_LOWER), (base + Z_SOFFIT, z1)
    glazing = tuple(TL.inset(list(lower), V.JUNCTION_INSET))
    sides = _sides(glazing)
    bays = _bays(sides)
    band = B.band(sink, lower, z0, accent=accent)
    C.cap(sink, lower, glazing, z0, finish=V.STONE)
    C.cap(sink, upper, glazing, z1, soffit=True, finish=V.SOFFIT)
    parts = _decks(sink, glazing, [(floor_deck, DECK), (ceiling_deck, CEILING)])
    parts += _glazing(sink, sides, floor_deck[1], ceiling_deck[0])
    parts += _accents(sink, sides, bays, floor_deck[1], ceiling_deck[0])
    return JunctionOut(glazing, floor_deck, ceiling_deck, band, tuple(bays), parts)
