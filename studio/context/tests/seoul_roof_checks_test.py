#!/usr/bin/env python3
"""Offline test of studio/context/seoul_roof_checks.py (the stadium roof's whole-section checks): each pure check on
fake rows written through seoul_rows, a violating and a passing case each (the exact distance, the clearance rules,
the terraces' headroom, the towers' outlines and slot, coplanar faces and interpenetration, the budget, the heights,
the Lowest, the flags, the rows' owners from the section's MODULE_ROWS), then checks(ctx, ...) on the real archive: with no Roof row every line
passes, and with one fake member over the stage the lines run against the real Stadium, Production and Towers rows.
Run from the repo root: python3 studio/context/tests/seoul_roof_checks_test.py
Prints one FAIL line per failed check and exits 1, or prints ALL PASS last.
"""
from __future__ import annotations

import math
import os
import runpy
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
CONTEXT = os.path.dirname(HERE)
sys.path.insert(0, CONTEXT)
import seoul_roof as roof  # noqa: E402
import seoul_roof_checks as rc  # noqa: E402
import seoul_roof_dims as dims  # noqa: E402
import seoul_rows as sr  # noqa: E402

OAK, GLOW, BRASS = sr.FINISH_PALETTE + dims.OAK, sr.FINISH_PALETTE + dims.GLOW, sr.FINISH_PALETTE + dims.BRASS
V = rc.Values(drum=40.0, slot=2.0, ring=20.0, fixture=10.0, beam_gap=2.0, tol=rc.JOINT_TOL)
TOL = 1e-6
SEAT = (0.0, 0.0, 0.0, 10.0, 10.0, 10.0)   # one seat zone round the origin's corner

failures = []


def check(ok, what):
    if not ok:
        failures.append(what)
        print("FAIL " + what)


def writer():
    w = sr.RowWriter()
    return w, w.meta("house.roof.test.001", "roof", "test", "Roof")


def rows_of(w):
    return w.decoded()[sr.KEY_PARTS]


def box(c, s, owner="r", index=1, tag="", zones=(), yaw=0.0):
    w, m = writer()
    w.box(c[0], c[1], c[2], s[0], s[1], s[2], yaw, finish=OAK, meta=m, flags=sr.FLAG_STRUCTURAL, model=0)
    return rc.solid_of(rows_of(w)[0], owner, index, tag, zones)


def passes(lines, label):
    line = next(x for x in lines if label in x[1])
    return line[0], line[1]


def test_distance():
    a = box((0, 0, 0), (1, 1, 1))
    check(abs(rc.convex_distance(a, box((3, 0, 0), (1, 1, 1))) - 2.0) < TOL, "two cubes 2 apart along x")
    d = rc.convex_distance(a, box((2, 2, 2), (1, 1, 1)))
    check(abs(d - math.sqrt(3.0)) < TOL, "two cubes apart corner to corner: %.6f" % d)
    check(rc.convex_distance(a, box((0.5, 0, 0), (1, 1, 1))) == 0.0, "overlapping cubes are 0 apart")
    turned = box((0, 0, 3), (4, 0.2, 0.2), yaw=45.0)
    check(abs(rc.convex_distance(box((0, 0, 0), (1, 1, 1)), turned) - 2.4) < 1e-4, "a turned bar over a cube")
    check(rc.penetration(a, box((0.9, 0, 0), (1, 1, 1))) > 0.0, "an overlap has a depth")
    check(abs(rc.segment_distance((0, 0, 0), (1, 0, 0), (0.5, 1, 1), (0.5, 1, -1)) - 1.0) < TOL, "crossed segments")


