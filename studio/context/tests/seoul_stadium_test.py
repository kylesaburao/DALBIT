"""Offline test of the Seoul 2100 stadium's section facade (seoul_stadium.py) and its cross-module checks
(seoul_stadium_checks.py), on the real plan core's ctx (seoul_plan.Ctx over the archive) and rows writer.

Run from the repo root: python3 studio/context/tests/seoul_stadium_test.py

It unit-tests seoul_stadium_checks.coplanar() on hand-made rows (an overlapping shared top plane is an offender; faces
touching but facing opposite ways, and a Kit.Detail.COPLANAR_SET stand-off, are fine) and solids() (boxes overlapping
by a quarter of their side, or one turned 30 degrees across another, are offenders; boxes touching face to face or
overlapping by half the tolerance, and a box above a wedge's slope inside its bounding box, are fine; a cylinder is
left out and counted), the section's structural lock check (_check_locked: a hand-made unlocked Seoul row fails it,
with no model excepted, and the same row locked passes), PairSweep (a row edited in place is tested again), a negative sliver raising, then checks peer_openings() (the risers one
per seoul_production.riser_boxes record, and an
ImportError without riser_boxes; every key present from s5's stadium_heads, and without it HeadsMissing, a section of
no module and exactly one FAIL from checks naming seoul_below.stadium_heads), heads_openings() on a fake
seoul_below.stadium_heads record (fake_heads: s5's values today, plan studs, the arrival read from s5's own
stadium_heads; the floor's and the stage's tests build on it too) and step_edge(), builds section(ctx) with
whichever section modules exist (the others print PENDING), runs checks(ctx, tables), prints
the parts per model and the totals, and ends `ALL PASS` (exit 0) or lists each FAIL (exit 1). The walkability round
the stair heads (seoul_stadium_checks.walk_round) is tested on hand-made rows (a box inside the walkway, in
the step-off lane or another opening fails; flush, overhead and the head's own parts don't count; another
section's part on the guard band is not the head's own unless the head has peer_inside, when every other section's
row inside its outline is; a lane reaching into the outline is clipped to outside it), on other sections' tables
in ctx.tables (a section's part rows counted, each other section named in the note whether counted or not) and on
the section's parts with the inner wall's glass laid back across a concourse well's head, the layout before answer
80, which fails. Brief 53's podium in interfaces(): stageR and parapetR derived from dims.PODIUM_R by the archive
parapet's depth, the walk band dj_walk_r +/- CLEAR_AISLE / 2 with dj_walk_r the archive counters' stand ring moved by
the podium's shift, and the two DJ sets 180 degrees apart, the main one on the arrival portal's bearing (the
boulevard's axis), each with its stands on the ring left to right as its DJs face; with the stage's record, djApproach
holds one walk per stand, from the step-off to its stand, and neither an approach nor the walk between the sets
crosses the bearing opposite dims.DJ_WALK_VIA_DEG.
"""
from __future__ import annotations

import copy
import importlib
import math
import os
import sys
import types
from typing import Any

HERE = os.path.dirname(os.path.abspath(__file__))
CONTEXT = os.path.dirname(HERE)
sys.path.insert(0, CONTEXT)

import seoul_plan  # noqa: E402
import seoul_production  # noqa: E402
import seoul_rows as rows  # noqa: E402
import seoul_stadium  # noqa: E402
import seoul_stadium_checks as sc  # noqa: E402
import seoul_stadium_dims as dims  # noqa: E402
import seoul_stadium_entrances as ent  # noqa: E402
import seoul_stadium_geom as geom  # noqa: E402
import seoul_stadium_innerwall as iw  # noqa: E402
import seoul_stadium_walk as walk  # noqa: E402

FINISH = rows.FINISH_PALETTE + "Concrete"  # any finish key; the check reads geometry only
UNIT = 4.0                                 # the hand-made boxes' size, studs
STAND_OFF = sc.kit_detail("COPLANAR_SET")  # the house's one offset that keeps two faces out of one plane
MIN_DECK = 1                               # at least one piece of the spiral's opening
DEEP = UNIT / 4                            # the offending boxes' overlap, studs: far past the tolerance
TURN = 30.0                                # the crossing box's yaw, degrees: off every axis of the other
P = seoul_plan.CP["P"]
WALK = P[walk.PLAN_CLEAR_AISLE]   # the hand-made head's walkway: the house's aisle minimum, studs
WALK_H = P[walk.PLAN_DOOR_H]      # its walking height
FLUSH = sc.kit_detail("INLAY_STEP")        # its flush height: an inlay's step
NEAR = WALK / 3                            # a box this far off the head stands inside the walkway
GUARD = UNIT / 4                           # the hand-made head's guard band: outline to opening

