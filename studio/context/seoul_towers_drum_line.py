#!/usr/bin/env python3
"""The stadium drum's plan lines as the towers meet them (brief 42, s4; answers 88, 89 and 91), and the plane helpers
the towers' placement and joint use. Pure Python: s2's drum geometry (seoul_stadium_drum, seoul_stadium_dims) turned
into plan studs through ctx alone; it never runs section(). The suite: python3 studio/context/tests/
seoul_towers_loft_test.py.

API (plan studs; angles plan degrees about ctx.root unless named archive)
    outer_apothem_m() -> metres: s2's outermost drum line at ground level (the foot band's plinth face), read through
        this one function so the switch to seoul_stadium_dims.outer_apothem() is one line
    drum_ring(ctx, vertex_r_m) -> [(x, y)]: the drum's dims.RING_FACETS-gon on dims.RING_PHASE (a vertex on every
        facet line, so one on each tower bearing) at vertex radius vertex_r_m, CCW
    outer_line(ctx) -> polygon: drum_ring at outer_apothem_m()'s vertex radius (the line the towers' bases clear by SET)
    seam_line(ctx) -> polygon: drum_ring at the glazing's outer face (s2's R_OUT): the joint's seam
    archive_dir(ctx, deg) -> plan degrees: the plan direction of the archive angle deg about the drum's centre
    angle_of(ctx, p) -> plan degrees of p about ctx.root; wrap(deg) -> (-180, 180]
    ray_hits(poly, origin, deg) -> (near, far) or None: where the ray from origin at plan deg enters and leaves a
        convex polygon, as distances along the ray
    clearance(a, b) -> studs: the least distance between two convex CCW polygons, 0.0 when they overlap or touch
    clears(a, b, need) -> bool: clearance(a, b) >= need, the pairs far off left unmeasured
    offset(poly, d) -> polygon: a convex CCW polygon's edges moved d outward, mitred, one point per vertex: a vertex
        between two edges on one line (a ring's split edge, seoul_towers_kit.rings) moves d along their normal;
        ValueError for a zero-length edge or one that doubles back
    inside(poly, p) -> bool: p strictly inside a convex CCW polygon
    split(poly, other) -> (outside, inside): poly's boundary chains outside and inside a convex `other` it crosses twice
    between(ctx, poly, p, q) -> points: poly's vertices strictly between p's and q's angles about ctx.root, p to q
    segment_inside(a, b, poly) -> (t0, t1) or None: the open span of the segment a -> b strictly inside a convex CCW
        polygon, as fractions of it (None when it only touches or misses)
    cut_outside(ctx, poly, other) -> polygon: a convex CCW polygon less a convex CCW `other` about ctx.root (the
        drum): poly's boundary outside other, and other's vertices inside poly where it dips in, CCW and simple (concave
        along other); poly unchanged when other doesn't reach in
    entering_edges(chain, poly, tol, closed=True) -> [k]: the edges of a chain (a polygon when closed) that reach more
        than tol inside a convex CCW polygon, every point of each edge tested (not only its ends)
"""
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_stadium_dims as dims  # noqa: E402
import seoul_stadium_drum as SD  # noqa: E402

FULL_TURN, HALF_TURN = 360.0, 180.0
NEAR_MARGIN = 1e-6   # studs: clears() measures a vertex-edge pair within need and this of the edge's box
PARALLEL = 1e-12        # a ray and an edge whose cross product is under this are parallel (no crossing)
COLLINEAR = 1e-9        # two edges' unit directions whose cross product is under this lie on one line (offset)


def outer_apothem_m():
    """s2's outermost line at ground level (archive metres): the plinth's outer face."""
    return SD.PLINTH_APOTHEM


def drum_ring(ctx, vertex_r_m):
    out = []
    for k in range(dims.RING_FACETS):
        x, y = SD.polar(vertex_r_m, SD.theta(k))
        out.append(ctx.xy(x, y))
    return out


def outer_line(ctx):
    return drum_ring(ctx, outer_apothem_m() / math.cos(SD.HALF_FACET))


def seam_line(ctx):
    return drum_ring(ctx, SD.R_OUT)


def wrap(deg):
    a = math.fmod(deg, FULL_TURN)
    if a <= -HALF_TURN:
        a += FULL_TURN
    elif a > HALF_TURN:
        a -= FULL_TURN
    return a


def angle_of(ctx, p):
    return math.degrees(math.atan2(p[1] - ctx.root.y, p[0] - ctx.root.x))


def archive_dir(ctx, deg):
    x, y = SD.polar(1.0, deg)
    return angle_of(ctx, ctx.xy(x, y))


