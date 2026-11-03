#!/usr/bin/env python3
"""Offline test of studio/context/seoul_stadium_parts.py on the plan core's real rows writer (seoul_rows): through
seoul_rows.corners, every box and wedge row's corners equal its intended plan piece at z0 and z1; a ring's segments
land on the n-gon's vertices; the rows' plan footprints sum to the region's area and never overlap, for a slab (an
annulus with holes across its edges), rings (whole and a sweep) and prisms (a trapezoid, a leaning parallelogram, a
rectangle).
Run from the repo root: python3 studio/context/tests/seoul_stadium_parts_test.py
Prints one FAIL line per failed check and exits 1, or prints ALL PASS last.
"""
from __future__ import annotations

import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import seoul_rows  # noqa: E402
import seoul_stadium_geom as geom  # noqa: E402
import seoul_stadium_parts as parts  # noqa: E402

POINT_TOL = 1e-6  # the brief's corner tolerance
REL_AREA_TOL = 1e-6  # relative area tolerance
FINISH = seoul_rows.FINISH_PALETTE + "Concrete"
Z0, Z1 = 2.0, 3.5

failures: list[str] = []


def check(ok: bool, what: str) -> None:
    if not ok:
        failures.append(what)
        print("FAIL " + what)


def close(a: float, b: float) -> bool:
    return abs(a - b) <= REL_AREA_TOL * max(abs(a), abs(b), 1.0)


def same_points(got: list, want: list) -> bool:
    """Every point in each list is within POINT_TOL of one in the other, and the counts match."""
    def covered(a: list, b: list) -> bool:
        return all(any(math.dist(p, q) <= POINT_TOL for q in b) for p in a)
    return len(got) == len(want) and covered(got, want) and covered(want, got)


def extruded(plan: list) -> list:
    return [(p[0], p[1], z) for z in (Z0, Z1) for p in plan]


def footprint(w, index: int) -> list:
    """A row's plan outline at Z0, CCW."""
    pts: list = []
    for c in w.corners(index):
        if abs(c[2] - Z0) <= POINT_TOL and not any(math.dist(c[:2], p) <= POINT_TOL for p in pts):
            pts.append(c[:2])
    mx, my = sum(p[0] for p in pts) / len(pts), sum(p[1] for p in pts) / len(pts)
    return sorted(pts, key=lambda p: math.atan2(p[1] - my, p[0] - mx))


def check_rows(name: str, w, rows: list, plans: list) -> None:
    """Each row's corners against its intended plan polygon, and every corner at Z0 or Z1."""
    check(len(rows) == len(plans), name + ": one row per piece")
    for index, plan in zip(rows, plans):
        check(same_points(w.corners(index), extruded(plan)), name + ": row %d corners" % index)


def overlap(a: list, b: list) -> float:
    common = geom.clip_convex(a, b)
    return geom.polygon_area(common) if len(common) >= 3 else 0.0


def check_tiling(name: str, polys: list, want_area: float) -> None:
    check(close(sum(geom.polygon_area(p) for p in polys), want_area), name + ": footprint area")
    bad = 0
    for i, a in enumerate(polys):
        for b in polys[i + 1:]:
            if overlap(a, b) > geom.AREA_EPS:
                bad += 1
    check(bad == 0, name + ": %d footprint pairs overlap" % bad)


def writer():
    w = seoul_rows.RowWriter()
    return w, w.model("Test")


def test_slab() -> None:
    outer = geom.regular_polygon(10, -5, 60, 48, 0)
    inner = geom.regular_polygon(10, -5, 20, 48, 0)
    holes = [geom.rect(50, 20, 8, 14, 36), geom.rect(10, 15, 6, 10, -4), geom.rect(10, 55, 10, 12, 60)]
    pieces = [p for t in geom.strip_fill(outer, inner, holes) for p in geom.trapezoid_pieces(t)]
    w, m = writer()
    rows = parts.slab(w, pieces, Z0, Z1, finish=FINISH, model=m)
    check_rows("slab", w, rows, [geom.piece_polygon(p) for p in pieces])
    shapes = {w.part(i)[0] for i in rows}
    check(shapes == {seoul_rows.SHAPE_BOX, seoul_rows.SHAPE_WEDGE}, "slab: boxes and wedges")
    want = geom.polygon_area(outer) - geom.polygon_area(inner)
    want -= sum(overlap(h, outer) - overlap(h, inner) for h in holes)
    check_tiling("slab", [footprint(w, i) for i in rows], want)


