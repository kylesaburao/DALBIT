#!/usr/bin/env python3
"""Offline test of studio/context/seoul_stadium_innerwall.py's inner piers, bronze frames, fluted Charcoal base and the
piers' white show lines (brief 56 items 7, 38, 44, 47, 49, 53, 58 and 63) and of seoul_stadium_innerwall_piers.py,
on the real plan core (seoul_plan.Ctx over the archive), the rows writer and the peers' openings
(seoul_stadium.peer_openings).

It checks:
- which pier bearings stand, derived from the lane rules: those blocked by a well head's lane or a joint's lane are
  exactly the survey's 16 (docs/detail-notes/56-stadium-walls/survey/survey-report.md section 3, kept here as test
  data); a joint's clear arc and the arrival's lobby block the rest, listed here;
- the inner wall's checks (seoul_stadium_innerwall.checks): no pier part in a lane, arc, cut or the lobby; the piers
  built and their parts; every pier part outside the inner fascia's plane and under the concourse's clear height;
  each model under seoul_plan.CHUNK;
- one pier's recipe: its part count, its inner face on the fascia, its bolt caps clear of the glass's band, its
  reveals clear of the wall's transom and head rail;
- the built wall: no mullion on a standing pier's vertex, each pier meeting a bronze rail or head on both sides at the
  soffit, the frames bronze and the base Charcoal (no oak but the piers'), each base's ribs whole cells inside its bay;
- the lines: the inner wall's line checks, then seoul_stadium_wall_line_runs.publish and line_checks on the built
  rows (the six INNER_PIER runs fill and pass the naming contract's checks); one pier's strips on its lifts' crowd
  face;
- the chord rules on made-up intervals: a cut ending under MIN_PANEL short of a pier runs to it with no post, the
  kick stops on the shoe and the glass on the pier.
The entrances' own test (seoul_stadium_entrances_test.py) runs their checks (paths, wells, lanes, coplanar overlap
and interpenetration) over the same wall. Prints `ALL PASS` (exit 0), or lists each FAIL (exit 1).

Run from the repo root: python3 studio/context/tests/seoul_stadium_innerwall_test.py
"""
from __future__ import annotations

import os
import sys
from typing import Any

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
sys.path.insert(1, HERE)

import seoul_plan  # noqa: E402
import seoul_rows as rows  # noqa: E402
import seoul_stadium as facade  # noqa: E402
import seoul_stadium_dims as dims  # noqa: E402
import seoul_stadium_entrances as ent  # noqa: E402
import seoul_stadium_innerwall as iw  # noqa: E402
import seoul_stadium_innerwall_piers as ip  # noqa: E402
import seoul_show_runs as show_runs  # noqa: E402
import seoul_stadium_wall_dims as wd  # noqa: E402
import seoul_stadium_wall_line_runs as line_runs  # noqa: E402
import seoul_stadium_wall_lines as lines  # noqa: E402

# The survey's inner piers that can't stand (section 3: the well heads' 12-stud lanes and the joints' lanes).
SURVEY_BLOCKED = (48.0, 54.0, 60.0, 66.0, 90.0, 168.0, 174.0, 180.0, 186.0, 210.0, 270.0, 288.0, 294.0, 300.0,
                  306.0, 330.0)
# The rest the existing rules hold clear: each joint's clear arc (seoul_stadium_joints' check), the arrival's lobby.
ARC_BLOCKED = (78.0, 84.0, 96.0, 102.0, 198.0, 204.0, 216.0, 222.0, 318.0, 324.0, 336.0, 342.0)
LOBBY_BLOCKED = (264.0, 276.0)
FINISH = rows.FIELDS[rows.KEY_PARTS].index("finish")   # a Parts row's finish
TOUCH = 0.05              # studs: a pier "meets" a rail this close (the joint gap is far under it)

results: list[tuple[bool, str]] = []


def check(passed: bool, msg: str) -> None:
    results.append((bool(passed), msg))
    print("%s %s" % ("PASS" if passed else "FAIL", msg))