def test_clearance():
    roof_row = box((0, 0, 100), (4, 4, 4))
    near_drum = box((0, 0, 70), (4, 4, 4), owner="Stadium", tag=rc.PEER_DRUM)
    far_drum = box((0, 0, 50), (4, 4, 4), owner="Stadium", tag=rc.PEER_DRUM)
    ok, msg = passes(rc.clearance_lines([roof_row], [near_drum], V), rc.LBL_DRUM)
    check(not ok, "a drum row 26 under the roof fails: " + msg)
    ok, msg = passes(rc.clearance_lines([roof_row], [far_drum], V), rc.LBL_DRUM)
    check(ok, "a drum row 46 under the roof passes: " + msg)

    seated = box((5, 5, 5), (4, 4, 4), zones=[SEAT])
    glass_seat = box((5, 9, 5), (4, 4, 4), owner="Towers", tag=rc.PEER_TOWER, zones=[SEAT])
    ok, msg = passes(rc.clearance_lines([seated], [glass_seat], V), rc.LBL_TOWER_SEAT)
    check(ok, "a Roof row touching the tower at a seat passes: " + msg)
    deep = box((5, 7, 5), (4, 4, 4), owner="Towers", tag=rc.PEER_TOWER, zones=[SEAT])
    ok, msg = passes(rc.clearance_lines([seated], [deep], V), rc.LBL_TOWER_SEAT)
    check(not ok, "a Roof row into the tower at a seat fails: " + msg)
    loose = box((50, 0, 5), (4, 4, 4))
    glass = box((50, 5, 5), (4, 4, 4), owner="Towers", tag=rc.PEER_TOWER)
    ok, msg = passes(rc.clearance_lines([loose], [glass], V), rc.LBL_TOWER)
    check(not ok, "a Roof row 1 stud off the glass away from the seats fails: " + msg)
    shoe = box((50, 5, 5), (4, 4, 4), owner="Towers", tag=rc.PEER_SHOE)
    check(passes(rc.clearance_lines([loose], [shoe], V), rc.LBL_TOWER_SEAT)[0],
          "a row beside a shoe, off every seat zone, passes (answer 127: the members land in the shoes)")
    shoe_in = box((5, 7, 5), (4, 4, 4), owner="Towers", tag=rc.PEER_SHOE)
    check(not passes(rc.clearance_lines([seated], [shoe_in], V), rc.LBL_TOWER_SEAT)[0], "a row 2 into a shoe fails")
    check(rc.tower_tag("house.skyscrapers.roofseat_shoe.001") == rc.PEER_SHOE
          and rc.tower_tag("house.skyscrapers.roofseat_slab_edge.001") == rc.PEER_TOWER and rc.tower_tag("") == rc.PEER_TOWER,
          "tower_tag tells a shoe's rows from the tower's others")
    check(rc.grown_zones([(0.0, 0.0, 0.0, 1.0, 1.0, 1.0)], 2.0) == [(-2.0, -2.0, -2.0, 3.0, 3.0, 3.0)],
          "grown_zones grows a zone on every side")
    glass_far = box((50, 7, 5), (4, 4, 4), owner="Towers", tag=rc.PEER_TOWER)
    check(passes(rc.clearance_lines([loose], [glass_far], V), rc.LBL_TOWER)[0], "3 studs off the glass passes")

    ring = box((0, 0, 85), (4, 4, 4), owner="Production", tag=rc.PEER_RING)
    check(not passes(rc.clearance_lines([roof_row], [ring], V), rc.LBL_RING)[0], "a ring 11 under the roof fails")
    ring_low = box((0, 0, 70), (4, 4, 4), owner="Production", tag=rc.PEER_RING)
    check(passes(rc.clearance_lines([roof_row], [ring_low], V), rc.LBL_RING)[0], "a ring 26 under the roof passes")
    head = box((0, 0, 92), (4, 4, 4), owner="Production", tag=rc.PEER_RIG)
    check(not passes(rc.clearance_lines([roof_row], [head], V), rc.LBL_RIG)[0], "a fixture 4 under the roof fails")
    hanger = box((0, 0, 96), (1, 1, 4), owner="Production", tag=rc.PEER_HANGER)
    check(passes(rc.clearance_lines([roof_row], [hanger], V), rc.LBL_HANGER)[0], "a hanger touching a spine passes")
    hanger_in = box((0, 0, 97), (1, 1, 4), owner="Production", tag=rc.PEER_HANGER)
    check(not passes(rc.clearance_lines([roof_row], [hanger_in], V), rc.LBL_HANGER)[0], "a hanger into it fails")
    truss = box((0, 0, 100), (4, 4, 4), owner="Production", tag=rc.PEER_TRUSS)
    lines = rc.clearance_lines([roof_row], [truss], V)
    check(all(ok for ok, _ in lines) and any("leaves out 1" in m for _, m in lines), "a truss row is left out")
    beam = box((5, 5, 9), (4, 4, 4), owner="Production", tag=rc.PEER_EXPOSED)
    check(not passes(rc.clearance_lines([seated], [beam], V), rc.LBL_SEATS)[0],
          "an exposed beam touching a seat fails (answer 10: SKY GATE's spine no longer bears on beam 002)")
    col = box((5, 5, 9.5), (4, 4, 4), owner="Production", tag=rc.PEER_RIG)
    check(not passes(rc.clearance_lines([seated], [col], V), rc.LBL_SEATS)[0], "the rig 1 off a seat fails")
    exposed = box((50, 0, 12), (4, 4, 4), owner="Production", tag=rc.PEER_EXPOSED)
    ok, msg = passes(rc.clearance_lines([loose], [exposed], V), rc.LBL_EXPOSED)
    check(ok, "an exposed member 3 under a Roof row passes the seats' gap: " + msg)
    exposed_in = box((50, 0, 9.5), (4, 4, 4), owner="Production", tag=rc.PEER_EXPOSED)
    check(not passes(rc.clearance_lines([loose], [exposed_in], V), rc.LBL_EXPOSED)[0], "an exposed member 0.5 off fails")
    check(all(ok for ok, _ in rc.clearance_lines([], [near_drum], V)), "no Roof row: every clearance line passes")