# s5's stadium_heads today (plan studs and plan degrees), for fake_heads: the deck's spiral U round its core, on
# the grid SPIRAL_XS by SPIRAL_YS; the 180-degree concourse well (the other two are it turned about
# the stadium's centre). The arrival well is s5's own record, read from seoul_below.stadium_heads.
SPIRAL_XS = (1683.2, 1690.2, 1703.2, 1710.2)
SPIRAL_YS = (-218.8, -211.7, -199.0, -191.8)
SPIRAL_PIECES = ((1, 0, 2, 1), (2, 0, 3, 1), (2, 1, 3, 2), (2, 2, 3, 3), (1, 2, 2, 3), (0, 2, 1, 3))  # grid x0 y0 x1 y1
SPIRAL_OUTLINE = ((0, 3), (0, 2), (2, 2), (2, 1), (1, 1), (1, 0), (3, 0), (3, 3))                   # the U, CCW
SPIRAL_STEP = (1686.7, -199.0, -90.0)
CONCOURSE_BOX, CONCOURSE_STEP = (1690.5, 13.6, 1733.0, 25.6), (1733.0, 19.6, 180.0)
CONCOURSE_TURNS = (("Concourse180", 0.0), ("Concourse060", -120.0), ("Concourse300", 120.0))  # plan degrees, unsorted
SECTION_MODEL = 0                          # a Parts row's model index for the section's own model (seoul_rows)
FIXTURE_MODEL = "Fixture"                  # the hand-made row's model: any name, as the lock check excepts none
FAR = 10.0                                 # studs: a step-off this far from every edge stands on none

results: list[tuple[bool, str]] = []


def check(passed: bool, msg: str) -> None:
    results.append((bool(passed), msg))
    print("%s %s" % ("PASS" if passed else "FAIL", msg))


def _box(cx: float, cy: float, cz: float, sx: float, sy: float, sz: float, yaw: float = 0.0) -> list[Any]:
    return [rows.SHAPE_BOX, cx, cy, cz, sx, sy, sz, yaw, 0.0, 0.0, FINISH, 1, "", 0]


def _offenders(parts: list[list[Any]]) -> list[tuple[int, int, float]]:
    return sc.coplanar(parts, rows.corners)["offenders"]


def test_coplanar() -> None:
    # two boxes whose tops share one plane and overlap by half
    shared = [_box(0, 0, 0, UNIT, UNIT, UNIT), _box(UNIT / 2, 0, 0, UNIT, UNIT, UNIT, yaw=90.0)]
    found = _offenders(shared)
    check(len(found) == 1 and found[0][:2] == (1, 2), "coplanar: two boxes sharing a top plane are an offender %s"
          % found)
    # one box on another: the lower's top and the upper's bottom touch, facing opposite ways
    stacked = [_box(0, 0, 0, UNIT, UNIT, UNIT), _box(0, 0, UNIT, UNIT, UNIT, UNIT)]
    check(len(_offenders(stacked)) == 0, "coplanar: faces touching back to back are fine")
    # a thin plate standing COPLANAR_SET proud of a slab's top
    plate = [_box(0, 0, 0, UNIT, UNIT, UNIT), _box(0, 0, UNIT / 2 + STAND_OFF - UNIT / 8, UNIT / 2, UNIT / 2,
                                                    UNIT / 4)]
    check(len(_offenders(plate)) == 0, "coplanar: a %.2f stand-off is fine" % STAND_OFF)
    flush = [_box(0, 0, 0, UNIT, UNIT, UNIT), _box(0, 0, UNIT / 2 - UNIT / 8, UNIT / 2, UNIT / 2, UNIT / 4)]
    check(len(_offenders(flush)) == 1, "coplanar: the same plate flush with the top is an offender")
    wedge = [rows.SHAPE_WEDGE, 0, 0, 0, UNIT, UNIT, UNIT, 0.0, 0.0, 0.0, FINISH, 1, "", 0]
    check(len(sc.faces(rows.corners(wedge))) == 5, "coplanar: a wedge has five faces")


def test_locked() -> None:
    """The lock check catches an unlocked Seoul row, whatever model holds it; locked, the same rows pass."""
    def section(flags: str) -> dict[str, list[Any]]:
        w = rows.RowWriter()
        fixture = w.model(FIXTURE_MODEL)
        w.box(0, 0, 0, UNIT, UNIT, UNIT, finish=FINISH, flags=rows.FLAG_STRUCTURAL, model=SECTION_MODEL)
        w.box(UNIT, 0, 0, UNIT, UNIT, UNIT, finish=FINISH, flags=flags, model=fixture)
        return w.decoded()

    found = seoul_stadium._check_locked(section(rows.FLAG_DECOR))
    check(len(found) == 1 and not found[0][0], "lock: an unlocked row in a fixture model fails (%s)" % found[0][1])
    found = seoul_stadium._check_locked(section(rows.FLAG_DECOR + rows.FLAG_STRUCTURAL))
    check(len(found) == 1 and found[0][0], "lock: the same row locked passes (%s)" % found[0][1])


def _solid_offenders(parts: list[list[Any]]) -> list[tuple[int, int, float]]:
    return sc.solids(parts, rows.corners)["offenders"]


