#!/usr/bin/env python3
"""The shared tower kit's planter (brief 60 item 8's planted ledge; brief 42 answer 71's layering): a planted bed on a
stone ledge, for SKY GATE's ledge at the opening's foot and the terrace on a collar's top. Writes through a
seoul_towerkit_sink.Sink (piece PIECE_PLANTER). Pure Python 3, stdlib plus the kit modules and seoul_towers_layout's
plates.

Units: plan studs; z is above the street. Outlines are convex and counter-clockwise.

What it builds, with the lawn's top at z (the caller stands the stone's foot, z - PLANTER_H, on its deck or collar top)
- the stone (STONE, structural): the bed's plan from z - PLANTER_H up to z - LAWN_H, so the ledge's edge stands a
  guard's height with the lawn;
- the lawn (LAWN, structural) on the stone, LAWN_INSET in from each of the stone's edges (the stone's rim shows round
  it), LAWN_H thick, from z - LAWN_H to z;
- the shrubs (FOLIAGE, decor and structural), SHRUB_W square and SHRUB_H tall, standing on the lawn in rows, SHRUBS
  evenly along each row at (i + 1/2) / SHRUBS: a solid bed has one row through the lawn's centroid along the outline's
  longest side, as far as the lawn reaches with each shrub's corners inside it; a ring has a row along each side of its
  middle line (the outline inset by depth / 2), turned with that side.
The bed: a ring `depth` wide in from the outline when the outline inset by depth keeps every side (each at least
MIN_SIZE and running its own way); the whole outline when depth reaches half the outline's least width (its
narrowest extent square to a side). A depth between the two raises ValueError, as does an outline that isn't convex
and counter-clockwise, or a shrub whose corners would leave the lawn.

API
    planter(sink, outline, z, *, depth) -> list[int]: the Parts indices, stone then lawn then shrubs.
    ROLE_STONE, ROLE_LAWN, ROLE_SHRUB: the Meta roles and components.

The suite: python3 studio/context/tests/seoul_towerkit_planter_test.py
"""
from __future__ import annotations

import math
import sys
from pathlib import Path
from typing import Any, Optional

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_rows as SR  # noqa: E402
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_sink as SK  # noqa: E402
import seoul_towerkit_values as V  # noqa: E402
import seoul_towers_layout as TL  # noqa: E402

ROLE_STONE = "planter_stone"
ROLE_LAWN = "planter_lawn"
ROLE_SHRUB = "planter_shrub"
SOLID = SR.FLAG_STRUCTURAL
SHRUB = SR.FLAG_DECOR + SR.FLAG_STRUCTURAL   # a shrub: no collision, locked as planting is
HALF = 0.5
EPS = TL.EPS                   # studs: geometry agreement (seoul_towers_layout's)


class _PieceRows:
    """seoul_towers_layout's plate writer: its box and wedge calls go through the sink as PIECE_PLANTER (the sink
    picks the chunk, so a model argument is never passed on)."""

    def __init__(self, sink: SK.Sink) -> None:
        self.sink = sink

    def box(self, *args: Any, **kw: Any) -> int:
        return self.sink.box(V.PIECE_PLANTER, *args, **kw)

    def wedge(self, *args: Any, **kw: Any) -> int:
        return self.sink.wedge(V.PIECE_PLANTER, *args, **kw)


# ---------------------------------------------------------------------------------------------------- pure geometry
def _side(outline: F.Outline, k: int) -> tuple[F.Point2, F.Point2, float]:
    """Side k's first vertex, unit direction and length."""
    a, b = outline[k], outline[(k + 1) % len(outline)]
    n = math.hypot(b[0] - a[0], b[1] - a[1])
    return a, ((b[0] - a[0]) / n, (b[1] - a[1]) / n), n


def _inward(a: F.Point2, t: F.Point2, p: F.Point2) -> float:
    """p's distance inside the side through a along t (CCW: the inside is on the left)."""
    return t[0] * (p[1] - a[1]) - t[1] * (p[0] - a[0])


def _check_convex(outline: F.Outline) -> None:
    n = len(outline)
    if n < 3 or any(_side(outline, k)[2] < V.MIN_SIZE for k in range(n)):
        raise ValueError("seoul_towerkit_planter: the outline needs 3 or more sides of at least MIN_SIZE")
    for k in range(n):
        a, t, _ = _side(outline, k)
        if any(_inward(a, t, p) < -EPS for p in outline):
            raise ValueError("seoul_towerkit_planter: the outline isn't convex and counter-clockwise (side %d)" % k)


def least_width(outline: F.Outline) -> float:
    """The outline's narrowest extent square to one of its sides."""
    return min(max(_inward(*_side(outline, k)[:2], p) for p in outline) for k in range(len(outline)))


def _inset(outline: F.Outline, d: float) -> Optional[F.Outline]:
    """outline inset by d (outset when d < 0), or None when a side would vanish or turn round."""
    out = tuple(TL.inset(list(outline), d))
    for k in range(len(outline)):
        _, t, _ = _side(outline, k)
        a, b = out[k], out[(k + 1) % len(out)]
        along = (b[0] - a[0]) * t[0] + (b[1] - a[1]) * t[1]
        if along < V.MIN_SIZE:
            return None
    return out


def _longest(outline: F.Outline) -> F.Point2:
    return max((_side(outline, k) for k in range(len(outline))), key=lambda s: s[2])[1]


def _yaw(t: F.Point2) -> float:
    return math.degrees(math.atan2(t[1], t[0]))


