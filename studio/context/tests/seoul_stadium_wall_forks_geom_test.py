"""Offline test of the stadium wall forks' pure layout (seoul_stadium_wall_forks_geom.py, brief 56 items 14 and 45).

Run from the repo root: python3 studio/context/tests/seoul_stadium_wall_forks_geom_test.py

On a made-up mouth (a level polyline beam over a made-up frame) it checks the bearings and landings, the branches past
the end faces left out, each pair's normal outward and square to both branches, and every crossing as rows: the
stopped branch's two pieces and fills touching the through branch's side faces and reaching into nothing, the node
plates, packs, bolt caps and tenon ends where the docstring puts them, and write()'s rows against seoul_rows.corners.
Then on the real plan core (seoul_roof's shell and edge plan) the survey's counts (survey-report.md section 2: 84
branches, 42 crossings, the 6 branches past an end face, node gaps from 0.04) with the largest node gap on the arrival
mouth brief 59 item 4 shapes (SURVEY_GAP), and every real crossing as rows. Ends `ALL PASS` (exit 0) or lists each
FAIL (exit 1).
"""
from __future__ import annotations

import math
import os
import sys
from typing import Any, NamedTuple

HERE = os.path.dirname(os.path.abspath(__file__))
CONTEXT = os.path.dirname(HERE)
sys.path.insert(0, CONTEXT)

import seoul_plan  # noqa: E402
import seoul_roof_edges as redges  # noqa: E402
import seoul_rows as rows  # noqa: E402
import seoul_stadium_checks as sc  # noqa: E402
import seoul_stadium_wall_dims as wd  # noqa: E402
import seoul_stadium_wall_forks as forks  # noqa: E402
import seoul_stadium_wall_forks_geom as geom  # noqa: E402
import seoul_towers_rows as tr  # noqa: E402

TOL = 1e-6
FINISH = rows.FINISH_PALETTE + "Oak"
# the made-up mouth: a level beam on a circle about the origin, its axis CHORDS straight lengths
FAKE_R, FAKE_Z, FAKE_FOOT_R, FAKE_FOOT_Z = 280.0, 110.0, 250.0, 67.0
FAKE_FROM, FAKE_TO, CHORDS = 9.0, 51.0, 12
FAKE_LEVEL_END = 47.9    # a made-up meeting end's springer level end: past the last length's end (47.5), short of 48
# the survey (section 2): the branches past an end face, the counts, the node gaps' range (its least; its largest on
# brief 59 item 4's arrival mouth)
SURVEY_SKIPPED = {(72, 78), (108, 102), (192, 198), (228, 222), (312, 318), (348, 342)}
SURVEY_BRANCHES, SURVEY_PAIRS = 84, 42
SURVEY_GAP = (0.041, 3.677)
GAP_TOL = 0.1            # studs: the feet stand on the ring beam's vertex line (250.09), the survey's on 250.0

results: list[tuple[bool, str]] = []


def check(passed: bool, msg: str) -> None:
    results.append((bool(passed), msg))
    print("%s %s" % ("PASS" if passed else "FAIL", msg))


class FakeEnd(NamedTuple):
    face: geom.Vec
    wedges: Any
    role: str = redges.ROLE_EDGE_L


class FakeWedge(NamedTuple):
    f: geom.Vec
    u: geom.Vec = (0.0, 0.0, 0.0)


class FakeJoint(NamedTuple):
    at: geom.Vec


class FakeMouth(NamedTuple):
    ends: Any
    lengths: Any
    joints: Any


def fake_beam(fr: geom.Frame, meet: bool = False) -> geom.Beam:
    """The made-up mouth; meet: its far end a meeting end (its face the station, its springer's level end at
    FAKE_LEVEL_END)."""
    pts = [geom.at(fr, FAKE_FROM + (FAKE_TO - FAKE_FROM) * k / CHORDS, FAKE_R, FAKE_Z) for k in range(CHORDS + 1)]
    lengths = [(pts[0], pts[1])] + [(pts[k], pts[k + 1]) for k in range(1, CHORDS - 1)] + [(pts[-2], pts[-1])]
    far = FakeEnd(pts[-1], (FakeWedge(pts[-1]), FakeWedge(pts[-1])))
    if meet:
        level = geom.at(fr, FAKE_LEVEL_END, FAKE_R, FAKE_Z)
        half = (0.0, 0.0, geom.rdims.EDGE_H / 2)
        foot = FakeWedge(tr.sub(level, half), tr.add(level, half))
        far = FakeEnd(pts[-1], (foot, foot), redges.ROLE_MEET)
    ends = [FakeEnd(pts[0], (FakeWedge(pts[0]), FakeWedge(pts[0]))), far]
    mouth = FakeMouth(ends, lengths[1:-1], [FakeJoint(p) for p in pts[2:-2]])
    return geom.beam_of(mouth, "Fake")