def test_solids() -> None:
    tol = sc.PENETRATION_TOL
    deep = [_box(0, 0, 0, UNIT, UNIT, UNIT), _box(UNIT - DEEP, 0, 0, UNIT, UNIT, UNIT)]
    found = _solid_offenders(deep)
    check(len(found) == 1 and found[0][:2] == (1, 2) and abs(found[0][2] - DEEP) <= tol,
          "solids: two boxes overlapping by %g studs are an offender %s" % (DEEP, found))
    touching = [_box(0, 0, 0, UNIT, UNIT, UNIT), _box(UNIT, 0, 0, UNIT, UNIT, UNIT)]
    check(len(_solid_offenders(touching)) == 0, "solids: boxes touching face to face are fine")
    shallow = [_box(0, 0, 0, UNIT, UNIT, UNIT), _box(UNIT - tol / 2, 0, 0, UNIT, UNIT, UNIT)]
    check(len(_solid_offenders(shallow)) == 0, "solids: boxes overlapping by %g (under the tolerance) are fine"
          % (tol / 2))
    # the wedge's full-height face is at plan -y, its slope falling toward +y: a box high on the +y side sits inside
    # the wedge's bounding box and clear of its slope
    wedge = [rows.SHAPE_WEDGE, 0, 0, 0, UNIT, UNIT, UNIT, 0.0, 0.0, 0.0, FINISH, 1, "", 0]
    above = _box(0, UNIT / 4, UNIT / 4, UNIT / 4, UNIT / 4, UNIT / 4)
    check(len(_solid_offenders([wedge, above])) == 0, "solids: a box above a wedge's slope, inside its bounds, is fine")
    turned = [_box(0, 0, 0, UNIT, UNIT, UNIT), _box(UNIT / 2, 0, 0, UNIT, UNIT, UNIT, yaw=TURN)]
    check(len(_solid_offenders(turned)) == 1, "solids: a box turned %g degrees crossing another is an offender"
          % TURN)
    rod = [rows.SHAPE_CYL, 0, 0, 0, UNIT, UNIT, UNIT, 0.0, 0.0, 0.0, FINISH, 1, "", 0]
    counted = sc.solids(deep + [rod], rows.corners)
    check(counted["skipped"] == 1 and counted["checked"] == len(deep) and len(counted["offenders"]) == 1,
          "solids: a cylinder through two boxes is left out and counted")


def _raises_on_negative_sliver(call: Any) -> bool:
    try:
        call()
    except ValueError:
        return True
    return False


def test_negative_sliver() -> None:
    """The failure this catches: faces _pair_overlap skips have area 0, which a negative sliver would report as a hit."""
    parts = [_box(0, 0, 0, UNIT, UNIT, UNIT), _box(0, 0, UNIT, UNIT, UNIT, UNIT)]
    check(_raises_on_negative_sliver(lambda: sc.coplanar(parts, rows.corners, sliver=-UNIT)),
          "coplanar: a negative sliver raises")
    check(_raises_on_negative_sliver(lambda: sc.PairSweep(rows.corners, sliver=-UNIT)),
          "PairSweep: a negative sliver raises")


def test_pair_sweep() -> None:
    """The failure this catches: a sweep that keys on row identity would keep a pair's old result after an in-place
    edit, and a check would pass on a stale answer."""
    far = UNIT * 3
    parts = {1: _box(0, 0, 0, UNIT, UNIT, UNIT), 2: _box(UNIT - DEEP, 0, 0, UNIT, UNIT, UNIT),
             3: _box(far, far, far, UNIT, UNIT, UNIT)}

    def agrees(label: str) -> None:
        listed = [parts[k] for k in sorted(parts)]
        deep, flat = sweep.offenders(parts)
        keys = sorted(parts)
        want_deep = [(keys[i - 1], keys[j - 1], v) for i, j, v in sc.solids(listed, rows.corners)["offenders"]]
        want_flat = [(keys[i - 1], keys[j - 1], v) for i, j, v in sc.coplanar(listed, rows.corners)["offenders"]]
        check(deep == want_deep and flat == want_flat, "PairSweep: %s, as solids and coplanar say %s" % (label, deep))

    sweep = sc.PairSweep(rows.corners)
    agrees("the first call")
    check(sweep.offenders(parts)[0][0][:2] == (1, 2), "PairSweep: an unchanged pair's offence stands")
    parts[2][1] = far      # the same list object, moved clear
    check(len(sweep.offenders(parts)[0]) == 0, "PairSweep: a row moved clear in place is tested again")
    agrees("after the in-place move")
    parts[3][1], parts[3][2], parts[3][3] = far + DEEP, 0, 0   # moved onto row 2 in place
    check(sweep.offenders(parts)[0][0][:2] == (2, 3), "PairSweep: a row moved onto another in place is tested again")
    agrees("after the second in-place move")
    del parts[3]
    agrees("after a row leaves")


def _corners(x0: float, y0: float, x1: float, y1: float) -> list[list[float]]:
    return [[x0, y0], [x1, y0], [x1, y1], [x0, y1]]


def _cell(c: tuple[int, int, int, int]) -> list[list[float]]:
    return _corners(SPIRAL_XS[c[0]], SPIRAL_YS[c[1]], SPIRAL_XS[c[2]], SPIRAL_YS[c[3]])


