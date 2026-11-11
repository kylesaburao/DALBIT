"""Offline test of the stadium walls' shared values and pier table (seoul_stadium_wall_dims.py and
seoul_stadium_wall_grid.py, brief 56).

Run from the repo root: python3 studio/context/tests/seoul_stadium_wall_grid_test.py

It checks the dims' derivations (the pitch, the bearings, the sections from the roof's members, the faces through the
plan core's ctx against seoul_stadium_dims), drives piers() on hand-made spans and a stand-in arch (each kind's rule,
the exit names, an arch top at the ring beam's underside), then table(ctx) on the real plan core against the survey's
pier table (docs/detail-notes/56-stadium-walls/survey/survey-report.md section 1, under items 37 and 43), and ends
`ALL PASS` (exit 0) or lists each FAIL (exit 1).
"""
from __future__ import annotations

import math
import os
import sys
from typing import Any, Optional

HERE = os.path.dirname(os.path.abspath(__file__))
CONTEXT = os.path.dirname(HERE)
sys.path.insert(0, CONTEXT)

import seoul_plan  # noqa: E402
import seoul_roof_dims as rdims  # noqa: E402
import seoul_stadium_dims as dims  # noqa: E402
import seoul_stadium_drum as drum  # noqa: E402
import seoul_stadium_wall_dims as wdims  # noqa: E402
import seoul_stadium_wall_grid as grid  # noqa: E402

TOL = 1e-9

# The pier table under items 37, 43 and 67 (the arch springing from the joint edges, symmetric about 270): the
# arch-span piers stand on the arch beam, 264 and 276 at the arrival, and no pier stands where the arch beam's top is
# less than PIER_MIN_RISE under the ring beam's underside (55.0): 252 and 288 at 52.76, 258 and 282 at 55.12 and 270
# at 57.0 studs. Every kind mirrors about the arrival's axis.
SURVEY_EXITS = {12: "Exit01", 18: "Exit01", 42: "Exit02", 48: "Exit02", 132: "Exit05", 138: "Exit05",
                162: "Exit06", 168: "Exit06", 252: "Exit09", 258: "Exit09", 282: "Exit10", 288: "Exit10"}
SURVEY_JOINTS = {deg: ("GalleryA", "NEEDLE") for deg in (78, 84, 90, 96, 102)}
SURVEY_JOINTS.update({deg: ("GalleryC", "GUST") for deg in (198, 204, 210, 216, 222)})
SURVEY_JOINTS.update({deg: ("GalleryB", "SKY GATE") for deg in (318, 324, 330, 336, 342)})
SURVEY_ARRIVAL = (264, 276)
SURVEY_ARCH = (228, 234, 240, 246, 294, 300, 306, 312)
SURVEY_NONE = (252, 258, 270, 282, 288)
SURVEY_COUNTS = {grid.KIND_GRADE: 22, grid.KIND_EXIT: 8, grid.KIND_ARRIVAL: 2, grid.KIND_ARCH: 8,
                 grid.KIND_JOINT: 15, grid.KIND_NONE: 5}

# The stand-in spans and arch for the pure cases (archive degrees and metres)
FAKE_HALF_DEG = 1.0       # an exit's half-angle
FAKE_JOINT_HALF_DEG = 10.0
FAKE_JOINT_TOP = 40.0     # studs
FAKE_STUDS_PER_M = 10.0
FAKE_ARCH = (120.0, 156.0)   # its span, archive degrees: its middle on a pier bearing beside ExitB
FAKE_TOWER = "TOWER"

results: list[tuple[bool, str]] = []


def check(passed: bool, msg: str) -> None:
    results.append((bool(passed), msg))
    print("%s %s" % ("PASS" if passed else "FAIL", msg))


class FakeArch:
    """An arch over FAKE_ARCH whose underside rises linearly from its ends to its middle, where the arch beam's top
    meets the ring beam's underside."""

    def underside(self, deg: float) -> Optional[float]:
        a0, a1 = FAKE_ARCH
        if not a0 <= deg <= a1:
            return None
        mid = (a0 + a1) / 2
        meet = (dims.DRUM_TOP * FAKE_STUDS_PER_M - wdims.RING_BEAM_H - wdims.ARCH_BEAM_H) / FAKE_STUDS_PER_M
        return meet * (1.0 - abs(deg - mid) / (a1 - mid) / 2)


