#!/usr/bin/env python3
"""The towers' sky floors' plan geometry (brief 42, s4): the layout's and the view's helpers under the sky module's
short names, and the pure polygon and member helpers seoul_towers_sky's parts share. Pure Python.

    ray_hit(poly, p, d): the distance from p along unit d to the polygon's boundary, or None
    _poly_gap(a, b): the plan gap between two convex polygons (0 when they touch or overlap)
    _poly_gap_at_least(a, b, need): _poly_gap(a, b) >= need, polygons whose boxes stand far apart left unmeasured
    _corner_extend(a, b, c, w), _ring_member(rows, a, b, ext, w, z0, z1, kw): a closed ring's mitred members
    _strip_poly(fl, face, along, a0, a1, d0, d1): the plan quad of a strip along a core face
The suite: python3 studio/context/tests/seoul_towers_sky_test.py
"""
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_towers_layout as LY  # noqa: E402
import seoul_towers_sky_view as SV  # noqa: E402
from seoul_towers_sky_values import (  # noqa: E402
    EPS)

GAP_MARGIN = 1e-6   # studs: _poly_gap_at_least measures polygons whose boxes come within need and this of each other


inset, clip, inside, ccw, hull = LY.inset, LY.clip, LY.inside, LY.ccw, LY.hull
_sub, _add, _dot, _len, _unit = SV.sub, SV.add, SV.dot, SV.norm, SV.unit
_bearing, _yaw_facing, _angle_gap, _rect_poly, _cyl = SV.bearing, SV.yaw_facing, SV.angle_gap, SV.rect_poly, SV.cyl
plate, box_at, facing, poly_dist = LY.plate, LY.box_at, LY.facing, LY.poly_dist


def ray_hit(poly, p, d):
    """The distance from p along unit d to the polygon's boundary (the nearest crossing ahead), or None."""
    best = None
    n = len(poly)
    for k in range(n):
        a, b = poly[k], poly[(k + 1) % n]
        e = _sub(b, a)
        den = d[0] * (-e[1]) + d[1] * e[0]
        if abs(den) < EPS:
            continue
        r = _sub(a, p)
        s = (r[0] * (-e[1]) + r[1] * e[0]) / den
        t = (d[0] * r[1] - d[1] * r[0]) / den
        if s > EPS and -EPS <= t <= 1 + EPS and (best is None or s < best):
            best = s
    return best


def _corner_extend(a, b, c, w):
    """How far a member of width w along a-b runs past b so its outer edge meets the next member's (b-c) outer
    edge: w / 2 * tan(turn / 2)."""
    t1, t2 = _unit(_sub(b, a)), _unit(_sub(c, b))
    turn = math.acos(max(-1.0, min(1.0, _dot(t1, t2))))
    return w / 2 * math.tan(turn / 2)


def _ring_member(rows, a, b, ext, w, z0, z1, kw):
    t = _unit(_sub(b, a))
    p, q = _add(a, t, -ext[0]), _add(b, t, ext[1])
    return box_at(rows, _add(p, _sub(q, p), 0.5), t, _len(_sub(q, p)), w, z0, z1, **kw)


def _poly_gap(a, b):
    """The plan gap between two convex polygons (0 when they touch or overlap)."""
    ca, cb = ccw(a), ccw(b)
    if LY.overlap(ca, cb, 0.0):
        return 0.0
    return min(min(poly_dist(cb, p) for p in a), min(poly_dist(ca, p) for p in b))


def _box(poly):
    return (min(p[0] for p in poly), min(p[1] for p in poly), max(p[0] for p in poly), max(p[1] for p in poly))


def _poly_gap_at_least(a, b, need):
    """Whether _poly_gap(a, b) >= need: always for need <= 0 (a gap is never negative), and without measuring when the
    two polygons' boxes stand more than need (and GAP_MARGIN) apart, since their gap is at least that far."""
    if need <= 0:
        return True
    ba, bb = _box(a), _box(b)
    reach = need + GAP_MARGIN
    if ba[0] - bb[2] > reach or bb[0] - ba[2] > reach or ba[1] - bb[3] > reach or bb[1] - ba[3] > reach:
        return True
    return _poly_gap(a, b) >= need


def _strip_poly(fl, face, along, a0, a1, d0, d1):
    """The plan quad of a face strip from a0 to a1 along the face (about `along`) and d0 to d1 out from it."""
    n, c, t, _ = fl.faces()[face]
    o = _add(c, t, along)
    return [_add(_add(o, t, a0), n, d0), _add(_add(o, t, a1), n, d0), _add(_add(o, t, a1), n, d1),
            _add(_add(o, t, a0), n, d1)]
