#!/usr/bin/env python3
"""Offline test of the site's plan geometry helpers (studio/context/seoul_landscape_geom.py), one test per public
helper: its normal case, its edges (degenerate and zero-area polygons, collinear points, touching against overlapping,
concave polygons such as a footprint cut along the drum's arc, CW against CCW input) and its documented errors. Every
expected value is worked by hand in the comment beside it or found by a second method in this file (a shoelace area,
a winding-number point test, a sampled boundary distance), never by the helper under test.
Run from the repo root: python3 studio/context/tests/seoul_landscape_geom_test.py
Prints one FAIL line per failed check and exits 1, or the checks per helper and ALL PASS last.
"""
import inspect
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
CONTEXT = os.path.dirname(HERE)
sys.path.insert(0, CONTEXT)
import seoul_landscape_geom as geom  # noqa: E402

EPS = 1e-9
LOOSE = 1e-6                       # for values through trig or a long float sum
MIN_PIECE = geom.MIN_PIECE

SQ = [(0.0, 0.0), (10.0, 0.0), (10.0, 10.0), (0.0, 10.0)]           # CCW, area 100
SQ_CW = list(reversed(SQ))
TRI = [(0.0, 0.0), (10.0, 0.0), (5.0, 10.0)]                          # CCW, area 50
RIGHT_TRI = [(0.0, 0.0), (3.0, 0.0), (0.0, 3.0)]                      # area 4.5, centroid (1, 1)
DIAMOND = [(0.0, -5.0), (5.0, 0.0), (0.0, 5.0), (-5.0, 0.0)]
# a footprint with a notch (a reflex vertex at (10, 8)): the square 0..20 less the triangle (20, 20), (10, 8), (0, 20)
NOTCHED = [(0.0, 0.0), (20.0, 0.0), (20.0, 20.0), (10.0, 8.0), (0.0, 20.0)]
NOTCHED_AREA = 400.0 - 120.0                                           # the notch: base 20, height 12
IN_NOTCH = (10.0, 12.0)            # outside the footprint, inside its hull
BOWTIE = [(0.0, 0.0), (10.0, 10.0), (10.0, 0.0), (0.0, 10.0)]
# a square whose bottom edge carries a dense run of vertices (a footprint cut along the drum's arc)
DENSE = [(float(x), 0.0) for x in range(20)] + [(20.0, 0.0), (20.0, 20.0), (0.0, 20.0)]
SQ20 = [(0.0, 0.0), (20.0, 0.0), (20.0, 20.0), (0.0, 20.0)]
SMALL = [(30.0, 0.0), (40.0, 0.0), (40.0, 10.0), (30.0, 10.0)]
PAIR_CENTRE = (15.0, 9.0)          # (400 * (10, 10) + 100 * (35, 5)) / 500

# a tower's footprint cut along the drum's arc: the box x -10..10, y 0..20 less the disc (ARC_C, ARC_R), its bottom a
# run of ARC_N chords from (10, ARC_Y) up over (0, 10) to (-10, ARC_Y), so the arc's inner vertices are all reflex
ARC_C, ARC_R, ARC_N = (0.0, -5.0), 15.0, 10
ARC_Y = ARC_C[1] + math.sqrt(ARC_R ** 2 - 10.0 ** 2)
_A0 = math.atan2(ARC_Y - ARC_C[1], 10.0)
ARC = [(ARC_C[0] + ARC_R * math.cos(math.pi - _A0 - (math.pi - 2 * _A0) * k / ARC_N),
        ARC_C[1] + ARC_R * math.sin(math.pi - _A0 - (math.pi - 2 * _A0) * k / ARC_N)) for k in range(ARC_N + 1)]
ARC = ARC + [(10.0, 20.0), (-10.0, 20.0)]
ARC_SAGITTA = ARC_R * (1 - math.cos((math.pi - 2 * _A0) / ARC_N / 2))

failures = []
counts = {}
current = [None]
TESTS = []


def check(ok, what):
    counts[current[0]] = counts.get(current[0], 0) + 1
    if not ok:
        failures.append(what)
        print(f"FAIL {current[0]}: {what}")


def helper(name):
    def register(fn):
        TESTS.append((name, fn))
        return fn
    return register


def near(a, b, tol=EPS):
    """Recursive approximate equality of numbers, tuples and lists (None only equals None)."""
    if a is None or b is None:
        return a is None and b is None
    if isinstance(a, (int, float)) and isinstance(b, (int, float)):
        return abs(a - b) <= tol
    if isinstance(a, (list, tuple)) and isinstance(b, (list, tuple)):
        return len(a) == len(b) and all(near(x, y, tol) for x, y in zip(a, b))
    return False


def same_set(a, b, tol=EPS):
    """Whether two point lists hold the same points, in any order."""
    return len(a) == len(b) and all(any(near(p, q, tol) for q in b) for p in a) \
        and all(any(near(p, q, tol) for q in a) for p in b)


def same_rects(a, b, tol=EPS):
    return same_set(list(a), list(b), tol)


def area(poly):
    """The signed shoelace area (CCW positive): the second method for areas and windings."""
    return sum(poly[i - 1][0] * poly[i][1] - poly[i][0] * poly[i - 1][1] for i in range(len(poly))) / 2


def winding(p, poly):
    """The winding number of poly round p (a second point test, by summed angles): nonzero inside."""
    total = 0.0
    for i in range(len(poly)):
        a, b = poly[i - 1], poly[i]
        a0, b0 = math.atan2(a[1] - p[1], a[0] - p[0]), math.atan2(b[1] - p[1], b[0] - p[0])
        d = b0 - a0
        while d > math.pi:
            d -= 2 * math.pi
        while d < -math.pi:
            d += 2 * math.pi
        total += d
    return round(total / (2 * math.pi))


def convex_ccw(poly, eps=EPS):
    """Whether poly turns left (or straight) at every vertex: a second convexity test."""
    for i in range(len(poly)):
        a, b, c = poly[i - 2], poly[i - 1], poly[i]
        if (b[0] - a[0]) * (c[1] - b[1]) - (b[1] - a[1]) * (c[0] - b[0]) < -eps:
            return False
    return True


def sampled_dist(p, poly, per_edge=2000):
    """The least distance from p to poly's boundary by sampling each edge: a second method for distances."""
    best = math.inf
    for i in range(len(poly)):
        a, b = poly[i - 1], poly[i]
        for k in range(per_edge + 1):
            t = k / per_edge
            best = min(best, math.hypot(a[0] + t * (b[0] - a[0]) - p[0], a[1] + t * (b[1] - a[1]) - p[1]))
    return best


def arc_inside(p, margin):
    """Whether p stands inside ARC by its shape (the box less the disc), at least margin off the box and the arc."""
    x, y = p
    if not (-10.0 + margin < x < 10.0 - margin and y < 20.0 - margin):
        return None if abs(abs(x) - 10.0) <= margin or abs(y - 20.0) <= margin else False
    r = math.hypot(x - ARC_C[0], y - ARC_C[1])
    if r > ARC_R + margin:
        return True
    if r < ARC_R - ARC_SAGITTA - margin:
        return False
    return None


def box_corners(r):
    """An axis-aligned or quarter-turned rect's x and y extents, worked without rect_pts (yaw 0 or 90 only)."""
    cx, cy, hu, hv, yaw = r
    hx, hy = (hu, hv) if round(yaw) % 180 == 0 else (hv, hu)
    return cx - hx, cy - hy, cx + hx, cy + hy


GRID = [(-14.75 + 0.5 * i, -4.75 + 0.5 * j) for i in range(60) for j in range(60)]


@helper("rect_pts")
def test_rect_pts():
    check(near(geom.rect_pts((0.0, 0.0, 2.0, 1.0, 0.0)), [(-2, -1), (2, -1), (2, 1), (-2, 1)]), "yaw 0 corners")
    # yaw 90: u = (0, 1), v = (-1, 0); corner (su, sv) = c + su hu u + sv hv v
    check(near(geom.rect_pts((5.0, 5.0, 2.0, 1.0, 90.0)), [(6, 3), (6, 7), (4, 7), (4, 3)]), "yaw 90 corners")
    s = math.sqrt(2)
    check(near(geom.rect_pts((0.0, 0.0, 1.0, 1.0, 45.0)), [(0, -s), (s, 0), (0, s), (-s, 0)]), "yaw 45 corners")
    pts = geom.rect_pts((3.0, -2.0, 4.0, 1.5, -30.0))
    check(abs(area(pts) - 4 * 4.0 * 1.5) <= LOOSE, f"corners CCW with area 4 hu hv ({area(pts)})")
    check(near(geom.rect_pts((1.0, 1.0, 0.0, 0.0, 0.0)), [(1, 1)] * 4), "a zero-size rect is its centre four times")


