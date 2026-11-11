#!/usr/bin/env python3
"""The shared tower kit's cap (brief 60 items 6 to 8; docs/detail-notes/60-towers/kit.md "Pieces" 6): the horizontal
stone where a block steps in (GUST's turns, SKY GATE's setback), a tier steps (NEEDLE's crown), or an opening shows an
underside or reveal (SKY GATE's lintel and legs). Pure Python 3, stdlib plus the kit modules; writes through a
seoul_towerkit_sink.Sink (piece PIECE_CAP), in the finish the caller gives, CAP_T thick (Kit.SeoulTowerKit.CAP_T).

Units: plan studs; z is above the street. Outlines are counter-clockwise and convex.

The region is `outer` less `inner`. The outlines need not nest: GUST's blocks turn 30 degrees, so the upper block
overhangs the lower at its corners and the region may be non-convex or in several pieces. It is cut into disjoint
convex pieces by peeling inner's half-planes off outer one at a time (piece j: outer, outside inner's edge j, inside
its edges before j), so the pieces never overlap and their areas sum to area(outer) - area(outer and inner). Each
piece is a level slab through seoul_towerkit_eave.slab_polygon: a rectangle one box, a right triangle one wedge, any
other triangle two; a piece of more than four points is cut into triangles by ears, the fattest ear first. Every
part is structure, locked (FLAGS: seoul_rows.FLAG_STRUCTURAL).

API
    cap(sink, outer, inner, z, *, soffit=False, finish) -> list[int]: the stone covering `outer` less `inner` (None:
        all of outer), sitting on z (from z to z + CAP_T); with soffit, hanging below z (from z - CAP_T to z: an
        underside, its top face at z), the ruled heights the junction reads. finish is the piece's role (STONE on a
        block top, SOFFIT on a soffit, FIN on a pilaster's top).
        Returns the Parts indices ([] when inner covers outer). ValueError for an outline that isn't convex and
        counter-clockwise, or a piece thinner than a part can be (seoul_towers_rows.MIN_LEG).
    pieces(outer, inner) -> list[Outline]: the disjoint convex pieces above, counter-clockwise (pure; the tests, the
        face query and the collar read it).
    triangles(poly) -> list of triangles: a convex polygon cut into triangles by ears, the fattest ear first (pure).

The suite: python3 studio/context/tests/seoul_towerkit_cap_test.py
"""
from __future__ import annotations

import sys
from pathlib import Path
from typing import Optional, Sequence

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_rows as SR  # noqa: E402
import seoul_towerkit_eave as E  # noqa: E402
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_sink as SK  # noqa: E402
import seoul_towerkit_values as V  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402

CAP_T = V.CAP_T             # the cap's thickness (Kit.SeoulTowerKit, the cap sub-block)
COMPONENT_CAP = "cap_stone"
FLAGS = SR.FLAG_STRUCTURAL  # stone is structure, locked
QUAD = 4
SAME = 1e-9                 # studs: clipped points closer than this are one point (float noise, not a size)
MODULE = "seoul_towerkit_cap"


def _side(a: F.Point2, b: F.Point2, p: F.Point2) -> float:
    """Positive when p is left of a -> b (inside a counter-clockwise outline's edge)."""
    return (b[0] - a[0]) * (p[1] - a[1]) - (b[1] - a[1]) * (p[0] - a[0])


def _clip(poly: list[F.Point2], a: F.Point2, b: F.Point2, keep_left: bool) -> list[F.Point2]:
    """poly cut to the side of line a -> b (left, or right), Sutherland-Hodgman."""
    sign = 1.0 if keep_left else -1.0
    out: list[F.Point2] = []
    for i, p in enumerate(poly):
        q = poly[(i + 1) % len(poly)]
        sp, sq = sign * _side(a, b, p), sign * _side(a, b, q)
        if sp >= 0:
            out.append(p)
        if (sp >= 0) != (sq >= 0):
            t = sp / (sp - sq)
            out.append((p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t))
    return out