def test_terraces():
    t = rc.Terrace("Needle", [(0.0, 0.0), (10.0, 0.0), (10.0, 10.0), (0.0, 10.0)], 40.0)
    low = box((5, 5, 72), (4, 4, 4))
    check(not rc.terrace_lines([low], [t], 40.0)[0][0], "a Roof row 30 over the terrace fails")
    check(rc.terrace_lines([box((5, 5, 90), (4, 4, 4))], [t], 40.0)[0][0], "a Roof row 48 over it passes")
    check(rc.terrace_lines([box((50, 5, 50), (4, 4, 4))], [t], 40.0)[0][0], "a Roof row beside it is not over it")


def test_towers():
    square = [(0.0, 0.0), (20.0, 0.0), (20.0, 20.0), (0.0, 20.0)]
    band = rc.TowerBand("Needle", lambda z: list(square), 3)
    inside = box((18, 10, 100), (4, 4, 4))
    check(not rc.tower_lines([inside], [band], 2.0, rc.JOINT_TOL)[0][0], "a Roof row inside a tower fails")
    close = box((23, 10, 100), (4, 4, 4))
    check(not rc.tower_lines([close], [band], 2.0, rc.JOINT_TOL)[0][0], "a Roof row 1 off the outline fails")
    clear = box((25, 10, 100), (4, 4, 4))
    check(rc.tower_lines([clear], [band], 2.0, rc.JOINT_TOL)[0][0], "a Roof row 3 off the outline passes")
    shoe = (18.0, 0.0, 90.0, 30.0, 20.0, 110.0)
    touching = box((22, 10, 100), (4, 4, 4), zones=[shoe])
    check(rc.tower_lines([touching], [band], 2.0, rc.JOINT_TOL)[0][0], "a seated Roof row on the face passes")
    bar = box((10, 10, 100), (40, 1, 1))
    check(not rc.tower_lines([bar], [band], 2.0, rc.JOINT_TOL)[0][0], "a bar through the tower fails")
    seated_bar = box((10, 10, 100), (40, 1, 1), zones=[shoe])
    check(not rc.tower_lines([seated_bar], [band], 2.0, rc.JOINT_TOL)[0][0], "a seated bar through the tower fails")
    check(rc.plan_gap([(-5, 9), (25, 9), (25, 11), (-5, 11)], square) < 0.0, "a crossing bar reaches in")
    # the failure these catch: a row skipped for lying far from the outline's boundary when it lies far inside it. The
    # first row is the slot off the outline, so it is measured and sets the best.
    slot_off = box((24, 10, 100), (4, 4, 4))
    check(rc.tower_lines([slot_off], [band], 2.0, rc.JOINT_TOL)[0][0], "a Roof row the slot off the outline passes")
    deep = box((10, 10, 100), (4, 4, 4))
    check(not rc.tower_lines([slot_off, deep], [band], 2.0, rc.JOINT_TOL)[0][0], "a row deep inside, after that, fails")
    far = box((24, 24, 100), (4, 4, 4))
    alone = rc.tower_lines([slot_off], [band], 2.0, rc.JOINT_TOL)
    check(rc.tower_lines([slot_off, far], [band], 2.0, rc.JOINT_TOL) == alone,
          "a row further than the best changes nothing")


def test_overlap():
    w, m = writer()
    w.box(0, 0, 0, 4, 4, 1, finish=OAK, meta=m, model=0)
    w.box(2, 0, 0, 4, 4, 1, finish=OAK, meta=m, model=0)
    lines = rc.overlap_lines(rows_of(w), lambda i: "seoul_roof_ribs" if i == 1 else "seoul_roof_spines", rc.JOINT_TOL)
    check(not lines[0][0] and not lines[1][0], "two overlapping boards fail both: %s" % [x[1] for x in lines])
    check("seoul_roof_ribs x seoul_roof_spines 1" in lines[0][1], "the offenders by module pair: " + lines[0][1])
    w, m = writer()
    w.box(0, 0, 0, 4, 4, 1, finish=OAK, meta=m, model=0)
    w.box(0, 0, 1 + 2 * rc.JOINT_TOL, 4, 3, 1, finish=OAK, meta=m, model=0)
    check(all(ok for ok, _ in rc.overlap_lines(rows_of(w), lambda i: rc.ROOF, rc.JOINT_TOL)), "stacked boards pass")