@helper("ccw")
def test_ccw():
    check(geom.ccw(SQ) == SQ, "a CCW square is kept")
    check(geom.ccw(SQ_CW) == SQ, "a CW square is reversed")
    out = geom.ccw(SQ)
    check(out is not SQ and SQ == [(0.0, 0.0), (10.0, 0.0), (10.0, 10.0), (0.0, 10.0)], "a new list, input untouched")
    check(geom.ccw(list(reversed(NOTCHED))) == NOTCHED, "a CW concave footprint is reversed")
    check(geom.ccw(tuple(SQ)) == SQ, "tuple input gives a list")
    check(area(geom.ccw(list(reversed(ARC)))) > 0, "the arc-cut footprint given CW comes back CCW")


@helper("convex_hull")
def test_convex_hull():
    hull = geom.convex_hull(SQ + [(5.0, 5.0), (5.0, 0.0)])
    check(same_set(hull, SQ) and area(hull) > 0, f"square with an inner and an edge point -> its corners CCW {hull}")
    check(same_set(geom.convex_hull(NOTCHED), SQ20), "a notched footprint's hull drops the reflex vertex")
    check(same_set(geom.convex_hull(SQ_CW), SQ) and area(geom.convex_hull(SQ_CW)) > 0, "CW input gives a CCW hull")
    check(same_set(geom.convex_hull([(0.0, 0.0), (1.0, 1.0), (2.0, 2.0), (3.0, 3.0)]), [(0, 0), (3, 3)]),
          "collinear points -> the two ends")
    check(geom.convex_hull([(1.0, 1.0), (1.0, 1.0)]) == [(1.0, 1.0)], "one repeated point -> that point")
    check(same_set(geom.convex_hull(SQ + [(10.0 + 1e-9, 10.0)]), SQ), "points within 1e-6 merge")
    check(geom.convex_hull([]) == [], "no points -> empty")


@helper("edges")
def test_edges():
    e = geom.edges(SQ)
    check(near(e, [((0, -1), 0), ((1, 0), 10), ((0, 1), 10), ((-1, 0), 0)]), f"square's outward normals {e}")
    check(all(n[0] * 5 + n[1] * 5 <= c for n, c in e), "the centre is inside every edge")
    check(sum(n[0] * 15 + n[1] * 5 > c for n, c in e) == 1, "a point east of it is outside one edge")
    check(len(geom.edges(SQ[:2] + [SQ[1]] + SQ[2:])) == 4, "a zero-length edge (repeated vertex) is skipped")
    # the hypotenuse (4, 0) -> (0, 3): (dy, -dx) / 5 = (3/5, 4/5), offset (3/5) 4
    check(near(geom.edges([(0.0, 0.0), (4.0, 0.0), (0.0, 3.0)])[1], ((0.6, 0.8), 2.4)), "a slanted edge's normal")
    check(all(n[0] * 5 + n[1] * 5 > c for n, c in geom.edges(SQ_CW)), "CW input (CCW only): the normals point in")


@helper("overlap")
def test_overlap():
    sq = lambda x0, y0, s: [(x0, y0), (x0 + s, y0), (x0 + s, y0 + s), (x0, y0 + s)]  # noqa: E731
    check(not geom.overlap(SQ, sq(20.0, 0.0, 10.0)), "apart")
    check(geom.overlap(SQ, sq(5.0, 5.0, 10.0)), "overlapping")
    check(geom.overlap(SQ, sq(2.0, 2.0, 1.0)) and geom.overlap(sq(2.0, 2.0, 1.0), SQ), "one inside the other")
    check(not geom.overlap(SQ, sq(10.0, 0.0, 10.0)), "edge to edge with grow 0 is no overlap")
    check(geom.overlap(SQ, sq(10.0, 0.0, 10.0), 0.5), "edge to edge with grow 0.5 overlaps")
    check(not geom.overlap(SQ, sq(12.0, 0.0, 10.0), 2.0), "a gap of exactly grow is no overlap")
    check(geom.overlap(SQ, sq(12.0, 0.0, 10.0), 3.0), "a gap under grow overlaps")
    check(geom.overlap(SQ, sq(9.0, 0.0, 10.0), -0.5) and not geom.overlap(SQ, sq(9.0, 0.0, 10.0), -1.0),
          "a negative grow needs that much depth")
    # a diamond off the square's corner: its edge x + y = 21 against the corner's x + y = 20, a gap of 1/sqrt 2 on
    # the diamond's own axis, though the bounding boxes overlap
    dia = [(11.5, 9.5), (13.5, 11.5), (11.5, 13.5), (9.5, 11.5)]
    check(not geom.overlap(SQ, dia), "separated only on the diamond's axis")
    check(geom.overlap(SQ, dia, 1.0), "the diamond's gap 0.707 under grow 1")
    check(geom.overlap(SQ_CW, sq(5.0, 5.0, 10.0)) and not geom.overlap(SQ_CW, sq(20.0, 0.0, 10.0)), "CW input")


R_STRIP = (0.0, 0.0, 10.0, 1.0, 0.0)                    # x -10..10, y -1..1
BLOCK_E = [(5.0, -5.0), (15.0, -5.0), (15.0, 5.0), (5.0, 5.0)]
BLOCK_W = [(-15.0, -5.0), (-5.0, -5.0), (-5.0, 5.0), (-15.0, 5.0)]
SLANT = [(0.0, -5.0), (10.0, -5.0), (10.0, 5.0)]        # hypotenuse y = x - 5: inside where x - y >= 5


@helper("clip")
def test_clip():
    check(near(geom.clip(R_STRIP, BLOCK_E, 0.0), (-2.5, 0, 7.5, 1, 0)), "cut back to x <= 5")
    check(near(geom.clip(R_STRIP, BLOCK_E, 1.0), (-3, 0, 7, 1, 0)), "grow 1: cut back to x <= 4")
    check(near(geom.clip(R_STRIP, list(reversed(BLOCK_E)), 0.0), (-2.5, 0, 7.5, 1, 0)), "CW polygon")
    check(geom.clip(R_STRIP, [(20.0, 0.0), (30.0, 0.0), (30.0, 5.0)], 0.0) is R_STRIP, "apart: r itself")
    check(geom.clip(R_STRIP, [(10.0, -5.0), (20.0, -5.0), (20.0, 5.0), (10.0, 5.0)], 0.0) is R_STRIP,
          "touching end on (grow 0): r itself")
    check(geom.clip(R_STRIP, [(-20.0, -5.0), (20.0, -5.0), (20.0, 5.0), (-20.0, 5.0)], 0.0) is None, "covered: None")
    edge = -10.0 + MIN_PIECE / 2
    check(geom.clip(R_STRIP, [(edge, -5.0), (20.0, -5.0), (20.0, 5.0), (edge, 5.0)], 0.0) is None,
          "a remnant under MIN_PIECE: None")
    # a block over x 2..4 leaves 12 to the west and 6 to the east: the west kept
    check(near(geom.clip(R_STRIP, [(2.0, -5.0), (4.0, -5.0), (4.0, 5.0), (2.0, 5.0)], 0.0), (-4, 0, 6, 1, 0)),
          "the larger side kept")
    # a slanted face: the rect must keep x - y < 5 for y up to 1, so x <= 4
    check(near(geom.clip(R_STRIP, SLANT, 0.0), (-3, 0, 7, 1, 0)), "cut back from a slanted face")
    # yaw 90: x -1..1, y -10..10 against a block over y 5..15 -> y -10..5
    q = geom.clip((0.0, 0.0, 10.0, 1.0, 90.0), [(-5.0, 5.0), (5.0, 5.0), (5.0, 15.0), (-5.0, 15.0)], 0.0)
    check(near(q, (0, -2.5, 7.5, 1, 90), LOOSE), f"yaw 90 cut along its own axis {q}")
    # across the rect's short axis: a block over y 0.5..5 on a wide rect x -1..1, y -10..10 keeps y -10..0.5
    q = geom.clip((0.0, 0.0, 1.0, 10.0, 0.0), [(-5.0, 0.5), (5.0, 0.5), (5.0, 5.0), (-5.0, 5.0)], 0.0)
    check(near(q, (0, -4.75, 1, 5.25, 0)), f"cut along v {q}")


@helper("clip_all")
def test_clip_all():
    check(near(geom.clip_all(R_STRIP, [BLOCK_E, BLOCK_W], 0.0), (0, 0, 5, 1, 0)), "both ends cut: x -5..5")
    big = [(-20.0, -5.0), (20.0, -5.0), (20.0, 5.0), (-20.0, 5.0)]
    check(geom.clip_all(R_STRIP, [big, BLOCK_E], 0.0) is None, "covered by the first: None")
    check(geom.clip_all(R_STRIP, [], 0.0) is R_STRIP, "no polygons: r itself")
    check(geom.clip_all(None, [BLOCK_E], 0.0) is None, "None in: None")


