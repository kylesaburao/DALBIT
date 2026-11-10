"""The stadium roof's tower edges (brief 42, answers 119 to 131; brief 59 item 4), split from seoul_roof_geom: the
chain a tower edge runs along, a slot off the tower's outlines through the roof's band and a gap off the exposed members
standing in front of it. Pure Python, stdlib only: no ctx, no repo modules but seoul_roof_geom's point types and plan
helpers. seoul_roof.py passes the chains to seoul_roof_geom.Seat.
The suite: python3 studio/context/tests/seoul_roof_geom_test.py (the tower edges, the keep-off)

Frame: seoul_roof_geom's (plan studs; bearings in radians counter-clockwise about the shell's root).

API
    slot_edge(root, outlines, a_right, a_left, slot, step, sag, keep_off=()) -> the tower edge chain (keep_off
      [(polygon, gap)]: each polygon the chain also stays gap outside)
    chord_clear(outlines, a, b) -> the least distance from the chord ab to the outlines
    KeepOff: slot_edge's keep_off type
"""
from __future__ import annotations

import math
from typing import Sequence

import seoul_roof_geom as geom

Point2 = geom.Point2

SLOT_ITERATIONS = 40      # bisection steps of a tower edge point (a span of 300 studs to under a micro-stud)
SLOT_REFINE = 24          # passes adding a ray inside each chord that dips under the slot (each quarters its sag)


def _outside(outlines: Sequence[Sequence[Point2]], p: Point2) -> float:
    """The least distance from p to the outlines, negative inside any of them."""
    return min(geom.polygon_distance(poly, p) for poly in outlines)


KeepOff = Sequence[tuple[Sequence[Point2], float]]   # (polygon, gap): a tower edge stays gap outside each polygon


def _edge_distance(px: float, py: float, a: Point2, b: Point2) -> float:
    """p's distance to the edge ab, as boundary_distance measures it."""
    ax, ay = a[0], a[1]
    ex, ey = b[0] - ax, b[1] - ay
    ll = ex * ex + ey * ey
    u = 0.0 if ll < geom.EPS else max(0.0, min(1.0, ((px - ax) * ex + (py - ay) * ey) / ll))
    return math.hypot(px - (ax + u * ex), py - (ay + u * ey))


def _near_edge(px: float, py: float, a: Point2, b: Point2, reach: float) -> bool:
    """Whether p lies within reach of the edge ab's box (further off, p is more than reach from the edge)."""
    return (min(a[0], b[0]) - reach <= px <= max(a[0], b[0]) + reach
            and min(a[1], b[1]) - reach <= py <= max(a[1], b[1]) + reach)


def _distance_under(poly: Sequence[Point2], p: Point2, limit: float) -> bool:
    """Whether polygon_distance(poly, p) < limit, for limit > 0: p inside, or an edge nearer than limit (an edge whose
    box p lies more than limit and BOX_MARGIN off is further than limit whatever the rounding, so it is skipped)."""
    px, py = p[0], p[1]
    reach = limit + geom.BOX_MARGIN
    n = len(poly)
    for k in range(n):
        a, b = poly[k], poly[(k + 1) % n]
        if _near_edge(px, py, a, b, reach) and _edge_distance(px, py, a, b) < limit:
            return True
    return geom.point_in_polygon(poly, p)


def _outside_over(outlines: Sequence[Sequence[Point2]], p: Point2, limit: float) -> bool:
    """Whether _outside(outlines, p) > limit."""
    if limit < 0:
        return _outside(outlines, p) > limit
    return not any(_distance_under(poly, p, math.nextafter(limit, math.inf)) for poly in outlines)


def _capsule_entry(root: Point2, d: Point2, a: Point2, b: Point2, gap: float) -> float:
    """How far along the ray from root (unit direction d) it first comes within gap of the segment ab (inf when it
    never does): the nearer of its crossings of the circles round a and b and of the two sides gap off the segment."""
    if geom._point_segment(root, a, b) <= gap:
        return 0.0
    best = math.inf
    for c in (a, b):
        w = geom._sub(c, root)
        along = w[0] * d[0] + w[1] * d[1]
        disc = along * along - (w[0] * w[0] + w[1] * w[1] - gap * gap)
        if disc >= 0.0 and along - math.sqrt(disc) >= 0.0:
            best = min(best, along - math.sqrt(disc))
    e = geom._sub(b, a)
    ln = math.hypot(e[0], e[1])
    if ln < geom.EPS:
        return best
    n = (-e[1] / ln, e[0] / ln)
    dn = d[0] * n[0] + d[1] * n[1]
    if abs(dn) < geom.EPS:
        return best
    for side in (-gap, gap):
        t = ((a[0] + side * n[0] - root[0]) * n[0] + (a[1] + side * n[1] - root[1]) * n[1]) / dn
        q = (root[0] + t * d[0], root[1] + t * d[1])
        u = ((q[0] - a[0]) * e[0] + (q[1] - a[1]) * e[1]) / (ln * ln)
        if t >= 0.0 and 0.0 <= u <= 1.0:
            best = min(best, t)
    return best


