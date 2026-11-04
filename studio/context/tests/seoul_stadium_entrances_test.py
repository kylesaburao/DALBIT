#!/usr/bin/env python3
"""Offline test of studio/context/seoul_stadium_entrances.py and its checks (seoul_stadium_entrances_checks.py) on the
real plan core (seoul_plan.Ctx over the archive) and rows writer, with the brief's fake stair wells: three tangential
rects at archive 60, 180 and 300 degrees (r 64.7 to 69.0 m, 19.8 m long) and the arrival well on 270 degrees (r 56.0
to 74.0 m, 4.3 m wide).

It builds the entrances, runs the module's checks, then checks what those can't see from inside: the archive jambs
stand on their archive boxes, the signs face the way they read (by seoul_rows.corners), each record's yaw and inward
vector agree and point at the stadium's centre from the glazing line, the inner wall opens round each concourse well's
head with a ROUTE_MIN_STUDS lane each end (and no wider), and a part dropped into an exit's path or a missing records
table fails. It then builds again on s5's stadium_heads (seoul_stadium_test.fake_heads) and checks the inner wall
there: clear of the well heads, opened round the concourse wells with their lanes, no coplanar overlap or
interpenetration. Prints the parts per model and ends `ALL PASS`
(exit 0), or lists each FAIL (exit 1).

Run from the repo root: python3 studio/context/tests/seoul_stadium_entrances_test.py
"""
from __future__ import annotations

import math
import os
import sys
from typing import Any

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
sys.path.insert(1, HERE)

import seoul_plan  # noqa: E402
import seoul_stadium as facade  # noqa: E402
import seoul_stadium_checks as sc  # noqa: E402
import seoul_stadium_dims as dims  # noqa: E402
import seoul_stadium_entrances as ent  # noqa: E402
import seoul_stadium_entrances_checks as entc  # noqa: E402
import seoul_stadium_floor as fl  # noqa: E402
import seoul_stadium_geom as geom  # noqa: E402
import seoul_stadium_innerwall as iw  # noqa: E402
import seoul_stadium_test as facade_test  # noqa: E402  (fake_heads)

# The brief's fake wells (archive metres and degrees).
WELL_DEGS = (60.0, 180.0, 300.0)
WELL_R0, WELL_R1, WELL_LEN = 64.7, 69.0, 19.8
ARRIVAL_R0, ARRIVAL_R1, ARRIVAL_W = 74.0, 56.0, 4.3

EPS = 1e-6
# seoul_rows.corners lists a box's corners for local signs (x, y, z) in (-1, 1) nested in that order, so corner k has
# local x sign bit 4, y bit 2, z bit 1. A face's corners are those with its axis' bit set (or clear).
FACE_CORNERS = {ent.FACE_RIGHT: (4, 5, 6, 7), ent.FACE_LEFT: (0, 1, 2, 3), ent.FACE_BACK: (1, 3, 5, 7),
                ent.FACE_FRONT: (0, 2, 4, 6)}

results: list[tuple[bool, str]] = []


def check(passed: bool, msg: str) -> None:
    results.append((bool(passed), msg))
    print("%s %s" % ("PASS" if passed else "FAIL", msg))


def _rect(ctx: Any, deg: float, r0: float, r1: float, across: float) -> list[geom.Point]:
    """A rectangle r0..r1 out along archive angle deg, `across` wide, in plan studs."""
    r, a = (r0 + r1) / 2, math.radians(deg)
    cx, cy = ctx.xy(r * math.cos(a), r * math.sin(a))
    return geom.rect(cx, cy, ctx.studs(abs(r1 - r0)), ctx.studs(across), ctx.yaw(deg))


def fake_openings(ctx: Any) -> dict[str, list[list[geom.Point]]]:
    wells = []
    for deg in WELL_DEGS:   # tangential: long across the radius
        r, a = (WELL_R0 + WELL_R1) / 2, math.radians(deg)
        cx, cy = ctx.xy(r * math.cos(a), r * math.sin(a))
        wells.append(geom.rect(cx, cy, ctx.studs(WELL_LEN), ctx.studs(WELL_R1 - WELL_R0), ctx.yaw(deg + 90.0)))
    return {ent.OPEN_WELLS: wells,
            ent.OPEN_ARRIVAL: [_rect(ctx, dims.ARRIVAL[1], ARRIVAL_R1, ARRIVAL_R0, ARRIVAL_W)]}


