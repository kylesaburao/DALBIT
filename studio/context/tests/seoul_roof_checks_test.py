#!/usr/bin/env python3
"""Offline test of studio/context/seoul_roof_checks.py (the stadium roof's whole-section checks): each pure check on
fake rows written through seoul_rows, a violating and a passing case each (the exact distance, the clearance rules,
the housed columns' rows left out of the rig's clearance over their housed range only, the wall's fork family's
exception (brief 56 items 21 and 40: the rows' classes, the shoes' contact, the rib and tower-edge clearances, the
fork lines only when a fork row is near), SKY GATE's tip beam (seoul_roof_tower_rules: the return bears on it, the
light line keeps the reveal, the bearer's other rows the slot),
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
import seoul_roof_edges as edges  # noqa: E402
import seoul_roof_fork_rules as fr  # noqa: E402
import seoul_roof_tower_rules as tr  # noqa: E402
import seoul_towerkit_cap as cap_kit  # noqa: E402
import seoul_towerkit_fin as fin_kit  # noqa: E402
import seoul_towers_roof_brace as brace  # noqa: E402
import seoul_towers_roof_seat as seat  # noqa: E402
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
    glass_seat = box((5, 9, 5), (4, 4, 4), owner="Towers", tag=tr.PEER_TOWER, zones=[SEAT])
    ok, msg = passes(rc.clearance_lines([seated], [glass_seat], V), tr.LBL_TOWER_SEAT)
    check(ok, "a Roof row touching the tower at a seat passes: " + msg)
    deep = box((5, 7, 5), (4, 4, 4), owner="Towers", tag=tr.PEER_TOWER, zones=[SEAT])
    ok, msg = passes(rc.clearance_lines([seated], [deep], V), tr.LBL_TOWER_SEAT)
    check(not ok, "a Roof row into the tower at a seat fails: " + msg)
    loose = box((50, 0, 5), (4, 4, 4))
    glass = box((50, 5, 5), (4, 4, 4), owner="Towers", tag=tr.PEER_TOWER)
    ok, msg = passes(rc.clearance_lines([loose], [glass], V), tr.LBL_TOWER)
    check(not ok, "a Roof row 1 stud off the glass away from the seats fails: " + msg)
    shoe = box((50, 5, 5), (4, 4, 4), owner="Towers", tag=tr.PEER_SHOE)
    check(passes(rc.clearance_lines([loose], [shoe], V), tr.LBL_TOWER_SEAT)[0],
          "a row beside a shoe, off every seat zone, passes (answer 127: the members land in the shoes)")
    shoe_in = box((5, 7, 5), (4, 4, 4), owner="Towers", tag=tr.PEER_SHOE)
    check(not passes(rc.clearance_lines([seated], [shoe_in], V), tr.LBL_TOWER_SEAT)[0], "a row 2 into a shoe fails")
    shoe_id, bearer_id = "house.skyscrapers.%s.001" % seat.SHOE_ROLE, "house.skyscrapers.%s.001" % brace.BEARER_ROLE
    check(tr.tower_tag(shoe_id, seat.SHOE_ROLE) == tr.PEER_SHOE
          and tr.tower_tag(bearer_id, brace.BEARER_BEAM_ROLE) == tr.PEER_BEARER
          and tr.tower_tag(bearer_id, brace.BEARER_ROLE) == tr.PEER_TOWER and tr.tower_tag("", "") == tr.PEER_TOWER,
          "tower_tag tells a shoe's rows and the tip beam's from the tower's others (the bearer's plates and brace)")
    check(tr.tower_tag("", tr.fin_component()) == tr.PEER_FIN
          and tr.tower_tag("", fin_kit.COMPONENT_PILASTER) == tr.PEER_TOWER
          and tr.tower_tag("", cap_kit.COMPONENT_CAP) == tr.PEER_TOWER,
          "tower_tag classes the kit's fin by its Meta component, and its pilasters and cap stone as the tower's rows "
          "(they stop under the roof and keep the slot)")
    fin = box((50, 4.0, 5), (4, 4, 4), owner="Towers", tag=tr.PEER_FIN)
    check(passes(rc.clearance_lines([loose], [fin], V), tr.LBL_FIN)[0],
          "a Roof row touching the kit's fin passes (the fin stands on the roof's skin)")
    fin_in = box((50, 3, 5), (4, 4, 4), owner="Towers", tag=tr.PEER_FIN)
    check(not passes(rc.clearance_lines([loose], [fin_in], V), tr.LBL_FIN)[0], "a row 1 into the kit's fin fails")
    pilaster = box((50, 4.02, 5), (4, 4, 4), owner="Towers", tag=tr.tower_tag("", fin_kit.COMPONENT_PILASTER))
    check(not passes(rc.clearance_lines([loose], [pilaster], V), tr.LBL_TOWER)[0],
          "a Roof row a hair off a pilaster fails (a pilaster keeps the slot: no roof row stops on it)")
    check(rc.grown_zones([(0.0, 0.0, 0.0, 1.0, 1.0, 1.0)], 2.0) == [(-2.0, -2.0, -2.0, 3.0, 3.0, 3.0)],
          "grown_zones grows a zone on every side")
    glass_far = box((50, 7, 5), (4, 4, 4), owner="Towers", tag=tr.PEER_TOWER)
    check(passes(rc.clearance_lines([loose], [glass_far], V), tr.LBL_TOWER)[0], "3 studs off the glass passes")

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


FORK_PREFIX = "WallFork"   # a test family's model-name prefix
C_BRANCH, C_SHOE, C_PLATE = "branch", "shoe", "packed_plate"   # test Meta components
FAMILY = fr.Family((FORK_PREFIX,), C_SHOE, 8.0, 4.0)
VF = V._replace(rib=FAMILY.rib, tower_edge=FAMILY.tower_edge, reveal=edges.LINE_REVEAL)


def test_bearer():
    """SKY GATE's tip beam: the return may bear on it, the light line keeps the reveal, its plates keep the slot."""
    vb = V._replace(reveal=edges.LINE_REVEAL)
    beam = box((50, 0, 5), (4, 4, 4), owner="Towers", tag=tr.PEER_BEARER)
    on = box((50, 0, 9), (4, 4, 4))
    check(passes(rc.clearance_lines([on], [beam], vb), tr.LBL_TOWER_SEAT)[0],
          "the return bearing on the tip beam passes")
    into = box((50, 0, 8.5), (4, 4, 4))
    check(not passes(rc.clearance_lines([into], [beam], vb), tr.LBL_TOWER_SEAT)[0], "a row 0.5 into the tip beam fails")
    for tag in tr.LINE_TAGS:
        line = box((50, 0, 7.1), (4, 4, 0.2), tag=tag)
        check(not passes(rc.clearance_lines([line], [beam], vb), tr.LBL_BEARER_LINE)[0],
              "a %s row on the tip beam fails the line's reveal" % tag)
        clear = box((50, 0, 7.1 + edges.LINE_REVEAL), (4, 4, 0.2), tag=tag)
        check(passes(rc.clearance_lines([clear], [beam], vb), tr.LBL_BEARER_LINE)[0],
              "a %s row LINE_REVEAL over the tip beam passes" % tag)
    plate = box((50, 0, 8), (4, 4, 4), owner="Towers", tag=tr.PEER_TOWER)
    check(not passes(rc.clearance_lines([on], [plate], vb), tr.LBL_TOWER)[0],
          "a bearer plate (a tower row) 1 under a Roof row fails the slot")
    check(tr.roof_class(edges.H_RETURN, edges.C_LINE, edges.H_RETURN, rc.MOUTH_TRIM) == tr.ROOF_RETURN_TRIM
          and tr.roof_class(edges.H_RETURN, edges.C_BEAM, edges.H_RETURN, rc.MOUTH_TRIM) == ""
          and tr.roof_class(edges.H_MOUTH, edges.C_LINE, edges.H_RETURN, rc.MOUTH_TRIM) == "",
          "roof_class tells the return's trim from its beam and from a mouth's rows")


