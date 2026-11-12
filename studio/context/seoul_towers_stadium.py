#!/usr/bin/env python3
"""The stadium's outer envelope as the towers keep out of it (brief 60, "NEEDLE through the stadium roof": no tower
mass enters the stadium; each tower stops at the roof's outer skin, the drum wall and the rig's clearance). Pure
Python 3 over a Stadium, which of(ctx) reads from the owners; the towers' builders reserve it as a keep-out and
seoul_towers_stadium_checks checks every Towers row against it.

Units: plan studs; z is above the street. Polygons are convex and counter-clockwise.

The volume is two parts:
- the drum: inside the drum's outer line (seoul_towers_drum_line.outer_line) from the street up to the roof's top skin
  (where the roof's plan doesn't reach, up to the drum's top, seoul_roof.drum_top);
- the roof: inside the roof's plan (seoul_roof_geom.Shell.inside) from its underside (S less seoul_roof.depth_max, the
  deepest member under S) up to its top skin (S plus seoul_roof_dims.skin_up()).

API
    Stadium(drum, roof_inside, deck, skin, depth, drum_top, street, ztop, box): drum the outer line's polygon;
        roof_inside (x, y) -> bool and deck (x, y) -> S the roof's shell; skin S to the top skin; depth S to the
        underside; drum_top the drum's top; street the drum volume's floor (seoul_roof_dims.STREET_Z); ztop the roof's
        highest top skin (over the stage's centre); box (x0, y0, x1, y1) a plan box holding the drum and the roof's
        plan (its outline at seoul_roof_dims.EDGE_SAMPLES per mouth).
    of(ctx) -> Stadium: the owners' values (above). It reads seoul_roof.inputs(ctx), so a tower spec's proud stone that
        calls it must do so lazily: the roof's inputs read the towers' specs.
    top(st, p) -> z or None: the roof's top skin over plan point p (None outside its plan).
    underside(st, p) -> z or None: the roof's underside over p (None outside its plan).
    ceiling(st, p) -> z: the drum volume's top over p: top(st, p), else st.drum_top.
    plan_depth(poly, p) -> studs: how far p lies inside a convex CCW polygon (negative outside).
    depth_in(st, p) -> studs: how far a point (x, y, z) lies inside the volume, the larger of its depths into the two
        parts (each the least of its plan depth and its heights over the floor and under the top; the roof's plan
        depth isn't measured, its heights only); 0 or less outside.
    strip_reach(poly, origin, normal, across, half) -> run or None: the least run q along the unit `normal` from
        `origin` at which the convex polygon meets the strip |(p - origin) . across| <= half (None when it doesn't).
    foot(st, origin, normal, across, half, q0, q1, tol) -> ((q, z), ...): the sloped foot of a straight strip (the
        strip above, from run q0 to q1) standing on the roof's top skin: stations by rising q, z the most the top skin
        reaches under the strip's width there (refined until no quarter point, CHORD_POINTS, stands more than tol
        over its chord), placed
        where the strip's middle line enters the roof's plan (bisected to tol) and wherever a chord sags more than tol
        under the top skin, held flat outside the roof's plan, never falling as q rises, and lifted by the largest sag
        found plus tol so no point of the strip stands under the top skin. () when no part of the strip lies in the
        roof's plan.

The suite: python3 studio/context/tests/seoul_towers_stadium_test.py
"""
from __future__ import annotations

import math
import sys
from pathlib import Path
from typing import Any, Callable, NamedTuple, Optional, Sequence

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_towers_drum_line as DL  # noqa: E402

Point2 = tuple[float, float]
Point3 = tuple[float, float, float]
CHORD_POINTS = (0.25, 0.5, 0.75)   # where a foot chord's sag is measured (its quarters: the top skin under the strip's
                                   # width is the most of several curves, so its sag needn't peak at the middle)


class Stadium(NamedTuple):
    drum: tuple[Point2, ...]
    roof_inside: Callable[[float, float], bool]
    deck: Callable[[float, float], float]
    skin: float
    depth: float
    drum_top: float
    street: float
    ztop: float
    box: tuple[float, float, float, float]


def of(ctx: Any) -> Stadium:
    import seoul_roof as roof   # lazily: the roof reads the towers' specs
    import seoul_roof_dims as dims

    ins = roof.inputs(ctx)
    shell = ins.shell
    drum = tuple(DL.outer_line(ctx))
    pts = list(drum) + list(shell.outline(dims.EDGE_SAMPLES))
    box = (min(p[0] for p in pts), min(p[1] for p in pts), max(p[0] for p in pts), max(p[1] for p in pts))
    return Stadium(drum, shell.inside, shell.height, dims.skin_up(), roof.depth_max(ins), roof.drum_top(ctx),
                   dims.STREET_Z, shell.params.centre_z + dims.skin_up(), box)


def top(st: Stadium, p: Point2) -> Optional[float]:
    return st.deck(p[0], p[1]) + st.skin if st.roof_inside(p[0], p[1]) else None


def underside(st: Stadium, p: Point2) -> Optional[float]:
    return st.deck(p[0], p[1]) - st.depth if st.roof_inside(p[0], p[1]) else None