def _turned(ctx: Any, p: tuple[float, ...], deg: float) -> list[float]:
    cx, cy = ctx.xy(0.0, 0.0)
    a = math.radians(deg)
    x, y = p[0] - cx, p[1] - cy
    return [cx + x * math.cos(a) - y * math.sin(a), cy + x * math.sin(a) + y * math.cos(a)]


def _step(x: float, y: float, yaw: float) -> dict[str, float]:
    return {seoul_stadium.STEP_X: x, seoul_stadium.STEP_Y: y, seoul_stadium.STEP_YAW: yaw}


def _s5_heads(ctx: Any) -> dict[str, Any]:
    """s5's real stadium_heads record (its module imported where the facade finds it)."""
    return getattr(importlib.import_module(seoul_stadium.BELOW), seoul_stadium.STADIUM_HEADS)(ctx)


def fake_heads(ctx: Any) -> dict[str, Any]:
    """A seoul_below.stadium_heads(ctx) record as s5's contract has it, with today's values."""
    h = seoul_stadium
    concourse = []
    for name, deg in CONCOURSE_TURNS:
        step = _turned(ctx, CONCOURSE_STEP, deg)
        poly = [_turned(ctx, tuple(p), deg) for p in _corners(*CONCOURSE_BOX)]
        concourse.append({h.HEAD_NAME: name, h.HEAD_POLY: poly,
                          h.HEAD_STEP_OFF: _step(step[0], step[1], CONCOURSE_STEP[2] + deg)})
    return {
        h.HEADS_CONCOURSE: concourse,
        h.HEADS_ARRIVAL: copy.deepcopy(_s5_heads(ctx)[h.HEADS_ARRIVAL]),
        h.HEADS_DECK_SPIRAL: {h.HEAD_NAME: "DeckSpiral", h.HEAD_POLY: [[SPIRAL_XS[i], SPIRAL_YS[j]] for i, j in
                                                                        SPIRAL_OUTLINE],
                              h.HEAD_STEP_OFF: _step(*SPIRAL_STEP), h.HEAD_PIECES: [_cell(c) for c in SPIRAL_PIECES]},
    }


def test_openings(ctx: Any) -> None:
    openings = seoul_stadium.peer_openings(ctx)
    for key in seoul_stadium.POLYGON_KEYS:
        polys = openings[key]
        ccw = all(geom._signed_area(p) > 0 for p in polys)
        check(len(polys) > 0 and ccw, "openings: %s has %d CCW polygons" % (key, len(polys)))
    boxes = seoul_production.riser_boxes(ctx)
    check(len(openings[seoul_stadium.OPEN_RISERS]) == len(boxes) > 0,
          "openings: one riser per seoul_production.riser_boxes record (%d)" % len(boxes))
    heads = _s5_heads(ctx)
    check(len(openings[seoul_stadium.OPEN_WELLS]) == len(heads[seoul_stadium.HEADS_CONCOURSE]),
          "openings: a stair well per s5 concourse head (%d)" % len(openings[seoul_stadium.OPEN_WELLS]))
    check(len(openings[seoul_stadium.OPEN_DECK]) >= MIN_DECK, "openings: the deck's stair opening")
    steps = [(seoul_stadium.OPEN_WELL_STEPS, seoul_stadium.OPEN_WELLS),
             (seoul_stadium.OPEN_ARRIVAL_STEPS, seoul_stadium.OPEN_ARRIVAL)]
    present = [key in openings for key, _ in steps] + [seoul_stadium.OPEN_DECK_STEPS in openings]
    check(all(present), "openings: the step-offs all present (%s)" % present)
    for key, polys in steps:
        check(len(openings.get(key, [])) == len(openings[polys]), "openings: a step-off per polygon of %s" % polys)
    check(len(openings.get(seoul_stadium.OPEN_DECK_STEPS, [])) == 1, "openings: the spiral's one step-off")


def test_risers_required(ctx: Any) -> None:
    """Without seoul_production.riser_boxes the openings raise: the slab is never cut at a stand-in."""
    real = sys.modules[seoul_stadium.PRODUCTION]
    bare = types.ModuleType(seoul_stadium.PRODUCTION)
    bare.__spec__ = real.__spec__   # found where the real one is, but without riser_boxes
    sys.modules[seoul_stadium.PRODUCTION] = bare
    try:
        seoul_stadium.peer_openings(ctx, log=lambda _line: None)
        check(False, "openings: a seoul_production without riser_boxes is refused")
    except ImportError:
        check(True, "openings: a seoul_production without riser_boxes is refused")
    finally:
        sys.modules[seoul_stadium.PRODUCTION] = real


