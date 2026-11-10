"""The stadium roof's skin: the corner fill at a strip's end (brief 59 item 4), split from seoul_roof_skin. Where the
lobe's boundary turns a corner between the two points a strip's edges leave it by (the return's end at J, between
the return and SKY GATE's tower edge), the strip's end wedge closes only the triangle up to the straight line between
those points; this fills the rest, out to the boundary's corners, in the end plate's own plane: the polygon from one
exit through each corner to the other, fanned into triangles, each laid as two right-angled wedges split at the foot
from the corner facing its longest side. Pure Python over seoul_roof_skin's plan (read lazily: it calls this module).
The suite: python3 studio/context/tests/seoul_roof_skin_test.py

API
    fill(lay, strip, poly, ends, specs, t0) -> None: the corner wedges at both ends of one laid stretch (specs its
        pieces, t0 where it starts, ends its edges' entries and exits on poly), appended to lay.out; an end that
        tapers (seoul_roof_skin._taper) with a corner beyond it is named in lay.dropped.
    leg_end(c, p, q) -> float: where a taper wedge's leg across ends (seoul_roof_skin._taper): its right angle c, its
        leg along to p on the end line, q the end line's other point; at q's across coordinate, or where the end line
        crosses the leg when q's would carry it past that line.
"""
from __future__ import annotations

import math
from typing import Any, Sequence

Point2 = tuple[float, float]


def _on_edge(poly: Sequence[Point2], p: Point2) -> int:
    """The index of the polygon edge (from vertex k to k + 1) p lies nearest."""
    import seoul_roof_geom as geom

    return min(range(len(poly)), key=lambda k: geom._point_segment(p, poly[k], poly[(k + 1) % len(poly)]))


def _between(poly: Sequence[Point2], a: Point2, b: Point2) -> list[Point2]:
    """The polygon's corners on its boundary between the points a and b (each on an edge), the shorter way round."""
    n = len(poly)
    ka, kb = _on_edge(poly, a), _on_edge(poly, b)
    forward = [poly[(ka + 1 + i) % n] for i in range((kb - ka) % n)]
    back = [poly[(ka - i) % n] for i in range((ka - kb) % n)]
    return forward if len(forward) <= len(back) else back


def _right_pair(pl: Any, tri: Sequence[Point2], t: float, tag: Any) -> list[Any]:
    """A triangle (plate coordinates) as two right-angled wedges, split at the foot from the corner facing its longest
    side."""
    import seoul_roof_skin as skin

    k = max(range(3), key=lambda i: math.dist(tri[(i + 1) % 3], tri[(i + 2) % 3]))
    c, p, q = tri[k], tri[(k + 1) % 3], tri[(k + 2) % 3]
    run = (q[0] - p[0], q[1] - p[1])
    u = ((c[0] - p[0]) * run[0] + (c[1] - p[1]) * run[1]) / (run[0] ** 2 + run[1] ** 2)
    foot = (p[0] + run[0] * u, p[1] + run[1] * u)
    out = [skin._wedge(pl, foot, end, c, t, tag) for end in (p, q)]
    return [w for w in out if w is not None]


def _corner_tris(pl: Any, ab: tuple[Point2, Point2], corners: Sequence[Point2], ci: Point2, own: float,
                 gap: float) -> list[list[Point2]]:
    """The fan, in plate coordinates, from the end's hypotenuse ab, moved gap off it, through the corners standing
    beyond it (on the side away from ci) and within own of its centre line across (inside the strip's laid plate)."""
    ca, cb = ab
    side = (cb[0] - ca[0]) * (ci[1] - ca[1]) - (cb[1] - ca[1]) * (ci[0] - ca[0])
    out = [pl.coords(v) for v in corners]
    out = [c for c in out if ((cb[0] - ca[0]) * (c[1] - ca[1]) - (cb[1] - ca[1]) * (c[0] - ca[0])) * side < 0
           and abs(c[1]) <= own]
    run = math.dist(ca, cb)
    if len(out) != 1 or run <= 0.0:   # one corner (a turn of the boundary, as at J); a run of a chain's points
        return []                     # (a curved edge) stays within the band the coverage leaves open
    off = (math.copysign(gap, -side) * -(cb[1] - ca[1]) / run, math.copysign(gap, -side) * (cb[0] - ca[0]) / run)
    ca, cb = (ca[0] + off[0], ca[1] + off[1]), (cb[0] + off[0], cb[1] + off[1])
    chain = [ca] + out + [cb]
    return [[ca, chain[i], chain[i + 1]] for i in range(1, len(chain) - 1)]


