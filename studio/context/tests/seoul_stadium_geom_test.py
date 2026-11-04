#!/usr/bin/env python3
"""Offline test of studio/context/seoul_stadium_geom.py: the strip fill's and the pieces' areas (holes inside the
region, across its edges, overlapping, inside the inner polygon and outside it all), that no two pieces overlap and
every piece stays in its region, the validation errors, oblique pieces for leaning spans, vertical sides,
ring_trapezoids and chord rings, and triangulate (a convex, a notched and a clockwise polygon with straight runs:
the triangles CCW, their areas summing to the polygon's, none overlapping; a polygon that crosses itself refused),
strip_fill_parts (a hole whose lower edge rises THIN_RISE across the region: that strip dropped, the kept and dropped
trapezoids' areas the region's less the hole's, every kept strip at least min_height high; with no min_height it is
strip_fill), trapezoid_polygon and bbox / bbox_meet.
Run from the repo root: python3 studio/context/tests/seoul_stadium_geom_test.py
Prints one FAIL line per failed check and exits 1, or prints ALL PASS last.
"""
from __future__ import annotations

import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import seoul_stadium_geom as geom  # noqa: E402

REL_AREA_TOL = 1e-6  # the brief's relative area tolerance
POINT_EPS = 1e-6  # a piece vertex this close to a boundary is on it
WORLD_EPS = 1e-9  # local-to-world round trips agree this closely

STADIUM_OUTER_R = 249.0
STADIUM_INNER_R = 27.5
STADIUM_SIDES = 120
THIN_SIDES = 48
THIN_OUTER_R = 30.0
THIN_INNER_R = 29.0  # close enough to the outer radius that annulus spans lean past their width
THIN_RISE = 0.005    # a hole edge's rise across the square: lower than MIN_STRIP
MIN_STRIP = 0.02     # the strip_fill_parts test's min_height

failures: list[str] = []


def check(ok: bool, what: str) -> None:
    if not ok:
        failures.append(what)
        print("FAIL " + what)


def close(a: float, b: float, rel: float = REL_AREA_TOL) -> bool:
    return abs(a - b) <= rel * max(abs(a), abs(b), 1.0)


def raises(fn) -> bool:
    try:
        fn()
    except ValueError:
        return True
    return False


def trap_area(t: geom.Trapezoid) -> float:
    y0, y1, xl0, xr0, xl1, xr1 = t
    return ((xr0 - xl0) + (xr1 - xl1)) / 2 * (y1 - y0)


def bbox(poly: list[geom.Point]) -> tuple[float, float, float, float]:
    xs, ys = [p[0] for p in poly], [p[1] for p in poly]
    return min(xs), min(ys), max(xs), max(ys)


def overlap(a: list[geom.Point], b: list[geom.Point]) -> float:
    common = geom.clip_convex(a, b)
    return geom.polygon_area(common) if len(common) >= 3 else 0.0


def count_overlaps(polys: list[list[geom.Point]]) -> int:
    boxes = sorted(((bbox(p), p) for p in polys), key=lambda bp: bp[0][1])
    bad = 0
    for i, (ba, pa) in enumerate(boxes):
        for bb, pb in boxes[i + 1:]:
            if bb[1] > ba[3] + POINT_EPS:
                break
            if bb[0] > ba[2] + POINT_EPS or ba[0] > bb[2] + POINT_EPS:
                continue
            if overlap(pa, pb) > geom.AREA_EPS:
                bad += 1
    return bad


def region_part(shape, outer, inner) -> float:
    """The area of a convex shape's part inside the region (inside outer, outside inner)."""
    return overlap(shape, outer) - (overlap(shape, inner) if inner is not None else 0.0)


def expected_area(outer, inner, holes) -> float:
    """The region's area less the holes', by inclusion and exclusion over hole pairs (test data has no point in
    three holes)."""
    want = geom.polygon_area(outer) - (geom.polygon_area(inner) if inner is not None else 0.0)
    want -= sum(region_part(h, outer, inner) for h in holes)
    for i, h in enumerate(holes):
        for g in holes[i + 1:]:
            both = geom.clip_convex(h, g)
            if len(both) >= 3:
                want += region_part(both, outer, inner)
    return want