def test_heads_required(ctx: Any) -> None:
    """Without seoul_below.stadium_heads the openings raise HeadsMissing; the section builds no module and names the
    missing interface; checks gives exactly one FAIL naming it."""
    real = importlib.import_module(seoul_stadium.BELOW)
    bare = types.ModuleType(seoul_stadium.BELOW)
    bare.__spec__ = real.__spec__   # found where the real one is, but without stadium_heads
    sys.modules[seoul_stadium.BELOW] = bare
    try:
        try:
            seoul_stadium.peer_openings(ctx, log=lambda _line: None)
            check(False, "openings: a seoul_below without stadium_heads is refused")
        except seoul_stadium.HeadsMissing:
            check(True, "openings: a seoul_below without stadium_heads is refused")
        tables = seoul_stadium.section(ctx)
        found = seoul_stadium.checks(ctx, tables)
    finally:
        sys.modules[seoul_stadium.BELOW] = real
    name = "%s.%s" % (seoul_stadium.BELOW, seoul_stadium.STADIUM_HEADS)
    check(tables[seoul_stadium.BUILT_KEY] == [] and tables.get(seoul_stadium.MISSING_KEY) == name
          and all(k in tables for k in (seoul_stadium.INTERFACES_KEY, seoul_stadium.OMITTED_KEY)),
          "section: without stadium_heads no module is built and %s is named" % name)
    seoul_plan.normalise(tables)  # raises on a value SeoulPlan.luau can't hold
    check(len(found) == 1 and not found[0][0] and name in found[0][1],
          "checks: without stadium_heads exactly one FAIL naming %s (%s)" % (name, found))


def test_heads(ctx: Any) -> None:
    ops = seoul_stadium.heads_openings(fake_heads(ctx))
    yaws = [s.yaw for s in ops[seoul_stadium.OPEN_WELL_STEPS]]
    check(yaws == sorted(yaws) and len(ops[seoul_stadium.OPEN_WELLS]) == len(CONCOURSE_TURNS),
          "heads: the concourse wells in their names' order (step-off yaws %s)" % yaws)
    deck = ops[seoul_stadium.OPEN_DECK]
    check(len(deck) == len(SPIRAL_PIECES), "heads: the deck's openings are the spiral's %d pieces" % len(SPIRAL_PIECES))
    arrival = _s5_heads(ctx)[seoul_stadium.HEADS_ARRIVAL][seoul_stadium.HEAD_STEP_OFF]
    arrival_step = seoul_stadium.StepOff(*(float(arrival[k]) for k in (seoul_stadium.STEP_X, seoul_stadium.STEP_Y,
                                                                        seoul_stadium.STEP_YAW)))
    check(ops[seoul_stadium.OPEN_DECK_STEPS] == [seoul_stadium.StepOff(*SPIRAL_STEP)]
          and ops[seoul_stadium.OPEN_ARRIVAL_STEPS] == [arrival_step],
          "heads: the spiral's and the arrival's step-offs carried through")
    check(all(geom._signed_area(p) > 0 for key in seoul_stadium.POLYGON_KEYS[1:] for p in ops[key]),
          "heads: every polygon CCW")
    flipped = fake_heads(ctx)
    flipped[seoul_stadium.HEADS_ARRIVAL][seoul_stadium.HEAD_POLY].reverse()
    try:
        seoul_stadium.heads_openings(flipped)
        check(False, "heads: a clockwise polygon is refused")
    except ValueError:
        check(True, "heads: a clockwise polygon is refused")


def test_step_edge(ctx: Any) -> None:
    edges = [((0.0, 0.0), (UNIT, 0.0)), ((UNIT, 0.0), (UNIT, UNIT))]
    check(seoul_stadium.step_edge(ctx, edges, (UNIT, UNIT / 2)) == 1, "step_edge: the edge the step-off stands on")
    try:
        seoul_stadium.step_edge(ctx, edges, (-FAR, -FAR))
        check(False, "step_edge: a step-off on no edge is refused")
    except ValueError:
        check(True, "step_edge: a step-off on no edge is refused")


def _square(half: float) -> list[geom.Point]:
    return [(-half, -half), (half, -half), (half, half), (-half, half)]


def _walk_head(lane: bool) -> sc.WalkHead:
    """A head at the origin: a UNIT-square guard outline round an opening GUARD in from it, the house's walkway, its
    step-off lane off its -x side when asked."""
    half = UNIT / 2
    strip = [(-half, half), (-half - WALK, half), (-half - WALK, -half), (-half, -half)]
    return sc.WalkHead("test head", [_square(half - GUARD)], [_square(half)], WALK, strip if lane else None, 0.0,
                       FLUSH, WALK_H)