R_WIDE = (0.0, 0.0, 10.0, 5.0, 0.0)                     # x -10..10, y -5..5
HOLE = [(-2.0, -1.0), (2.0, -1.0), (2.0, 1.0), (-2.0, 1.0)]


@helper("carve")
def test_carve():
    out = geom.carve(R_WIDE, HOLE, 0.0)
    want = [(0, -3, 10, 2, 0), (0, 3, 10, 2, 0), (-6, 0, 4, 1, 0), (6, 0, 4, 1, 0)]
    check(same_rects(out, want), f"a hole in the middle: four pieces round it {out}")
    check(abs(sum(4 * r[2] * r[3] for r in out) - (200 - 8)) <= EPS, "the pieces' area is r's less the hole")
    check(same_rects(geom.carve(R_WIDE, HOLE, 1.0),
                     [(0, -3.5, 10, 1.5, 0), (0, 3.5, 10, 1.5, 0), (-6.5, 0, 3.5, 2, 0), (6.5, 0, 3.5, 2, 0)]),
          "grow 1: the hole is x -3..3, y -2..2")
    check(geom.carve(R_WIDE, [(20.0, 0.0), (30.0, 0.0), (30.0, 5.0)], 0.0) == [R_WIDE], "apart: [r]")
    check(geom.carve(R_WIDE, [(-20.0, -9.0), (20.0, -9.0), (20.0, 9.0), (-20.0, 9.0)], 0.0) == [], "covered: []")
    # the hole reaches y -4.5, leaving a strip under MIN_PIECE below it: the side pieces run to the edge instead
    out = geom.carve(R_WIDE, [(-2.0, -4.5), (2.0, -4.5), (2.0, 1.0), (-2.0, 1.0)], 0.0)
    check(same_rects(out, [(0, 3, 10, 2, 0), (-6, -2, 4, 3, 0), (6, -2, 4, 3, 0)]), f"no thin strip kept {out}")
    # across the east end: x 5..15 over y -1..1 -> the west piece x -10..5 between the full-width strips
    out = geom.carve(R_WIDE, [(5.0, -1.0), (15.0, -1.0), (15.0, 1.0), (5.0, 1.0)], 0.0)
    check(same_rects(out, [(0, -3, 10, 2, 0), (0, 3, 10, 2, 0), (-2.5, 0, 7.5, 1, 0)]), f"clamped to r {out}")
    # yaw 90: r covers x -5..5, y -10..10 with u = (0, 1), v = (-1, 0); the hole x -1..1, y -2..2
    out = geom.carve((0.0, 0.0, 10.0, 5.0, 90.0), [(-1.0, -2.0), (1.0, -2.0), (1.0, 2.0), (-1.0, 2.0)], 0.0)
    want = [(3, 0, 10, 2, 90), (-3, 0, 10, 2, 90), (0, -6, 4, 1, 90), (0, 6, 4, 1, 90)]
    check(same_rects(out, want, LOOSE), f"yaw 90 pieces {out}")


@helper("carve_all")
def test_carve_all():
    top = [(-20.0, 1.0), (20.0, 1.0), (20.0, 10.0), (-20.0, 10.0)]
    out = geom.carve_all([R_WIDE], [HOLE, top], 0.0)
    check(same_rects(out, [(0, -3, 10, 2, 0), (-6, 0, 4, 1, 0), (6, 0, 4, 1, 0)]),
          f"the second polygon takes the top piece; the side pieces only touch it {out}")
    check(geom.carve_all([R_WIDE], [], 0.0) == [R_WIDE], "no polygons: unchanged")
    check(geom.carve_all([], [HOLE], 0.0) == [], "no rects: []")


@helper("cut_round")
def test_cut_round():
    dia = [(0.0, -10.0), (10.0, 0.0), (0.0, 10.0), (-10.0, 0.0)]     # bounding box 20 x 20
    # a rect 8 long (<= 20) is clipped against the diamond's faces x +- y = 10: it keeps x >= 11 (y up to 1)
    check(near(geom.cut_round([(10.0, 0.0, 4.0, 1.0, 0.0)], [dia], 0.0), [(12.5, 0, 1.5, 1, 0)]),
          "short rect: clipped at the face")
    # a rect 22 long (> 20) is carved round the diamond's bounding box: it keeps x >= 10
    check(near(geom.cut_round([(10.0, 0.0, 11.0, 1.0, 0.0)], [dia], 0.0), [(15.5, 0, 5.5, 1, 0)]),
          "long rect: carved round the bounding box")
    check(same_rects(geom.cut_round([(0.0, 0.0, 20.0, 5.0, 0.0)], [HOLE], 0.0),
                     [(0, -3, 20, 2, 0), (0, 3, 20, 2, 0), (-11, 0, 9, 1, 0), (11, 0, 9, 1, 0)]),
          "a polygon inside a long rect: carved round")
    check(geom.cut_round([(0.0, 0.0, 0.5, 0.5, 0.0)], [HOLE], 0.0) == [], "a rect within the polygon: clipped away")
    check(near(geom.cut_round([(10.0, 0.0, 5.0, 1.0, 0.0)], [[(0.0, -5.0), (5.0, 0.0), (0.0, 5.0), (-5.0, 0.0)]],
                              0.0), [(10, 0, 5, 1, 0)]), "touching a small diamond's tip: unchanged")
    check(near(geom.cut_round([(10.0, 0.0, 10.0, 1.0, 0.0)], [dia], 0.0), [(15.5, 0, 4.5, 1, 0)]),
          "2 max(hu, hv) equal to the narrow side: clipped (x >= 11 of 0..20)")
    check(geom.cut_round([R_STRIP], [], 0.0) == [R_STRIP], "no polygons: unchanged")


@helper("removed_part")
def test_removed_part():
    check(near(geom.removed_part(R_STRIP, None), geom.rect_pts(R_STRIP)), "q None: all of r")
    check(near(geom.removed_part(R_STRIP, (-2.5, 0.0, 7.5, 1.0, 0.0)), [(5, -1), (10, -1), (10, 1), (5, 1)]),
          "west kept: x 5..10 removed")
    check(near(geom.removed_part(R_STRIP, (2.5, 0.0, 7.5, 1.0, 0.0)), [(-10, -1), (-5, -1), (-5, 1), (-10, 1)]),
          "east kept: x -10..-5 removed")
    check(near(geom.removed_part((0.0, 0.0, 1.0, 10.0, 0.0), (0.0, -2.5, 1.0, 7.5, 0.0)),
               [(-1, 5), (1, 5), (1, 10), (-1, 10)]), "cut along v: y 5..10 removed")
    check(geom.removed_part(R_STRIP, R_STRIP) == [], "nothing cut: []")


@helper("halves")
def test_halves():
    check(near(geom.halves((0.0, 0.0, 4.0, 1.0, 0.0)), [(-2, 0, 2, 1, 0), (2, 0, 2, 1, 0)]), "across u")
    check(near(geom.halves((0.0, 0.0, 1.0, 4.0, 0.0)), [(0, -2, 1, 2, 0), (0, 2, 1, 2, 0)]), "across v")
    check(near(geom.halves((0.0, 0.0, 4.0, 1.0, 90.0)), [(0, -2, 2, 1, 90), (0, 2, 2, 1, 90)], LOOSE), "yaw 90")
    check(near(geom.halves((0.0, 0.0, 2.0, 2.0, 0.0)), [(-1, 0, 1, 2, 0), (1, 0, 1, 2, 0)]), "a square: across u")


def clear_of_slant(r):
    """Whether rect r (yaw 0) keeps clear of SLANT: every corner on x - y <= 5, or wholly beside it."""
    x0, y0, x1, y1 = box_corners(r)
    return max(x1 - y0, x1 - y1, x0 - y0, x0 - y1) <= 5 + EPS or x0 >= 10 - EPS or y1 <= -5 + EPS


@helper("clip_fit")
def test_clip_fit():
    far = [(20.0, 0.0), (30.0, 0.0), (30.0, 5.0)]
    out = geom.clip_fit(R_STRIP, [far], 0.0, 0.5)
    check(len(out) == 1 and out[0] is R_STRIP, "apart: [r]")
    check(near(geom.clip_fit(R_STRIP, [BLOCK_E], 0.0, 0.5), [(-2.5, 0, 7.5, 1, 0)]), "a square cut: one piece")
    # the slanted cut leaves the corner (4, 1) sqrt 2 off the face: within tol 2 it is one piece
    check(near(geom.clip_fit(R_STRIP, [SLANT], 0.0, 2.0), [(-3, 0, 7, 1, 0)]), "slant within tol: one piece")
    out = geom.clip_fit(R_STRIP, [SLANT], 0.0, 1.0)
    check(len(out) > 1, f"slant over tol: halved into pieces ({len(out)})")
    check(all(clear_of_slant(r) for r in out), "every piece clear of the face")
    check(all(-10 - EPS <= box_corners(r)[0] and box_corners(r)[2] <= 10 + EPS for r in out), "every piece within r")
    # every point of r more than tol (plus a sample's half step) off the face's line is covered
    pts = [(-9.95 + 0.1 * i, -0.95 + 0.1 * j) for i in range(200) for j in range(20)]
    open_pts = [p for p in pts if (5 - (p[0] - p[1])) / math.sqrt(2) > 1.0 + 0.1
                and not any(box_corners(r)[0] <= p[0] <= box_corners(r)[2]
                            and box_corners(r)[1] <= p[1] <= box_corners(r)[3] for r in out)]
    check(not open_pts, f"nothing more than tol off the face is left open ({open_pts[:3]})")
    check(len(geom.clip_fit(R_STRIP, [], 0.0, 0.5)) == 1, "no polygons: [r]")