def _span(key: str, kind: str, deg: float, half_deg: float) -> drum.Span:
    return {drum.SPAN_KEY: key, drum.SPAN_KIND: kind, drum.SPAN_DEG: deg, drum.SPAN_HALF_DEG: half_deg}


def test_dims() -> None:
    bearings = wdims.pier_bearings()
    check(len(bearings) == wdims.PIER_COUNT and wdims.PIER_PITCH_DEG == 2 * dims.BAY_DEG
          and all(abs(b - (wdims.PIER_PHASE_DEG + n * wdims.PIER_PITCH_DEG)) < TOL for n, b in enumerate(bearings)),
          "pier_bearings: %d every %.1f deg from %.1f" % (len(bearings), wdims.PIER_PITCH_DEG, wdims.PIER_PHASE_DEG))
    check(grid.pier_bearings is wdims.pier_bearings, "the grid re-exports pier_bearings")
    check(wdims.RING_BEAM_W == rdims.EDGE_W and wdims.RING_BEAM_H == rdims.EDGE_H
          and wdims.ARCH_BEAM_W == rdims.EDGE_W and wdims.ARCH_BEAM_H == rdims.EDGE_H
          and wdims.JOINT_BEAM_H == rdims.TOWER_EDGE_H,
          "the beams in the roof's sections: ring and arch %s x %s, joint %s deep" % (
              wdims.RING_BEAM_W, wdims.RING_BEAM_H, wdims.JOINT_BEAM_H))
    w, h = wdims.BRANCH_SECTION
    check(abs(w - rdims.RIB_W * wdims.BRANCH_SCALE) < TOL and abs(h / w - rdims.RIB_H / rdims.RIB_W) < TOL,
          "the branch section %.2f x %.2f, the rib's 1:2 at %.1f times" % (w, h, wdims.BRANCH_SCALE))
    check(wdims.PIER_SHOE_MARGIN < rdims.SHOE_MARGIN and wdims.SHOE_HALF_ALONG > wdims.BRANCH_SECTION[1],
          "the pier shoe margin %.2f and the top shoe's half-length %.2f" % (wdims.PIER_SHOE_MARGIN,
                                                                          wdims.SHOE_HALF_ALONG))


def test_faces(ctx: Any) -> None:
    r0, r1 = wdims.pier_r(ctx)
    plinth = ctx.studs(dims.outer_apothem()) / math.cos(math.radians(dims.BAY_DEG / 2))
    check(abs(r1 - plinth) < TOL and abs(r1 - r0 - wdims.PIER_D) < TOL,
          "pier_r: %.2f to %.2f, its outer face on the plinth's at the vertex line" % (r0, r1))
    b0, b1 = wdims.base_r(ctx)
    check(abs(b1 - ctx.studs(dims.FIN_R0)) < 1e-6 and b0 < b1 and abs(wdims.base_proud(ctx) - (r1 - b1)) < TOL,
          "base_r: %.2f to %.2f (the glazing line); the pier stands %.2f proud of it" % (b0, b1,
                                                                                       wdims.base_proud(ctx)))
    l0, l1 = wdims.louvre_r(ctx)
    check(abs(ctx.studs(dims.FIN_R1) - l1 - wdims.LOUVRE_SETBACK) < TOL and abs(
        (l1 - l0) - ctx.studs(dims.FIN_R1 - dims.FIN_R0)) < 1e-6,
          "louvre_r: %.2f to %.2f, the fins' band %.1f in; the pier %.2f proud of it" % (
              l0, l1, wdims.LOUVRE_SETBACK, r1 - l1))
    a0, a1 = wdims.ring_beam_r(ctx)
    z0, z1 = wdims.ring_beam_z(ctx)
    check(abs(a1 - ctx.studs(dims.FIN_R1)) < TOL and abs(a1 - a0 - wdims.RING_BEAM_W) < TOL
          and abs(z1 - ctx.z(dims.DRUM_TOP)) < TOL and abs(z1 - z0 - wdims.RING_BEAM_H) < TOL
          and abs(wdims.ring_beam_centre_r(ctx) - (a0 + a1) / 2) < TOL,
          "the ring beam: apothems %.2f to %.2f, z %.2f to %.2f" % (a0, a1, z0, z1))
    j0, j1 = wdims.joint_beam_r(ctx)
    check(j0 == r0 and abs(j1 - ctx.studs(dims.FIN_R0)) < TOL, "joint_beam_r: %.2f to the seam %.2f" % (j0, j1))