def test_walk_round() -> None:
    """walk_round on hand-made rows: a box inside the walkway fails, the same box past it passes; a flush plate, a box
    above the walking height and the head's own guard don't count; a box in the step-off lane fails."""
    head, half = _walk_head(lane=False), UNIT / 2

    def run(rows_: list[list[Any]], h: sc.WalkHead = head) -> sc.WalkResult:
        return sc.walk_round(h, sc.blockers(rows_, rows.corners))

    near = run([_box(half + NEAR + WALK / 2, 0, UNIT / 2, WALK, UNIT, UNIT)])  # it reaches past the ring
    check(not near.ok and abs(near.clearance - NEAR) < 1e-9 and near.ring_hits > 0,
          "walk: a box %g studs off a head fails (clearance %.2f, %d ring samples on it)" % (NEAR, near.clearance,
                                                                                           near.ring_hits))
    far = run([_box(half + WALK + 1 + UNIT / 2, 0, UNIT / 2, UNIT, UNIT, UNIT)])
    check(far.ok and far.samples > 0, "walk: the same box past the walkway passes (clearance %.2f, %d samples)" % (
        far.clearance, far.samples))
    guard = _box(0, half - GUARD / 2, UNIT / 2, UNIT, GUARD / 2, UNIT)   # in the outline, clear of the opening
    ignored = run([_box(half + NEAR, 0, FLUSH / 2, UNIT, UNIT, FLUSH),
                   _box(half + NEAR, 0, WALK_H + UNIT, UNIT, UNIT, UNIT), guard])
    check(ignored.ok, "walk: a flush plate, a box over the walking height and the head's own guard don't block")
    over = run([_box(0, 0, UNIT / 2, GUARD, GUARD, UNIT)])
    check(not over.ok, "walk: a part standing over the head's opening is not its own and fails")
    in_lane = run([_box(-half - WALK + UNIT / 2, 0, UNIT / 2, UNIT / 2, UNIT / 2, UNIT)], _walk_head(lane=True))
    check(not in_lane.ok and len(in_lane.lane_hits) == 1, "walk: a box in the step-off lane fails")
    hole = sc.walk_round(head, [sc.opening(geom.rect(half + NEAR + UNIT / 2, 0, UNIT, UNIT, 0.0))])
    check(not hole.ok, "walk: another opening inside the walkway fails")
    peer = sc.walk_round(head, sc.blockers([guard], rows.corners, owner=_peer_keys()[0]))
    check(not peer.ok and peer.nearest is not None and peer.nearest.owner == _peer_keys()[0],
          "walk: another section's part on the head's guard band is not its own by default and fails")
    test_walk_peer_inside(head, guard)
    test_walk_lane_clip(head)


def test_walk_peer_inside(head: sc.WalkHead, guard: list[Any]) -> None:
    """With peer_inside (the deck's heads), another section's rows inside the outline are the head's own, over its
    opening too; one reaching past the outline still blocks."""
    half, owner = UNIT / 2, _peer_keys()[0]
    deck = head._replace(peer_inside=True)
    over = _box(0, 0, UNIT / 2, GUARD, GUARD, UNIT)
    inside = sc.walk_round(deck, sc.blockers([guard, over], rows.corners, owner=owner))
    check(inside.ok, "walk: with peer_inside, another section's rows inside the outline are the head's own")
    past = sc.walk_round(deck, sc.blockers([_box(half, 0, UNIT / 2, GUARD, GUARD, UNIT)], rows.corners, owner=owner))
    check(not past.ok, "walk: with peer_inside, another section's row reaching past the outline still blocks")


def test_walk_lane_clip(head: sc.WalkHead) -> None:
    """A step-off lane reaching into the head's outline is clipped to outside it: a row in the clipped stretch is no
    lane hit, one in the kept stretch is."""
    half, owner = UNIT / 2, _peer_keys()[0]
    lane = [(-half + GUARD, half), (-half - WALK, half), (-half - WALK, -half), (-half + GUARD, -half)]
    reaching = head._replace(lane=lane)
    area = sum(geom.polygon_area(p) for p in sc.lane_pieces(reaching))
    check(abs(area - WALK * UNIT) < 1e-9, "walk: the lane less the outline, %.4f sq studs (%g)" % (area, WALK * UNIT))
    band = _box(-half + GUARD / 2, 0, UNIT / 2, GUARD / 2, GUARD / 2, UNIT)   # in the outline, in the lane's reach
    clipped = sc.walk_round(reaching, sc.blockers([band], rows.corners, owner=owner))
    check(len(clipped.lane_hits) == 0, "walk: a row where the lane runs over the outline is no lane hit")
    kept = sc.walk_round(reaching, sc.blockers([_box(-half - WALK + UNIT / 2, 0, UNIT / 2, UNIT / 2, UNIT / 2, UNIT)],
                                               rows.corners, owner=owner))
    check(len(kept.lane_hits) == 1, "walk: a row in the clipped lane's kept stretch is a lane hit")


def _peer_keys() -> list[str]:
    """The other sections' SeoulPlan keys, in their run order."""
    return [key for key, stem in seoul_plan.SECTIONS if stem != seoul_stadium.OWN_STEM]


def test_peer_blockers(ctx: Any) -> None:
    """Another section's part rows count once its table is in ctx.tables; a section not yet run, not yet written or
    without part rows is named in the note, never left out silently."""
    keys = _peer_keys()
    w = ctx.rows()
    w.box(0.0, 0.0, UNIT / 2, UNIT, UNIT, UNIT, finish=FINISH, model=0)
    held = ctx.tables
    ctx.tables = {keys[0]: {}, keys[1]: w.tables(), keys[2]: {rows.KEY_STRINGS: []}}   # the last key not run
    try:
        found, readers, note = walk._peer_blockers(ctx)
    finally:
        ctx.tables = held
    check(len(found) == 1 and found[0].owner == keys[1] and found[0].row == 1 and keys[1] in readers,
          "peers: %s's one part row counted as a blocker it owns" % keys[1])
    check(all(key in note for key in keys), "peers: every other section named in the note (%s)" % note)