@helper("fit_all")
def test_fit_all():
    apart = (0.0, 20.0, 10.0, 1.0, 0.0)                 # x -10..10, y 19..21: far from BLOCK_E and SLANT
    check(geom.fit_all([], [BLOCK_E], 0.0, 0.5) == [], "no rects: []")
    check(near(geom.fit_all([R_STRIP, apart], [], 0.0, 0.5), [R_STRIP, apart]), "no polygons: the rects, in order")
    out = geom.fit_all([R_STRIP, apart], [BLOCK_E], 0.0, 0.5)
    check(near(out, [(-2.5, 0, 7.5, 1, 0), apart]), "one flat list: the cut rect, then the one the block misses")
    out = geom.fit_all([R_STRIP, apart], [BLOCK_E, BLOCK_W], 0.0, 0.5)
    check(near(out, [(0, 0, 5, 1, 0), apart]), "a rect cut by each polygon in turn")
    grown = geom.fit_all([R_STRIP], [BLOCK_E], 1.0, 1.5)
    check(near(grown, [(-3, 0, 7, 1, 0)]), "grow 1, tol 1.5: one piece, its cut standing off the polygon by grow")
    inside = (10.0, 0.0, 1.0, 1.0, 0.0)                 # wholly in BLOCK_E
    check(near(geom.fit_all([inside, apart], [BLOCK_E], 0.0, 0.5), [apart]), "a rect wholly in a polygon goes")
    # the slanted cut: over tol the strip's halved, its neighbour kept whole, and each piece is clip_fit's
    rects = [R_STRIP, apart]
    out = geom.fit_all(rects, [SLANT], 0.0, 1.0)
    each = geom.clip_fit(R_STRIP, [SLANT], 0.0, 1.0)
    check(len(each) > 1 and near(out, each + [apart]), f"a slant over tol: clip_fit's {len(each)} pieces flattened")
    check(all(clear_of_slant(r) for r in each), "every slanted piece clear of the face")
    # every cut end within tol: what's lost of the strip lies within tol (plus a sample's half step) of the face
    pts = [(-9.95 + 0.1 * i, -0.95 + 0.1 * j) for i in range(200) for j in range(20)]
    open_pts = [p for p in pts if (5 - (p[0] - p[1])) / math.sqrt(2) > 1.0 + 0.1
                and not any(box_corners(r)[0] <= p[0] <= box_corners(r)[2]
                            and box_corners(r)[1] <= p[1] <= box_corners(r)[3] for r in out)]
    check(not open_pts, f"nothing of a rect more than tol off the face is left open ({open_pts[:3]})")


@helper("disc_span")
def test_disc_span():
    o, east = (-10.0, 0.0), (1.0, 0.0)      # n = (0, -1): d runs south of the line
    check(near(geom.disc_span((0.0, 0.0), 5.0, o, east, -1.0, 1.0), (5, 15)), "through the centre: tc -+ r")
    check(near(geom.disc_span((0.0, 0.0), 5.0, o, east, 3.0, 4.0), (6, 14)), "strip 3..4 off: h = sqrt(25 - 9)")
    check(geom.disc_span((0.0, 0.0), 5.0, o, east, 6.0, 7.0) is None, "strip past the disc: None")
    check(geom.disc_span((0.0, 0.0), 5.0, o, east, 5.0, 7.0) is None, "strip tangent: None")
    # a centre 3 north of the line lies at d = -3: the strip 1..2 is 4 off it (h 3), the strip -4..-2 holds it
    check(near(geom.disc_span((0.0, 3.0), 5.0, o, east, 1.0, 2.0), (7, 13)), "side of n: south strip")
    check(near(geom.disc_span((0.0, 3.0), 5.0, o, east, -4.0, -2.0), (5, 15)), "side of n: north strip")
    check(near(geom.disc_span((0.0, 0.0), 5.0, (0.0, -10.0), (0.0, 1.0), -1.0, 1.0), (5, 15)), "a northward line")
    check(near(geom.disc_span((0.0, 0.0), 5.0, (10.0, 0.0), east, -1.0, 1.0), (-15, -5)), "the disc behind p")


@helper("disc_clear")
def test_disc_clear():
    o, east = (-10.0, 0.0), (1.0, 0.0)
    check(near(geom.disc_clear((0.0, 0.0), 5.0, o, east, 0.0, 20.0, -10.0, 10.0), [(-10, -5), (5, 10)]),
          "the length passes the centre: the disc's full width taken")
    check(near(geom.disc_clear((0.0, 0.0), 5.0, o, east, 0.0, 2.0, -10.0, 10.0), [(-10, 10)]), "length short of it")
    check(near(geom.disc_clear((0.0, 0.0), 5.0, o, east, 0.0, 5.0, -10.0, 10.0), [(-10, 10)]), "length ends tangent")
    check(near(geom.disc_clear((0.0, 0.0), 5.0, o, east, 0.0, 7.0, -10.0, 10.0), [(-10, -4), (4, 10)]),
          "length ends 3 short of the centre: the chord's half 4")
    check(near(geom.disc_clear((0.0, 0.0), 5.0, o, east, 0.0, 20.0, -5.5, 10.0), [(5, 10)]),
          "a range under MIN_PIECE dropped")
    check(geom.disc_clear((0.0, 0.0), 5.0, o, east, 0.0, 20.0, -3.0, 3.0) == [], "the disc spans the strip: []")
    check(near(geom.disc_clear((0.0, 3.0), 5.0, o, east, 0.0, 20.0, -10.0, 10.0), [(-10, -8), (2, 10)]),
          "an off-line centre at d = -3")


@helper("dist_pt_rect")
def test_dist_pt_rect():
    r = (0.0, 0.0, 2.0, 1.0, 0.0)
    check(geom.dist_pt_rect((1.0, 0.5), r) == 0.0 and geom.dist_pt_rect((2.0, 0.0), r) == 0.0, "inside, on edge: 0")
    check(near(geom.dist_pt_rect((5.0, 0.0), r), 3), "beside: 3")
    check(near(geom.dist_pt_rect((5.0, 5.0), r), 5), "off a corner: hypot(3, 4)")
    r90 = (0.0, 0.0, 2.0, 1.0, 90.0)                    # x -1..1, y -2..2
    check(near(geom.dist_pt_rect((4.0, 0.0), r90), 3) and near(geom.dist_pt_rect((0.0, 5.0), r90), 3), "yaw 90")
    r45 = (0.0, 0.0, 1.0, 1.0, 45.0)                    # corners at distance sqrt 2 on the axes
    check(near(geom.dist_pt_rect((3.0, 0.0), r45), 3 - math.sqrt(2)), "yaw 45: off a corner")
    check(near(geom.dist_pt_rect((2.0, 2.0), r45), 2 * math.sqrt(2) - 1), "yaw 45: off a face")


@helper("on_segment")
def test_on_segment():
    a, b = (0.0, 0.0), (10.0, 0.0)
    check(geom.on_segment((5.0, 0.0), a, b) and geom.on_segment(a, a, b) and geom.on_segment(b, a, b), "mid, ends")
    check(not geom.on_segment((11.0, 0.0), a, b), "collinear past the end")
    check(not geom.on_segment((5.0, 1e-6), a, b) and geom.on_segment((5.0, 1e-10), a, b), "off the line vs within eps")
    check(geom.on_segment((3.0, 4.0), (0.0, 0.0), (6.0, 8.0)), "a slanted segment")
    check(geom.on_segment((1.0, 1.0), (1.0, 1.0), (1.0, 1.0)) and not geom.on_segment((1.0, 2.0), (1.0, 1.0),
                                                                                      (1.0, 1.0)), "a point segment")
    long_b = (1e6, 0.0)                                 # the tolerance is a distance, whatever the length
    check(geom.on_segment((5e5, 1e-10), a, long_b) and not geom.on_segment((5e5, 1e-8), a, long_b), "a long segment")


