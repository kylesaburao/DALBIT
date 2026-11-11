"""Offline test of the stadium's outer wall (seoul_stadium_wall.py and its builders seoul_stadium_wall_piers,
seoul_stadium_wall_beams and seoul_stadium_wall_louvres, brief 56), on the real plan core's ctx and rows writer.

Run from the repo root: python3 studio/context/tests/seoul_stadium_wall_test.py

It builds the wall, checks what the module's checks don't measure (the ring beam's faces and top, a grade pier's foot,
shaft and faces, an arch pier's shoe on the arch beam, the joint beams' top inside the seam, the arch beam under the
ring beam, the cap bare over every pier bearing, no louvre on a built pier's bearing, the fork saddles up to the ring
beam's underside and mirrored about the arrival's axis, build and emit agreeing; brief 60's cap round a made-up tower
fin on the wall top; brief 56's material pass: a grade pier Charcoal below the concourse roof's top and oak above,
the louvres dark bronze, the band's three strips round a grade pier at the band's height, the ring line's strips under
the ring beam), runs seoul_stadium_wall_checks through
seoul_stadium_wall.checks, prints the parts per model, and ends `ALL PASS` (exit 0) or lists each FAIL (exit 1).
"""
from __future__ import annotations

import math
import os
import sys
from typing import Any

HERE = os.path.dirname(os.path.abspath(__file__))
CONTEXT = os.path.dirname(HERE)
sys.path.insert(0, CONTEXT)

import seoul_plan  # noqa: E402
import seoul_roof_edges as redges  # noqa: E402
import seoul_roof_geom as rgeom  # noqa: E402
import seoul_rows as rows  # noqa: E402
import seoul_stadium_dims as dims  # noqa: E402
import seoul_stadium_drum as drum  # noqa: E402
import seoul_stadium_drum_checks as drum_checks  # noqa: E402
import seoul_stadium_wall as wall  # noqa: E402
import seoul_stadium_wall_beams as beams  # noqa: E402
import seoul_stadium_wall_dims as wdims  # noqa: E402
import seoul_stadium_wall_grid as grid  # noqa: E402
import seoul_stadium_wall_joints as wall_joints  # noqa: E402
import seoul_stadium_wall_lines as lines  # noqa: E402
import seoul_stadium_wall_strips as strips  # noqa: E402

QUARTER_TURN = 90.0      # degrees: a cap part this near a fork's bearing is on its side of the drum
TOL = 1e-6           # studs
GRADE_DEG = 6.0      # a grade pier's bearing (the survey's table)
ARCH_DEG = 246.0     # an arch pier's

FINISH = rows.FIELDS[rows.KEY_PARTS].index("finish")
WRAP = 3             # the band's strips round a grade pier: its two sides and its front
FIN_SKEW_DEG = 20.0  # the made-up fin's faces turned this far off its bay line's ray, so no face is square to a chord
FIN_REACH = 3.0      # the made-up fin runs this many ring beam depths across the drum's line, past both its faces
CLEAR_FACETS = 2     # the made-up fin's bay line stands at least this many facets from any fork's
SET = redges.COPLANAR_SET

results: list[tuple[bool, str]] = []


def check(passed: bool, msg: str) -> None:
    results.append((bool(passed), msg))
    print("%s %s" % ("PASS" if passed else "FAIL", msg))


class Probe:
    """The built wall read back in plan studs about the stadium's centre."""

    def __init__(self, ctx: Any, rec: wall.Record):
        self.ctx, self.rec = ctx, rec
        self.o = ctx.xy(0.0, 0.0)

    def corners(self, i: int) -> list[tuple[float, float, float]]:
        return [tuple(p) for p in self.rec.w.corners(i)]

    def deg(self, p: Any) -> float:
        """A plan point's archive bearing (plan bearing + 90)."""
        return (math.degrees(math.atan2(p[1] - self.o[1], p[0] - self.o[0])) + drum.QUARTER_TURN) % drum.FULL_TURN

    def r(self, p: Any) -> float:
        return math.hypot(p[0] - self.o[0], p[1] - self.o[1])

    def of(self, component: str) -> list[int]:
        return [i for i in self.rec.parts if self.rec.kinds.get(i) == component]

    def near(self, component: str, deg: float, reach: float) -> list[int]:
        out = []
        for i in self.of(component):
            pts = self.corners(i)
            cx, cy = sum(p[0] for p in pts) / len(pts), sum(p[1] for p in pts) / len(pts)
            if abs((self.deg((cx, cy)) - deg + drum.FULL_TURN / 2) % drum.FULL_TURN - drum.FULL_TURN / 2) < reach:
                out.append(i)
        return out


