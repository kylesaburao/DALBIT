"""The Seoul 2100 stadium section's walkability round every stair and lift head (brief 42, s2): one of the facade's
section checks (seoul_stadium). The facade loads this module where its checks run, as this module imports it.

The walkability (seoul_stadium_checks.walk_round), a PASS or FAIL line per head with its least clearance in studs:
the concourse wells and the arrival well (each grown by the floor's head_reach; walkway the floor's LANE_W; the
step-off lane LANE_W deep off the floor's step-off side; the floor's top to Plan.luau's DOOR_H), and the deck's lift
and spiral stair (grown by the stage's trim, and trim and shoe; walkway Plan.luau's CLEAR_AISLE; the spiral's lane
off the edge the stage's step-off stands on; one head when the two touch, as s5's spiral wraps the lift). Every
other opening on the same floor blocks walking, and so does every part row standing at walking height: the
section's own, and each other section's in seoul_plan.SECTIONS whose table ctx.tables holds when these checks run
(Production's compound fences, say), decoded through seoul_rows.reader. Another section's part is never a floor
head's own; on the deck, one inside the head's outline is (peer_inside: s5's lift head stands on the lift's
footprint, by the stage contract). Each step-off lane is clipped to outside its head's outline
(seoul_stadium_checks.lane_pieces). Each line names the other sections counted and those not (not run before these
checks, not yet written, or without part rows). The joints' seams are not walk heads: each joint checks its own arc
and lanes (seoul_stadium_joints).

API
- checks(ctx, tables, read, decoded) -> list[(bool, str)]: a line per head (a PENDING line for the deck while the
  stage's record is not in the section), on the section's rows through `read` (seoul_rows.reader) and its decoded rows.
- For the facade's test: _peer_blockers(ctx), _floor_heads(ctx, openings), _archive_deg(ctx, poly), and PLAN_DOOR_H
  and PLAN_CLEAR_AISLE, Plan.luau's keys.

Units: archive metres and degrees in the constants (seoul_stadium_dims for shared ones); plan studs only through
ctx.xy, ctx.z, ctx.studs and ctx.yaw.
"""
from __future__ import annotations

import math
import os
import sys
from typing import Any, Optional

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)

import seoul_rows as rows  # noqa: E402
import seoul_stadium as facade  # noqa: E402
import seoul_stadium_checks as sc  # noqa: E402
import seoul_stadium_dims as dims  # noqa: E402

Polygon = facade.Polygon
Check = facade.Check
WalkSpec = tuple[sc.WalkHead, list[Polygon]]   # a head and the openings round it that block walking (all but its own)

PLAN_DOOR_H, PLAN_CLEAR_AISLE = "DOOR_H", "CLEAR_AISLE"   # Plan.luau's door height and aisle minimum, studs (rules.md
                                                          # "Clearance standard": aisles at least 6 studs)
STAGE_OPENINGS, STAGE_STEP_OFF = "openings", "stepOff"    # seoul_stadium_stage's record fields (its docstring)
WELL_HEAD_NAME = "concourse well at archive %03.0f deg"
ARRIVAL_HEAD_NAME = "arrival well"
DECK_LIFT_NAME, DECK_SPIRAL_NAME = "deck lift", "deck spiral stair"
DECK_JOINT_NAME = "deck lift and spiral stair (one opening)"


def _strip(poly: Polygon, k: int, depth: float) -> Polygon:
    """The strip `depth` deep off edge k of a CCW polygon, outward, CCW."""
    a, b = poly[k], poly[(k + 1) % len(poly)]
    length = math.dist(a, b)
    n = ((b[1] - a[1]) / length * depth, -(b[0] - a[0]) / length * depth)
    return [a, (a[0] + n[0], a[1] + n[1]), (b[0] + n[0], b[1] + n[1]), b]


def _archive_deg(ctx: Any, poly: Polygon) -> float:
    """The archive angle of a plan polygon's centre round the stadium's."""
    c, o = (sum(p[0] for p in poly) / len(poly), sum(p[1] for p in poly) / len(poly)), ctx.xy(0.0, 0.0)
    return (math.degrees(math.atan2(c[1] - o[1], c[0] - o[0])) - ctx.yaw(0.0)) % facade.FULL_TURN


def _floor_heads(ctx: Any, openings: facade.Openings) -> list[WalkSpec]:
    """The concourse wells' and the arrival well's heads: each well grown by the floor's head reach, the walkway
    LANE_W, the step-off lane LANE_W deep off the floor's step-off side."""
    import seoul_plan  # the house's door height (Plan.luau); loaded here so the section's import stays light
    import seoul_stadium_entrances as ent  # grow; loaded here, as the section modules import the facade
    import seoul_stadium_floor as fl

    reach, lane = fl.head_reach(ctx), ctx.studs(fl.LANE_W)
    holes = [p for key in (facade.OPEN_RISERS, facade.OPEN_WELLS, facade.OPEN_ARRIVAL) for p in openings[key]]
    out: list[WalkSpec] = []
    for n, spec in enumerate(fl.head_specs(openings)):
        grown = ent.grow(spec.poly, reach)
        well = n < len(openings[facade.OPEN_WELLS])
        name = WELL_HEAD_NAME % _archive_deg(ctx, spec.poly) if well else ARRIVAL_HEAD_NAME
        head = sc.WalkHead(name, [spec.poly], [grown], lane, _strip(grown, fl.step_side(ctx, spec), lane),
                           ctx.z(dims.SLAB_TOP), fl.INLAY_RISE, seoul_plan.CP["P"][PLAN_DOOR_H])
        out.append((head, [p for p in holes if p is not spec.poly]))
    return out