def test_jambs(ctx: Any, o: ent.Out) -> None:
    for obj in ctx.role(ent.JAMB_ROLE):
        (cx, cy, _), (sx, sy, sz), _ = ctx.box(obj)
        found = [n for n in o.notes if n.source == obj[ent.A_ID] and abs(n.z1 - n.z0 - sz) < EPS
                 and math.dist(_centre(n.foot), (cx, cy)) < EPS
                 and abs(geom.polygon_area(n.foot) - sx * sy) < EPS]
        check(len(found) == 1, "%s stands on its archive box" % obj[ent.A_ID])


def _centre(poly: list[geom.Point]) -> geom.Point:
    return (sum(p[0] for p in poly) / len(poly), sum(p[1] for p in poly) / len(poly))


def test_signs(ctx: Any, o: ent.Out) -> None:
    """Each sign's face points the way it reads: an exit's panel carries its sign out and in, every other sign out."""
    centre = ctx.xy(0.0, 0.0)
    exit_texts = {ent.EXIT_SIGN % n for n in range(1, len(dims.EXITS) + 1)}
    ways: dict[int, list[bool]] = {}
    for part, face, _ in o.signs:
        pts = o.w.corners(part)
        mid = [sum(p[i] for p in pts) / len(pts) for i in range(2)]
        f = [sum(pts[k][i] for k in FACE_CORNERS[face]) / len(FACE_CORNERS[face]) for i in range(2)]
        radial = (mid[0] - centre[0], mid[1] - centre[1])
        ways.setdefault(part, []).append((f[0] - mid[0]) * radial[0] + (f[1] - mid[1]) * radial[1] > 0)
    texts = {part: text for part, _, text in o.signs}
    bad = [part for part, w in ways.items()
           if sorted(w) != ([False, True] if texts[part] in exit_texts else [True])]
    check(len(bad) == 0 and len(ways) > 0, "%d signs on %d parts face the way they read (%d wrong: %s)" % (
        len(o.signs), len(ways), len(bad), bad[:5]))


def test_records(ctx: Any, records: list[dict[str, Any]]) -> None:
    centre = ctx.xy(0.0, 0.0)
    for r in records:
        to_centre = (centre[0] - r[ent.R_X], centre[1] - r[ent.R_Y])
        d = math.hypot(*to_centre)
        yaw = math.radians(r[ent.R_YAW])
        ok = (abs(d - ctx.studs(dims.GLAZING_R)) < EPS and abs(r[ent.R_IN_X] - to_centre[0] / d) < EPS
              and abs(r[ent.R_IN_Y] - to_centre[1] / d) < EPS and abs(math.cos(yaw) - r[ent.R_IN_X]) < EPS
              and abs(math.sin(yaw) - r[ent.R_IN_Y]) < EPS)
        check(ok, "%s record on the glazing line at (%.2f, %.2f), facing in at yaw %.1f, %.2f studs wide" % (
            r[ent.R_KEY], r[ent.R_X], r[ent.R_Y], r[ent.R_YAW], r[ent.R_WIDTH]))
    arrival = [r for r in records if r[ent.R_KEY] == dims.ARRIVAL[0]][0]
    check(abs(arrival[ent.R_Y] - centre[1]) < EPS and arrival[ent.R_X] < centre[0] and abs(arrival[ent.R_YAW]) < EPS,
          "the arrival faces the boulevard (west of the centre, facing plan east into the stadium)")


def _archive_deg(ctx: Any, p: geom.Point) -> float:
    return math.degrees(math.atan2(*ent.local(ctx, 0.0, p)))