def leg_end(c: Point2, p: Point2, q: Point2) -> float:
    """The across coordinate where a taper wedge's leg from its right angle c (at c's along coordinate) ends: q's, or
    where the end line p q crosses the leg when q's would carry its tip past that line (a plate frame turned a little
    from the end's, so the line runs slant to its axes)."""
    run = (q[0] - p[0], q[1] - p[1])

    def side(v: Point2) -> float:
        return run[0] * (v[1] - p[1]) - run[1] * (v[0] - p[0])

    if abs(run[0]) <= 0.0 or side((c[0], q[1])) * side(c) >= 0.0:
        return q[1]
    return p[1] + run[1] * (c[0] - p[0]) / run[0]


def _past(a: Point2, b: Point2, c: Point2) -> float:
    """How far c stands off the line a b."""
    run = math.dist(a, b)
    return abs((b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])) / run if run > 0.0 else math.dist(a, c)


def fill(lay: Any, strip: Any, poly: Sequence[Point2], ends: Any, specs: Sequence[Any], t0: float) -> None:
    import seoul_roof_skin as skin
    import seoul_roof_skin_checks as checks

    for at, spec, open_end in ((0, specs[0], t0 > strip.t_min), (1, specs[-1], True)):
        if not open_end:
            continue
        a, b = ends[0][at], ends[1][at]
        corners = _between(poly, a, b)
        if len(corners) == 0:
            continue
        pl = spec.pl
        zs = [pl.side(ends[k][0]) * spec.hz for k in (0, 1)]
        xs = skin._end_xs(pl, ends, zs, at)
        tris = _corner_tris(pl, ((xs[0], zs[0]), (xs[1], zs[1])), corners, ((spec.x0 + spec.x1) / 2, 0.0), spec.hz,
                            skin.JOINT_GAP)
        deep = max((_past((xs[0], zs[0]), (xs[1], zs[1]), t[1]) for t in tris), default=0.0)
        if deep <= checks.COVER_EDGE_TOL:   # a shallower corner lies in the band along the outline the coverage
                                             # leaves open (the edges' tops): left as the end wedge leaves it
            continue
        mine = [v for v in corners if any(pl.coords(v) == t[1] for t in tris)]
        if any(v in lay.filled for v in mine):   # a corner in two strips' laid plates (a high course's lap) is
            continue                             # filled once, by the strip laid first
        lay.filled.extend(mine)
        for tri in tris:
            frame = _frame(lay, strip, pl, (xs, zs), at, sum(c[0] for c in tri) / 3)
            plate = [frame.coords(pl.plan(*c)) for c in tri]
            lay.out.extend(_right_pair(frame, plate, lay.d.SHINGLE_T, strip.tag))


def _frame(lay: Any, strip: Any, pl: Any, end: tuple[Sequence[float], Sequence[float]], at: int, x: float) -> Any:
    """The frame a corner triangle whose middle is at x (pl's coordinates) lies on: the end plate's own, or on a
    tapered end the taper's plate over x (seoul_roof_skin._taper's frames), so it meets that plate's plane."""
    import seoul_roof_skin as skin

    xs0, zs0 = end
    k = skin._far(xs0, at)
    xs, zs = (xs0[1 - k], xs0[k]), (zs0[1 - k], zs0[k])
    span = END_SPAN(lay)
    if abs(xs[1] - xs[0]) <= span:
        return pl
    n = math.ceil(abs(xs[1] - xs[0]) / span)
    m = min(n - 1, max(0, int((x - xs[0]) / (xs[1] - xs[0]) * n)))
    xa, xb = xs[0] + (xs[1] - xs[0]) * m / n, xs[0] + (xs[1] - xs[0]) * (m + 1) / n
    za = zs[1] + (zs[0] - zs[1]) * (1 - m / n)
    zc = (zs[1] + za) / 2
    lo, hi = (xa, xb) if xa < xb else (xb, xa)
    return skin._plate(lay.shell, pl.plan(lo, zc), pl.plan(hi, zc), skin._mid(lay.d, strip.lift), abs(za - zs[1]) / 2)


def END_SPAN(lay: Any) -> float:
    import seoul_roof_skin as skin

    return skin.END_MAX_OF_PITCH * lay.d.RIB_PITCH