def test_bearings(plist: list[ip.Pier]) -> None:
    lanes = sorted(p.bearing for p in plist if ip.BLOCK_WELL_LANE in p.reasons or ip.BLOCK_JOINT_LANE in p.reasons)
    check(lanes == sorted(SURVEY_BLOCKED), "the lane rules block the survey's %d bearings: %s" % (
        len(SURVEY_BLOCKED), lanes))
    arc = sorted(p.bearing for p in plist if p.reasons == [ip.BLOCK_JOINT_CLEAR])
    check(arc == sorted(ARC_BLOCKED), "a joint's clear arc alone blocks %s" % arc)
    lobby = sorted(p.bearing for p in plist if p.reasons == [ip.BLOCK_LOBBY])
    check(lobby == sorted(LOBBY_BLOCKED), "the arrival's lobby alone blocks %s" % lobby)
    stand = [p for p in plist if len(p.reasons) == 0]
    want = wd.PIER_COUNT - len(SURVEY_BLOCKED) - len(ARC_BLOCKED) - len(LOBBY_BLOCKED)
    check(len(stand) == want and [p.bearing for p in plist] == list(wd.pier_bearings()),
          "%d of %d bearings stand (%d expected), one per wall_dims pier bearing" % (len(stand), len(plist), want))


def test_recipe(per_m: float) -> None:
    boxes = ip.parts(per_m)
    r0, r1 = ip.radii(per_m)
    check(len(boxes) == ip.part_count(per_m) and abs((r1 - r0) * per_m - ip.PIER_D) < 1e-9
          and abs(2 * ip.body_half(per_m) * per_m - ip.PIER_W) < 1e-9,
          "a pier: %d parts, %g by %g studs" % (len(boxes), ip.PIER_W, ip.PIER_D))
    check(min(b.r0 for b in boxes) == dims.INNER_FASCIA_R and max(b.z1 for b in boxes) == dims.CONCOURSE_CLEAR,
          "its inner face on the inner fascia's plane, its top at the concourse's clear height")
    band = iw.wall_radius() + iw.WALL_D / 2 + iw.SILL_PROUD
    caps = [b for b in boxes if b.finish == ip.BRASS]
    check(len(caps) == 2 * len(ip.CAP_DEPTHS) + 2 and all(b.r0 > band for b in caps),
          "%d brass bolt caps, all outside the glass's band (r %.3f m)" % (len(caps), band))
    reveals = [b for b in boxes if b.finish == ip.BRONZE and b.z0 > dims.SLAB_TOP and b.z1 < dims.CONCOURSE_CLEAR]
    rails = [(dims.EXIT_HEAD, dims.EXIT_HEAD + iw.RAIL_H), (dims.CONCOURSE_CLEAR - iw.RAIL_H, dims.CONCOURSE_CLEAR)]
    clash = [b for b in reveals for z0, z1 in rails if b.z0 < z1 and b.z1 > z0]
    check(len(reveals) == ip.PIER_LIFTS - 1 and len(clash) == 0,
          "%d bronze reveals, none beside the wall's transom or head rail (%d)" % (len(reveals), len(clash)))


def test_wall(ctx: Any, o: ent.Out, plist: list[ip.Pier]) -> None:
    import seoul_stadium_checks as sc

    stand = [p for p in plist if len(p.reasons) == 0]
    prefix = ip.INNER_PIER_ID.split("%")[0]
    wall = [n for n in o.notes if n.model.startswith(iw.MODEL_INNER_WALL.split("%")[0])
            and not n.source.startswith(prefix)]
    top = ctx.z(dims.CONCOURSE_CLEAR - iw.RAIL_H)
    on_vertex, lonely = [], []
    for p in stand:
        r0, r1 = ip.radii(ctx.studs(1.0))
        body = ent._frame_poly(ctx, p.bearing, -ip.body_half(ctx.studs(1.0)), ip.body_half(ctx.studs(1.0)), r0, r1)
        near = [n for n in wall if sc.polygon_distance(n.foot, body) < TOUCH]
        on_vertex += [n.index for n in near if n.z0 < top]
        rails = [n for n in near if n.z0 >= top - TOUCH]
        sides = {ent.local(ctx, p.bearing, n.foot[0])[0] > 0 for n in rails}
        if len(sides) < 2:
            lonely.append(p.bearing)
    check(len(lonely) == 0, "each standing pier meets a bronze head rail or opening head on both sides (alone: %s)" %
          lonely)
    low = [i for i in on_vertex
           if o.w.part(i)[FINISH] not in (iw.BRONZE, ent.DARK_STONE, iw.CHARCOAL, ent.BRASS, ent.GLASS)]
    check(len(low) == 0, "nothing but the bays' kick, base, sill, glass and bronze rails meets a pier below the head "
          "(%d)" % len(low))
    finishes = {o.w.part(n.index)[FINISH] for n in wall}
    check(iw.BRONZE in finishes and iw.CHARCOAL in finishes and ip.OAK not in finishes,
          "the frames are bronze and the base Charcoal, no oak in the wall but the piers' (%s)" % sorted(finishes))
    base = [n for n in wall if o.w.part(n.index)[FINISH] == iw.CHARCOAL]
    tops = {round(n.z1, 6) for n in base}
    check(tops == {round(ctx.z(iw.base_top() - iw.SILL_H), 6)},
          "%d base parts, all topped by the brass sill at the base's top (%s)" % (len(base), sorted(tops)))
    ribs = iw.flutes(-1.0, 1.0)
    cell = 2.0 / len(ribs)
    check(ribs[0][0] > -1.0 and ribs[-1][1] < 1.0 and all(abs((b - a) - cell * iw.FLUTE_RIB) < 1e-9 for a, b in ribs),
          "the ribs: %d whole cells in a 2 m bay, each %g of its cell, a half flute at each end" % (
              len(ribs), iw.FLUTE_RIB))