def test_walk_wall(ctx: Any) -> None:
    """The walkability on the section's own parts, with the inner wall's glass laid back across the first concourse
    well's head on the wall's line (the layout before answer 80): that head fails, the others still pass."""
    tables = seoul_stadium.section(ctx)
    parts = rows.reader(tables).decoded()[rows.KEY_PARTS]
    ops = seoul_stadium.peer_openings(ctx, log=lambda _line: None)
    heads = walk._floor_heads(ctx, ops)
    well = ops[seoul_stadium.OPEN_WELLS][0]
    deg = walk._archive_deg(ctx, well)
    a = math.radians(deg)
    rw = iw.wall_radius()
    cx, cy = ctx.xy(rw * math.cos(a), rw * math.sin(a))
    span = max(math.dist(p, q) for p in well for q in well) + 2 * WALK   # past the head both ways, as the wall ran
    z0, z1 = ctx.z(dims.SLAB_TOP), ctx.z(dims.CONCOURSE_CLEAR)
    glass = _box(cx, cy, (z0 + z1) / 2, span, ctx.studs(ent.PANE_T), z1 - z0, yaw=ctx.yaw(deg + ent.QUARTER_TURN))
    found = sc.blockers(parts + [glass], rows.corners)
    results_ = [sc.walk_round(h, found + [sc.opening(p) for p in holes]) for h, holes in heads]
    check(not results_[0].ok and results_[0].clearance == 0.0,
          "walk: the inner wall's glass across the %s fails it (clearance %.2f studs)" % (heads[0][0].name,
                                                                                         results_[0].clearance))
    check(all(r.ok for r in results_[1:]), "walk: the other floor heads still pass (%s)" % ", ".join(
        "%.2f" % r.clearance for r in results_[1:]))


def _print_counts(tables: dict[str, Any]) -> None:
    decoded = rows.reader(tables).decoded()
    models = decoded[rows.KEY_MODELS]
    model_col = rows.FIELDS[rows.KEY_PARTS].index("model")
    name_col = rows.FIELDS[rows.KEY_MODELS].index("name")
    counts: dict[int, int] = {}
    for row in decoded[rows.KEY_PARTS]:
        counts[row[model_col]] = counts.get(row[model_col], 0) + 1
    for index, n in sorted(counts.items()):
        print("  model %s: %d parts" % ("(section)" if index == 0 else models[index - 1][name_col], n))
    for b in tables[seoul_stadium.BUILT_KEY]:
        print("  module %s: %d parts" % (b[seoul_stadium.BUILT_MODULE], b[seoul_stadium.BUILT_PARTS]))
    print("  totals: %d models, %d parts, %d metas, %d omitted, %d entrances" % (
        len(models), len(decoded[rows.KEY_PARTS]), len(decoded[rows.KEY_META]),
        len(tables[seoul_stadium.OMITTED_KEY]), len(tables[seoul_stadium.ENTRANCES_KEY])))


def test_section(ctx: Any) -> None:
    tables = seoul_stadium.section(ctx)
    check(isinstance(tables, dict), "section returns a dict")
    seoul_plan.normalise(tables)  # raises on a value SeoulPlan.luau can't hold
    check(True, "section: every value normalises for SeoulPlan.luau")
    for key in (seoul_stadium.ENTRANCES_KEY, seoul_stadium.INTERFACES_KEY, seoul_stadium.OMITTED_KEY):
        check(key in tables, "section: has %s" % key)
    _print_counts(tables)
    for passed, msg in seoul_stadium.checks(ctx, tables):
        check(passed, msg)


def _crosses_bearing(ctx: Any, points: list[Any], bearing: float) -> bool:
    """Whether the path's turn round the stage's centre passes the plan bearing (its legs each under a half turn)."""
    cx, cy = ctx.xy(0.0, 0.0)
    angles = [math.degrees(math.atan2(p[1] - cy, p[0] - cx)) for p in points]
    for a0, a1 in zip(angles, angles[1:]):
        d = (a1 - a0 + seoul_stadium.HALF_TURN) % seoul_stadium.FULL_TURN - seoul_stadium.HALF_TURN
        off = (bearing - a0) % seoul_stadium.FULL_TURN
        if (d > 0 and off < d) or (d < 0 and off - seoul_stadium.FULL_TURN > d):
            return True
    return False