def check_region(name: str, outer, inner, holes) -> list[geom.Piece]:
    """Fills the region and checks every property the brief names; returns the pieces."""
    traps = geom.strip_fill(outer, inner, holes)
    want = expected_area(outer, inner, holes)
    check(close(sum(trap_area(t) for t in traps), want), name + ": trapezoid area")
    pieces = [p for t in traps for p in geom.trapezoid_pieces(t)]
    check(close(geom.pieces_area(pieces), want), name + ": pieces area")
    polys = [geom.piece_polygon(p) for p in pieces]
    check(count_overlaps(polys) == 0, name + ": pieces overlap")
    cutters = ([inner] if inner is not None else []) + list(holes)
    for poly in polys:
        check(all(geom.inside_convex(outer, v, -POINT_EPS) for v in poly), name + ": piece leaves the outer polygon")
        for c in cutters:
            check(not any(geom.inside_convex(c, v, POINT_EPS) for v in poly), name + ": piece vertex in a cutter")
            check(overlap(poly, c) <= geom.AREA_EPS, name + ": piece overlaps a cutter")
    return pieces


def test_stadium_annulus() -> None:
    outer = geom.regular_polygon(0, 0, STADIUM_OUTER_R, STADIUM_SIDES, 0)
    half_step = 360 / STADIUM_SIDES / 2
    inner = geom.regular_polygon(0, 0, STADIUM_INNER_R, STADIUM_SIDES, -half_step)
    flush_x = STADIUM_INNER_R * math.cos(math.radians(half_step))  # the inner polygon's vertical right edge
    holes = [
        geom.rect(flush_x + 10, 0, 20, 4, 0),  # flush against the inner polygon's vertical edge
        geom.rect(flush_x + 30, 0, 20, 30, 0),  # sharing its left side with the hole above
        geom.rect(150 * math.cos(math.radians(36)), 150 * math.sin(math.radians(36)), 30, 60, 36),
        geom.rect(-120, -40, 18, 50, -4),  # touching nothing else
        geom.rect(-60, 170, 25, 40, 60),
        geom.regular_polygon(0, -180, 20, 6, 15),
        geom.rect(-STADIUM_INNER_R, 8, 12, 9, 36),  # straddles the inner polygon's edge
        geom.rect(0, STADIUM_OUTER_R, 30, 14, -4),  # straddles the outer polygon's edge
        geom.rect(-200, -60, 30, 20, 66),  # these two overlap each other
        geom.rect(-185, -60, 30, 20, 0),
        geom.rect(0, 0, 12, 4, 0),  # wholly inside the inner polygon
        geom.rect(400, 0, 10, 10, 0),  # wholly outside the outer polygon
    ]
    check_region("stadium annulus", outer, inner, holes)


def test_errors() -> None:
    outer = geom.regular_polygon(0, 0, STADIUM_OUTER_R, STADIUM_SIDES, 0)
    inner = geom.regular_polygon(0, 0, STADIUM_INNER_R, STADIUM_SIDES, 0)
    bent = [(0, 0), (10, 0), (5, 2), (10, 10), (0, 10)]
    check(raises(lambda: geom.strip_fill(bent)), "non-convex outer")
    check(raises(lambda: geom.strip_fill(inner, outer)), "inner larger than outer")


def test_disc_and_thin_ring() -> None:
    disc = geom.regular_polygon(5, -3, STADIUM_OUTER_R, STADIUM_SIDES, 7)
    check_region("disc", disc, None, [geom.rect(40, 60, 30, 20, 36), geom.rect(-100, 0, 10, 80, 0),
                                      geom.rect(-STADIUM_OUTER_R, 0, 40, 40, 60)])
    outer = geom.regular_polygon(0, 0, THIN_OUTER_R, THIN_SIDES, 0)
    inner = geom.regular_polygon(0, 0, THIN_INNER_R, THIN_SIDES, 0)
    check_region("48-gon thin ring", outer, inner, [])
    leaning = [t for t in geom.strip_fill(outer, inner) if max(t[2], t[4]) > min(t[3], t[5]) + geom.LENGTH_EPS]
    check(len(leaning) > 0, "48-gon thin ring: some spans lean past their width")
    check_region("48-gon wide ring", outer, geom.regular_polygon(0, 0, 12, THIN_SIDES, 3),
                 [geom.rect(20, 0, 3, 3, 36), geom.rect(12, 12, 6, 30, 36)])
    check_region("48-gon thin ring, a riser across it", outer, inner, [geom.rect(0, 29.5, 4, 6, -4)])


