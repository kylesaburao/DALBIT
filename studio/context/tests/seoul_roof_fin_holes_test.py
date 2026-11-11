#!/usr/bin/env python3
"""Offline test of studio/context/seoul_roof_fin_holes.py on a made-up kit tower (a square block with a fin on its
drum-side face from half its height): the fin's footprint is its outline pushed COPLANAR_SET out, its faces the three
outside the shaft (the sides and the toe) pushed the same, none below the fin; a part entering the footprint at any
height of its range is blocked, one standing more than COPLANAR_SET off the fin or under it isn't; cut keeps the rest
in order and reports each part it left out with its plan extent; trim stops a band crossing the fin COPLANAR_SET off
its sides (pieces either side), leaves out one wholly inside and keeps one clear, and trim_segment does the same for a
segment.
Run from the repo root: python3 studio/context/tests/seoul_roof_fin_holes_test.py
Prints one FAIL line per failed check and exits 1, or prints ALL PASS last.
"""
from __future__ import annotations

import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import seoul_roof_fin_holes as FH  # noqa: E402
import seoul_roof_geom as geom  # noqa: E402
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_spec as SP  # noqa: E402
import seoul_towerkit_values as V  # noqa: E402
import seoul_towers_values as TV  # noqa: E402

TOL = 1e-6
HALF = 100.0                 # the block's half width
TOP = 400.0
FIN_Z0 = TOP / 2             # the fin stands from here to the top
FIN_W, FIN_P = 40.0, 30.0    # the fin's width along the face and its projection
SAMPLES = 3                  # heights through a part's range the holes read
BOX = 4.0                    # a test part's plan size
KEY = V.TOWER_NEEDLE

failures = []


def check(ok, what):
    if not ok:
        failures.append(what)
        print("FAIL " + what)


def fin(z):
    """The fin's footprint at z (counter-clockwise): plumb, the same at every height."""
    return [(-HALF - FIN_P, FIN_W / 2), (-HALF - FIN_P, -FIN_W / 2), (-HALF, -FIN_W / 2), (-HALF, FIN_W / 2)]


def make_spec():
    square = ((-HALF, -HALF), (HALF, -HALF), (HALF, HALF), (-HALF, HALF))
    shape = F.Shape(square, (F.FACE_MAIN,) * len(square))
    form = F.Form((F.Block(shape, shape, 0.0, TOP),))
    proud = SP.Proud(V.EDGE_FIN, FIN_Z0, TOP, lambda z: [fin(z)])
    return SP.TowerSpec(KEY, form, (), V.PATTERN_TTEULSAL, None, (proud,))


def square(cx, cy, z0, z1, size=BOX):
    h = size / 2
    return [(cx + sx * h, cy + sy * h, z) for sx in (-1, 1) for sy in (-1, 1) for z in (z0, z1)]


def make_holes(spec):
    seat = geom.Seat(KEY, [], [], 0.0, FIN_Z0, fins=FH.KitFins(spec))
    plain = geom.Seat(V.TOWER_GUST, [], [], 0.0, FIN_Z0)
    return FH.Holes([plain, seat], SAMPLES)


def test_fins(spec):
    z = (FIN_Z0 + TOP) / 2
    fins = FH.KitFins(spec)
    feet, faces = fins.footprints(z), fins.faces(z)
    check(len(feet) == 1 and len(faces) == 1 and fins.footprints(FIN_Z0 / 2) == [] and fins.faces(FIN_Z0 / 2) == [],
          "one fin from its bottom up, none under it")
    if len(feet) != 1 or len(faces) != 1:
        return
    toe = (-HALF - FIN_P - TV.SET, 0.0)
    check(abs(geom.boundary_distance(feet[0], toe)) < TOL and geom.polygon_area(feet[0]) > 0,
          "the footprint is the fin pushed COPLANAR_SET out, counter-clockwise")
    mids = sorted(((a[0] + b[0]) / 2, (a[1] + b[1]) / 2) for a, b in faces[0])
    want = sorted([(-HALF - FIN_P - TV.SET, 0.0), (-HALF - FIN_P / 2, FIN_W / 2 + TV.SET),
                   (-HALF - FIN_P / 2, -FIN_W / 2 - TV.SET)])
    check(len(mids) == 3 and all(math.dist(a, b) < TOL for a, b in zip(mids, want)),
          "the faces are the fin's sides and toe outside the shaft, COPLANAR_SET out (%r)" % (mids,))