@helper("in_poly")
def test_in_poly():
    check(geom.in_poly((5.0, 5.0), SQ) and not geom.in_poly((15.0, 5.0), SQ), "inside, outside")
    check(geom.in_poly((10.0, 5.0), SQ) and geom.in_poly((10.0, 10.0), SQ), "on an edge and a vertex")
    check(geom.in_poly((5.0, 5.0), SQ_CW) and not geom.in_poly((15.0, 5.0), SQ_CW) and geom.in_poly((0.0, 3.0), SQ_CW),
          "CW")
    check(not geom.in_poly((-5.0, 0.0), SQ) and not geom.in_poly((-5.0, 10.0), SQ), "level with a horizontal edge")
    check(not geom.in_poly((-10.0, 0.0), DIAMOND) and geom.in_poly((0.0, 0.0), DIAMOND)
          and geom.in_poly((-3.0, 0.0), DIAMOND), "a ray through vertices")
    check(not geom.in_poly(IN_NOTCH, NOTCHED) and geom.in_poly((10.0, 4.0), NOTCHED)
          and geom.in_poly((3.0, 15.0), NOTCHED) and geom.in_poly((17.0, 15.0), NOTCHED)
          and geom.in_poly((10.0, 8.0), NOTCHED), "concave: in the notch, under it, the two prongs, the reflex vertex")
    bad = [p for p in GRID if arc_inside(p, 0.1) is not None and geom.in_poly(p, ARC) != arc_inside(p, 0.1)]
    check(not bad, f"the arc-cut footprint against its shape ({bad[:3]})")
    bad = [p for p in GRID if (winding(p, ARC) != 0) != geom.in_poly(p, list(reversed(ARC)))]
    check(not bad, f"the arc-cut footprint CW against the winding number ({bad[:3]})")


@helper("dist_pt_poly")
def test_dist_pt_poly():
    check(geom.dist_pt_poly((5.0, 5.0), SQ) == 0.0 and geom.dist_pt_poly((10.0, 3.0), SQ) == 0.0, "inside, on: 0")
    check(near(geom.dist_pt_poly((15.0, 5.0), SQ), 5) and near(geom.dist_pt_poly((13.0, 14.0), SQ), 5), "face, corner")
    check(near(geom.dist_pt_poly((13.0, 14.0), SQ_CW), 5), "CW")
    # in the notch: off the face (10, 8) -> (20, 20) by |cross((10, 12), (0, 4))| / |(10, 12)|
    check(near(geom.dist_pt_poly(IN_NOTCH, NOTCHED), 40 / math.sqrt(244)), "in a concave notch")
    check(near(geom.dist_pt_poly((15.0, 5.0), SQ[:2] + [SQ[1]] + SQ[2:]), 5), "a repeated vertex")
    p = (0.0, 5.0)                                      # under the arc, 10 from the disc's centre
    d = geom.dist_pt_poly(p, ARC)
    check(abs(d - sampled_dist(p, ARC)) <= 0.01 and ARC_R - 10 - ARC_SAGITTA <= d <= ARC_R - 10 + EPS,
          f"under the arc-cut footprint: {d} against sampling and the disc")


@helper("poly_box")
def test_poly_box():
    check(geom.poly_box(SQ) == (0.0, 0.0, 10.0, 10.0), "a square's box")
    xs, ys = [q[0] for q in NOTCHED], [q[1] for q in NOTCHED]
    check(geom.poly_box(NOTCHED) == (min(xs), min(ys), max(xs), max(ys)), "a concave polygon's box")


BOXED_POLYS = (SQ, SQ_CW, DIAMOND, NOTCHED, ARC)
BOXED_TOLS = (0.0, 0.05, 0.1, 3.0)


@helper("in_poly_boxed")
def test_in_poly_boxed():
    bad = [(p, poly) for poly in BOXED_POLYS for p in GRID
           if geom.in_poly_boxed(p, poly, geom.poly_box(poly)) != geom.in_poly(p, poly)]
    check(not bad, f"the same answer as in_poly over the grid ({bad[:3]})")
    check(geom.in_poly_boxed((10.0, 10.0), SQ, geom.poly_box(SQ)), "a vertex on the box's corner is inside")
    check(not geom.in_poly_boxed((-5.0, 5.0), SQ, geom.poly_box(SQ)), "left of the box, its ray crossing two edges")


@helper("within_poly")
def test_within_poly():
    bad = [(p, tol) for poly in BOXED_POLYS for tol in BOXED_TOLS for p in GRID
           if geom.within_poly(p, poly, geom.poly_box(poly), tol) != (geom.dist_pt_poly(p, poly) <= tol)]
    check(not bad, f"the same answer as dist_pt_poly <= tol over the grid ({bad[:3]})")
    box = geom.poly_box(SQ)
    check(geom.within_poly((10.5, 5.0), SQ, box, 0.5), "exactly tol outside an edge, in the box's reach")
    check(not geom.within_poly((10.5, 5.0), SQ, box, 0.25), "further than tol, in the box's grown reach or not")
    check(geom.within_poly((5.0, 5.0), SQ, box, 0.0), "inside at tol 0")


@helper("segments_meet")
def test_segments_meet():
    sm = geom.segments_meet
    check(sm((0, 0), (10, 10), (0, 10), (10, 0)), "crossing")
    check(not sm((0, 0), (10, 0), (0, 1), (10, 1)), "parallel apart")
    check(sm((0, 0), (10, 0), (5, 0), (5, 5)), "T touch")
    check(sm((0, 0), (10, 0), (10, 0), (10, 5)), "a shared end")
    check(sm((0, 0), (10, 0), (5, 0), (15, 0)), "collinear overlapping")
    check(sm((0, 0), (10, 0), (10, 0), (15, 0)), "collinear end to end")
    check(not sm((0, 0), (10, 0), (11, 0), (15, 0)), "collinear apart")
    check(not sm((0, 0), (10, 0), (5, 1e-6), (5, 5)), "a near miss")
    check(not sm((0, 0), (1, 1), (0, 10), (10, 0)), "the lines cross past the segments' ends")


@helper("polys_meet")
def test_polys_meet():
    pm = geom.polys_meet
    sq = lambda x0, y0, s: [(x0, y0), (x0 + s, y0), (x0 + s, y0 + s), (x0, y0 + s)]  # noqa: E731
    check(pm(SQ, sq(5.0, 5.0, 10.0)) and not pm(SQ, sq(20.0, 0.0, 10.0)), "overlapping, apart")
    check(pm(SQ, sq(2.0, 2.0, 1.0)) and pm(sq(2.0, 2.0, 1.0), SQ), "one inside the other, either order")
    check(pm(SQ, sq(10.0, 0.0, 10.0)) and pm(SQ, sq(10.0, 10.0, 5.0)), "touching on an edge, at a corner")
    check(pm([(-5.0, 5.0), (15.0, 5.0)], SQ) and pm([(2.0, 2.0), (3.0, 3.0)], SQ)
          and not pm([(20.0, 0.0), (20.0, 10.0)], SQ), "a segment across, inside, apart")
    notch_sq = [(9.5, 12.0), (10.5, 12.0), (10.5, 13.0), (9.5, 13.0)]   # within the notch (x 6.7..13.3 at y 12)
    check(not pm(notch_sq, NOTCHED) and not pm(NOTCHED, notch_sq), "inside a concave notch: apart")
    check(pm(SQ_CW, sq(5.0, 5.0, 10.0)), "CW")


@helper("dist_poly_poly")
def test_dist_poly_poly():
    dpp = geom.dist_poly_poly
    sq = lambda x0, y0, s: [(x0, y0), (x0 + s, y0), (x0 + s, y0 + s), (x0, y0 + s)]  # noqa: E731
    check(near(dpp(SQ, sq(15.0, 0.0, 10.0)), 5), "a gap of 5")
    check(near(dpp(SQ, [(13.0, 14.0), (20.0, 14.0), (20.0, 20.0), (13.0, 20.0)]), 5), "corner to corner: hypot(3, 4)")
    check(dpp(SQ, sq(10.0, 0.0, 10.0)) == 0.0 and dpp(SQ, sq(5.0, 5.0, 10.0)) == 0.0 and dpp(SQ, sq(2.0, 2.0, 1.0))
          == 0.0, "touching, overlapping, inside: 0")
    check(near(dpp(SQ, [(15.0, 5.0), (20.0, 0.0), (20.0, 10.0)]), 5), "a vertex against a face")
    check(near(dpp([(15.0, 5.0), (20.0, 0.0), (20.0, 10.0)], SQ), 5), "either order")
    notch_sq = [(9.5, 12.0), (10.5, 12.0), (10.5, 13.0), (9.5, 13.0)]
    check(near(dpp(notch_sq, NOTCHED), 34 / math.sqrt(244)), "in the notch: (10.5, 12) off the face (10, 8)->(20, 20)")
    check(near(dpp([(0.0, 15.0), (10.0, 15.0)], SQ), 5), "a line over the square")
    check(near(dpp(SQ_CW, sq(15.0, 0.0, 10.0)), 5), "CW")