def test_fork_classes():
    roles = rc.ROOF_ROLES
    check(fr.roof_class(edges.H_MOUTH, edges.C_BEAM, roles) == fr.ROOF_MOUTH_BEAM
          and fr.roof_class(edges.H_MOUTH, edges.C_SPRINGER, roles) == fr.ROOF_MOUTH_BEAM
          and fr.roof_class(edges.H_MOUTH, edges.C_LINE, roles) == fr.ROOF_MOUTH_TRIM
          and fr.roof_class(edges.H_MOUTH, edges.C_UPLIGHT, roles) == fr.ROOF_MOUTH_TRIM
          and fr.roof_class(edges.H_TOWER, edges.C_TOWER_EDGE, roles) == fr.ROOF_TOWER_EDGE
          and fr.roof_class("rib", edges.C_BEAM, roles) == "",
          "a Roof row's class by its house id's role and its component (the mouth's beam and its trim)")
    check(fr.in_family(FAMILY, ["Chunk", FORK_PREFIX + "1"], C_SHOE) == fr.PEER_FORK_SHOE
          and fr.in_family(FAMILY, [FORK_PREFIX + "1"], C_PLATE) == fr.PEER_FORK
          and fr.in_family(FAMILY, [FORK_PREFIX + "1"], C_BRANCH) == fr.PEER_FORK,
          "a family row's class: a shoe, or any other (a packed plate too; under a chunk model too)")
    check(fr.in_family(FAMILY, ["Drum"], C_SHOE) == "", "a row in another model is not in the family")
    w = sr.RowWriter()
    top = w.model(FORK_PREFIX + "Mouth1")
    chunk = w.model("Chunk1", parent=top)
    drum = w.model("Drum")
    for comp, model in ((C_SHOE, chunk), (C_BRANCH, top), (C_BRANCH, drum)):
        meta = w.meta("house.stadium.wall.001", "stadium", comp, "Stadium")
        w.box(0, 0, 0, 1, 1, 1, finish=OAK, meta=meta, model=model)
    region = (-10.0, -10.0, -10.0, 10.0, 10.0, 10.0)
    got = rc.peer_solids(w.tables(), rc.STADIUM, lambda *_: rc.PEER_DRUM, region, 1.0, (), FAMILY)
    check([x.tag for x in got] == [fr.PEER_FORK_SHOE, fr.PEER_FORK, rc.PEER_DRUM], "peer_solids classes the family's "
          "rows and leaves the others to tag_of: %s" % [x.tag for x in got])
    got = rc.peer_solids(w.tables(), rc.STADIUM, lambda *_: rc.PEER_DRUM, region, 1.0, ())
    check(all(x.tag == rc.PEER_DRUM for x in got), "without the family every row is the drum's")
    w = sr.RowWriter()
    for role, comp in ((edges.H_MOUTH, edges.C_BEAM), (edges.H_MOUTH, edges.C_LINE_FILL),
                       (edges.H_TOWER, edges.C_TOWER_EDGE), ("rib", edges.C_BEAM), (edges.H_RETURN, edges.C_LINE)):
        w.box(0, 0, 0, 1, 1, 1, finish=OAK, meta=w.meta(edges.HOUSE_ID % (role, 1), "roof", comp, "Roof"), model=0)
    check(rc.roof_tags(w.tables()) == {1: fr.ROOF_MOUTH_BEAM, 2: fr.ROOF_MOUTH_TRIM, 3: fr.ROOF_TOWER_EDGE,
                                       5: tr.ROOF_RETURN_TRIM},
          "roof_tags reads the edges' roles and components")
    forks = type("Forks", (), {"FAMILY": type("F", (), {"MODEL_PREFIX": FORK_PREFIX, "TOP_SHOE": C_SHOE}),
                               "RIB_CLEAR": "rib", "TOWER_EDGE_CLEAR": "edge",
                               "fork_clearances": staticmethod(lambda ctx: {"rib": 7.5, "edge": 4.25})})
    got = fr.family(forks, None)
    check(got.models == (FORK_PREFIX,) and got.shoe == C_SHOE and got.rib == 7.5 and got.tower_edge == 4.25,
          "family reads the forks module's FAMILY and fork_clearances: %s" % (got,))