def _centroid(outline: F.Outline) -> F.Point2:
    a = cx = cy = 0.0
    for k in range(len(outline)):
        (x0, y0), (x1, y1) = outline[k], outline[(k + 1) % len(outline)]
        c = x0 * y1 - x1 * y0
        a, cx, cy = a + c, cx + (x0 + x1) * c, cy + (y0 + y1) * c
    return cx / (3 * a), cy / (3 * a)


def _reach(lawn: F.Outline, c: F.Point2, t: F.Point2, margin: float) -> tuple[float, float]:
    """The span (s0, s1) of c + s t that stays margin inside every side of the convex lawn."""
    lo, hi = -math.inf, math.inf
    for k in range(len(lawn)):
        a, e, _ = _side(lawn, k)
        rate, base = e[0] * t[1] - e[1] * t[0], _inward(a, e, c) - margin
        if abs(rate) < EPS:
            if base < 0:
                return 0.0, 0.0
            continue
        s = -base / rate
        lo, hi = (max(lo, s), hi) if rate > 0 else (lo, min(hi, s))
    return lo, hi


def _row(a: F.Point2, t: F.Point2, s0: float, s1: float) -> list[tuple[F.Point2, float]]:
    """SHRUBS shrub centres evenly along a + s t, s0 to s1, each with the row's yaw."""
    yaw = _yaw(t)
    out = []
    for i in range(V.SHRUBS):
        s = s0 + (s1 - s0) * (i + HALF) / V.SHRUBS
        out.append(((a[0] + t[0] * s, a[1] + t[1] * s), yaw))
    return out


def shrub_spots(outline: F.Outline, inner: Optional[F.Outline], lawn: F.Outline,
                depth: float) -> list[tuple[F.Point2, float]]:
    """The shrubs' plan centres and yaws (module docstring's rows)."""
    if inner is None:
        t = _longest(outline)
        c = _centroid(lawn)
        s0, s1 = _reach(lawn, c, t, V.SHRUB_W * HALF * math.sqrt(2))
        return _row(c, t, s0, s1)
    mid = _inset(outline, depth * HALF)
    if mid is None:
        raise ValueError("seoul_towerkit_planter: the ring's middle line loses a side")
    out = []
    for k in range(len(mid)):
        a, t, n = _side(mid, k)
        out += _row(a, t, 0.0, n)
    return out


def _corners(c: F.Point2, yaw: float) -> list[F.Point2]:
    u = (math.cos(math.radians(yaw)) * V.SHRUB_W * HALF, math.sin(math.radians(yaw)) * V.SHRUB_W * HALF)
    v = (-u[1], u[0])
    return [(c[0] + su * u[0] + sv * v[0], c[1] + su * u[1] + sv * v[1]) for su in (-1, 1) for sv in (-1, 1)]


# ---------------------------------------------------------------------------------------------------- the writes
def _bed(outline: F.Outline, depth: float) -> Optional[F.Outline]:
    """The ring's inner outline, or None for a solid bed (module docstring)."""
    if depth <= 0:
        raise ValueError("seoul_towerkit_planter: depth must be positive, got %r" % (depth,))
    if depth >= least_width(outline) * HALF:
        return None
    inner = _inset(outline, depth)
    if inner is None:
        raise ValueError("seoul_towerkit_planter: depth %r loses a side of the outline but doesn't fill it (half its "
                         "least width is %r)" % (depth, least_width(outline) * HALF))
    return inner


def planter(sink: SK.Sink, outline: F.Outline, z: float, *, depth: float) -> list[int]:
    """The planted bed round outline, its lawn's top at z (module docstring)."""
    _check_convex(outline)
    inner = _bed(outline, depth)
    lawn = _inset(outline, V.LAWN_INSET)
    lawn_inner = None if inner is None else _inset(inner, -V.LAWN_INSET)
    if lawn is None or (inner is not None and lawn_inner is None):
        raise ValueError("seoul_towerkit_planter: the lawn loses a side LAWN_INSET in from the stone")
    top = z
    stone_top = top - V.LAWN_H
    spots = shrub_spots(outline, inner, lawn, depth)
    lawn_rings = [list(lawn)] + ([] if lawn_inner is None else [list(lawn_inner)])
    for c, yaw in spots:
        if not all(TL.contains(lawn_rings, p) for p in _corners(c, yaw)):
            raise ValueError("seoul_towerkit_planter: a shrub at %r leaves the lawn (the bed is too narrow)" % (c,))
    rows, yaw = _PieceRows(sink), _yaw(_longest(outline))
    stone = sink.meta(ROLE_STONE, ROLE_STONE)
    rings = [list(outline)] + ([] if inner is None else [list(inner)])
    out = TL.region_plate(rows, rings, top - V.PLANTER_H, stone_top, yaw, finish=V.STONE, meta=stone, flags=SOLID)
    grass = sink.meta(ROLE_LAWN, ROLE_LAWN)
    out += TL.region_plate(rows, lawn_rings, stone_top, top, yaw, finish=V.LAWN, meta=grass, flags=SOLID)
    shrub = sink.meta(ROLE_SHRUB, ROLE_SHRUB)
    for (x, y), turn in spots:
        out.append(sink.box(V.PIECE_PLANTER, x, y, top + V.SHRUB_H * HALF, V.SHRUB_W, V.SHRUB_W, V.SHRUB_H, turn,
                            finish=V.FOLIAGE, meta=shrub, flags=SHRUB))
    return out