@helper("turn_cross")
def test_turn_cross():
    check(geom.turn_cross((0, 0), (1, 0), (1, 1)) == 1, "left turn: positive")
    check(geom.turn_cross((0, 0), (1, 0), (1, -1)) == -1, "right turn: negative")
    check(geom.turn_cross((0, 0), (1, 0), (2, 0)) == 0, "straight: 0")
    check(geom.turn_cross((0, 0), (2, 0), (2, 3)) == 6, "magnitude: |ab| |bc| sin")


@helper("is_convex")
def test_is_convex():
    check(geom.is_convex(SQ) and geom.is_convex(TRI), "a square, a triangle")
    check(not geom.is_convex(SQ_CW), "CW (CCW only): not convex")
    check(not geom.is_convex(NOTCHED) and not geom.is_convex(ARC), "concave footprints")
    check(geom.is_convex([(0.0, 0.0), (5.0, 0.0), (10.0, 0.0), (10.0, 10.0), (0.0, 10.0)]), "a collinear vertex")
    check(geom.is_convex([(0.0, 0.0), (5.0, 1e-12), (10.0, 0.0), (10.0, 10.0), (0.0, 10.0)]), "a dent within eps")
    check(not geom.is_convex([(0.0, 0.0), (5.0, 1e-3), (10.0, 0.0), (10.0, 10.0), (0.0, 10.0)]), "a dent past eps")


@helper("is_simple")
def test_is_simple():
    check(geom.is_simple(SQ) and geom.is_simple(SQ_CW) and geom.is_simple(TRI), "square either way, triangle")
    check(geom.is_simple(NOTCHED) and geom.is_simple(ARC), "concave footprints")
    check(not geom.is_simple(BOWTIE), "a bowtie")
    check(not geom.is_simple([(0.0, 0.0), (1.0, 0.0), (2.0, 0.0)]), "collinear: no area")
    check(not geom.is_simple([(0.0, 0.0), (1.0, 0.0)]) and not geom.is_simple([]), "under three points")
    check(not geom.is_simple([(0.0, 0.0), (10.0, 0.0), (5.0, 5.0), (10.0, 10.0), (0.0, 10.0), (5.0, 5.0)]),
          "pinched at a repeated vertex")
    check(not geom.is_simple([(0.0, 0.0), (10.0, 0.0), (5.0, 0.0), (5.0, 10.0)]), "doubling back along an edge")


@helper("drop_collinear")
def test_drop_collinear():
    mids = [(0.0, 0.0), (5.0, 0.0), (10.0, 0.0), (10.0, 5.0), (10.0, 10.0), (5.0, 10.0), (0.0, 10.0), (0.0, 5.0)]
    check(geom.drop_collinear(mids) == SQ, "edge midpoints dropped, order kept")
    check(geom.drop_collinear([(5.0, 0.0), (10.0, 0.0), (10.0, 10.0), (0.0, 10.0), (0.0, 0.0)])
          == [(10.0, 0.0), (10.0, 10.0), (0.0, 10.0), (0.0, 0.0)], "the first vertex, across the wrap")
    check(geom.drop_collinear(SQ[:2] + [SQ[1]] + SQ[2:]) == SQ, "a repeated vertex")
    check(geom.drop_collinear(NOTCHED) == NOTCHED and geom.drop_collinear(ARC) == ARC, "none to drop")
    check(len(geom.drop_collinear([(0.0, 0.0), (1.0, 0.0), (2.0, 0.0), (3.0, 0.0)])) == 3, "never under three")
    before = list(mids)
    geom.drop_collinear(mids)
    check(mids == before, "input untouched")


def check_pieces(pieces, poly, what, convex):
    """Pieces of poly: each CCW (and convex when asked), their areas summing to poly's, their vertices poly's own, and
    each piece's centroid inside poly by the winding number."""
    check(all(area(t) > EPS for t in pieces), f"{what}: every piece CCW")
    if convex:
        check(all(convex_ccw(t) for t in pieces), f"{what}: every piece convex")
    check(abs(sum(area(t) for t in pieces) - abs(area(poly))) <= LOOSE, f"{what}: the areas sum to the polygon's")
    check(all(any(near(q, v) for v in poly) for t in pieces for q in t), f"{what}: no new vertices")
    cents = [(sum(q[0] for q in t) / len(t), sum(q[1] for q in t) / len(t)) for t in pieces]
    check(all(winding(c, poly) != 0 for c in cents), f"{what}: every piece inside the polygon")


@helper("triangulate")
def test_triangulate():
    check(geom.triangulate(TRI) == [TRI], "a triangle: itself")
    tris = geom.triangulate(SQ)
    check(len(tris) == 2, "a square: two triangles")
    check_pieces(tris, SQ, "square", True)
    tris = geom.triangulate(NOTCHED)
    check(len(tris) == len(NOTCHED) - 2, "notched: n - 2 triangles")
    check_pieces(tris, NOTCHED, "notched", True)
    tris = geom.triangulate(ARC)
    check(len(tris) == len(ARC) - 2, "arc-cut: n - 2 triangles")
    check_pieces(tris, ARC, "arc-cut", True)
    try:
        geom.triangulate(SQ_CW)
        check(False, "a CW square raises ValueError")
    except ValueError:
        check(True, "a CW square raises ValueError")


@helper("merged")
def test_merged():
    a, b = [(0.0, 0.0), (10.0, 0.0), (10.0, 10.0)], [(0.0, 0.0), (10.0, 10.0), (0.0, 10.0)]
    m = geom.merged(a, b)
    check(m is not None and same_set(m, SQ) and near(area(m), 100), f"two halves across the diagonal: the square {m}")
    check(geom.merged(a, [(20.0, 0.0), (30.0, 0.0), (30.0, 10.0)]) is None, "no shared edge: None")
    check(geom.merged(a, [(10.0, 10.0), (20.0, 10.0), (20.0, 20.0)]) is None, "a shared vertex only: None")
    check(geom.merged(a, [(0.0, 0.0), (10.0, 0.0), (5.0, -5.0)]) is None, "an edge run the same way: None")


@helper("convex_parts")
def test_convex_parts():
    check(geom.convex_parts(SQ) == [SQ] and geom.convex_parts(SQ_CW) == [SQ], "a convex square (either way): itself")
    mids = [(0.0, 0.0), (5.0, 0.0), (10.0, 0.0), (10.0, 10.0), (0.0, 10.0)]
    check(geom.convex_parts(mids) == [SQ], "a collinear vertex dropped")
    parts = geom.convex_parts(NOTCHED)
    # the reflex angle at (10, 8) is 280.4 deg; a diagonal to (0, 0) or (20, 0) leaves 191.5 on one side, so no
    # single diagonal makes two convex pieces: three
    check(len(parts) == 3, f"notched: three pieces ({len(parts)})")
    check_pieces(parts, NOTCHED, "notched", True)
    check_pieces(geom.convex_parts(list(reversed(NOTCHED))), NOTCHED, "notched CW", True)
    parts = geom.convex_parts(ARC)
    check(len(parts) < len(ARC) - 2, f"arc-cut: triangles merged ({len(parts)} pieces)")
    check_pieces(parts, ARC, "arc-cut", True)
    bad = [p for p in GRID if arc_inside(p, 0.1) and not any(winding(p, t) != 0 for t in parts)]
    check(not bad, f"arc-cut: the pieces cover it ({bad[:3]})")


@helper("band_xrange")
def test_band_xrange():
    check(near(geom.band_xrange(SQ, 2.0, 5.0), (0, 10)), "a square")
    check(geom.band_xrange(SQ, 20.0, 30.0) is None, "above it: None")
    check(near(geom.band_xrange(TRI, 4.0, 6.0), (2, 8)), "a triangle: its sides at y 4 (x 2, 8) and 6 (x 3, 7)")
    check(near(geom.band_xrange(DIAMOND, -1.0, 1.0), (-5, 5)), "vertices inside the band")
    check(near(geom.band_xrange(TRI, -5.0, 2.0), (0, 10)), "the band over the base")
    check(near(geom.band_xrange(NOTCHED, 10.0, 12.0), (0, 20)), "concave: its extent across the notch")
    check(near(geom.band_xrange(SQ_CW, 2.0, 5.0), (0, 10)), "CW")
    check(near(geom.band_xrange(ARC, 9.0, 9.5), (-10, 10)), "the arc-cut footprint's prongs")
    check(near(geom.band_xrange(SQ, 0.0, 10.0), (0, 10)), "the band's edges along the square's top and bottom sides")
    # TRI in band 0..5: its base (0, 0)-(10, 0) lies on the band's lower edge, so the extent is the base, not its sides
    # at y 5 (x 2.5, 7.5)
    check(near(geom.band_xrange(TRI, 0.0, 5.0), (0, 10)), "a triangle's base on the band's edge")
    check(near(geom.band_xrange(TRI, 10.0, 15.0), (5, 5)), "touching at one vertex: the apex (5, 10)")
    check(near(geom.band_xrange(DIAMOND, 5.0, 8.0), (0, 0)), "touching at one vertex: the top (0, 5)")