def _apothem(probe: Probe, p: Any) -> float:
    """A plan point's distance out along its facet's normal (studs)."""
    deg = probe.deg(p)
    n = drum.theta(drum.facet_of(deg)) + drum.FACET_DEG / 2
    a = math.radians(n - drum.QUARTER_TURN)   # the plan direction of archive bearing n
    return (p[0] - probe.o[0]) * math.cos(a) + (p[1] - probe.o[1]) * math.sin(a)


def test_ring(ctx: Any, probe: Probe) -> None:
    oak = [i for i in probe.of(wall.C_BEAM) if min(p[2] for p in probe.corners(i)) >= ctx.z(dims.DRUM_TOP) - 2 *
           wdims.RING_BEAM_H]
    ring = [i for i in oak if abs(max(p[2] for p in probe.corners(i)) - ctx.z(dims.DRUM_TOP)) < TOL]
    a0, a1 = wdims.ring_beam_r(ctx)
    faces = [_apothem(probe, p) for i in ring for p in probe.corners(i)]
    check(len(ring) >= dims.RING_FACETS and abs(max(faces) - a1) < 1e-4 and abs(min(faces) - a0) < 1e-4,
          "the ring beam: %d oak parts with their top at DRUM_TOP, faces on apothems %.3f to %.3f (want %.3f to %.3f)"
          % (len(ring), min(faces), max(faces), a0, a1))
    cap = probe.of(wall.C_SHINGLE)
    bare = []
    # the cap stops round each fork's base: BASE_HALF_ALONG off the fork's pier bearing's ray, parallel to it
    forks = beams.fork_bearings(ctx)
    for deg in forks:
        for i in cap:
            pts = probe.corners(i)
            off = min(probe.r(p) * abs(math.sin(math.radians(probe.deg(p) - deg))) for p in pts)
            near = min(abs(wall.stadium.wrap(probe.deg(p) - deg)) for p in pts) < QUARTER_TURN
            if near and off < wdims.BASE_HALF_ALONG - 1e-3:
                bare.append(deg)
                break
    check(len(forks) > 0 and len(bare) == 0, "the cap stops BASE_HALF_ALONG either side of each of the %d fork "
          "bearings (shingles on %s)" % (len(forks), bare))


def test_piers(ctx: Any, probe: Probe, plan: wall.Plan) -> None:
    r0, r1 = wdims.pier_r(ctx)
    oak = probe.near(wall.C_PIER, GRADE_DEG, 1.0)
    shoe = probe.near(wall.C_SHOE, GRADE_DEG, 1.0)
    pts = [p for i in oak for p in probe.corners(i)]
    low = min(p[2] for i in shoe for p in probe.corners(i))
    radii = [probe.r(p) for p in pts]
    check(len(shoe) == 1 and abs(low - ctx.z(dims.SLAB_TOP)) < TOL and abs(min(radii) - r0) < 0.01
          and max(radii) < r1 + 0.01 and abs(max(p[2] for p in pts) - ctx.z(dims.DRUM_TOP)) < TOL,
          "the pier at %.0f: shoe on the street, oak r %.2f to %.2f (want %.2f to %.2f) up to DRUM_TOP" % (
              GRADE_DEG, min(radii), max(radii), r0, r1))
    shoe = probe.near(wall.C_SHOE, ARCH_DEG, 1.0)
    saddle = probe.near(wall.C_SADDLE, ARCH_DEG, 1.0)
    foot = [p for p in plan.table if p.bearing == ARCH_DEG][0].foot
    low = min(p[2] for i in shoe for p in probe.corners(i))
    check(len(shoe) == 1 and len(saddle) > 0 and low >= foot - TOL,
          "the arch pier at %.0f: its shoe on a bronze saddle (%d parts) at %.2f studs, over the arch beam's top "
          "on its bearing (%.2f)" % (ARCH_DEG, len(saddle), low, foot))
    saddled = beams.fork_saddles(ctx, plan)
    ring_under = wdims.ring_beam_z(ctx)[0]
    tops = {b: max(p[2] for i in probe.rec.saddles.get(b, []) for p in probe.corners(i)) for b in saddled}
    mirrored = sorted(round((2 * dims.ARRIVAL[1] - b) % drum.FULL_TURN, 6) for b in saddled)
    check(len(saddled) > 0 and all(abs(z - ring_under) < TOL for z in tops.values())
          and mirrored == sorted(round(b, 6) for b in saddled),
          "a fork saddle up to the ring beam's underside (%.2f) at %s, mirrored about the arrival's axis" % (
              ring_under, ", ".join("%.0f (top %.2f)" % kv for kv in sorted(tops.items()))))
    louvre_degs = [probe.deg(probe.corners(i)[0]) for i in probe.rec.louvres]
    on = [p.bearing for p in plan.piers for d in louvre_degs
          if abs((d - p.bearing + 180.0) % 360.0 - 180.0) < drum.FIN_STEP / 4]
    check(len(on) == 0, "no louvre on a built pier's bearing (%s)" % on[:5])