def _keep_off_entry(root: Point2, d: Point2, keep_off: KeepOff) -> float:
    """How far along the ray from root (unit direction d) it first comes within a keep_off polygon's gap of it."""
    return min([math.inf] + [_capsule_entry(root, d, poly[k], poly[(k + 1) % len(poly)], gap)
                             for poly, gap in keep_off for k in range(len(poly))])


def _slot_point(root: Point2, outlines: Sequence[Sequence[Point2]], a: float, slot: float,
                keep_off: KeepOff = ()) -> Point2:
    """The point on the ray from root at bearing a slot from the nearest of the outlines, short of where the ray first
    comes within a keep_off polygon's gap of it (bisection between root and the nearer of the outlines' nearest
    crossing and that entry)."""
    d = (math.cos(a), math.sin(a))
    lo, hi = 0.0, min([geom.nearest_hit(root, poly, a) for poly in outlines] + [_keep_off_entry(root, d, keep_off)])
    for _ in range(SLOT_ITERATIONS):
        mid = (lo + hi) / 2
        if _outside_over(outlines, (root[0] + mid * d[0], root[1] + mid * d[1]), slot):
            lo = mid
        else:
            hi = mid
    return (root[0] + lo * d[0], root[1] + lo * d[1])


def chord_clear(outlines: Sequence[Sequence[Point2]], a: Point2, b: Point2) -> float:
    """The least distance from the chord ab to the outlines: its midpoint's and its ends' (negative inside one), and
    every outline vertex's to the chord."""
    mid = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
    out = min(_outside(outlines, p) for p in (a, mid, b))
    return min([out] + [geom._point_segment(v, a, b) for poly in outlines for v in poly])


def _chord_under(outlines: Sequence[Sequence[Point2]], a: Point2, b: Point2, limit: float) -> bool:
    """Whether chord_clear(outlines, a, b) < limit: an end or the midpoint nearer than limit to an outline (or inside
    one), or an outline vertex nearer than limit to the chord (a vertex more than limit and BOX_MARGIN off the chord's
    box is further than limit whatever the rounding, so it is skipped)."""
    if limit <= 0:
        return chord_clear(outlines, a, b) < limit
    mid = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
    if any(_distance_under(poly, p, limit) for p in (a, mid, b) for poly in outlines):
        return True
    reach = limit + geom.BOX_MARGIN
    return any(_near_edge(v[0], v[1], a, b, reach) and geom._point_segment(v, a, b) < limit
               for poly in outlines for v in poly)


def _dips(outlines: Sequence[Sequence[Point2]], keep_off: KeepOff, a: Point2, b: Point2, slot: float,
          sag: float) -> bool:
    """Whether the chord ab comes closer than slot less sag to the outlines, or than a keep_off polygon's gap less sag
    to it (chord_clear, through _chord_under)."""
    if _chord_under(outlines, a, b, slot - sag):
        return True
    return any(_chord_under([poly], a, b, gap - sag) for poly, gap in keep_off)


def slot_edge(root: Point2, outlines: Sequence[Sequence[Point2]], a_right: float, a_left: float, slot: float,
              step: float, sag: float, keep_off: KeepOff = ()) -> list[Point2]:
    """The roof's edge along a tower: on each ray from root between a_right and a_left (the ends, a ray every step and
    one through each vertex of each outline's near chain and of each keep_off polygon inside the span), the point slot
    from the nearest of the outlines and each keep_off polygon's gap outside it, CCW about root; then, pass by pass (at
    most SLOT_REFINE), a ray halfway between the two ends of every chord that comes closer than slot less sag to the
    outlines or than a keep_off polygon's gap less sag to it (chord_clear), until none does."""
    span = geom.ccw_from(a_right, a_left)
    offs = {0.0, span} | {span * j / math.ceil(span / step) for j in range(1, math.ceil(span / step))}
    for poly in outlines:
        for v in geom.near_chain(root, poly, a_right, a_left)[1:-1]:
            offs.add(geom.ccw_from(a_right, math.atan2(v[1] - root[1], v[0] - root[0])))
    for poly, _ in keep_off:
        offs |= {o for o in (geom.ccw_from(a_right, math.atan2(v[1] - root[1], v[0] - root[0])) for v in poly) if o < span}
    pts = {off: _slot_point(root, outlines, a_right + off, slot, keep_off) for off in offs}
    for _ in range(SLOT_REFINE):
        order = sorted(pts)
        dips = [(o0 + o1) / 2 for o0, o1 in zip(order, order[1:])
                if math.dist(pts[o0], pts[o1]) > geom.NEAR_TOL and _dips(outlines, keep_off, pts[o0], pts[o1], slot, sag)]
        if len(dips) == 0:
            break
        pts.update({off: _slot_point(root, outlines, a_right + off, slot, keep_off) for off in dips})
    else:
        raise ValueError("seoul_roof_slot: the tower edge still dips under its slot after %d passes" % SLOT_REFINE)
    out: list[Point2] = []
    for off in sorted(pts):
        p = pts[off]
        if len(out) == 0 or math.dist(out[-1], p) > geom.NEAR_TOL:
            out.append(p)
    return out
