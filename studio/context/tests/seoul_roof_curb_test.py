#!/usr/bin/env python3
"""Offline test of studio/context/seoul_roof_curb.py on a made-up roof: a sloping plane over a square tower with a fin
on its drum-side face (seoul_roof_fin_holes_test's), the roof ending short of the tower's face, and parts the hole
left out round the fin. The curb is as wide as the largest of those parts; it runs along the fin's three exposed faces
(the shaft's side not), each run in boxes at most the width long, over the roof only; the toe's corner square is
covered; no box comes nearer the fin's stone than COPLANAR_SET, none meets another, and every box's bottom stands
at least COPLANAR_SET over the roof's top (the module's own checks on its rows pass).
Run from the repo root: python3 studio/context/tests/seoul_roof_curb_test.py
Prints one FAIL line per failed check and exits 1, or prints ALL PASS last.
"""
from __future__ import annotations

import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import seoul_roof_curb as curb  # noqa: E402
import seoul_roof_fin_holes as FH  # noqa: E402
import seoul_roof_geom as geom  # noqa: E402
import seoul_roof_ribs_layout as rlay  # noqa: E402
import seoul_rows as rows  # noqa: E402
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_spec as SP  # noqa: E402
import seoul_towerkit_values as V  # noqa: E402
import seoul_towers_values as TV  # noqa: E402

TOL = 1e-6
HALF = 100.0                 # the block's half width
TOP = 400.0
FIN_W, FIN_P = 40.0, 30.0    # the fin's width along the face and its projection
ROOF_END = -HALF - 5.0       # the roof covers x < ROOF_END (it stops short of the tower's face, at x = -HALF)
ROOF_Z, SLOPE_X, SLOPE_Y = 120.0, -0.3, 0.1   # the roof's plane: z = ROOF_Z + SLOPE_X x' + SLOPE_Y y (x' from the face)
SKIN_UP = 1.5                # the stand-in dims' skin_up()
WIDTHS = (3.0, 7.0, 5.0)     # the plan sizes of the parts the hole left out (the curb takes the largest)
KEY = V.TOWER_NEEDLE

failures = []


def check(ok, what):
    if not ok:
        failures.append(what)
        print("FAIL " + what)


def fin(z):
    return [(-HALF - FIN_P, FIN_W / 2), (-HALF - FIN_P, -FIN_W / 2), (-HALF, -FIN_W / 2), (-HALF, FIN_W / 2)]


def make_spec():
    square = ((-HALF, -HALF), (HALF, -HALF), (HALF, HALF), (-HALF, HALF))
    shape = F.Shape(square, (F.FACE_MAIN,) * len(square))
    form = F.Form((F.Block(shape, shape, 0.0, TOP),))
    return SP.TowerSpec(KEY, form, (), V.PATTERN_TTEULSAL, None, (SP.Proud(V.EDGE_FIN, 0.0, TOP, lambda z: [fin(z)]),))


class Roof:
    """The stand-in shell: a plane, inside west of ROOF_END, one kit seat with the fin."""

    def __init__(self, spec):
        self.seats = [geom.Seat(KEY, [], [], 0.0, ROOF_Z, fins=FH.KitFins(spec))]

    def height(self, x, y):
        return ROOF_Z + SLOPE_X * (x + HALF) + SLOPE_Y * y

    def normal(self, x, y):
        n = (-SLOPE_X, -SLOPE_Y, 1.0)
        k = math.sqrt(n[0] ** 2 + n[1] ** 2 + 1.0)
        return (n[0] / k, n[1] / k, n[2] / k)

    def inside(self, x, y):
        return x < ROOF_END


class Dims:
    def skin_up(self):
        return SKIN_UP