def test_housed():
    """A housed column's rows are left out of the rig's clearance over its housed range only; an exposed one is
    caught."""
    housed_id, exposed_id = "rig.column.001", "rig.column.002"
    w = sr.RowWriter()
    for source in (housed_id, exposed_id):
        meta = w.meta(source, "rig", "portal_column", "Production")
        w.box(0, 0, 88, 1, 1, 16, finish=OAK, meta=meta, model=0)    # a shaft z 80 to 96, 2 under the roof
        w.box(0, 0, 96.5, 1, 1, 1, finish=OAK, meta=meta, model=0)   # its cap z 96 to 97, 1 under it
    ranges = {housed_id: ((0.0, 97.0),)}
    roof_row = box((0, 0, 100), (4, 4, 4))
    region, pad = roof_row.box, 20.0
    tag_of = lambda *_: rc.PEER_RIG   # noqa: E731
    got = rc.peer_solids(w.tables(), rc.PRODUCTION, tag_of, region, pad, (), housed=ranges)
    check([x.tag for x in got] == [rc.PEER_HOUSED, rc.PEER_HOUSED, rc.PEER_RIG, rc.PEER_RIG],
          "peer_solids tags the housed column's rows in its range: %s" % [x.tag for x in got])
    check(not passes(rc.clearance_lines([roof_row], got, V), rc.LBL_RIG)[0], "the exposed column 1 under fails")
    housed_only = got[:2]
    ok, msg = passes(rc.clearance_lines([roof_row], housed_only, V), rc.LBL_RIG)
    check(ok and "no pair" in msg, "the housed column in its range is left out: " + msg)
    line = rc.housed_line(ranges, got)
    check(len(line) == 1 and housed_id in line[0][1] and exposed_id not in line[0][1], "the INFO line names it")
    lower = {housed_id: ((0.0, 90.0),)}   # the range ends under the shaft's top: its top 6 studs stay checked
    got = rc.peer_solids(w.tables(), rc.PRODUCTION, tag_of, region, pad, (), housed=lower)[:3]
    check([(x.tag, x.box[2], x.box[5]) for x in got[:2]] == [(rc.PEER_HOUSED, 80.0, 90.0), (rc.PEER_RIG, 90.0, 96.0)],
          "a shaft crossing the range's end is cut there: %s" % [(x.tag, x.box[2], x.box[5]) for x in got])
    check(not passes(rc.clearance_lines([roof_row], got, V), rc.LBL_RIG)[0], "the shaft over its range is caught")
    seated = box((0, 0, 100), (4, 4, 4), zones=[(-5.0, -5.0, 90.0, 5.0, 5.0, 110.0)])
    check(not passes(rc.clearance_lines([seated], housed_only, V), rc.LBL_SEATS)[0],
          "a housed row keeps the seats' gap")