def test_vertical_sides_and_triangles() -> None:
    square = geom.regular_polygon(0, 0, 10, 4, 45)
    pieces = check_region("square", square, None, [])
    check(all(p["kind"] == geom.KIND_BOX for p in pieces), "square: vertical sides give no triangle")
    check(len(geom.trapezoid_pieces((0, 1, 0, 4, 0, 4))) == 1, "rectangle trapezoid is one box")
    one_side = geom.trapezoid_pieces((0, 2, 0, 4, 1, 4))
    check([p["kind"] for p in one_side] == [geom.KIND_BOX, geom.KIND_TRI], "one slanted side gives one triangle")
    for t in ((0, 2, 0, 4, 1, 3), (0, 2, 1, 3, 0, 4), (0, 3, 0, 0, -2, 2)):
        pieces = geom.trapezoid_pieces(t)
        check(close(geom.pieces_area(pieces), trap_area(t)), "pieces tile trapezoid %r" % (t,))
        for p in pieces:
            if p["kind"] == geom.KIND_TRI:
                corner, h_end, v_end = p["points"]
                check(corner[1] == h_end[1] and corner[0] == v_end[0], "triangle vertex order %r" % (p["points"],))
    for t in ((0, 1, 0, 1, 5, 6), (0, 1, 0, 0, 1, 2), (0, 1, 5, 7, 0, 1), (0, 2, 0, 1, 3, 3)):
        pieces = geom.trapezoid_pieces(t)
        check(close(geom.pieces_area(pieces), trap_area(t)), "oblique pieces tile trapezoid %r" % (t,))
        polys = [geom.piece_polygon(p) for p in pieces]
        check(count_overlaps(polys) == 0, "oblique pieces of %r overlap" % (t,))
        for p in pieces:
            corner, a_end, b_end = p["points"]
            dot = (a_end[0] - corner[0]) * (b_end[0] - corner[0]) + (a_end[1] - corner[1]) * (b_end[1] - corner[1])
            check(p["kind"] == geom.KIND_TRI and abs(dot) < POINT_EPS, "oblique piece of %r is a right triangle" % (t,))


def test_rect_and_area() -> None:
    r = geom.rect(3, 4, 10, 2, 36)
    check(close(geom.polygon_area(r), 20), "rect area")
    check(geom._signed_area(r) > 0, "rect is CCW")
    n, rad = 12, 5.0
    want = n / 2 * rad * rad * math.sin(2 * math.pi / n)
    check(close(geom.polygon_area(geom.regular_polygon(1, 1, rad, n, 10)), want), "regular polygon area")


# A notched polygon, clockwise, with two vertices on straight runs (the second and the last).
NOTCHED_CW = [(0.0, 0.0), (0.0, 2.0), (0.0, 4.0), (6.0, 4.0), (6.0, 0.0), (4.0, 0.0), (4.0, 3.0), (2.0, 3.0),
              (2.0, 0.0), (1.0, 0.0)]
NOTCHED_AREA = 6.0 * 4.0 - 2.0 * 3.0
CROSSED = [(0.0, 0.0), (4.0, 4.0), (4.0, 0.0), (0.0, 4.0)]


def check_triangles(points: list[geom.Point], want: float, label: str) -> None:
    tris = geom.triangulate(points)
    check(all(len(t) == 3 and geom._signed_area(t) > 0 for t in tris), "triangulate %s: every triangle CCW" % label)
    check(close(sum(geom.polygon_area(t) for t in tris), want), "triangulate %s: the triangles' area is the "
          "polygon's" % label)
    apart = all(geom.polygon_area(geom.clip_convex(a, b)) <= geom.AREA_EPS for i, a in enumerate(tris)
                for b in tris[i + 1:] if len(geom.clip_convex(a, b)) >= geom.MIN_POLYGON_SIDES)
    check(apart, "triangulate %s: no two triangles overlap" % label)


def test_triangulate() -> None:
    hexagon = geom.regular_polygon(1, 2, 3.0, 6, 15)
    check_triangles(hexagon, geom.polygon_area(hexagon), "a convex hexagon")
    check_triangles(NOTCHED_CW, NOTCHED_AREA, "a notched clockwise polygon")
    try:
        geom.triangulate(CROSSED)
        check(False, "triangulate refuses a polygon that crosses itself")
    except ValueError:
        pass


def to_world(seg: geom.RingSegment, x: float, y: float) -> geom.Point:
    a = math.radians(seg["yaw"])
    cx, cy = seg["centre"]
    return (cx + x * math.cos(a) - y * math.sin(a), cy + x * math.sin(a) + y * math.cos(a))


def near(p: geom.Point, q: geom.Point) -> bool:
    return math.hypot(p[0] - q[0], p[1] - q[1]) < WORLD_EPS * max(1.0, math.hypot(*q))