def ray_hits(poly, origin, deg):
    r = math.radians(deg)
    d = (math.cos(r), math.sin(r))
    lo, hi = -math.inf, math.inf
    n = len(poly)
    for k in range(n):
        a, b = poly[k], poly[(k + 1) % n]
        e = (b[0] - a[0], b[1] - a[1])
        # inside a CCW polygon: cross(e, p - a) >= 0, with p = origin + s d
        c0 = e[0] * (origin[1] - a[1]) - e[1] * (origin[0] - a[0])
        c1 = e[0] * d[1] - e[1] * d[0]
        if abs(c1) < PARALLEL:
            if c0 < 0:
                return None
            continue
        s = -c0 / c1
        if c1 > 0:
            lo = max(lo, s)
        else:
            hi = min(hi, s)
    if lo > hi or hi < 0:
        return None
    return max(lo, 0.0), hi


def _seg_dist(p, a, b):
    ex, ey = b[0] - a[0], b[1] - a[1]
    ll = ex * ex + ey * ey
    t = 0.0 if ll <= 0 else max(0.0, min(1.0, ((p[0] - a[0]) * ex + (p[1] - a[1]) * ey) / ll))
    return math.hypot(p[0] - a[0] - t * ex, p[1] - a[1] - t * ey)


def _separated(a, b):
    """A separating axis among a's edge normals: b entirely outside one of a's edges."""
    n = len(a)
    for k in range(n):
        p, q = a[k], a[(k + 1) % n]
        ex, ey = q[0] - p[0], q[1] - p[1]
        if all(ex * (v[1] - p[1]) - ey * (v[0] - p[0]) < 0 for v in b):
            return True
    return False


def clearance(a, b):
    if not (_separated(a, b) or _separated(b, a)):
        return 0.0
    best = math.inf
    for poly, other in ((a, b), (b, a)):
        n = len(other)
        for p in poly:
            for k in range(n):
                best = min(best, _seg_dist(p, other[k], other[(k + 1) % n]))
    return best


def _box(poly):
    return (min(p[0] for p in poly), min(p[1] for p in poly), max(p[0] for p in poly), max(p[1] for p in poly))


def _near_box(p, box, reach):
    return box[0] - reach <= p[0] <= box[2] + reach and box[1] - reach <= p[1] <= box[3] + reach


def clears(a, b, need):
    """Whether clearance(a, b) >= need, stopping at the first vertex-edge pair nearer than need. A pair is measured only
    where the vertex lies within need (and NEAR_MARGIN) of the edge's box: further off, the pair's distance passes need
    whatever its rounding, so leaving it out never changes the answer."""
    if not (_separated(a, b) or _separated(b, a)):
        return 0.0 >= need
    reach = need + NEAR_MARGIN
    for poly, other in ((a, b), (b, a)):
        near = _box(poly)
        n = len(other)
        for k in range(n):
            p0, p1 = other[k], other[(k + 1) % n]
            edge = (min(p0[0], p1[0]), min(p0[1], p1[1]), max(p0[0], p1[0]), max(p0[1], p1[1]))
            if not (edge[0] - reach <= near[2] and near[0] <= edge[2] + reach and edge[1] - reach <= near[3]
                    and near[1] <= edge[3] + reach):
                continue
            for p in poly:
                if _near_box(p, edge, reach) and _seg_dist(p, p0, p1) < need:
                    return False
    return math.inf >= need


def offset(poly, d):
    """A convex CCW polygon's edges moved d outward (negative: inward), meeting at their new corners (mitred), one point
    per vertex. A vertex whose two edges lie on one line has no mitre: it moves d along their shared normal."""
    n = len(poly)
    lines = []
    for k in range(n):
        a, b = poly[k], poly[(k + 1) % n]
        ln = math.hypot(b[0] - a[0], b[1] - a[1])
        if ln == 0.0:
            raise ValueError(f"seoul_towers_drum_line.offset: vertices {k} and {(k + 1) % n} repeat the point {a}")
        t = ((b[0] - a[0]) / ln, (b[1] - a[1]) / ln)
        out = (t[1], -t[0])
        lines.append(((a[0] + out[0] * d, a[1] + out[1] * d), t))
    pts = []
    for k in range(n):
        (p, t), (q, u) = lines[k - 1], lines[k]
        turn = t[0] * u[1] - t[1] * u[0]
        if abs(turn) < COLLINEAR:
            if t[0] * u[0] + t[1] * u[1] < 0:
                raise ValueError(f"seoul_towers_drum_line.offset: the outline doubles back at vertex {k} {poly[k]}")
            pts.append(q)          # q is poly[k] moved d along the line's normal
            continue
        s = ((q[0] - p[0]) * u[1] - (q[1] - p[1]) * u[0]) / turn
        pts.append((p[0] + s * t[0], p[1] + s * t[1]))
    return pts


