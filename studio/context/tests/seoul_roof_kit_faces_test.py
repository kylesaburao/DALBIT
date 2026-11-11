#!/usr/bin/env python3
"""Offline test of studio/context/seoul_roof_kit_faces.py on a made-up kit tower (a square block with a fin on its
drum-side face): the stone is the face query's outline with the fin in it, the edge stone without it, the seat line stands the standoff off every
edge of it (the fin's sides and toe included), a member inside the fin reads as housed, and the standoff is the shoe's
depth plus COPLANAR_SET.
Run from the repo root: python3 studio/context/tests/seoul_roof_kit_faces_test.py
Prints one FAIL line per failed check and exits 1, or prints ALL PASS last.
"""
from __future__ import annotations

import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import seoul_roof_geom as geom  # noqa: E402
import seoul_roof_kit_faces as RK  # noqa: E402
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_spec as SP  # noqa: E402
import seoul_towerkit_values as V  # noqa: E402
import seoul_towers_values as TV  # noqa: E402

TOL = 1e-6
HALF = 100.0                 # the block's half width
TOP = 400.0
FIN_W, FIN_P = 40.0, 30.0    # the fin's width along the face and its projection
ROOT = (-1000.0, 0.0)        # the stage's centre, west of the tower: the drum-side face is x = -HALF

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
    block = F.Block(shape, shape, 0.0, TOP)
    form = F.Form((block,))
    proud = SP.Proud(V.EDGE_FIN, 0.0, TOP, lambda z: [fin(z)])
    return SP.TowerSpec(V.TOWER_NEEDLE, form, (), V.PATTERN_TTEULSAL, None, (proud,))


def test_stone_and_seat():
    spec = make_spec()
    stone = RK.stone_at(spec, ROOT)
    z = TOP / 2
    poly = stone(z)
    check(geom.polygon_area(poly) > 0, "the stone is counter-clockwise")
    toe = (-HALF - FIN_P, 0.0)
    check(abs(geom.boundary_distance(poly, toe)) < TOL, "the fin's toe is on the stone's outline")
    by = RK.standoff(1.5)
    check(abs(by - (1.5 + TV.SET)) < TOL, "the standoff is the shoe's depth plus COPLANAR_SET")
    seat = RK.seat_at(stone, by)(z)
    for p in ((-HALF - FIN_P - by, 0.0), (-HALF - FIN_P / 2, FIN_W / 2 + by), (-HALF - by, HALF / 2)):
        check(abs(geom.boundary_distance(seat, p)) < TOL, "the seat line passes %r, the standoff off the stone" % (p,))
    check(stone(z) is not stone(z) and stone(z) == stone(z), "each call gets its own list of the held outline")
    check(RK.housed(stone, (-HALF - FIN_P / 2, 0.0), z), "a member inside the fin is housed")
    check(not RK.housed(stone, (-HALF - FIN_P - 1.0, 0.0), z), "a member in front of the fin isn't")
    bare = RK.edge_stone_at(spec, ROOT)(z)
    check(abs(geom.boundary_distance(bare, (-HALF, 0.0))) < TOL and not geom.point_in_polygon(bare, toe),
          "the edge stone leaves the fin out: its face runs across the fin's root")


def test_pushed():
    sq = [(0.0, 0.0), (10.0, 0.0), (10.0, 10.0), (0.0, 10.0)]
    got = RK.pushed(sq, 1.0)
    check(all(math.dist(a, b) < TOL for a, b in zip(got, [(-1.0, -1.0), (11.0, -1.0), (11.0, 11.0), (-1.0, 11.0)])),
          "a square pushed out 1 is the square grown 1 each side (got %r)" % (got,))
    try:
        RK.pushed([(0.0, 0.0), (10.0, 0.0), (5.0, 0.0)], 1.0)
        check(False, "an outline doubling back raises")
    except ValueError:
        pass


def main():
    test_stone_and_seat()
    test_pushed()
    if failures:
        sys.exit(1)
    print("ALL PASS")


if __name__ == "__main__":
    main()