def test_ring_trapezoids() -> None:
    r_in, r_out, n, phase = 100.0, 112.0, THIN_SIDES, 2.0
    segs = geom.ring_trapezoids(3, -2, r_in, r_out, n, phase)
    check(len(segs) == n, "ring: one segment per side")
    want = geom.polygon_area(geom.regular_polygon(0, 0, r_out, n, 0)) - geom.polygon_area(
        geom.regular_polygon(0, 0, r_in, n, 0))
    pieces = [geom.trapezoid_pieces(s["trap"]) for s in segs]
    check(close(sum(geom.pieces_area(p) for p in pieces), want), "ring: area")
    check(all(len(p) == 3 for p in pieces), "ring: each segment is a box and two triangles")
    for i, s in enumerate(segs):
        y0, y1, xl0, xr0, xl1, xr1 = s["trap"]
        corners = (to_world(s, xr0, y0), to_world(s, xr1, y1), to_world(s, xl1, y1), to_world(s, xl0, y0))
        named = (s["inner_start"], s["outer_start"], s["outer_end"], s["inner_end"])
        check(all(near(c, w) for c, w in zip(corners, named)), "ring: segment %d local frame matches its corners" % i)
        nxt = segs[(i + 1) % n]
        check(s["inner_end"] == nxt["inner_start"] and s["outer_end"] == nxt["outer_start"],
              "ring: segments %d and %d share their radial edge" % (i, i + 1))
    part = geom.ring_trapezoids(0, 0, r_in, r_out, n, 0, 350, 20)
    check(len(part) == 4, "ring: a sweep across 0 degrees picks its segments (got %d)" % len(part))
    check(raises(lambda: geom.ring_trapezoids(0, 0, r_in, r_out, n, 0, 10)), "ring: a0 without a1")


def test_chord_ring() -> None:
    segs = geom.chord_ring(1, 2, 50, 54, 30, 90, 6)
    check(len(segs) == 6, "chord ring: segment count")
    step = math.radians(10)
    for s in segs:
        check(close(s["outer_chord"], 2 * 54 * math.sin(step / 2)), "chord ring: outer chord")
        check(close(math.dist(s["inner_start"], s["inner_end"]), s["inner_chord"]), "chord ring: inner chord")
        box = geom.chord_segment_box(s)
        check(close(box["depth"], 4) and close(box["length"], 2 * 52 * math.sin(step / 2)), "chord box: size")
        check(close(math.dist(box["centre"], (1, 2)), 52 * math.cos(step / 2)), "chord box: centre radius")
        axis = math.radians(box["yaw"])
        chord = (s["outer_end"][0] - s["outer_start"][0], s["outer_end"][1] - s["outer_start"][1])
        check(abs(chord[0] * math.sin(axis) - chord[1] * math.cos(axis)) < POINT_EPS, "chord box: yaw along chord")


def test_strip_fill_parts() -> None:
    square = geom.rect(0, 0, 20, 20, 0)
    hole = [(-6.0, 2.0), (6.0, 2.0 + THIN_RISE), (6.0, 8.0), (-6.0, 8.0)]
    fill = geom.strip_fill_parts(square, None, [hole], MIN_STRIP)
    total = sum(trap_area(t) for t in fill.kept + fill.dropped)
    check(close(total, geom.polygon_area(square) - geom.polygon_area(hole)), "strip_fill_parts: kept and dropped "
          "cover the square less the hole")
    check(len(fill.dropped) > 0 and all(t[1] - t[0] < MIN_STRIP for t in fill.dropped)
          and all(t[1] - t[0] >= MIN_STRIP for t in fill.kept), "strip_fill_parts: the strip under the hole's rising "
          "edge dropped, every kept strip at least min_height high")
    check(geom.strip_fill_parts(square, None, [hole]).kept == geom.strip_fill(square, None, [hole]),
          "strip_fill_parts: without min_height, strip_fill")
    t = fill.dropped[0]
    check(close(geom.polygon_area(geom.trapezoid_polygon(t)), trap_area(t))
          and geom._signed_area(geom.trapezoid_polygon(t)) > 0, "trapezoid_polygon: CCW, the trapezoid's area")
    check(geom.bbox(hole) == (-6.0, 2.0, 6.0, 8.0) and geom.bbox_meet(geom.bbox(hole), geom.bbox(square))
          and not geom.bbox_meet(geom.bbox(hole), (7.0, 0.0, 9.0, 1.0)), "bbox and bbox_meet")


def main() -> None:
    test_stadium_annulus()
    test_strip_fill_parts()
    test_errors()
    test_disc_and_thin_ring()
    test_vertical_sides_and_triangles()
    test_rect_and_area()
    test_ring_trapezoids()
    test_chord_ring()
    test_triangulate()
    if len(failures) > 0:
        print("FAIL %d checks" % len(failures))
        sys.exit(1)
    print("ALL PASS")


if __name__ == "__main__":
    main()