@helper("band_overlap_xrange")
def test_band_overlap_xrange():
    check(near(geom.band_overlap_xrange(SQ, 2.0, 5.0), (0, 10)), "a square across the band")
    check(near(geom.band_overlap_xrange(TRI, 0.0, 5.0), (0, 10)), "a triangle's base on the band's lower edge, its "
          "body in the band: band_xrange's extent")
    check(geom.band_overlap_xrange(SQ, 10.0, 20.0) is None, "the square's top side on the band's lower edge: None")
    check(geom.band_overlap_xrange(SQ, -5.0, 0.0) is None, "the square's bottom side on the band's upper edge: None")
    check(geom.band_overlap_xrange(TRI, 10.0, 15.0) is None, "touching at the apex only: None")
    check(geom.band_overlap_xrange(SQ, 20.0, 30.0) is None, "above it: None")


@helper("band_yrange")
def test_band_yrange():
    check(near(geom.band_yrange(SQ, 2.0, 5.0), (0, 10)), "a square")
    check(near(geom.band_yrange(TRI, 1.0, 2.0), (0, 4)), "a triangle: its side y = 2x up to x 2")
    check(geom.band_yrange(SQ, 20.0, 30.0) is None, "beside it: None")
    check(near(geom.band_yrange(NOTCHED, 9.0, 11.0), (0, 8 + 12 / 10)), "concave: under the notch's tip")


@helper("clip_half")
def test_clip_half():
    out = geom.clip_half(SQ, (1.0, 0.0), 5.0)
    check(same_set(out, [(0, 0), (5, 0), (5, 10), (0, 10)]) and near(area(out), 50), f"x <= 5 {out}")
    out = geom.clip_half(SQ, (1.0, 0.0), 20.0)
    check(same_set(out, SQ) and near(area(out), 100), "all kept")
    check(geom.clip_half(SQ, (1.0, 0.0), -1.0) == [], "all cut: []")
    out = geom.clip_half(SQ, (1.0, 1.0), 10.0)
    check(same_set(out, [(0, 0), (10, 0), (0, 10)]), f"x + y <= 10 through two vertices: no doubled points {out}")
    check(near(area(geom.clip_half(SQ_CW, (1.0, 0.0), 5.0)), -50), "CW kept CW")
    # NOTCHED below y 10: the square 0..20 x 0..10 less the notch's tip, base 20/6 * 2 at y 10, height 2
    out = geom.clip_half(NOTCHED, (0.0, 1.0), 10.0)
    check(near(area(out), 200 - 10 / 3, LOOSE), f"concave below the notch's tip ({area(out)})")
    # NOTCHED above y 15: the two prongs, each a triangle 25/6 wide at y 15 and 5 high
    out = geom.clip_half(NOTCHED, (0.0, -1.0), -15.0)
    check(near(area(out), 2 * 0.5 * 25 / 6 * 5, LOOSE), f"concave cut into two prongs ({area(out)})")


@helper("strip_reach")
def test_strip_reach():
    o, east = (0.0, 0.0), (1.0, 0.0)
    block = [(10.0, -5.0), (20.0, -5.0), (20.0, 5.0), (10.0, 5.0)]
    check(near(geom.strip_reach(block, o, east, 1.0), 10), "a face square on")
    check(geom.strip_reach([(10.0, 5.0), (20.0, 5.0), (20.0, 15.0), (10.0, 15.0)], o, east, 1.0) is None, "a miss")
    check(near(geom.strip_reach([(10.0, 1.0), (20.0, 1.0), (20.0, 10.0), (10.0, 10.0)], o, east, 1.0), 10),
          "the strip's edge touching")
    off = [(10.0, 2.0), (20.0, 2.0), (20.0, 10.0), (10.0, 10.0)]
    check(geom.strip_reach(off, o, east, 1.0) is None and near(geom.strip_reach(off, o, east, 3.0), 10), "half wider")
    check(geom.strip_reach([(-20.0, -5.0), (-10.0, -5.0), (-10.0, 5.0), (-20.0, 5.0)], o, east, 1.0) is None,
          "behind: None")
    check(near(geom.strip_reach([(10.0, 0.0), (20.0, -10.0), (20.0, 10.0)], o, east, 2.0), 10), "an apex")
    # concave: a V face (reflex at (15, 0)), x = 15 - |y| / 2: the strip's edges y = +-1 meet it at 14.5
    vee = [(10.0, -10.0), (20.0, -10.0), (20.0, 10.0), (10.0, 10.0), (15.0, 0.0)]
    check(near(geom.strip_reach(vee, o, east, 1.0), 14.5), "a concave V face")
    check(near(geom.strip_reach([(-5.0, 10.0), (5.0, 10.0), (5.0, 20.0), (-5.0, 20.0)], o, (0.0, 1.0), 1.0), 10),
          "northward")
    d = (1 / math.sqrt(2), 1 / math.sqrt(2))
    check(near(geom.strip_reach([(10.0, 10.0), (20.0, 10.0), (20.0, 20.0), (10.0, 20.0)], o, d, 0.5),
               10 * math.sqrt(2), LOOSE), "diagonal onto a corner")


@helper("box_poly")
def test_box_poly():
    check(geom.box_poly((0.0, 0.0, 10.0, 5.0)) == [(0, 0), (10, 0), (10, 5), (0, 5)], "corners")
    check(area(geom.box_poly((-3.0, -2.0, 1.0, 4.0))) == 24, "CCW, area w h")
    check(geom.box_poly((1.0, 1.0, 1.0, 1.0)) == [(1, 1)] * 4, "a zero box")


@helper("grow_box")
def test_grow_box():
    check(geom.grow_box((0.0, 0.0, 10.0, 5.0), 2.0) == (-2, -2, 12, 7), "grown")
    check(geom.grow_box((0.0, 0.0, 10.0, 5.0), -1.0) == (1, 1, 9, 4), "shrunk")
    check(geom.grow_box((0.0, 0.0, 10.0, 5.0), 0.0) == (0, 0, 10, 5), "zero")


@helper("poly_center")
def test_poly_center():
    check(near(geom.poly_center(SQ), (5, 5)) and near(geom.poly_center(SQ_CW), (5, 5)), "a square, either way")
    check(near(geom.poly_center(RIGHT_TRI), (1, 1)), "a triangle")
    # DENSE: x sum 0 + ... + 19 + 20 + 20 + 0 = 230, y sum 40, over 23 vertices
    check(near(geom.poly_center(DENSE), (10, 40 / 23)), "a dense run pulls the vertex mean")


@helper("poly_centroid")
def test_poly_centroid():
    check(near(geom.poly_centroid([SQ]), (5, 5)) and near(geom.poly_centroid([SQ_CW]), (5, 5)), "a square either way")
    check(near(geom.poly_centroid([RIGHT_TRI]), (1, 1)), "a triangle: its vertex mean")
    check(near(geom.poly_centroid([DENSE]), (10, 10)), "a dense run doesn't move it")
    check(near(geom.poly_centroid([SQ20, SMALL]), PAIR_CENTRE), "two polygons weighted by area")
    # NOTCHED: the square (400 at (10, 10)) less the notch (120 at (10, 16))
    check(near(geom.poly_centroid([NOTCHED]), (10, (4000 - 1920) / 280)), "concave")
    check(near(geom.poly_centroid([[(x + 1000.0, y - 500.0) for x, y in SQ]]), (1005, -495), LOOSE), "far off")
    for what, polys in (("collinear", [[(0.0, 0.0), (1.0, 0.0), (2.0, 0.0)]]), ("no polygons", []),
                        ("an empty polygon", [[]])):
        try:
            geom.poly_centroid(polys)
            check(False, f"{what} raises ValueError")
        except ValueError:
            check(True, f"{what} raises ValueError")


@helper("frange")
def test_frange():
    check(geom.frange(0.0, 1.0, 0.25) == [0, 0.25, 0.5, 0.75, 1.0], "exact steps, both ends")
    check(near(geom.frange(0.0, 1.0, 0.3), [0, 0.3, 0.6, 0.9]), "stops short of b")
    out = geom.frange(0.0, 1.0, 0.1)
    check(len(out) == 11 and near(out[-1], 1.0), "float steps still reach b")
    check(geom.frange(2.0, 2.0, 1.0) == [2.0] and geom.frange(3.0, 2.0, 1.0) == [], "a == b, a > b")


