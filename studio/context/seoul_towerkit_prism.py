#!/usr/bin/env python3
"""The shared tower kit's plan prisms (brief 60; the collar's stone): a solid that is a convex plan polygon standing
between two heights, cut by convex regions (openings, deck holes) and written as level slabs. Pure Python 3, stdlib
plus the kit modules (seoul_towerkit_cap's convex pieces and triangles, seoul_towerkit_eave.slab_polygon).

Units: plan studs; z is above the street. Polygons are convex and counter-clockwise.

API
    Solid(poly, z0, z1, finish, meta): a prism, poly from z0 to z1, written in `finish` with Meta index `meta`.
    Region(poly, z0, z1): a convex plan polygon from z0 to z1 taken out of the solids.
    ccw(poly) -> Outline: poly counter-clockwise.
    overlaps(p, q) -> bool: whether two convex polygons share an area (touching along an edge or at a point doesn't
        count).
    width(poly) -> float: a convex polygon's least width (over its edges, the farthest point from the edge's line).
    clip(solids, regions, only=None) -> list[Solid]: the solids less every region (only the solids whose meta is
        `only`, when given). A solid a region reaches in plan and height is cut in height at the region's ends and,
        between them, into the convex pieces of its plan outside the region (seoul_towerkit_cap.pieces, their straight
        vertices dropped); a piece thinner than a part can be (seoul_towers_rows.MIN_LEG) is dropped, as no part can
        hold it. A solid a region doesn't reach is kept whole.
    write(sink, piece, solid, *, flags="") -> list[int]: the solid as parts carrying `flags`: its plan (a triangle or
        quad, else cut into triangles by seoul_towerkit_cap.triangles) as level slabs from z0 to z1
        (seoul_towerkit_eave.slab_polygon: a rectangle one box, a right triangle one wedge).

The suite: python3 studio/context/tests/seoul_towerkit_prism_test.py
"""
from __future__ import annotations

import math
import sys
from dataclasses import dataclass, replace
from pathlib import Path
from typing import Optional, Sequence

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_towerkit_cap as CP  # noqa: E402
import seoul_towerkit_eave as E  # noqa: E402
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_sink as SK  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402

TOL = 1e-6        # studs: float agreement
QUAD = 4


@dataclass(frozen=True)
class Solid:
    poly: F.Outline
    z0: float
    z1: float
    finish: str
    meta: int


@dataclass(frozen=True)
class Region:
    poly: F.Outline
    z0: float
    z1: float


def _side(p: F.Point2, a: F.Point2, b: F.Point2) -> float:
    """p's signed distance left of the line a -> b."""
    length = math.dist(a, b)
    return ((b[0] - a[0]) * (p[1] - a[1]) - (b[1] - a[1]) * (p[0] - a[0])) / length


def ccw(poly: Sequence[F.Point2]) -> F.Outline:
    out = tuple(poly)
    return out if F.signed_area(out) > 0 else out[::-1]


def overlaps(p: F.Outline, q: F.Outline) -> bool:
    """Whether two convex polygons share an area (module docstring)."""
    for poly in (p, q):
        for i in range(len(poly)):
            a, b = poly[i], poly[(i + 1) % len(poly)]
            length = math.dist(a, b)
            if length <= TOL:
                continue
            n = ((b[1] - a[1]) / length, (a[0] - b[0]) / length)
            pp = [x[0] * n[0] + x[1] * n[1] for x in p]
            qq = [x[0] * n[0] + x[1] * n[1] for x in q]
            if max(pp) <= min(qq) + TOL or max(qq) <= min(pp) + TOL:
                return False
    return True


def width(poly: F.Outline) -> float:
    """A convex polygon's least width (module docstring)."""
    best = math.inf
    for i in range(len(poly)):
        a, b = poly[i], poly[(i + 1) % len(poly)]
        if math.dist(a, b) > TOL:
            best = min(best, max(abs(_side(p, a, b)) for p in poly))
    return best


def _tidy(poly: Sequence[F.Point2]) -> F.Outline:
    """A clipped polygon without its straight vertices (seoul_towerkit_cap.pieces wants every vertex turning)."""
    pts = list(poly)
    k = 0
    while k < len(pts) and len(pts) > F.MIN_POINTS:
        a, b, c = pts[k - 1], pts[k], pts[(k + 1) % len(pts)]
        if math.dist(a, c) <= TOL or abs(_side(b, a, c)) <= TOL:
            pts.pop(k)
        else:
            k += 1
    return tuple(pts)


def clip(solids: Sequence[Solid], regions: Sequence[Region], only: Optional[int] = None) -> list[Solid]:
    """The solids less every region (module docstring)."""
    out = list(solids)
    for r in regions:
        nxt = []
        for sd in out:
            if (only is not None and sd.meta != only) or r.z0 >= sd.z1 - TOL or r.z1 <= sd.z0 + TOL \
                    or not overlaps(sd.poly, r.poly):
                nxt.append(sd)
                continue
            lo, hi = max(sd.z0, r.z0), min(sd.z1, r.z1)
            if lo - sd.z0 > TOL:
                nxt.append(replace(sd, z1=lo))
            if sd.z1 - hi > TOL:
                nxt.append(replace(sd, z0=hi))
            for piece in CP.pieces(sd.poly, r.poly):
                piece = _tidy(piece)
                if len(piece) >= F.MIN_POINTS and width(piece) >= TR.MIN_LEG:
                    nxt.append(replace(sd, poly=piece, z0=lo, z1=hi))
        out = nxt
    return out


def write(sink: SK.Sink, piece: str, sd: Solid, *, flags: str = "") -> list[int]:
    """The solid as parts (module docstring)."""
    polys: list[Sequence[F.Point2]] = [sd.poly] if len(sd.poly) <= QUAD else list(CP.triangles(sd.poly))
    out = []
    for poly in polys:
        cx = sum(p[0] for p in poly) / len(poly)
        cy = sum(p[1] for p in poly) / len(poly)
        out += E.slab_polygon(sink, piece, [(p[0], p[1], sd.z0) for p in poly], sd.z1 - sd.z0, (cx, cy, sd.z1),
                              finish=sd.finish, meta=sd.meta, flags=flags)
    return out