def dropped():
    """Parts the hole left out round the fin, squares of WIDTHS' sides (their extents their diagonals)."""
    out = []
    for k, w in enumerate(WIDTHS):
        cx, cy = -HALF - FIN_P / 2, -FIN_W / 2 + k * FIN_W / len(WIDTHS)
        hull = [(cx - w / 2, cy - w / 2), (cx + w / 2, cy - w / 2), (cx + w / 2, cy + w / 2), (cx - w / 2, cy + w / 2)]
        out.append(FH.Dropped(KEY, 0, hull, ROOF_Z, ROOF_Z + 1.0, FH.extent(hull)))
    return out


def _hull(p):
    return [(c[0], c[1]) for c in rows.corners(rlay.part_row(p))]


def test_layout():
    shell, dims = Roof(make_spec()), Dims()
    c = curb.layout(shell, dims, dropped())
    width = max(w * math.sqrt(2) for w in WIDTHS)
    check(abs(c.widths.get((KEY, 0), 0.0) - width) < TOL, "the curb is as wide as the largest part left out (%r)"
          % (c.widths,))
    check(len(c.parts) > 0 and all(p.sx <= width + TOL and abs(p.sy - width) < TOL and abs(p.sz - V.BAND_H) < TOL
                                   and p.finish == V.BAND for p in c.parts),
          "its boxes are at most the width long, the width across, Kit's band tall, in the band's stone")
    stone = fin(ROOF_Z)
    near = min(geom.polygon_distance(stone, (q[0], q[1])) for p in c.parts for q in rows.corners(rlay.part_row(p)))
    check(near >= TV.SET - TOL, "no box nearer the fin's stone than COPLANAR_SET (%.4f)" % near)
    check(all(q[0] < ROOF_END + TOL for p in c.parts for q in _hull(p)), "every box over the roof")
    toe = (-HALF - FIN_P - TV.SET, FIN_W / 2 + TV.SET)
    corner = (toe[0] - width / 2, toe[1] + width / 2)
    check(any(geom.point_in_polygon(_hull_xy(p), corner) for p in c.parts), "the toe's corner square is covered")
    got = [rlay.part_row(p) for p in c.parts]
    for ok, msg in curb.check_rows(shell, dims, c, got):
        check(ok, msg)
    check(curb.layout(shell, dims, []).parts == [], "no curb where the hole left nothing out")


GAP = 8.0   # the clear gap between two fins on one face (narrower than both curbs' widths together)


def fin_pair(z):
    """Two fins on the face, GAP apart: the curbs on their facing sides reach into each other unless drawn back."""
    other = [(x, y + FIN_W + GAP) for x, y in fin(z)]
    return [fin(z), other]


def test_two_fins():
    """Two fins of one tower whose curbs reach toward each other across GAP: the facing boxes are narrowed to half the
    gap less COPLANAR_SET, so they meet nowhere and none is left out."""
    square = ((-HALF, -HALF), (HALF, -HALF), (HALF, HALF), (-HALF, HALF))
    shape = F.Shape(square, (F.FACE_MAIN,) * len(square))
    form = F.Form((F.Block(shape, shape, 0.0, TOP),))
    spec = SP.TowerSpec(KEY, form, (), V.PATTERN_TTEULSAL, None, (SP.Proud(V.EDGE_FIN, 0.0, TOP, fin_pair),))
    shell, dims = Roof(spec), Dims()
    cut = dropped() + [d._replace(fin=1, hull=[(x, y + FIN_W + GAP) for x, y in d.hull]) for d in dropped()]
    c = curb.layout(shell, dims, cut)
    check({f for _, f in c.widths} == {0, 1}, "both fins have a curb (%r)" % (c.widths,))
    got = [rlay.part_row(p) for p in c.parts]
    deep = [m for ok, m in curb.check_rows(shell, dims, c, got) if not ok]
    check(len(deep) == 0, "two fins' curbs meet nowhere: %s" % deep)
    feet = shell.seats[0].fins.footprints(ROOF_Z)   # the fins' footprints the curb stands on (COPLANAR_SET off)
    half = curb._gap(feet[0], feet[1]) / 2 - TV.SET
    between = [p for p in c.parts if -HALF - FIN_P < p.c[0] < -HALF and FIN_W / 2 < p.c[1] < FIN_W / 2 + GAP / 2]
    reach = max((geom.polygon_distance(feet[0], (q[0], q[1])) for p in between for q in _hull(p)), default=math.inf)
    check(len(between) > 0 and reach <= half + 1e-3,
          "the facing boxes reach at most half the gap less COPLANAR_SET from their fin (%.4f)" % reach)
    gone = [n for n in c.notes if "another fin's curb" in n]
    check(all(float(n.split("(")[1].split(",")[0]) < -HALF - FIN_P for n in gone),
          "only the toes' carries, running into each other, are left out (%s)" % gone)