def ceiling(st: Stadium, p: Point2) -> float:
    t = top(st, p)
    return st.drum_top if t is None else t


def plan_depth(poly: Sequence[Point2], p: Point2) -> float:
    best = math.inf
    n = len(poly)
    for k in range(n):
        a, b = poly[k], poly[(k + 1) % n]
        length = math.dist(a, b)
        best = min(best, ((b[0] - a[0]) * (p[1] - a[1]) - (b[1] - a[1]) * (p[0] - a[0])) / length)
    return best


def depth_in(st: Stadium, p: Point3) -> float:
    xy, z = (p[0], p[1]), p[2]
    drum = min(plan_depth(st.drum, xy), z - st.street, ceiling(st, xy) - z)
    t = top(st, xy)
    roof = -math.inf if t is None else min(z - (t - st.skin - st.depth), t - z)
    return max(drum, roof)


def _at(origin: Point2, normal: Point2, across: Point2, q: float, t: float) -> Point2:
    return (origin[0] + normal[0] * q + across[0] * t, origin[1] + normal[1] * q + across[1] * t)


def strip_reach(poly: Sequence[Point2], origin: Point2, normal: Point2, across: Point2, half: float
                ) -> Optional[float]:
    """The module docstring's strip_reach: the least run over the polygon's corners inside the strip and its edges'
    crossings of the strip's two sides (a linear function's least over the convex polygon cut to the strip)."""
    def q_t(p: Point2) -> tuple[float, float]:
        d = (p[0] - origin[0], p[1] - origin[1])
        return d[0] * normal[0] + d[1] * normal[1], d[0] * across[0] + d[1] * across[1]

    pts = [q_t(p) for p in poly]
    runs = [q for q, t in pts if abs(t) <= half]
    n = len(pts)
    for k in range(n):
        (qa, ta), (qb, tb) = pts[k], pts[(k + 1) % n]
        for side in (-half, half):
            if (ta - side) * (tb - side) < 0:
                runs.append(qa + (qb - qa) * (side - ta) / (tb - ta))
    return min(runs) if runs else None


def _across_max(st: Stadium, origin: Point2, normal: Point2, across: Point2, half: float, q: float, tol: float
                ) -> Optional[float]:
    """The highest top skin under the strip's width at run q (None where none of it lies in the roof's plan): its
    sides and middle, each half refined while its midpoint stands more than tol over the chord."""
    def h(t: float) -> Optional[float]:
        return top(st, _at(origin, normal, across, q, t))

    found = [v for v in (h(-half), h(0.0), h(half)) if v is not None]
    work = [(-half, 0.0), (0.0, half)]
    while work:
        a, b = work.pop()
        ha, hb, hm = h(a), h(b), h((a + b) / 2)
        if hm is None:
            continue
        found.append(hm)
        if b - a > tol and (ha is None or hb is None or hm > (ha + hb) / 2 + tol):
            work += [(a, (a + b) / 2), ((a + b) / 2, b)]
    return max(found) if found else None


def _enters(st: Stadium, origin: Point2, normal: Point2, across: Point2, half: float, q: float) -> bool:
    return any(st.roof_inside(*_at(origin, normal, across, q, t)) for t in (-half, 0.0, half))


def foot(st: Stadium, origin: Point2, normal: Point2, across: Point2, half: float, q0: float, q1: float, tol: float
         ) -> tuple[tuple[float, float], ...]:
    """The module docstring's foot."""
    def h(q: float) -> Optional[float]:
        return _across_max(st, origin, normal, across, half, q, tol)

    if not _enters(st, origin, normal, across, half, q1) and not _enters(st, origin, normal, across, half, q0):
        return ()
    lo, hi = q0, q1
    if not _enters(st, origin, normal, across, half, lo):
        if not _enters(st, origin, normal, across, half, hi):
            return ()
        while hi - lo > tol:
            mid = (lo + hi) / 2
            lo, hi = (lo, mid) if _enters(st, origin, normal, across, half, mid) else (mid, hi)
    start = hi if not _enters(st, origin, normal, across, half, q0) else q0
    stations = {start: h(start), q1: h(q1)}
    sag = 0.0
    work = [(start, q1)]
    while work:
        a, b = work.pop()
        za, zb = stations[a], stations[b]
        if za is None or zb is None:
            continue
        under = -math.inf
        for t in CHORD_POINTS:
            ht = h(a + (b - a) * t)
            if ht is not None:
                under = max(under, ht - (za + (zb - za) * t))
        mid = (a + b) / 2
        if under > tol and b - a > tol:
            stations[mid] = h(mid)
            work += [(a, mid), (mid, b)]
        else:
            sag = max(sag, under)
    out: list[tuple[float, float]] = []
    level = -math.inf
    for q in sorted(stations):
        z = stations[q]
        level = max(level, -math.inf if z is None else z)
        out.append((q, level))
    if start > q0:
        out.insert(0, (q0, out[0][1]))
    lift = sag + tol
    return tuple((q, z + lift) for q, z in out if z > -math.inf)