def test_dj_podium(ctx: Any) -> None:
    import seoul_stadium_djgear as gear
    import seoul_stadium_djsets as djsets
    import seoul_stadium_stage as stage

    have = seoul_stadium.interfaces(ctx)
    check(have["stageR"] == ctx.studs(dims.PODIUM_R), "podium: stageR is dims.PODIUM_R")
    check(have["parapetR"] == ctx.studs(dims.PODIUM_R - dims.PARAPET_DEPTH),
          "podium: parapetR is PODIUM_R less the archive parapet's depth")
    walk_r = gear.dj_stand_r(ctx) + ctx.studs(dims.PODIUM_R - dims.ARCHIVE_STAGE_R)
    check(djsets.dj_walk_r(ctx) == walk_r, "podium: the DJs' ring is the archive's moved by the podium's shift")
    check(have["djWalkR0"] == walk_r - WALK / 2 and have["djWalkR1"] == walk_r + WALK / 2,
          "podium: the walk band is CLEAR_AISLE wide, centred on the DJs' ring")
    check(have["djWalkVia"] == ctx.yaw(dims.DJ_WALK_VIA_DEG),
          "podium: djWalkVia is dims.DJ_WALK_VIA_DEG's plan yaw (%g)" % have["djWalkVia"])
    check("djApproach" not in have, "podium: no djApproach without the stage's record")
    sets = have["djSets"]
    check(len(sets) == len(dims.DJ_SETS), "podium: %d DJ sets" % len(sets))
    main_set, second = sets[0], sets[1]
    check(main_set[djsets.DJ_SET_DEG] == dims.ARRIVAL[1],
          "podium: the main set on the arrival's bearing (%.1f)" % main_set[djsets.DJ_SET_DEG])
    apart = (second[djsets.DJ_SET_DEG] - main_set[djsets.DJ_SET_DEG]) % seoul_stadium.FULL_TURN
    check(apart == seoul_stadium.HALF_TURN, "podium: the sets %.1f degrees apart" % apart)
    centre = ctx.xy(0.0, 0.0)
    for record in sets:
        check(record[djsets.DJ_SET_YAW] == ctx.yaw(record[djsets.DJ_SET_DEG]),
              "podium: %s's yaw is its bearing's plan yaw" % record[djsets.DJ_SET_ID])
        stands = record[djsets.DJ_SET_STANDS]
        check(len(stands) == dims.DJ_SET_DJS, "podium: %s has %d stands" % (record[djsets.DJ_SET_ID], len(stands)))
        rel = [((math.degrees(math.atan2(p[1] - centre[1], p[0] - centre[0])) - record[djsets.DJ_SET_YAW]
                 + seoul_stadium.HALF_TURN) % seoul_stadium.FULL_TURN - seoul_stadium.HALF_TURN) for p in stands]
        check(rel == sorted(rel, reverse=True) and rel[0] > 0 > rel[-1],
              "podium: %s's stands left (counter-clockwise) to right as its DJs face out (%s)"
              % (record[djsets.DJ_SET_ID], ["%.1f" % a for a in rel]))
        check(all(abs(math.dist(p[:2], centre) - walk_r) < stage.LENGTH_TOL for p in stands),
              "podium: %s's stands on the DJs' ring" % record[djsets.DJ_SET_ID])
    tables = stage.build(ctx, ctx.rows(), seoul_stadium.heads_openings(fake_heads(ctx)))
    walks = seoul_stadium.interfaces(ctx, tables[stage.RECORD_KEY])["djApproach"]
    check(len(walks) == dims.DJ_SET_DJS * len(dims.DJ_SETS), "podium: one approach per stand (%d)" % len(walks))
    avoid = ctx.yaw(dims.DJ_WALK_VIA_DEG + seoul_stadium.HALF_TURN)
    for w in walks:
        pts = w[djsets.WALK_POINTS]
        stand = sets[w[djsets.WALK_SET] - 1][djsets.DJ_SET_STANDS][w[djsets.WALK_STAND] - 1]
        check(math.dist(pts[-1], stand) < stage.LENGTH_TOL, "podium: set %d stand %d's approach ends at its stand"
              % (w[djsets.WALK_SET], w[djsets.WALK_STAND]))
        check(not _crosses_bearing(ctx, pts[djsets.RING_START:], avoid), "podium: set %d stand %d's approach keeps "
              "to the %g-degree side" % (w[djsets.WALK_SET], w[djsets.WALK_STAND], dims.DJ_WALK_VIA_DEG))
    check(not _crosses_bearing(ctx, djsets.between(ctx), avoid), "podium: the walk between the sets keeps to the "
          "%g-degree side" % dims.DJ_WALK_VIA_DEG)


def main() -> int:
    test_coplanar()
    test_solids()
    test_locked()
    test_negative_sliver()
    test_pair_sweep()
    test_walk_round()
    objects, constants, _ = seoul_plan.load_archive()
    ctx = seoul_plan.Ctx(objects, constants)
    test_openings(ctx)
    test_risers_required(ctx)
    test_heads_required(ctx)
    test_heads(ctx)
    test_step_edge(ctx)
    test_peer_blockers(ctx)
    test_walk_wall(ctx)
    test_dj_podium(ctx)
    test_section(ctx)
    failed = [msg for passed, msg in results if not passed]
    if len(failed) > 0:
        print("%d FAIL" % len(failed))
        return 1
    print("ALL PASS")
    return 0


if __name__ == "__main__":
    sys.exit(main())