LOW_TOP = ROOF_Z + 2.0   # the first fin's top: over the left-out parts' middle height, under the curb's boxes


def test_fin_topping_under_the_curb():
    """Two fins of one tower, the first topping out under the curb's boxes (GUST's pilasters top under the roof's top):
    a fin is the same fin at every height, so the facing boxes still narrow to half the fins' gap and the layout
    reads no fin past the fins that hold a box's height."""
    square = ((-HALF, -HALF), (HALF, -HALF), (HALF, HALF), (-HALF, HALF))
    shape = F.Shape(square, (F.FACE_MAIN,) * len(square))
    form = F.Form((F.Block(shape, shape, 0.0, TOP),))
    proud = (SP.Proud(V.EDGE_FIN, 0.0, LOW_TOP, lambda z: [fin(z)]),
             SP.Proud(V.EDGE_FIN, 0.0, TOP, lambda z: [fin_pair(z)[1]]))
    spec = SP.TowerSpec(KEY, form, (), V.PATTERN_TTEULSAL, None, proud)
    shell, dims = Roof(spec), Dims()
    cut = dropped() + [d._replace(fin=1, hull=[(x, y + FIN_W + GAP) for x, y in d.hull]) for d in dropped()]
    try:
        c = curb.layout(shell, dims, cut)
    except IndexError as e:
        check(False, "the layout reads a fin past those holding a box's height (%s)" % e)
        return
    check(min(p.c[2] for p in c.parts) > LOW_TOP, "the curb's boxes stand over the first fin's top")
    got = [rlay.part_row(p) for p in c.parts]
    deep = [m for ok, m in curb.check_rows(shell, dims, c, got) if not ok]
    check(len(deep) == 0, "the two fins' curbs meet nowhere: %s" % deep)
    feet = FH.KitFins(spec).footprints(ROOF_Z)
    half = curb._gap(feet[0], feet[1]) / 2 - TV.SET
    between = [p for p in c.parts if -HALF - FIN_P < p.c[0] < -HALF and FIN_W / 2 < p.c[1] < FIN_W / 2 + GAP / 2]
    reach = max((geom.polygon_distance(feet[0], (q[0], q[1])) for p in between for q in _hull(p)), default=math.inf)
    check(len(between) > 0 and reach <= half + 1e-3,
          "the first fin's facing boxes reach at most half the gap less COPLANAR_SET from it (%.4f)" % reach)


def _hull_xy(p):
    """A box's plan footprint (its bottom corners), counter-clockwise."""
    cs = rows.corners(rlay.part_row(p))
    pts = [(cs[k][0], cs[k][1]) for k in curb.BOTTOM_CORNERS]
    cx, cy = sum(q[0] for q in pts) / len(pts), sum(q[1] for q in pts) / len(pts)
    return sorted(pts, key=lambda q: math.atan2(q[1] - cy, q[0] - cx))


def main():
    test_layout()
    test_two_fins()
    test_fin_topping_under_the_curb()
    if failures:
        print("%d FAILED" % len(failures))
        sys.exit(1)
    print("ALL PASS")


if __name__ == "__main__":
    main()