def test_beams(ctx: Any, probe: Probe, plan: wall.Plan) -> None:
    ring_under = wdims.ring_beam_z(ctx)[0]
    arch = [i for i in probe.of(wall.C_BEAM) if max(p[2] for p in probe.corners(i)) < ring_under + TOL
            and any(plan.arch.at(wall.at(probe.deg(p), 0.0, drum.R_IN)) is not None for p in probe.corners(i))]
    over = [i for i in arch if max(p[2] for p in probe.corners(i)) > ring_under + TOL]
    check(len(arch) > 0 and len(over) == 0, "the arch beam's %d oak parts all under the ring beam's underside" %
          len(arch))
    seam = ctx.studs(dims.FIN_R0)
    tops = {round(j.z1 * ctx.studs(1.0), 6) for j in plan.joints}
    joint = [i for i in probe.of(wall.C_BEAM) if any(abs(max(p[2] for p in probe.corners(i)) - t) < TOL for t in tops)]
    out = [i for i in joint if max(probe.r(p) for p in probe.corners(i)) > seam + 1e-4]
    check(len(plan.joints) == len(dims.GALLERIES) and len(joint) > 0 and len(out) == 0,
          "the joint beams: tops at %s studs, %d oak parts, none past the seam (%.2f)" % (sorted(tops), len(joint),
                                                                                       seam))
    check(beams.light_every(plan) >= 1 and probe.rec.lights > 0, "the ring beam's line lights: %d, every %d facets"
          % (probe.rec.lights, beams.light_every(plan)))


def test_materials(ctx: Any, probe: Probe, plan: wall.Plan) -> None:
    w = probe.rec.w
    split = ctx.z(dims.CONCOURSE_ROOF_TOP)
    base = probe.near(wall.C_PIER_BASE, GRADE_DEG, 1.0)
    oak = probe.near(wall.C_PIER, GRADE_DEG, 1.0)
    check(len(base) > 0 and all(w.part(i)[FINISH] == wall.CHARCOAL for i in base)
          and abs(max(p[2] for i in base for p in probe.corners(i)) - split) < TOL
          and min(p[2] for i in oak for p in probe.corners(i)) >= split - TOL,
          "the pier at %.0f: Charcoal to the concourse roof's top, oak above (item 54)" % GRADE_DEG)
    check(all(w.part(i)[FINISH] == wall.BRONZE for i in probe.rec.louvres), "every louvre dark bronze (item 52)")
    z0, z1 = (ctx.z(z) for z in plan.band_z)
    band = probe.near(lines.BAND, GRADE_DEG, 1.0)
    check(len(band) == WRAP and all(abs(min(p[2] for p in probe.corners(i)) - z0) < TOL
                                    and abs(max(p[2] for p in probe.corners(i)) - z1) < TOL for i in band),
          "the band's %d strips round the pier at %.0f, from %.2f to %.2f studs (item 51)" % (len(band), GRADE_DEG,
                                                                                         z0, z1))
    under = ctx.z(plan.ring_z[0])
    ring = probe.of(lines.RING_LINE)
    check(len(ring) > 0 and all(abs(max(p[2] for p in probe.corners(i)) - under) < TOL for i in ring),
          "the ring line's %d strips under the ring beam (item 55)" % len(ring))
    check(set(probe.rec.written) == set(strips.ROLES), "the strips of %s" % ", ".join(sorted(probe.rec.written)))


def _cap_parts(ctx: Any, plan: wall.Plan, stones: Any) -> list[tuple[tuple[float, float, float], ...]]:
    """The ring's cap shingles and raised tiles (corner tuples) built with the beams round these stones."""
    rec = wall.Record(ctx.rows())
    beams.build(ctx, rec, plan, stones)
    return [tuple(tuple(p) for p in rec.w.corners(i)) for i in rec.parts
            if rec.kinds.get(i) in (wall.C_SHINGLE, wall.C_RAISED)]