def test_accepted_figures():
    """The figures of brief 46 item 26: a pair passes up to its limit within its reach, and fails past either."""
    w, m = writer()
    w.box(0, 0, 0, 4, 4, 1, finish=OAK, meta=m, model=0)
    w.box(2, 0, 0, 4, 4, 1, finish=OAK, meta=m, model=0)
    a, b = "seoul_roof_deck", "seoul_roof_skin"

    def owner(i):
        return a if i == 1 else b

    def ok(limit, reach, pair=(a, b)):
        left = rc.Leftovers({}, {pair: dims.Accepted(limit, reach)}, lambda p: math.hypot(p[0], p[1]), dims.accepted)
        return rc.overlap_lines(rows_of(w), owner, rc.JOINT_TOL, left)[1][0]

    check(ok(1, 3.0), "an overlap within its limit and reach passes")
    check(not ok(0, 3.0), "an overlap past its limit fails")
    check(not ok(1, 1.0), "an overlap past its reach fails")
    check(not ok(1, 3.0, (b, b)), "an overlap with no figure for its pair fails")
    check(dims.accepted([1.0, 2.0], dims.Accepted(2, 2.0)) and not dims.accepted([1.0, 3.0], dims.Accepted(2, 2.0))
          and not dims.accepted([1.0, 1.0, 1.0], dims.Accepted(2, 2.0)), "accepted reads the limit and the reach")


def test_budget():
    check(rc.budget_lines([("a", 10), ("b", None)], 10, 30000, 45000)[0][0], "a module not written: INFO")
    check(not rc.budget_lines([("a", 10000), ("b", 5000)], 15000, 30000, 45000)[0][0], "15,000 parts fail")
    check(rc.budget_lines([("a", 30000), ("b", 5000)], 35000, 30000, 45000)[0][0], "35,000 parts pass")


def test_heights():
    probe = rc.Probe("the centre", (0.0, 0.0), 220.0)
    skin = dims.skin_up()
    check(rc.height_lines([box((0, 0, 219), (4, 4, 2))], [probe], skin, rc.HEIGHT_TOL)[0][0], "a top at S passes")
    check(not rc.height_lines([box((0, 0, 230), (4, 4, 2))], [probe], skin, rc.HEIGHT_TOL)[0][0], "a top at 231 fails")
    line = rc.height_lines([box((50, 0, 219), (4, 4, 2))], [probe], skin, rc.HEIGHT_TOL)[0]
    check(line[0] and "no Roof row" in line[1], "no row at the probe: INFO")
    tilted = [(x, y, 0.5 * x + h) for x in (-10.0, 10.0) for y in (-2.0, 2.0) for h in (0.0, 0.2)]
    slab = rc.Solid(rc.sr.SHAPE_BOX, "a", 1, tuple(tilted), rc._box3(tilted))
    check(abs(rc.built_top([slab], (0.0, 0.0), rc.HEIGHT_PROBE) - 0.2) < 1e-6,
          "a tilted board's height is read at the probe, not its whole top")
    check(abs(rc.top_at(slab, (11.0, 0.0)) - 5.2) < 1e-6, "a probe off the footprint reads its nearest point")
    row = box((0, 0, 110), (4, 4, 4))
    check(rc.lowest_lines([row], 108.0, 100.0, rc.JOINT_TOL)[0][0], "the Lowest is the rows' lowest z")
    check(not rc.lowest_lines([row], 100.0, 100.0, rc.JOINT_TOL)[0][0], "a Lowest off the rows fails")
    check(not rc.lowest_lines([row], 108.0, 109.0, rc.JOINT_TOL)[0][0], "a row under the dry zone's top fails")
    check(rc.lowest_lines([], None, 100.0, rc.JOINT_TOL)[0][0], "no rows, no Lowest")