def test_fork_clearance():
    mouth = box((0, 0, 100), (4, 4, 4), tag=fr.ROOF_MOUTH_BEAM)
    trim = box((20, 0, 100), (4, 4, 4), tag=fr.ROOF_MOUTH_TRIM)
    edge = box((50, 0, 100), (4, 4, 4), tag=fr.ROOF_TOWER_EDGE)
    rib = box((-50, 0, 100), (4, 4, 4))

    def peer(c, tag):
        return box(c, (4, 4, 4), owner=rc.STADIUM, tag=tag)

    ok, msg = passes(rc.clearance_lines([mouth], [peer((0, 0, 96), fr.PEER_FORK_SHOE)], VF), fr.LBL_SHOE)
    check(ok, "a top shoe touching a mouth edge beam passes: " + msg)
    check(not passes(rc.clearance_lines([mouth], [peer((0, 0, 97), fr.PEER_FORK_SHOE)], VF), fr.LBL_SHOE)[0],
          "a top shoe 1 into the beam fails")
    ok, msg = passes(rc.clearance_lines([mouth], [peer((0, 0, 95.98), fr.PEER_FORK)], VF), fr.LBL_MOUTH)
    check(ok, "a branch 0.02 off the beam passes: " + msg)
    check(not passes(rc.clearance_lines([mouth], [peer((0, 0, 95.995), fr.PEER_FORK)], VF), fr.LBL_MOUTH)[0],
          "a branch 0.005 off the beam fails: its gap must exceed JOINT_TOL (only the shoes may touch)")
    check(not passes(rc.clearance_lines([trim], [peer((20, 0, 96), fr.PEER_FORK)], VF), fr.LBL_MOUTH)[0],
          "a branch touching a mouth's housing fails")
    ok, msg = passes(rc.clearance_lines([trim], [peer((20, 0, 95.98), fr.PEER_FORK_SHOE)], VF), fr.LBL_SHOE_TRIM)
    check(ok, "a shoe the line's reveal off a mouth's light line passes: " + msg)
    check(not passes(rc.clearance_lines([trim], [peer((20, 0, 96), fr.PEER_FORK_SHOE)], VF), fr.LBL_SHOE_TRIM)[0],
          "a shoe touching a mouth's light line fails")
    short = edges.LINE_REVEAL - 2 * edges.FIT_TOL   # past the rows' rounding, still over JOINT_TOL
    check(not passes(rc.clearance_lines([trim], [peer((20, 0, 96 - short), fr.PEER_FORK_SHOE)], VF),
                     fr.LBL_SHOE_TRIM)[0], "a shoe %g off a mouth's light line fails: the reveal's only slack is the "
          "rows' rounding (FIT_TOL)" % short)
    check(passes(rc.clearance_lines([rib], [peer((-50, 0, 87), fr.PEER_FORK)], VF), fr.LBL_RIB)[0],
          "a branch 9 under a rib passes the rib clearance 8")
    check(not passes(rc.clearance_lines([rib], [peer((-50, 0, 89), fr.PEER_FORK_SHOE)], VF), fr.LBL_RIB)[0],
          "a shoe 7 under a rib fails it")
    check(passes(rc.clearance_lines([edge], [peer((50, 0, 91), fr.PEER_FORK)], VF), fr.LBL_TOWER_EDGE)[0],
          "a branch 5 under a tower edge passes the tower-edge clearance 4")
    check(not passes(rc.clearance_lines([edge], [peer((50, 0, 93), fr.PEER_FORK)], VF), fr.LBL_TOWER_EDGE)[0],
          "a branch 3 under a tower edge fails")
    ok, msg = passes(rc.clearance_lines([rib], [peer((-50, 0, 87), rc.PEER_DRUM)], VF), rc.LBL_DRUM)
    check(not ok, "a drum row 9 under the roof still keeps OPEN_BAND_MIN: " + msg)
    lines = rc.clearance_lines([rib], [peer((-50, 0, 50), rc.PEER_DRUM)], VF)
    check(not any(label in msg for _, msg in lines for label in fr.LABELS), "no fork row near: no fork lines")