@helper("free_spans")
def test_free_spans():
    fs = geom.free_spans
    check(fs(0.0, 10.0, []) == [(0, 10)], "no cuts")
    check(fs(0.0, 10.0, [(3.0, 5.0)]) == [(0, 3), (5, 10)], "a middle cut")
    check(fs(0.0, 10.0, [(-2.0, 2.0)]) == [(2, 10)] and fs(0.0, 10.0, [(8.0, 12.0)]) == [(0, 8)], "over each end")
    check(fs(0.0, 10.0, [(-1.0, 11.0)]) == [], "covered")
    check(fs(0.0, 10.0, [(10.0, 12.0)]) == [(0, 10)] and fs(0.0, 10.0, [(-3.0, 0.0)]) == [(0, 10)], "touching")
    check(fs(0.0, 10.0, [(MIN_PIECE / 2, 10.0)]) == [], "a remnant under MIN_PIECE")
    check(fs(0.0, 10.0, [(2.0, 4.0), (3.0, 6.0)]) == [(0, 2), (6, 10)]
          and fs(0.0, 10.0, [(3.0, 6.0), (2.0, 4.0)]) == [(0, 2), (6, 10)], "overlapping cuts, either order")


@helper("edge_hit")
def test_edge_hit():
    check(near(geom.edge_hit(SQ, 5.0, True), (10, (-1, 0))) and near(geom.edge_hit(SQ, 5.0, False), (0, (1, 0))),
          "a square's top and bottom, with their directions")
    check(near(geom.edge_hit(SQ_CW, 5.0, True), (10, (1, 0))), "CW: the side's own direction")
    check(geom.edge_hit(SQ, 15.0, True) is None, "beside it: None")
    check(near(geom.edge_hit(SQ, 0.0, True)[0], 10) and near(geom.edge_hit(SQ, 0.0, False)[0], 0),
          "on a vertical side: the horizontal sides' ends")
    s5 = math.sqrt(5)
    check(near(geom.edge_hit(TRI, 2.5, True), (5, (-1 / s5, -2 / s5))), "a slanted side")
    check(near(geom.edge_hit(TRI, 5.0, True)[0], 10), "at the apex")
    check(near(geom.edge_hit(NOTCHED, 10.0, True)[0], 8) and near(geom.edge_hit(NOTCHED, 5.0, True)[0], 14),
          "concave: the notch is the upper side")


@helper("lower_spans")
def test_lower_spans():
    ls = geom.lower_spans
    west, east = ((0.0, -6.0), (4.0, -6.0)), ((6.0, -6.0), (10.0, -6.0))   # under SQ's lower side y 0
    check(ls(SQ, [west, east], 1.0) == [(0, 4), (6, 10)], "two walks under the square, 2 apart: gap 1 keeps both")
    check(ls(SQ, [west, east], 2.0) == [(0, 10)], "gap 2: 6 lies within 2 of 4, merged")
    check(ls(SQ, [east, west], 1.0) == [(0, 4), (6, 10)], "west to east whatever the order given")
    check(ls(SQ, [((4.0, -6.0), (0.0, -6.0))], 0.0) == [(0, 4)], "a segment drawn east to west: (lo, hi)")
    check(ls(SQ, [((0.0, -6.0), (6.0, -6.0)), ((4.0, -6.0), (10.0, -6.0))], 0.0) == [(0, 10)], "overlapping: merged")
    check(ls(SQ, [((0.0, -6.0), (10.0, -6.0)), ((2.0, -6.0), (4.0, -6.0))], 0.0) == [(0, 10)],
          "one inside another: the outer one")
    check(ls(SQ, [((0.0, 16.0), (10.0, 16.0))], 1.0) == [], "a walk over the upper side (midpoint y 16 > 0): none")
    check(ls(SQ, [((2.0, 0.0), (8.0, 0.0))], 1.0) == [], "a midpoint on the lower side (y 0, not south of it): none")
    check(ls(SQ, [((12.0, -6.0), (18.0, -6.0))], 1.0) == [], "a midpoint beside the square (x 15, no edge_hit): none")
    # NOTCHED's lower side is y 0 all along; the notch reaches down to (10, 8) from above
    check(ls(NOTCHED, [((8.0, 12.0), (12.0, 12.0)), ((5.0, -3.0), (15.0, -3.0))], 0.0) == [(5, 15)],
          "concave: one in the notch (over the lower side) is left out, one under the footprint kept")
    check(ls(SQ, [], 1.0) == [], "no segments")


@helper("nearest_in")
def test_nearest_in():
    ni = geom.nearest_in
    # x 40, inset 2: (0, 10) gives 8 (32 off), (50, 60) gives 52 (12 off)
    check(ni([(0.0, 10.0), (50.0, 60.0)], 40.0, 2.0) == 52.0, "the nearer span, x moved to its inset end")
    check(ni([(0.0, 10.0)], 5.0, 1.0) == 5.0, "x inside a span's inset: x itself")
    check(ni([(0.0, 10.0)], -5.0, 1.0) == 1.0 and ni([(0.0, 10.0)], 15.0, 1.0) == 9.0, "x west, east: the inset ends")
    check(ni([(0.0, 4.0)], 10.0, 2.0) == 2.0, "a span exactly twice the inset: its middle")
    check(ni([(0.0, 3.0)], 1.0, 2.0) is None, "a span shorter than twice the inset: None")
    check(ni([(0.0, 3.0), (20.0, 30.0)], 1.0, 2.0) == 22.0, "a short span skipped for a longer one further off")
    check(ni([(0.0, 10.0), (20.0, 30.0)], 15.0, 0.0) == 10.0, "a tie (5 off each way): the first span")
    check(ni([], 5.0, 1.0) is None, "no spans: None")


@helper("Index")
def test_index():
    rects = [(0.0, 0.0, 1.0, 1.0, 0.0), (10.0, 0.0, 1.0, 1.0, 0.0), (5.0, 5.0, 0.5, 0.5, 45.0),
             (-10.0, -10.0, 1.0, 1.0, 0.0), (0.0, 20.0, 10.0, 1.0, 90.0)]
    ix = geom.Index(rects, 4.0)
    check(0 in ix.near((0.0, 0.0), 0.0) and 1 not in ix.near((0.0, 0.0), 0.0), "near: its own cell")
    check(ix.near((0.0, 0.0), 30.0) == set(range(len(rects))) and ix.near((100.0, 100.0), 1.0) == set(),
          "near: all, none")
    check(ix.covered((0.0, 0.0)) and ix.covered((1.0, 1.0)) and not ix.covered((1.5, 0.0)), "covered: in, edge, out")
    check(ix.covered((1.5, 0.0), 0.5) and not ix.covered((1.5, 0.0), 0.4), "covered within tol")
    check(ix.covered((5.7, 5.0)) and not ix.covered((5.8, 5.0)), "a yaw 45 rect: corner at sqrt(0.5) = 0.707")
    check(ix.covered((-10.5, -10.5)) and not ix.covered((-8.5, -10.0)), "negative cells")
    check(ix.covered((0.5, 29.5)) and not ix.covered((1.5, 29.5)), "a yaw 90 rect over several cells")
    # every grid point against the rects' boxes worked without dist_pt_rect (yaw 0 and 90 ones)
    boxes = [box_corners(r) for r in rects if round(r[4]) % 90 == 0]
    ix2 = geom.Index([r for r in rects if round(r[4]) % 90 == 0], 4.0)
    pts = [(-12.25 + 0.5 * i, -12.25 + 0.5 * j) for i in range(50) for j in range(90)]
    bad = [p for p in pts if ix2.covered(p, 0.3) != any(
        math.hypot(max(b[0] - p[0], p[0] - b[2], 0), max(b[1] - p[1], p[1] - b[3], 0)) <= 0.3 for b in boxes)]
    check(not bad, f"covered against the boxes ({bad[:3]})")
    check(geom.Index([], 4.0).near((0.0, 0.0), 5.0) == set() and not geom.Index([], 4.0).covered((0.0, 0.0)),
          "an empty index")


def public_helpers():
    return sorted(name for name, obj in vars(geom).items() if not name.startswith("_")
                  and (inspect.isfunction(obj) or inspect.isclass(obj)) and obj.__module__ == geom.__name__)


def main():
    for name, fn in TESTS:
        current[0] = name
        fn()
    current[0] = "coverage"
    missing = sorted(set(public_helpers()) - set(name for name, _ in TESTS))
    check(not missing, f"every public helper of seoul_landscape_geom has a test here (missing {missing})")
    print("checks per helper: " + ", ".join(f"{name} {counts.get(name, 0)}" for name, _ in TESTS))
    if failures:
        print(f"{len(failures)} FAILED")
        return 1
    print(f"ALL PASS ({sum(counts.values())} checks over {len(TESTS)} helpers)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