def segment_plans(seg: dict) -> list:
    """The segment's pieces in plan, by the ring frame geom documents."""
    a = math.radians(seg["yaw"])
    c, s = math.cos(a), math.sin(a)
    cx, cy = seg["centre"]
    return [[(cx + x * c - y * s, cy + x * s + y * c) for x, y in geom.piece_polygon(p)]
            for p in geom.trapezoid_pieces(seg["trap"])]


def test_ring() -> None:
    cx, cy, r_in, r_out, n, phase = -30.0, 12.0, 80.0, 92.0, 36, 5.0
    w, m = writer()
    per_segment = parts.ring(w, cx, cy, r_in, r_out, n, phase, Z0, Z1, finish=FINISH, model=m)
    check(len(per_segment) == n, "ring: one row list per segment")
    segs = geom.ring_trapezoids(cx, cy, r_in, r_out, n, phase)
    inner, outer = geom.regular_polygon(cx, cy, r_in, n, phase), geom.regular_polygon(cx, cy, r_out, n, phase)
    polys: list = []
    for k, (rows, seg) in enumerate(zip(per_segment, segs)):
        check(len(rows) == 3, "ring: segment %d is a box and two wedges" % k)
        check_rows("ring segment %d" % k, w, rows, segment_plans(seg))
        verts = [p for i in rows for p in footprint(w, i)]
        for v in (inner[k], inner[(k + 1) % n], outer[k], outer[(k + 1) % n]):
            check(any(math.dist(v, p) <= POINT_TOL for p in verts), "ring: segment %d reaches n-gon vertex" % k)
        polys += [footprint(w, i) for i in rows]
    check_tiling("ring", polys, geom.polygon_area(outer) - geom.polygon_area(inner))
    w2, m2 = writer()
    part = parts.ring(w2, cx, cy, r_in, r_out, n, phase, Z0, Z1, finish=FINISH, model=m2, a0_deg=phase, a1_deg=phase + 90)
    check(len(part) == n // 4, "ring: a quarter sweep from a vertex gives a quarter of the segments (got %d)" % len(part))


def test_prism() -> None:
    def turned(points: list, yaw: float, dx: float, dy: float) -> list:
        a = math.radians(yaw)
        return [(dx + x * math.cos(a) - y * math.sin(a), dy + x * math.sin(a) + y * math.cos(a)) for x, y in points]

    quads = {
        "trapezoid": turned([(0, 0), (10, 0), (7, 4), (2, 4)], 36, 5, -3),
        "leaning parallelogram": turned([(0, 0), (1, 0), (6, 3), (5, 3)], -4, 0, 0),
        "rectangle": geom.rect(3, 3, 6, 2, 60),
        "clockwise trapezoid": turned([(0, 0), (3, 5), (5, 5), (8, 0)], 66, -2, 1),
    }
    for name, quad in quads.items():
        w, m = writer()
        rows = parts.prism(w, quad, Z0, Z1, finish=FINISH, model=m)
        polys = [footprint(w, i) for i in rows]
        check_tiling("prism " + name, polys, geom.polygon_area(quad))
        for poly in polys:
            check(all(geom.inside_convex(quad, v, -POINT_TOL) for v in poly), "prism %s: a row leaves it" % name)
    w, m = writer()
    check(len(parts.prism(w, geom.rect(0, 0, 4, 2, 36), Z0, Z1, finish=FINISH, model=m)) == 1, "rectangle: one box")
    for bad in ([(0, 0), (4, 0), (5, 3), (0, 2)], [(0, 0), (4, 0), (2, 2)]):
        try:
            parts.prism(w, bad, Z0, Z1, finish=FINISH, model=m)
            check(False, "prism %r raises" % (bad,))
        except ValueError:
            pass


def main() -> None:
    test_slab()
    test_ring()
    test_prism()
    if len(failures) > 0:
        print("FAIL %d checks" % len(failures))
        sys.exit(1)
    print("ALL PASS")


if __name__ == "__main__":
    main()