def test_flags():
    fv = rc.FlagValues(dims.RIB_H, dims.NODE_W, GLOW, BRASS, rc.MEMBER_TOL)
    flat = 120.0

    def height(x, y):
        return flat

    w, m = writer()
    w.member(0, 0, flat - dims.RIB_H / 2, 8, 0, flat - dims.RIB_H / 2, dims.RIB_W, dims.RIB_H, finish=OAK, meta=m,
             flags=sr.FLAG_STRUCTURAL, model=0)
    w.box(0, 0, 100, 0.2, 0.2, 0.2, finish=GLOW, meta=m, flags=sr.FLAG_DECOR + sr.FLAG_NO_SHADOW + sr.FLAG_STRUCTURAL,
          model=0)
    w.box(0, 0, 100, 0.4, 0.4, 0.2, finish=BRASS, meta=m, flags=sr.FLAG_DECOR + sr.FLAG_STRUCTURAL, model=0)
    check(all(ok for ok, _ in rc.flag_lines(rows_of(w), height, fv)), "a flagged member, glow and cap pass")
    check("1 members" in rc.flag_lines(rows_of(w), height, fv)[0][1], "the member is found on the deck line")
    w, m = writer()
    w.member(0, 0, flat - dims.RIB_H / 2, 8, 0, flat - dims.RIB_H / 2, dims.RIB_W, dims.RIB_H, finish=OAK, meta=m,
             model=0)
    w.box(0, 0, 100, 0.2, 0.2, 0.2, finish=GLOW, meta=m, flags=sr.FLAG_STRUCTURAL, model=0)
    w.box(0, 0, 100, 0.4, 0.4, 0.2, finish=BRASS + sr.FINISH_TONE_SEP + "2", flags=sr.FLAG_STRUCTURAL, model=0)
    lines = rc.flag_lines(rows_of(w), height, fv)
    check(not lines[0][0], "an unflagged member fails")
    check(not lines[1][0], "a glow row that isn't decor fails")
    check(not lines[2][0], "a row without Meta fails")
    check(not lines[3][0] and "1 of 3" in lines[3][1], "the unflagged member fails the lock")


def test_owners():
    owner, ok = rc.owner_fn([("a", 2), ("b", None), ("c", 3)], 5)
    check(ok and owner(1) == "a" and owner(2) == "a" and owner(3) == "c" and owner(5) == "c", "rows by module")
    owner, ok = rc.owner_fn([("a", 2)], 5)
    check(not ok and owner(4) == rc.ROOF, "counts that don't add up name every row Roof")
    counts = rc.module_rows({roof.MODULE_ROWS: {roof.MODULES[0]: [1, 4], roof.MODULES[1]: [5, 4]}})
    check(counts is not None and counts[0] == (roof.MODULES[0], 4) and counts[1] == (roof.MODULES[1], 0)
          and all(n is None for _, n in counts[2:]), "the section's MODULE_ROWS give each module's count: %s" % counts)
    check(rc.module_rows({}) is None, "tables without MODULE_ROWS give no counts")


def make_ctx():
    plan = runpy.run_path(os.path.join(CONTEXT, "seoul_plan.py"), run_name="notmain")
    objects, constants, _ = plan["load_archive"]()
    return plan, plan["Ctx"](objects, constants)


def test_real(plan, ctx):
    sh = roof.shell(ctx)
    for ok, msg in rc.checks(ctx, {}, sh, dims):
        check(ok, "no Roof row: " + msg)
    for key, stem in plan["SECTIONS"]:
        mod = plan["load_section"](stem, lambda _: None) if key != rc.ROOF else None
        ctx.tables[key] = {} if mod is None else mod["section"](ctx)
    w, m = writer()
    z = sh.params.centre_z - dims.RIB_H / 2
    w.member(sh.root[0] - 4, sh.root[1], z, sh.root[0] + 4, sh.root[1], z, dims.RIB_W, dims.RIB_H, finish=OAK,
             meta=m, flags=sr.FLAG_STRUCTURAL, model=0)
    tables = w.tables()
    tables[roof.LOWEST_KEY] = w.bounds()[roof.BOUNDS_Z0]
    lines = rc.checks(ctx, tables, sh, dims)
    for ok, msg in lines:
        check(ok, "one member over the stage: " + msg)
    check(any("roof height at the stage's centre: built top" in msg for _, msg in lines), "the centre is measured")
    check(any("1 members on the deck line" in msg for _, msg in lines), "the member is on the deck line")


def main():
    test_distance()
    test_clearance()
    test_terraces()
    test_towers()
    test_overlap()
    test_accepted_figures()
    test_budget()
    test_heights()
    test_flags()
    test_owners()
    test_real(*make_ctx())
    if failures:
        print("%d FAILED" % len(failures))
        sys.exit(1)
    print("ALL PASS")


if __name__ == "__main__":
    main()