def crossing_rows(bs: list[geom.Branch], p: geom.Pair, cr: geom.Crossing) -> tuple[list[Any], list[str]]:
    w = rows.RowWriter()
    m = w.model("T")
    kinds = []

    def put(spec: Any, kind: str) -> None:
        geom.write(w, spec, finish=FINISH, meta=0, flags="", model=m)
        kinds.append(kind)

    t, s = bs[p.through], bs[p.stopped]
    put(geom.Bar(t.foot, t.land, geom.W, geom.H, p.n), "through")
    put(geom.Bar(s.foot, cr.low.end, geom.W, geom.H, p.n), "low")
    put(geom.Bar(cr.high.end, s.land, geom.W, geom.H, p.n), "high")
    put(cr.low.fill, "fill")
    put(cr.high.fill, "fill")
    for spec in cr.plates:
        put(spec, "plate")
    for spec in cr.packs:
        put(spec, "pack")
    for spec in cr.tenons:
        put(spec, "tenon")
    return w.decoded()[rows.KEY_PARTS], kinds


def crossing_faults(bs: list[geom.Branch], ps: list[geom.Pair], crs: list[geom.Crossing]) -> list[str]:
    import seoul_roof_checks as rc

    out = []
    for p, cr in zip(ps, crs):
        parts, kinds = crossing_rows(bs, p, cr)
        found = sc.solids(parts, rows.corners)["offenders"]
        found += [(i, j, a) for i, j, a in sc.coplanar(parts, rows.corners)["offenders"]]
        solid = [rc.solid_of(r, "T", i) for i, r in enumerate(parts, start=1)]
        touch = max(rc.convex_distance(solid[0], solid[k]) for k in (1, 2, 3, 4))
        if found or touch > TOL:
            out.append("%.0f/%.0f: %s, the cut ends %.6f off the through branch" % (
                bs[p.through].pier, bs[p.through].to, [(kinds[i - 1], kinds[j - 1]) for i, j, _ in found], touch))
    return out


def test_fake() -> None:
    fr = geom.Frame((0.0, 0.0), 0.0)
    check(abs(geom.bearing_of(fr, geom.at(fr, 33.0, 10.0, 0.0)) - 33.0) < TOL, "bearing_of inverts at()")
    beam = fake_beam(fr)
    bearings = [6.0 * k for k in range(60)]
    bs, skipped = geom.branches(fr, [beam], bearings, FAKE_FOOT_R, FAKE_FOOT_Z, 6.0)
    piers = [deg for deg in range(0, 360, 6) if FAKE_FROM < deg < FAKE_TO]
    inner = {(a, b) for a in piers for b in piers if abs(a - b) == 6}
    check({(round(b.pier), round(b.to)) for b in bs} == inner,
          "made-up mouth: a branch each way between neighbouring piers under it (%d)" % len(bs))
    check({(round(s.pier), round(s.to)) for s in skipped} == {(12, 6), (48, 54)},
          "made-up mouth: the two branches past the end faces left out (%s)" % [(s.pier, s.to) for s in skipped])
    met, met_skipped = geom.branches(fr, [fake_beam(fr, meet=True)], bearings, FAKE_FOOT_R, FAKE_FOOT_Z, 6.0)
    level = geom.at(fr, FAKE_LEVEL_END, FAKE_R, FAKE_Z)
    check(math.dist(fake_beam(fr, meet=True).faces[1], level) < TOL
          and {(round(b.pier), round(b.to)) for b in met} == inner - {(42, 48), (48, 42)}
          and {(round(s.pier), round(s.to)) for s in met_skipped} == {(12, 6), (42, 48)},
          "made-up mouth: a meeting end's face is its springer's level end, a bearing past it (48) not under the beam "
          "(%s)" % sorted((round(s.pier), round(s.to)) for s in met_skipped))
    lands = all(abs(b.land[2] - (FAKE_Z - geom.rdims.EDGE_H / 2)) < TOL for b in bs)
    check(lands, "made-up mouth: every landing on the level beam's underside (EDGE_H / 2 under its axis)")
    ps = geom.pairs(fr, bs)
    check(len(ps) == len(piers) - 1, "made-up mouth: a crossing between each two neighbouring piers (%d)" % len(ps))
    square = all(abs(tr.dot(p.n, geom.direction(bs[k]))) < TOL for p in ps for k in (p.through, p.stopped))
    outward = all(tr.dot(p.n, (p.ct[0], p.ct[1], 0.0)) > 0 for p in ps)
    check(square and outward, "made-up mouth: each pair's normal square to both branches and outward")
    check(all(geom.rises_ccw(bs[p.through]) and not geom.rises_ccw(bs[p.stopped]) for p in ps),
          "made-up mouth: the counter-clockwise riser runs through")
    ups = geom.up_of(bs, ps)
    check(all(ups[p.through] == p.n and ups[p.stopped] == p.n for p in ps),
          "up_of: a pair's branches roll to its normal")
    crs = [geom.crossing(p, bs) for p in ps]
    faults = crossing_faults(bs, ps, crs)
    check(not faults, "made-up mouth: every crossing's parts apart, the cut ends touching the through branch (%s)"
          % faults[:3])
    cr = crs[0]
    check(len(cr.plates) == 2 and len(cr.caps) == 2 * len(geom.CORNER_SIGNS) and len(cr.tenons) == 4,
          "a node: two plates, eight bolt caps, four tenon ends")