def test_terraces():
    t = rc.Terrace("Needle", [(0.0, 0.0), (10.0, 0.0), (10.0, 10.0), (0.0, 10.0)], 40.0)
    low = box((5, 5, 72), (4, 4, 4))
    check(not rc.terrace_lines([low], [t], 40.0)[0][0], "a Roof row 30 over the terrace fails")
    check(rc.terrace_lines([box((5, 5, 90), (4, 4, 4))], [t], 40.0)[0][0], "a Roof row 48 over it passes")
    check(rc.terrace_lines([box((50, 5, 50), (4, 4, 4))], [t], 40.0)[0][0], "a Roof row beside it is not over it")
    ell = rc.Terrace("Needle", [(0.0, 0.0), (30.0, 0.0), (30.0, 10.0), (10.0, 10.0), (10.0, 30.0), (0.0, 30.0)], 40.0)
    check(rc.terrace_lines([box((20, 20, 50), (4, 4, 4))], [ell], 40.0)[0][0],
          "a Roof row in the notch of an L-shaped ledge (inside its hull) is not over it")
    check(not rc.terrace_lines([box((5, 20, 50), (4, 4, 4))], [ell], 40.0)[0][0], "one over the L's arm is")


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
    test_bearer()
    test_fork_classes()
    test_housed()
    test_fork_clearance()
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