def _deck_heads(ctx: Any, openings: facade.Openings, tables: dict[str, Any]) -> list[WalkSpec]:
    """The deck's heads: the lift's footprint grown by the stage's trim, the spiral stair's pieces by its trim and
    guard shoe; one head when the two touch (one opening, one guard), else two. The walkway is the house's aisle
    minimum; the spiral's step-off lane LANE_W deep off the edge the stage's step-off stands on. Another section's
    row inside a deck head's outline is its own (peer_inside)."""
    import seoul_plan
    import seoul_stadium_entrances as ent
    import seoul_stadium_floor as fl
    import seoul_stadium_stage as stage  # its trim and shoe widths and the step-off it built with

    record = tables.get(stage.RECORD_KEY)
    if record is None:
        return []
    deck = openings[facade.OPEN_DECK]
    lift = ent.grow(deck[0], ctx.studs(stage.TRIM_W))
    stair = [ent.grow(p, ctx.studs(stage.TRIM_W + stage.SHOE_D)) for p in deck[1:]]
    step = record[STAGE_OPENINGS][STAGE_STEP_OFF]
    edges = [(i, j) for i, p in enumerate(deck[1:]) for j in range(len(p))]
    i, j = edges[facade.step_edge(ctx, [(deck[1 + i][j], deck[1 + i][(j + 1) % len(deck[1 + i])]) for i, j in edges],
                                  (step[0], step[1]))]
    lane = _strip(stair[i], j, ctx.studs(fl.LANE_W))
    kw = {"walk": seoul_plan.CP["P"][PLAN_CLEAR_AISLE], "floor": ctx.z(dims.STAGE_TOP), "flush": fl.INLAY_RISE,
          "height": seoul_plan.CP["P"][PLAN_DOOR_H], "peer_inside": True}
    if any(sc.polygon_distance(lift, p) <= sc.OWN_TOL for p in stair):
        return [(sc.WalkHead(DECK_JOINT_NAME, list(deck), [lift] + stair, lane=lane, **kw), [])]
    return [(sc.WalkHead(DECK_LIFT_NAME, [deck[0]], [lift], lane=None, **kw), list(deck[1:])),
            (sc.WalkHead(DECK_SPIRAL_NAME, list(deck[1:]), stair, lane=lane, **kw), [deck[0]])]


def _peer_blockers(ctx: Any) -> tuple[list[sc.Blocker], dict[str, Any], str]:
    """Every other section's part rows as Blockers (owner its SeoulPlan key), from the tables ctx holds when these
    checks run; a reader per section counted; and a note naming each other section, counted or not and why."""
    import seoul_plan  # the sections' keys and order; loaded here so the section's import stays light

    found: list[sc.Blocker] = []
    readers: dict[str, Any] = {}
    notes: list[str] = []
    for key, stem in seoul_plan.SECTIONS:
        if stem == facade.OWN_STEM:
            continue
        table = ctx.tables.get(key)
        if table is None:
            notes.append("%s not run before these checks, not counted" % key)
        elif rows.KEY_PARTS not in table:
            notes.append("%s %s, nothing counted" % (key, "not yet written" if len(table) == 0 else "has no part rows"))
        else:
            read = rows.reader(table)
            readers[key] = read
            found += sc.blockers(read.decoded()[rows.KEY_PARTS], rows.corners, owner=key)
            notes.append("%s's %d parts counted" % (key, read.count()))
    return found, readers, "; ".join(notes)


def _blocker_name(readers: dict[str, Any], b: Optional[sc.Blocker]) -> str:
    """A blocker for a walk line: an opening, the section's own row described, or another section's likewise."""
    if b is None or b.row == 0:
        return "an opening"
    described = facade._describe(readers[b.owner], b.row)
    return described if b.owner == sc.OWN_SECTION else "%s %s" % (b.owner, described)


def _blocker_row(b: sc.Blocker) -> str:
    return "row %d" % b.row if b.owner == sc.OWN_SECTION else "%s row %d" % (b.owner, b.row)


def checks(ctx: Any, tables: dict[str, Any], read: Any, d: facade.Decoded) -> list[Check]:
    """The walkability round every stair and lift head (seoul_stadium_checks.walk_round), a line per head."""
    openings = facade.peer_openings(ctx, log=lambda _line: None)
    peers, readers, note = _peer_blockers(ctx)
    readers[sc.OWN_SECTION] = read
    parts = sc.blockers(d[rows.KEY_PARTS], rows.corners) + peers
    out: list[Check] = []
    deck = _deck_heads(ctx, openings, tables)
    if len(deck) == 0:
        out.append((True, "%s the deck's heads: the stage's record is not in the section (its module not yet "
                    "written), skipped" % facade.PENDING))
    for head, holes in _floor_heads(ctx, openings) + deck:
        r = sc.walk_round(head, parts + [sc.opening(p) for p in holes])
        lane = ("none" if head.lane is None else "clear" if len(r.lane_hits) == 0
                else "blocked by %s" % ", ".join(_blocker_row(b) for b in r.lane_hits[:facade.MAX_LISTED]))
        out.append((r.ok, "walkable round the %s: clearance %.2f studs (at least %g; nearest %s), step-off lane %s, "
                    "ring of %d samples %s; other sections: %s" % (
                        head.name, r.clearance, head.walk, _blocker_name(readers, r.nearest), lane, r.samples,
                        "clear" if r.ring_hits == 0 else "%d on a blocker" % r.ring_hits, note)))
    return out