def test_lines(ctx: Any, o: ent.Out, plist: list[ip.Pier]) -> None:
    per_m = ctx.studs(1.0)
    strips = ip.line_parts(per_m)
    check(len(strips) == len(ip.lifts(per_m)) and all(b.r1 == ip.radii(per_m)[0] for b in strips)
          and all(abs((b.t1 - b.t0) * per_m - lines.breadth(lines.INNER_PIER)) < 1e-9 for b in strips)
          and all(b.finish == lines.WHITE and b.flags == lines.LIT for b in strips),
          "a pier's line: %d white strips, one on each lift's crowd face, %g studs across" % (
              len(strips), lines.breadth(lines.INNER_PIER)))
    stand = [p for p in plist if len(p.reasons) == 0]
    runs = iw.line_runs(stand)
    check(sorted(runs) == list(range(1, lines.count(lines.INNER_PIER) + 1)),
          "every drum sector holds a standing pier: %s" % {n: [p.bearing for p in ps] for n, ps in runs.items()})
    domains, show = line_runs.publish(o.w, (lines.INNER_PIER,))
    tables = o.w.tables()
    tables[show_runs.DOMAINS_KEY] = domains
    tables[show_runs.SHOW_KEY] = {show_runs.SHOW_VENUE: rows.VENUE_ID, show_runs.SHOW_RUNS_KEY: show}
    for ok, msg in line_runs.line_checks(tables, (lines.INNER_PIER,), show_runs.DOMAINS_KEY):
        check(ok, "published: " + msg)


def test_chords() -> None:
    half, per_m = 2.0, 10.0 / 3.0
    pier = iw.Vertex(iw.V_PIER, iw._stop(ip.body_half(per_m)), iw._stop(ip.shoe_half(per_m)),
                     iw._stop(ip.body_half(per_m)))
    mullion = iw.Vertex(iw.V_MULLION, iw._zone(), iw._zone(), iw._zone())
    lo = -half + pier.glass
    near = iw._chord(half, [(lo + iw.MIN_PANEL / 2, 0.5)], pier, mullion)
    check(near.posts == [(0.5, 0.5 + iw.END_POST_W)] and near.heads[0][0] == lo and near.infill[0][0] > 0.5,
          "a cut ending under MIN_PANEL short of a pier runs to the pier's face: no post there, its head to the face")
    far = iw._chord(half, [(lo + iw.MIN_PANEL + iw.END_POST_W + 0.1, half)], pier, iw.Vertex(iw.V_OPEN, 0.0, 0.0,
                                                                                             iw._zone()))
    check(len(far.posts) == 1 and far.infill[0][0] == lo and far.kick[0][0] == -half + pier.kick
          and far.heads[0][1] == half - iw._zone(),
          "a wider bay keeps its post; its glass stops on the pier, its kick on the shoe, a head short of an open "
          "vertex")
    check(pier.kick > pier.glass > iw._zone(), "the shoe's stop past the pier's, the pier's past a mullion's")


def main() -> int:
    objects, constants, _ = seoul_plan.load_archive()
    ctx = seoul_plan.Ctx(objects, constants)
    openings = facade.peer_openings(ctx, log=lambda _line: None)
    o, _, spec_list = ent._build(ctx, ctx.rows(), openings)
    plist, _ = iw.piers(ctx, spec_list, openings)
    test_bearings(plist)
    for ok, msg in iw.checks(ctx, o, spec_list, openings):
        check(ok, msg)
    test_recipe(ctx.studs(1.0))
    test_wall(ctx, o, plist)
    test_lines(ctx, o, plist)
    test_chords()
    failed = [m for ok, m in results if not ok]
    if len(failed) > 0:
        print("%d FAILED" % len(failed))
        return 1
    print("ALL PASS")
    return 0


if __name__ == "__main__":
    sys.exit(main())