def test_write() -> None:
    w = rows.RowWriter()
    m = w.model("T")
    x, y = tr.unit((1.0, 2.0, 0.5)), None
    y = tr.unit(tr.cross(x, (0.0, 0.0, 1.0)))
    y = tr.unit(tr.cross(y, x))
    box = geom.Box((1.0, 2.0, 3.0), x, y, 4.0, 2.0, 1.0)
    pts = rows.corners(w.part(geom.write(w, box, finish=FINISH, meta=0, flags="", model=m)))
    along = max(tr.dot(tr.sub(p, box.c), x) for p in pts)
    up = max(tr.dot(tr.sub(p, box.c), y) for p in pts)
    check(abs(along - 2.0) < TOL and abs(up - 0.5) < TOL, "write: a Box's sx along x and sz along y")
    cap = geom.Cap((0.0, 0.0, 0.0), y, 0.6, 0.3)
    pts = rows.corners(w.part(geom.write(w, cap, finish=FINISH, meta=0, flags="", model=m)))
    check(abs(max(tr.dot(p, y) for p in pts) - 0.15) < TOL, "write: a Cap's length along its axis")


def test_real() -> None:
    objects, constants, _ = seoul_plan.load_archive()
    ctx = seoul_plan.Ctx(objects, constants)
    lay = forks.layout(ctx)
    bs, ps = lay.branches, lay.pairs
    check(len(bs) == SURVEY_BRANCHES and len(ps) == SURVEY_PAIRS,
          "real: %d branches and %d crossings (the survey's %d and %d)" % (len(bs), len(ps), SURVEY_BRANCHES,
                                                                            SURVEY_PAIRS))
    skipped = {(round(s.pier), round(s.to)) for s in lay.skipped}
    check(skipped == SURVEY_SKIPPED, "real: the 6 branches past an end face left out (%s)" % sorted(skipped))
    gaps = [p.gap for p in ps]
    check(abs(min(gaps) - SURVEY_GAP[0]) < GAP_TOL and abs(max(gaps) - SURVEY_GAP[1]) < GAP_TOL,
          "real: node gaps %.3f to %.3f (the survey's %.3f to %.3f)" % (min(gaps), max(gaps), *SURVEY_GAP))
    foot_r = wd.ring_beam_centre_r(ctx) / math.cos(wd.HALF_FACET)
    feet = all(abs(math.dist(b.foot[:2], lay.frame.root) - foot_r) < TOL for b in bs)
    check(feet, "real: every foot on the ring beam's centre line at the pier's bearing (r %.2f)" % foot_r)
    faults = crossing_faults(bs, ps, lay.crossings)
    check(not faults, "real: every crossing's parts apart, the cut ends touching the through branch (%s)" % faults[:3])
    packed = sum(1 for cr in lay.crossings if cr.packs)
    print("INFO real: %d crossings with packed plates, %d packs" % (packed, sum(len(c.packs) for c in lay.crossings)))


def main() -> int:
    test_fake()
    test_write()
    test_real()
    failed = [m for ok, m in results if not ok]
    if failed:
        print("%d FAIL" % len(failed))
        return 1
    print("ALL PASS")
    return 0


if __name__ == "__main__":
    sys.exit(main())