def _fin(ctx: Any, plan: wall.Plan, j: int) -> tuple[list[tuple[float, float]], Any, tuple[float, float]]:
    """A made-up tower fin across the ring beam on bay line j, skewed off its ray, standing only above the ring beam's
    top (as a fin springing from the drum's top): its plan outline, its outlines_at and its across direction (plan)."""
    a0, a1 = plan.ring_a
    mid = wall.at(drum.theta(j), 0.0, (a0 + a1) / 2 / beams.COS_H)
    d = wall.unit(drum.theta(j) + FIN_SKEW_DEG)
    t = (-d[1], d[0])
    reach, half = FIN_REACH * (a1 - a0) / 2, plan.m(wall.SHINGLE_MAX) / 2
    corners = [(mid[0] + u * reach * d[0] + v * half * t[0], mid[1] + u * reach * d[1] + v * half * t[1])
               for u, v in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    outline = [ctx.xy(*c) for c in corners]
    top = ctx.z(plan.ring_z[1])
    o, tip = ctx.xy(0.0, 0.0), ctx.xy(*t)
    across = (tip[0] - o[0], tip[1] - o[1])

    def outlines_at(z: float) -> list[list[tuple[float, float]]]:
        return [outline] if z > top else []

    return outline, outlines_at, across


def test_cap_round_stone(ctx: Any, plan: wall.Plan) -> None:
    """The cap round a made-up tower fin crossing the ring beam's top (brief 60): no shingle or raised tile nearer than
    COPLANAR_SET to it, the pieces either side of the cut ending exactly COPLANAR_SET off its skewed faces, and every
    cap piece clear of it built as without it. It catches the cap running into a tower's stone on the wall top, a cut
    left short of or past the SET spacing, a stone read only at the shingles' underside (the fin is absent there), and
    a cut that reshuffles the cap or its tile scatter elsewhere on the ring."""
    forks = beams.fork_bearings(ctx)
    j = next(j for j in range(dims.RING_FACETS)
             if all(abs(wall.stadium.wrap(drum.theta(j) - f)) > CLEAR_FACETS * drum.FACET_DEG for f in forks))
    outline, outlines_at, across = _fin(ctx, plan, j)
    centre = (sum(p[0] for p in outline) / len(outline), sum(p[1] for p in outline) / len(outline))

    def gap(part: Any) -> float:
        return rgeom.plan_distance(drum_checks.hull([(p[0], p[1]) for p in part]), outline)

    def side(part: Any) -> bool:
        return sum((p[0] - centre[0]) * across[0] + (p[1] - centre[1]) * across[1] for p in part) > 0

    clear, cut = _cap_parts(ctx, plan, []), _cap_parts(ctx, plan, [outlines_at])
    crossed = [q for q in clear if gap(q) < SET]
    nearest = {s: min((gap(q) for q in cut if side(q) == s), default=math.inf) for s in (False, True)}
    worst = min(gap(q) for q in cut)
    kept = set(cut)

    def same(q: Any, r: Any) -> bool:   # a cut shingle's far part, rebuilt from its new end, within the rows' rounding
        return len(q) == len(r) and all(abs(u - v) <= redges.FIT_TOL for a, b in zip(q, r) for u, v in zip(a, b))

    moved = [q for q in clear if gap(q) >= SET and q not in kept and not any(same(q, r) for r in cut)]
    check(len(crossed) > 0 and worst >= SET - redges.FIT_TOL
          and all(abs(g - SET) <= redges.FIT_TOL for g in nearest.values()) and len(moved) == 0,
          "the cap round a fin on bay line %d: %d pieces crossed it unclipped; clipped, the nearest %.4f off it "
          "(want COPLANAR_SET %g, %.4f and %.4f either side), %d clear pieces changed" % (
              j, len(crossed), worst, SET, nearest[False], nearest[True], len(moved)))


def main() -> int:
    objects, constants, _ = seoul_plan.load_archive()
    ctx = seoul_plan.Ctx(objects, constants)
    w = ctx.rows()
    out = wall.build(ctx, w, {})
    check(len(out[wall.RECORD_KEY][wall.RECORD_MODELS]) == wall.SECTORS, "build records %d models" % wall.SECTORS)
    rec, plan = wall.emit(ctx, ctx.rows())
    joints = wall_joints.build(ctx, ctx.rows())   # build writes the kit towers' joint blocks and bands after the wall
    check(sum(rec.counts.values()) + joints == w.count(), "build and emit agree: %d parts (%d the joints' blocks and "
          "bands)" % (w.count(), joints))
    for name, n in sorted(rec.counts.items()):
        print("  %s %d parts" % (name, n))
    check(len(plan.piers) == len([p for p in grid.table(ctx) if p.kind in grid.BUILT_KINDS]), "the plan's piers")
    probe = Probe(ctx, rec)
    test_ring(ctx, probe)
    test_piers(ctx, probe, plan)
    test_beams(ctx, probe, plan)
    test_materials(ctx, probe, plan)
    test_cap_round_stone(ctx, plan)
    for passed, msg in wall.checks(ctx, {}):
        check(passed, msg)
    failed = [m for ok, m in results if not ok]
    if len(failed) > 0:
        print("%d FAIL" % len(failed))
        return 1
    print("ALL PASS")
    return 0


if __name__ == "__main__":
    sys.exit(main())