def inside(poly, p):
    """p strictly inside a convex CCW polygon."""
    n = len(poly)
    return all((poly[(k + 1) % n][0] - poly[k][0]) * (p[1] - poly[k][1])
               - (poly[(k + 1) % n][1] - poly[k][1]) * (p[0] - poly[k][0]) > 0 for k in range(n))


def _exit_point(a, b, poly):
    """Where the segment from a (inside poly) to b (outside) leaves the convex CCW polygon."""
    t_exit = 1.0
    n = len(poly)
    for k in range(n):
        q, r = poly[k], poly[(k + 1) % n]
        fa = (r[0] - q[0]) * (a[1] - q[1]) - (r[1] - q[1]) * (a[0] - q[0])
        fb = (r[0] - q[0]) * (b[1] - q[1]) - (r[1] - q[1]) * (b[0] - q[0])
        if fb < 0 <= fa:
            t_exit = min(t_exit, fa / (fa - fb))
    return (a[0] + (b[0] - a[0]) * t_exit, a[1] + (b[1] - a[1]) * t_exit)


def split(poly, other):
    """A convex CCW polygon's boundary cut where it crosses a convex CCW `other` (exactly twice):
    (outside, inside), each a chain in poly's CCW order with the two crossing points at its ends: outside runs from
    where poly leaves other to where it enters it, inside the rest."""
    n = len(poly)
    flags = [inside(other, p) for p in poly]
    leave = [k for k in range(n) if flags[k] and not flags[(k + 1) % n]]
    enter = [k for k in range(n) if not flags[k] and flags[(k + 1) % n]]
    if len(leave) != 1 or len(enter) != 1:
        raise ValueError(f"seoul_towers_drum_line: the polygons cross {len(leave)} + {len(enter)} times, not twice")
    i, j = leave[0], enter[0]
    p_leave = _exit_point(poly[i], poly[(i + 1) % n], other)
    p_enter = _exit_point(poly[(j + 1) % n], poly[j], other)
    out_chain = [p_leave] + [poly[k % n] for k in range(i + 1, (j if j > i else j + n) + 1)] + [p_enter]
    in_chain = [p_enter] + [poly[k % n] for k in range(j + 1, (i if i > j else i + n) + 1)] + [p_leave]
    return out_chain, in_chain


def segment_inside(a, b, poly):
    t0, t1 = 0.0, 1.0
    d = (b[0] - a[0], b[1] - a[1])
    n = len(poly)
    for k in range(n):
        q, r = poly[k], poly[(k + 1) % n]
        e = (r[0] - q[0], r[1] - q[1])
        f0 = e[0] * (a[1] - q[1]) - e[1] * (a[0] - q[0])   # > 0 inside this edge
        df = e[0] * d[1] - e[1] * d[0]
        if abs(df) < PARALLEL:
            if f0 <= 0:
                return None
            continue
        t = -f0 / df
        if df > 0:
            t0 = max(t0, t)
        else:
            t1 = min(t1, t)
    return (t0, t1) if t0 < t1 else None


def _at(a, b, t):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)


def cut_outside(ctx, poly, other):
    n = len(poly)
    starts = [k for k in range(n) if not inside(other, poly[k])]
    if not starts:
        raise ValueError("seoul_towers_drum_line: cut_outside: every vertex is inside the other polygon")
    ring = poly[starts[0]:] + poly[:starts[0]]
    out, entered = [], None
    for k in range(n):
        a, b = ring[k], ring[(k + 1) % n]
        if entered is None:
            out.append(a)
        span = segment_inside(a, b, other)
        if span is None:
            continue
        if span[0] > 0 and entered is None:
            entered = _at(a, b, span[0])
            out.append(entered)
        if span[1] < 1 and entered is not None:
            leave = _at(a, b, span[1])
            out.extend(between(ctx, other, entered, leave))
            out.append(leave)
            entered = None
    if entered is not None:
        raise ValueError("seoul_towers_drum_line: cut_outside: the boundary enters the other polygon and never leaves")
    return out


def entering_edges(chain, poly, tol, closed=True):
    shrunk = offset(poly, -tol)
    n = len(chain)
    last = n if closed else n - 1
    return [k for k in range(last) if segment_inside(chain[k], chain[(k + 1) % n], shrunk) is not None]


def between(ctx, poly, p, q):
    """poly's vertices whose angle about ctx.root lies strictly between p's and q's (the shorter way), from p to q."""
    a, b = angle_of(ctx, p), angle_of(ctx, q)
    span = wrap(b - a)
    picked = [(wrap(angle_of(ctx, v) - a) / span, v) for v in poly]
    return [v for f, v in sorted(picked) if 0 < f < 1]