def _clean(poly: list[F.Point2]) -> list[F.Point2]:
    out: list[F.Point2] = []
    for p in poly:
        if len(out) == 0 or abs(p[0] - out[-1][0]) > SAME or abs(p[1] - out[-1][1]) > SAME:
            out.append(p)
    while len(out) > 1 and abs(out[0][0] - out[-1][0]) <= SAME and abs(out[0][1] - out[-1][1]) <= SAME:
        out.pop()
    return out


def _check(name: str, outline: F.Outline) -> None:
    n = len(outline)
    ok = n >= F.MIN_POINTS and F.signed_area(outline) > 0
    ok = ok and all(_side(outline[i - 1], outline[i], outline[(i + 1) % n]) > 0 for i in range(n))
    if not ok:
        raise ValueError("%s.cap: %s isn't a convex counter-clockwise outline" % (MODULE, name))


def pieces(outer: F.Outline, inner: Optional[F.Outline]) -> list[F.Outline]:
    """outer less inner as disjoint convex pieces (module docstring)."""
    _check("outer", outer)
    if inner is None:
        return [tuple(outer)]
    _check("inner", inner)
    out = []
    rest = list(outer)
    n = len(inner)
    for j in range(n):
        a, b = inner[j], inner[(j + 1) % n]
        piece = _clean(_clip(rest, a, b, keep_left=False))
        if len(piece) >= F.MIN_POINTS and F.signed_area(tuple(piece)) > 0:
            out.append(tuple(piece))
        rest = _clean(_clip(rest, a, b, keep_left=True))
        if len(rest) < F.MIN_POINTS:
            break
    return out


def _height(a: F.Point2, b: F.Point2, c: F.Point2) -> float:
    """The triangle's smallest altitude (its thinness)."""
    return _width((a, b, c))


def _width(poly: Sequence[F.Point2]) -> float:
    """A convex polygon's width: over its edges, the least of the farthest point's distance from the edge's line."""
    n = len(poly)
    best = float("inf")
    for i in range(n):
        a, b = poly[i], poly[(i + 1) % n]
        span = max(abs(b[0] - a[0]), abs(b[1] - a[1]))
        if span <= SAME:
            continue
        length = ((b[0] - a[0]) ** 2 + (b[1] - a[1]) ** 2) ** 0.5
        best = min(best, max(abs(_side(a, b, p)) for p in poly) / length)
    return best


def triangles(poly: Sequence[F.Point2]) -> list[tuple[F.Point2, F.Point2, F.Point2]]:
    """A convex polygon cut into triangles by ears, the fattest ear first."""
    ring = list(poly)
    out = []
    while len(ring) > F.MIN_POINTS:
        k = max(range(len(ring)), key=lambda i: _height(ring[i - 1], ring[i], ring[(i + 1) % len(ring)]))
        out.append((ring[k - 1], ring[k], ring[(k + 1) % len(ring)]))
        ring.pop(k)
    out.append((ring[0], ring[1], ring[2]))
    return out


def cap(sink: SK.Sink, outer: F.Outline, inner: Optional[F.Outline], z: float, *, soffit: bool = False,
        finish: str) -> list[int]:
    """The cap stone (module docstring)."""
    meta = sink.meta(V.PIECE_CAP, COMPONENT_CAP)
    up = -CAP_T if soffit else CAP_T
    out: list[int] = []
    for piece in pieces(outer, inner):
        if _width(piece) < TR.MIN_LEG:
            raise ValueError("%s.cap: a piece of the region is thinner than %r studs: %r" % (MODULE, TR.MIN_LEG, piece))
        polys: list[Sequence[F.Point2]] = [piece] if len(piece) <= QUAD else list(triangles(piece))
        for poly in polys:
            cx = sum(p[0] for p in poly) / len(poly)
            cy = sum(p[1] for p in poly) / len(poly)
            pts = [(p[0], p[1], z) for p in poly]
            out += E.slab_polygon(sink, V.PIECE_CAP, pts, CAP_T, (cx, cy, z + up), finish=finish, meta=meta,
                                  flags=FLAGS)
    return out
