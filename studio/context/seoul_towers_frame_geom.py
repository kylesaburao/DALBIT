#!/usr/bin/env python3
"""The towers' megaframes' plan geometry (brief 42, s4): the pure point, polygon and member-row helpers
seoul_towers_frame's writer and checks share. Pure Python.

    _radial(centre, p): the plan unit vector from centre out through p (z 0)
    _offset(tower, spec, polys, verts, span): a tower's node offset from its loft (seoul_towers_frame's FRAME_CLEAR)
    _outside_by(p, poly): signed plan distance of p outside a polygon (negative inside)
    _seg_poly_dist(a, b, poly): plan distance from segment ab to a polygon (0 when they meet)
    _ends(row): a member row's two end centres
    _toward(p, q, f): the point f of the way from p to q
The suite: python3 studio/context/tests/seoul_towers_frame_test.py
"""
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_rows as SR  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402
from seoul_towers_frame_values import (  # noqa: E402
    COLLAR_PROUD, COLLAR_SPAN, FACADE_OUT, FRAME_CLEAR, SIZE_KEYS)


# ---------------------------------------------------------------------------------------------------- geometry
def _flat_unit(v):
    return TR.unit((v[0], v[1], 0.0), "frame radial")


def _radial(centre, p):
    return _flat_unit((p[0] - centre[0], p[1] - centre[1]))


def _facet_angle(centre, polys, verts):
    """The largest angle between a frame vertex's radial and either loft facet beside it, over every level's
    polygon (radians)."""
    worst, c = 0.0, centre
    for pts in polys:
        n = len(pts)
        for k in verts:
            r = _radial(c, pts[k])
            for a, b in ((pts[k - 1], pts[k]), (pts[k], pts[(k + 1) % n])):
                e = _flat_unit((b[0] - a[0], b[1] - a[1]))
                normal = (e[1], -e[0], 0.0)
                if TR.dot(normal, r) < 0:
                    normal = TR.scale(normal, -1)
                worst = max(worst, math.acos(max(-1.0, min(1.0, TR.dot(normal, r)))))
    return worst


def _offset(tower, spec, polys, verts, span):
    """The tower's node offset from the loft: the deepest collar and widest member clear the facade's outer line by
    FRAME_CLEAR at the steepest facet of the levels' polygons, plus the sag of a straight member over `span` loft
    facets (round the first level's widest radius)."""
    sizes = [spec[k] for k in SIZE_KEYS if k in spec]
    w = COLLAR_SPAN * max(s[0] for s in sizes)
    half_d = max(s[1] for s in sizes) / 2 + COLLAR_PROUD
    theta = _facet_angle(tower["centre"], polys, verts)
    r = max(math.hypot(p[0] - tower["centre"][0], p[1] - tower["centre"][1]) for p in polys[0])
    sag = r * (1 - math.cos(math.pi * span / tower["sides"])) if span > 1 else 0.0
    return (FACADE_OUT + FRAME_CLEAR + half_d) / math.cos(theta) + w / 2 * math.tan(theta) + sag


def _seg_dist(p, a, b):
    ab = (b[0] - a[0], b[1] - a[1])
    L2 = ab[0] * ab[0] + ab[1] * ab[1]
    t = 0.0 if L2 == 0 else max(0.0, min(1.0, ((p[0] - a[0]) * ab[0] + (p[1] - a[1]) * ab[1]) / L2))
    return math.hypot(p[0] - a[0] - ab[0] * t, p[1] - a[1] - ab[1] * t)


def _inside(p, poly):
    hit = False
    n = len(poly)
    for i in range(n):
        a, b = poly[i], poly[(i + 1) % n]
        if (a[1] > p[1]) != (b[1] > p[1]):
            x = a[0] + (p[1] - a[1]) * (b[0] - a[0]) / (b[1] - a[1])
            if p[0] < x:
                hit = not hit
    return hit


def _outside_by(p, poly):
    """Signed plan distance of p outside a polygon (negative inside)."""
    d = min(_seg_dist(p, poly[i], poly[(i + 1) % len(poly)]) for i in range(len(poly)))
    return -d if _inside(p, poly) else d


def _segments_cross(a, b, c, d):
    def orient(p, q, r):
        return (q[0] - p[0]) * (r[1] - p[1]) - (q[1] - p[1]) * (r[0] - p[0])
    return (orient(a, b, c) * orient(a, b, d) < 0) and (orient(c, d, a) * orient(c, d, b) < 0)


def _seg_poly_dist(a, b, poly):
    """Plan distance from segment ab to a polygon (0 when they meet)."""
    if _inside(a, poly) or _inside(b, poly):
        return 0.0
    n = len(poly)
    best = math.inf
    for i in range(n):
        c, d = poly[i], poly[(i + 1) % n]
        if _segments_cross(a, b, c, d):
            return 0.0
        best = min(best, _seg_dist(c, a, b), _seg_dist(d, a, b), _seg_dist(a, c, d), _seg_dist(b, c, d))
    return best


def _ends(row):
    """A member row's two end centres (along its local X)."""
    c = SR.COLUMNS[SR.KEY_PARTS]
    get = dict(zip(c, row))
    x, _, _ = TR.axes(get["yaw"], get["pitch"], get["roll"])
    mid = (get["cx"], get["cy"], get["cz"])
    return TR.add(mid, TR.scale(x, -get["sx"] / 2)), TR.add(mid, TR.scale(x, get["sx"] / 2))



def _toward(p, q, f):
    return tuple(a + (b - a) * f for a, b in zip(p, q))