def test_well_cuts(ctx: Any, o: ent.Out, openings: dict[str, Any], label: str) -> None:
    """The inner wall opens round each concourse well's head (the well grown by the floor's head reach, its guard
    outline) with a lane each end: on each side the nearest wall part below the door head stands at least
    ROUTE_MIN_STUDS off the head, and not over-wide: at most the cut's WELL_HEAD_GAP, a post and its joint (an end moved
    off a bay vertex) and a member's depth past that."""
    wall = [n for n in o.notes if n.model.startswith(iw.MODEL_INNER_WALL[:-4]) and n.z0 < ctx.z(ent.DOOR_HEAD_HOUSE)]
    slack = ctx.studs(ent.WELL_HEAD_GAP + iw.END_POST_W + ent.MULLION_W / 2 + iw.JOINT_GAP + iw.WALL_D)
    for poly in openings[ent.OPEN_WELLS]:
        head = ent.grow(poly, fl.head_reach(ctx))
        centre = _archive_deg(ctx, (sum(p[0] for p in poly) / len(poly), sum(p[1] for p in poly) / len(poly)))
        sides: dict[float, float] = {-1.0: math.inf, 1.0: math.inf}
        for n in wall:
            rel = (_archive_deg(ctx, n.foot[0]) - centre + ent.HALF_TURN) % ent.FULL_TURN - ent.HALF_TURN
            side = math.copysign(1.0, rel)
            sides[side] = min(sides[side], sc.polygon_distance(n.foot, head))
        ok = all(ent.ROUTE_MIN_STUDS - EPS <= d <= ent.ROUTE_MIN_STUDS + slack for d in sides.values())
        check(ok, "%s: the inner wall opened round the %.0f-degree well's head, its nearest part %.2f studs off "
              "clockwise and %.2f counter-clockwise (%g to %.2f)" % (label, centre % ent.FULL_TURN, sides[-1.0],
                                                                    sides[1.0], ent.ROUTE_MIN_STUDS,
                                                                    ent.ROUTE_MIN_STUDS + slack))


def test_heads(ctx: Any) -> None:
    """The inner wall on s5's stadium_heads (seoul_stadium_test.fake_heads): the concourse wells' openings, their
    lanes, and no coplanar overlap or interpenetration among the entrances' parts."""
    openings = dict(facade.heads_openings(facade_test.fake_heads(ctx)))
    o, _, _ = ent._build(ctx, ctx.rows(), openings)
    found = (entc._check_wells(ctx, o, openings) + entc._check_well_lanes(ctx, o, openings)
             + entc._check_counts(ctx, o))
    for ok, msg in found:
        check(ok, "fake_heads: " + msg)
    test_well_cuts(ctx, o, openings, "fake_heads")


def test_negatives(ctx: Any, openings: dict[str, Any], tables: dict[str, Any]) -> None:
    o, _, spec_list = ent._build(ctx, ctx.rows(), openings)
    s = [x for x in spec_list if x.key == dims.EXITS[0][0]][0]
    o.use(s.key, s.source_id)
    mid = (dims.INNER_FASCIA_R + dims.GLAZING_R) / 2
    o.box(s.theta, -ent.TOTEM_W / 2, ent.TOTEM_W / 2, mid, mid + ent.TOTEM_D, dims.SLAB_TOP, ent.TOTEM_H,
          ent.DARK_STONE, ent.SOLID)
    failed = [m for ok, m in entc._check_paths(ctx, o, spec_list) if not ok]
    check(len(failed) == 1 and failed[0].startswith(s.key), "a part dropped in %s's path fails its walk check" % s.key)
    no_records = {k: v for k, v in tables.items() if k != ent.ENTRANCES_KEY}
    check(not all(ok for ok, _ in ent.checks(ctx, no_records, openings)), "a section without the records fails")


def main() -> int:
    objects, constants, _ = seoul_plan.load_archive()
    ctx = seoul_plan.Ctx(objects, constants)
    openings = fake_openings(ctx)
    w = ctx.rows()
    out = ent.build(ctx, w, openings)
    tables = w.tables()
    tables.update(out)
    for ok, msg in ent.checks(ctx, tables, openings):
        check(ok, msg)
    o, records, _ = ent._build(ctx, ctx.rows(), openings)
    test_jambs(ctx, o)
    test_signs(ctx, o)
    test_records(ctx, records)
    test_well_cuts(ctx, o, openings, "the brief's wells")
    test_negatives(ctx, openings, tables)
    test_heads(ctx)
    for key, n in sorted(ent.part_counts(o).items()):
        print("  %-12s %4d parts" % (key, n))
    print("  total        %4d parts, %d signs" % (len(o.notes), len(o.signs)))
    failed = [m for ok, m in results if not ok]
    if len(failed) > 0:
        print("%d FAILED" % len(failed))
        return 1
    print("ALL PASS")
    return 0


if __name__ == "__main__":
    sys.exit(main())