def test_joint_line(ctx: Any) -> None:
    """The joint line: catches a facet phased onto the vertices (a pier's shoe corner would cross it), a wrong apothem
    term (a collar on it would touch a shoe or stand off the drum) and a CW polygon (the clip helpers need CCW)."""
    line = wdims.joint_line(ctx)
    ap = wdims.joint_line_apothem(ctx)
    r1 = wdims.pier_r(ctx)[1]
    check(len(line) == wdims.PIER_COUNT and abs(ap - (r1 + wdims.PIER_SHOE_MARGIN + wdims.COPLANAR_SET)) < TOL,
          "joint_line: a %d-gon at apothem %.3f (pier face %.3f, shoe margin %g, COPLANAR_SET %g)" % (
              len(line), ap, r1, wdims.PIER_SHOE_MARGIN, wdims.COPLANAR_SET))
    n = len(line)
    signed = sum(line[k][0] * line[(k + 1) % n][1] - line[(k + 1) % n][0] * line[k][1] for k in range(n)) / 2
    check(signed > 0, "joint_line is CCW (signed area %.1f)" % signed)
    ox, oy = ctx.xy(0.0, 0.0)
    worst = 0.0
    shoe_half = wdims.PIER_W / 2 + wdims.PIER_SHOE_MARGIN
    for k, deg in enumerate(wdims.pier_bearings()):
        ux, uy = ctx.xy(math.cos(math.radians(deg)), math.sin(math.radians(deg)))
        ux, uy = ux - ox, uy - oy
        norm = math.hypot(ux, uy)
        ux, uy = ux / norm, uy / norm
        a, b = line[(k - 1) % n], line[k]   # the facet whose vertices lie half a pitch either side of the bearing
        mid = ((a[0] + b[0]) / 2 - ox, (a[1] + b[1]) / 2 - oy)
        worst = max(worst, abs(mid[0] * ux + mid[1] * uy - ap), abs(mid[0] * uy - mid[1] * ux))
        for side in (-1.0, 1.0):   # the shoe's outer corners, SET inside the facet
            cx = ux * (r1 + wdims.PIER_SHOE_MARGIN) - uy * side * shoe_half
            cy = uy * (r1 + wdims.PIER_SHOE_MARGIN) + ux * side * shoe_half
            ex, ey = b[0] - a[0], b[1] - a[1]
            d = (ex * (cy - (a[1] - oy)) - ey * (cx - (a[0] - ox))) / math.hypot(ex, ey)
            worst = max(worst, abs(d - wdims.COPLANAR_SET))
    check(worst < 1e-6, "joint_line: each facet centred on its pier bearing at the apothem, each shoe's outer corners "
                        "COPLANAR_SET inside it (worst error %.2e)" % worst)


