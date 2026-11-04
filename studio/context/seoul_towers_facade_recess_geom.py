#!/usr/bin/env python3
"""Plan geometry for the towers' facade recesses (seoul_towers_facade_recess, brief 42, s4): pure functions on plan
points (x, y) and polygons (lists of points, CCW unless said).

API
    p3(p, z), lerp2(a, b, t), left(p, q) (the unit left normal of p -> q), box(c, u, w, depth, normal) (a plan
    rectangle), overlap(pa, pb, tol) (two convex polygons overlap by more than tol), inside(p, poly), between(solid,
    line) (the regions inside solid and outside line), ears(poly) (a simple polygon's triangles)
"""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import seoul_towers_rows as TR  # noqa: E402

SAT_EPS = 1e-9         # a separating axis, cross product or turn smaller than this is none


def p3(p, z):
    return (p[0], p[1], z)


def lerp2(a, b, t):
    return a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t


def left(p, q):
    """The unit left normal of p -> q (into the solid on a CCW outline)."""
    dx, dy = q[0] - p[0], q[1] - p[1]
    ln = math.hypot(dx, dy)
    return -dy / ln, dx / ln


def box(c, u, w, depth, normal):
    """A plan rectangle: centre c, w along unit u, depth along unit normal."""
    return [(c[0] + u[0] * a * w / 2 + normal[0] * b * depth / 2, c[1] + u[1] * a * w / 2 + normal[1] * b * depth / 2)
            for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]


def overlap(pa, pb, tol):
    """Two convex plan polygons overlap by more than tol (separating axes)."""
    for poly in (pa, pb):
        for i, p in enumerate(poly):
            q = poly[(i + 1) % len(poly)]
            ax = (q[1] - p[1], p[0] - q[0])
            ln = math.hypot(*ax)
            if ln < SAT_EPS:
                continue
            ax = (ax[0] / ln, ax[1] / ln)
            ra = [x[0] * ax[0] + x[1] * ax[1] for x in pa]
            rb = [x[0] * ax[0] + x[1] * ax[1] for x in pb]
            if min(ra) >= max(rb) - tol or min(rb) >= max(ra) - tol:
                return False
    return True


def inside(p, poly):
    """Point in a simple polygon (crossings)."""
    hit = False
    for i, a in enumerate(poly):
        b = poly[(i + 1) % len(poly)]
        if (a[1] > p[1]) != (b[1] > p[1]):
            x = a[0] + (p[1] - a[1]) * (b[0] - a[0]) / (b[1] - a[1])
            hit = hit != (x > p[0])
    return hit


def cross_at(p, q, a, b):
    """Where segment p-q crosses segment a-b: (t along a-b, point) or None."""
    r, s = (q[0] - p[0], q[1] - p[1]), (b[0] - a[0], b[1] - a[1])
    den = r[0] * s[1] - r[1] * s[0]
    if abs(den) < SAT_EPS:
        return None
    t = ((a[0] - p[0]) * s[1] - (a[1] - p[1]) * s[0]) / den
    u = ((a[0] - p[0]) * r[1] - (a[1] - p[1]) * r[0]) / den
    if 0 <= t <= 1 and 0 <= u <= 1:
        return u, (p[0] + r[0] * t, p[1] + r[1] * t)
    return None


def first_cross(p, q, poly):
    for j, a in enumerate(poly):
        got = cross_at(p, q, a, poly[(j + 1) % len(poly)])
        if got is not None:
            return j, got[0], got[1]
    raise ValueError("seoul_towers_facade_recess_geom: a closure's outline doesn't cross")


def between(solid, line):
    """The plan regions inside `solid` and outside `line` (both CCW simple polygons), each a CCW polygon: per run of
    line's points inside solid, the run between its two crossings, then solid's boundary back (clockwise) to the
    first crossing."""
    n, m = len(line), len(solid)
    flags = [inside(p, solid) for p in line]
    if all(flags):
        raise ValueError("seoul_towers_facade_recess_geom: a closure's line lies wholly inside its solid")
    out = []
    for a in range(n):
        if flags[a] or not flags[(a + 1) % n]:
            continue
        run, b = [], (a + 1) % n
        while flags[b]:
            run.append(line[b])
            b = (b + 1) % n
        j0, t0, x = first_cross(line[a], line[(a + 1) % n], solid)
        j1, t1, y = first_cross(line[(b - 1) % n], line[b], solid)
        if j1 == j0 and t0 > t1:
            raise ValueError("seoul_towers_facade_recess_geom: a closure runs round the whole outline")
        back, j = [], j1
        while j != j0:
            back.append(solid[j])
            j = (j - 1) % m
        out.append(list(reversed([x] + run + [y] + back)))
    return out


def area(poly):
    return sum(poly[i][0] * poly[(i + 1) % len(poly)][1] - poly[(i + 1) % len(poly)][0] * poly[i][1]
               for i in range(len(poly))) / 2


def ears(poly):
    """A CCW simple polygon's triangles (ear clipping), near-duplicate and straight points dropped."""
    pts = []
    for p in poly:
        if not pts or math.dist(p, pts[-1]) > TR.MIN_LEG:
            pts.append(p)
    if len(pts) > 1 and math.dist(pts[0], pts[-1]) <= TR.MIN_LEG:
        pts.pop()
    if area(pts) < 0:
        pts.reverse()
    out = []
    while len(pts) > 3:
        for i in range(len(pts)):
            a, b, c = pts[i - 1], pts[i], pts[(i + 1) % len(pts)]
            turn = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
            if turn <= SAT_EPS:
                if abs(turn) <= SAT_EPS:
                    pts.pop(i)
                    break
                continue
            if any(inside(p, [a, b, c]) for p in pts if p not in (a, b, c)):
                continue
            out.append((a, b, c))
            pts.pop(i)
            break
        else:
            raise ValueError("seoul_towers_facade_recess_geom: a closure has no ear")
    if len(pts) == 3:
        out.append(tuple(pts))
    return out