def test_blocked(spec):
    holes = make_holes(spec)
    z0, z1 = FIN_Z0 + 1.0, FIN_Z0 + 2.0
    toe_x = -HALF - FIN_P
    into = square(toe_x, 0.0, z0, z1)
    near = square(toe_x - BOX / 2 - TV.SET / 2, 0.0, z0, z1)
    clear = square(toe_x - BOX / 2 - 2 * TV.SET, 0.0, z0, z1)
    under = square(toe_x, 0.0, FIN_Z0 - 2.0, FIN_Z0 - 1.0)
    across = square(toe_x, 0.0, FIN_Z0 - 1.0, FIN_Z0 + 1.0)

    def plan(c):
        return [(p[0], p[1]) for p in c]

    def zs(c):
        return min(p[2] for p in c), max(p[2] for p in c)

    check(holes.entered(plan(into), *zs(into)) == (KEY, 0) and holes.blocked(plan(near), *zs(near)),
          "a part in the fin, or within COPLANAR_SET of its faces, is blocked")
    check(not holes.blocked(plan(clear), *zs(clear)) and not holes.blocked(plan(under), *zs(under)),
          "a part more than COPLANAR_SET off the fin, or under it, isn't")
    check(holes.blocked(plan(across), *zs(across)), "a part reaching up into the fin from under it is blocked")
    parts = [clear, into, under, near]
    kept, dropped = FH.cut(holes, parts, lambda c: c)
    check(kept == [clear, under] and [(d.key, d.fin) for d in dropped] == [(KEY, 0), (KEY, 0)],
          "cut keeps the parts clear of the fin in order and reports the rest")
    check(all(abs(d.extent - BOX * math.sqrt(2)) < TOL for d in dropped),
          "a part left out reports its plan extent (its footprint's diagonal)")
    check(FH.warn_line("m", []) is None and FH.warn_line("m", dropped) is not None,
          "a line is printed only when parts are left out")


def test_trim(spec):
    """A band crossing the fin stops COPLANAR_SET off its sides; one wholly inside is gone; one clear is kept."""
    holes = make_holes(spec)
    z0, z1 = FIN_Z0 + 1.0, FIN_Z0 + 2.0
    x0, x1 = -HALF - FIN_P / 2 - BOX / 2, -HALF - FIN_P / 2 + BOX / 2
    band = [(x0, -2 * FIN_W), (x1, -2 * FIN_W), (x1, 2 * FIN_W), (x0, 2 * FIN_W)]
    pieces = holes.trim(band, z0, z1)
    ys = sorted((min(p[1] for p in q), max(p[1] for p in q)) for q in pieces)
    want = [(-2 * FIN_W, -FIN_W / 2 - TV.SET), (FIN_W / 2 + TV.SET, 2 * FIN_W)]
    check(len(ys) == 2 and all(abs(a[k] - b[k]) < TOL for a, b in zip(ys, want) for k in (0, 1))
          and all(geom.polygon_area(q) > 0 for q in pieces),
          "trim stops a band crossing the fin COPLANAR_SET off its two sides, counter-clockwise (%r)" % (ys,))
    inside = [(x0, -BOX), (x1, -BOX), (x1, BOX), (x0, BOX)]
    clear = [(x0, 2 * FIN_W), (x1, 2 * FIN_W), (x1, 3 * FIN_W), (x0, 3 * FIN_W)]
    check(holes.trim(inside, z0, z1) == [] and holes.trim(clear, z0, z1) == [clear],
          "trim leaves out a part wholly inside the fin and keeps one clear of it")
    check(holes.trim(band, FIN_Z0 - 2.0, FIN_Z0 - 1.0) == [band], "trim keeps a band under the fin whole")
    mid = (x0 + x1) / 2
    segs = holes.trim_segment(((mid, -2 * FIN_W), (mid, 2 * FIN_W)), z0, z1)
    ends = [(round(a[1], 9), round(b[1], 9)) for a, b in segs]
    check(ends == [(-2 * FIN_W, round(-FIN_W / 2 - TV.SET, 9)), (round(FIN_W / 2 + TV.SET, 9), 2 * FIN_W)],
          "trim_segment keeps the segment's two stretches outside the fin, in order (%r)" % (ends,))


def main():
    spec = make_spec()
    test_fins(spec)
    test_blocked(spec)
    test_trim(spec)
    if failures:
        print("%d FAILED" % len(failures))
        sys.exit(1)
    print("ALL PASS")


if __name__ == "__main__":
    main()