def test_rules() -> None:
    spans = [_span("ExitA", drum.KIND_EXIT, 15.0, FAKE_HALF_DEG),
             _span("JointA", drum.KIND_JOINT, 60.0, FAKE_JOINT_HALF_DEG),
             _span("ExitB", drum.KIND_EXIT, 135.0, FAKE_HALF_DEG),
             _span("Arrival", drum.KIND_ARRIVAL, 228.0, FAKE_HALF_DEG)]
    joints = {"JointA": grid.JointTop(FAKE_TOWER, FAKE_JOINT_TOP)}
    table = {round(p.bearing): p for p in grid.piers(spans, FakeArch(), FAKE_STUDS_PER_M, joints)}
    check(table[12].kind == grid.KIND_EXIT and table[18].exit == "ExitA" and table[24].kind == grid.KIND_GRADE
          and table[24].exit is None and table[0].foot == dims.SLAB_TOP * FAKE_STUDS_PER_M,
          "an exit's flanks at grade name it; the next pier is at grade")
    check(table[54].kind == grid.KIND_JOINT and table[54].gallery == "JointA" and table[54].tower == FAKE_TOWER
          and table[54].foot == FAKE_JOINT_TOP and table[48].kind == grid.KIND_GRADE,
          "a joint's piers stand on its ring top and name it and its tower; the edge bearing outside is at grade")
    check(table[222].kind == grid.KIND_ARRIVAL and table[234].kind == grid.KIND_ARRIVAL
          and table[228].kind == grid.KIND_GRADE, "the arrival's flanks one pitch either side are its piers")
    ring_under = dims.DRUM_TOP * FAKE_STUDS_PER_M - wdims.RING_BEAM_H
    arch = [p for p in table.values() if FAKE_ARCH[0] <= p.bearing <= FAKE_ARCH[1]]
    none = [p for p in arch if p.kind == grid.KIND_NONE]
    check(table[132].kind == grid.KIND_ARCH and table[132].exit == "ExitB" and len(none) == 1
          and none[0].bearing == sum(FAKE_ARCH) / 2 and none[0].exit == "ExitB" and all(p.foot < ring_under for p in arch if p not in none),
          "the arch's piers stand on its beam and keep their exit; only where its top meets the ring beam's "
          "underside (%.1f) is none built (%s)" % (ring_under, ", ".join("%.0f" % p.bearing for p in none)))


def test_table(ctx: Any) -> None:
    table = grid.table(ctx)
    counts = {k: len([p for p in table if p.kind == k]) for k in grid.KINDS}
    check(counts == SURVEY_COUNTS, "table(ctx)'s kinds against the survey: %s" % counts)
    wrong = []
    for p in table:
        deg = round(p.bearing)
        want = grid.KIND_GRADE
        if deg in SURVEY_JOINTS:
            want = grid.KIND_JOINT
        elif deg in SURVEY_ARRIVAL:
            want = grid.KIND_ARRIVAL
        elif deg in SURVEY_NONE:
            want = grid.KIND_NONE
        elif deg in SURVEY_ARCH:
            want = grid.KIND_ARCH
        elif deg in SURVEY_EXITS:
            want = grid.KIND_EXIT
        names = (p.exit, p.gallery, p.tower)
        joint = SURVEY_JOINTS.get(deg, (None, None))
        if p.kind != want or names != (SURVEY_EXITS.get(deg), *joint):
            wrong.append("%d %s %s" % (deg, p.kind, names))
    check(len(wrong) == 0, "every bearing's kind and names as the survey's (wrong: %s)" % (", ".join(wrong) or "none"))
    ring_under = wdims.ring_beam_z(ctx)[0]
    raised = [p for p in table if p.kind in (grid.KIND_ARCH, grid.KIND_JOINT)]
    check(all(ctx.z(dims.SLAB_TOP) < p.foot <= ring_under - wdims.PIER_MIN_RISE for p in raised),
          "every raised pier's foot between the street and the ring beam's underside (%.1f): %s" % (
              ring_under, ", ".join("%.0f %.1f" % (p.bearing, p.foot) for p in raised)))


def main() -> int:
    objects, constants, _ = seoul_plan.load_archive()
    ctx = seoul_plan.Ctx(objects, constants)
    test_dims()
    test_faces(ctx)
    test_joint_line(ctx)
    test_rules()
    test_table(ctx)
    failed = [m for ok, m in results if not ok]
    if len(failed) > 0:
        print("%d FAIL" % len(failed))
        return 1
    print("ALL PASS")
    return 0


if __name__ == "__main__":
    sys.exit(main())
