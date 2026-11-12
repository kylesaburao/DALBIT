#!/usr/bin/env python3
"""Offline test of studio/context/seoul_stadium_stage.py (the DJ platform) on the plan core's real ctx and rows
writer, with a faked deck opening (a 3.6 m square stair opening at (-2.6, -1.0), its step-off the middle of its archive-west side), then again with the
deck of a fake seoul_below.stadium_heads record (seoul_stadium_test.fake_heads: s5's values today, the spiral's opening a U of six rectangles round the core, its
step-off on one piece's edge, the U's straight edge running on past it): each time the module's own checks all pass; the
rebuild matches; every part the writer holds (Stage, the DJ sets and their reveals) is written locked, with no
closing pass; no two parts interpenetrate; the deck covers the 60-gon less the openings' trimmed union exactly and
the trims fill the band; the guard stands beside every guarded stretch of the stair opening's outline and beside none
of the step-off side, and tops at the parapet's height. Every set's task strip is named; each set's laptop lids lean
away from the DJs with their screens toward them, the desk gear stays clear of the DJs' stand ring and of a jet on the
parapet at the set's bearing; ECLIPSE's trackpad offset (trackpad_from_dj, which sets the stand ring) is DjgLoad's
hand (studio/anim/gear_points.luau's Laptop_Pad from its Deck spot); every desk part moved past the brass edge fails
the module's check;
the checks fail on a missing record and on openings outside dims.OPENINGS_INSIDE_R; build refuses a stair opening
that is not a rectangle, and one without its step-off. Prints the parts per model.
Run from the repo root: python3 studio/context/tests/seoul_stadium_stage_test.py
Prints one FAIL line per failed check and exits 1, or prints ALL PASS last.
"""
from __future__ import annotations

import json
import math
import os
import subprocess
import sys
from typing import Any

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))
sys.path.insert(0, os.path.dirname(HERE))
import seoul_plan  # noqa: E402
import seoul_rows as rows  # noqa: E402
import seoul_stadium as facade  # noqa: E402
import seoul_stadium_checks as sc  # noqa: E402
import seoul_stadium_dims as dims  # noqa: E402
import seoul_stadium_djgear as gear  # noqa: E402
import seoul_stadium_djsets as djsets  # noqa: E402
import seoul_stadium_geom as geom  # noqa: E402
import seoul_stadium_stage as stage  # noqa: E402
import seoul_stadium_test as facade_test  # noqa: E402  (fake_heads and its grid)

PAST_EDGE = 0.1           # studs: how far past the brass edge the negative test moves a part
STAIR_CENTRE = (-2.6, -1.0)  # the brief's fake spiral opening (archive metres)
STAIR_SIDE = 3.6
FAR_SHIFT = -3.0  # metres: moves the stair opening west until its far corners pass OPENINGS_INSIDE_R
REL_AREA_TOL = 1e-6
VOLUME_EPS = 1e-6  # studs: z spans and areas this small are contact, not interpenetration
PROBE_LEN = 0.5    # of an edge's length: the probe beside its middle where the guard is looked for

failures: list[str] = []


def check(ok: bool, what: str) -> None:
    if not ok:
        failures.append(what)
        print("FAIL " + what)


def openings(ctx: Any, shift: float = 0.0) -> dict[str, Any]:
    x, y = ctx.xy(STAIR_CENTRE[0] + shift, STAIR_CENTRE[1])
    side = ctx.studs(STAIR_SIDE)
    sx, sy = ctx.xy(STAIR_CENTRE[0] + shift - STAIR_SIDE / 2, STAIR_CENTRE[1])   # the west side's middle
    return {stage.OPENINGS_KEY: [geom.rect(x, y, side, side, ctx.yaw(0.0))],
            facade.OPEN_DECK_STEPS: [facade.StepOff(sx, sy, ctx.yaw(0.0))]}   # stepping down eastward


def heads_openings(ctx: Any) -> dict[str, Any]:
    """The deck's openings and the spiral's step-off from the fake stadium_heads."""
    ops = facade.heads_openings(facade_test.fake_heads(ctx))
    return {stage.OPENINGS_KEY: ops[facade.OPEN_DECK], facade.OPEN_DECK_STEPS: ops[facade.OPEN_DECK_STEPS]}


def prism(p: dict[str, Any]) -> tuple[list, float, float]:
    zs = [c[2] for c in p["corners"]]
    return stage._footprint(p["corners"]), min(zs), max(zs)


def test_interpenetration(r: stage.Recorder) -> None:
    """No two upright parts share volume (each a prism: its footprint by its z span). The module's own check takes the
    rolled laptop lids and screens, which have no flat foot, through seoul_stadium_checks.solids."""
    uprights = [p for p in r.parts if p["component"] not in (gear.C_LAPTOP_LID, gear.C_LAPTOP_SCREEN)]
    solids = [prism(p) for p in uprights]
    boxes = [(min(q[0] for q in f), min(q[1] for q in f), max(q[0] for q in f), max(q[1] for q in f)) for f, _, _ in
             solids]
    order = sorted(range(len(solids)), key=lambda i: boxes[i][0])
    bad = []
    for k, i in enumerate(order):
        for j in order[k + 1:]:
            if boxes[j][0] >= boxes[i][2]:
                break
            if boxes[j][1] >= boxes[i][3] or boxes[i][1] >= boxes[j][3]:
                continue
            fi, z0i, z1i = solids[i]
            fj, z0j, z1j = solids[j]
            if min(z1i, z1j) - max(z0i, z0j) <= VOLUME_EPS:
                continue
            if geom.polygon_area(geom.clip_convex(fi, fj)) > VOLUME_EPS:
                bad.append((uprights[i]["component"], uprights[j]["component"]))
    check(len(bad) == 0, "no two parts interpenetrate (%d pairs: %s)" % (len(bad), bad[:stage.MAX_LISTED]))


def _union_area(polys: list[list[geom.Point]]) -> float:
    """The area of a union of convex polygons: each less the ones before it."""
    return sum(geom.pieces_area([pc for t in geom.strip_fill(p, holes=polys[:k]) for pc in geom.trapezoid_pieces(t)])
               for k, p in enumerate(polys))


def eclipse_hand() -> tuple[tuple[float, float, float], float]:
    """DjgLoad's hand at contact from gear_points.luau, the animations' own source: Laptop_Pad from the Deck spot (to the
    DJ's right, ahead, over its floor), and its touch tolerance."""
    run = subprocess.run([sys.executable, os.path.join(REPO, "studio", "gates", "luau_bundle.py"),
                          os.path.join(REPO, "studio", "anim", "gear_points.luau"), "studio/build/Plan.luau", "kit",
                          "studio/build/Build/Props.luau", "studio/build/Build/Club.luau"], check=True,
                         capture_output=True, text=True, cwd=REPO)
    gear = json.loads(run.stdout)
    p, spot, facing = gear["points"]["Laptop_Pad"], gear["spots"]["Deck"], gear["facing"]
    px, py, pz = p["plan"]
    dx, dy = px - spot[0], py - spot[1]
    return (dx * facing[1] - dy * facing[0], dx * facing[0] + dy * facing[1], pz - gear["floor"]), gear["gear"]["TouchTol"]


def test_desk(ctx: Any, r: stage.Recorder) -> None:
    """The laptops' lids and screens, and the desk gear's clearances from the DJs' stand ring and a jet on the parapet
    (its centreline and top) at the set's bearing."""
    centre = ctx.xy(0.0, 0.0)
    jet_r, jet_top = ctx.studs(dims.PARAPET_CENTRE_R), ctx.z(stage.parapet_top(ctx))
    near, jet = math.inf, math.inf
    ring = djsets.dj_walk_r(ctx)
    hand, _ = eclipse_hand()
    check(max(abs(a - b) for a, b in zip(gear.trackpad_from_dj(), hand)) < stage.LENGTH_TOL,
          "trackpad_from_dj %s is gear_points' %s" % (gear.trackpad_from_dj(), hand))
    mid = lambda p: [sum(c[k] for c in p["corners"]) / len(p["corners"]) for k in (0, 1)]  # noqa: E731
    for s in gear.set_geoms(ctx):
        mine = [p for p in r.parts if p["source"] == s.set_id]
        lids = [p for p in mine if p["component"] == gear.C_LAPTOP_LID]
        screens = [p for p in mine if p["component"] == gear.C_LAPTOP_SCREEN]
        check(len(lids) == len(gear.SIDES) and len(screens) == len(gear.SIDES), "set %d: a laptop at each end" % s.n)
        for lid, screen in zip(lids, screens):
            low = min(lid["corners"], key=lambda c: c[2])
            high = max(lid["corners"], key=lambda c: c[2])
            check(math.dist(high[:2], centre) > math.dist(low[:2], centre), "set %d: the lid leans away from the DJ"
                  % s.n)
            check(math.dist(mid(screen), centre) < math.dist(mid(lid), centre), "set %d: the screen faces the DJ" % s.n)
        az = math.radians(ctx.yaw(s.deg))
        nozzle = (centre[0] + jet_r * math.cos(az), centre[1] + jet_r * math.sin(az), jet_top)
        for p in mine:
            if p["component"] in gear.C_LAPTOP_PARTS + gear.C_PHONES_PARTS:
                near = min(near, min(math.dist(c[:2], centre) for c in p["corners"]))
                jet = min(jet, min(math.dist(c, nozzle) for c in p["corners"]))
    check(near - ring > 0, "the desk gear %.2f studs clear of the DJs' stand ring" % (near - ring))
    check(jet > 0, "the desk gear %.2f studs clear of the jet" % jet)
    print("desk gear: %.2f studs from the DJs' stand ring, %.2f from a jet" % (near - ring, jet))


def test_desk_on_counter(ctx: Any, r: stage.Recorder) -> None:
    """Every desk part must be over the counter: each moved just past the brass edge fails the module's check."""
    s = gear.set_geoms(ctx)[0]
    edge = ctx.studs(s.r0 + gear.EDGE_W)
    centre = ctx.xy(0.0, 0.0)
    check(gear.desk_ok(ctx, r, s), "set %d's desk gear as built is on the counter" % s.n)
    for comp in gear.C_LAPTOP_PARTS + gear.C_PHONES_PARTS:
        part = [p for p in r.parts if p["source"] == s.set_id and p["component"] == comp][0]
        kept = part["corners"]
        px, py = sum(c[0] for c in kept) / len(kept), sum(c[1] for c in kept) / len(kept)
        length = math.dist((px, py), centre)
        inward = ((centre[0] - px) / length, (centre[1] - py) / length)
        shift = min(math.dist(c[:2], centre) for c in kept) - edge + PAST_EDGE
        part["corners"] = [(c[0] + shift * inward[0], c[1] + shift * inward[1], c[2]) for c in kept]
        check(not gear.desk_ok(ctx, r, s), "a %s past the brass edge fails the check" % comp)
        part["corners"] = kept


def test_deck_area(ctx: Any, r: stage.Recorder, ops: dict[str, Any], label: str) -> None:
    cx, cy = ctx.xy(0.0, 0.0)
    outer = geom.regular_polygon(cx, cy, ctx.studs(dims.PARAPET_INNER_R), dims.STAGE_FACETS, ctx.yaw(0.0))
    openings = ops[stage.OPENINGS_KEY]
    band = _union_area([stage._offset(p, ctx.studs(stage.TRIM_W)) for p in openings])
    want = geom.polygon_area(outer) - band
    got = sum(geom.polygon_area(prism(p)[0]) for p in r.parts if p["component"] == stage.C_DECK)
    check(abs(got - want) <= REL_AREA_TOL * want, "%s: the deck covers the 60-gon less the trimmed openings (%.4f of "
          "%.4f sq studs)" % (label, got, want))
    trims = sum(geom.polygon_area(prism(p)[0]) for p in r.parts if p["component"] == stage.C_TRIM)
    want_trim = band - sum(geom.polygon_area(o) for o in openings)
    check(abs(trims - want_trim) <= REL_AREA_TOL * want_trim, "%s: the trims fill the band round the openings (%.4f "
          "of %.4f sq studs)" % (label, trims, want_trim))


def _probe(ctx: Any, a: geom.Point, b: geom.Point) -> list[geom.Point]:
    """A probe on the guard's line beside the middle of the edge a to b (the opening on its left)."""
    u = ((b[0] - a[0]) / math.dist(a, b), (b[1] - a[1]) / math.dist(a, b))
    c = ctx.studs(stage.TRIM_W + stage.SHOE_D / 2)
    mid = ((a[0] + b[0]) / 2 + u[1] * c, (a[1] + b[1]) / 2 - u[0] * c)
    return geom.rect(mid[0], mid[1], PROBE_LEN * math.dist(a, b), ctx.studs(stage.SHOE_D) / 2,
                     math.degrees(math.atan2(u[1], u[0])))


def test_guard(ctx: Any, r: stage.Recorder, guarded: list[tuple[geom.Point, geom.Point]],
               bare: list[tuple[geom.Point, geom.Point]], label: str) -> None:
    """The guard stands beside the middle of every guarded edge and of no bare one; its rail tops at the parapet's
    height."""
    guard = [stage._footprint(p["corners"]) for p in r.parts if p["source"] == stage.GUARD_ID]
    for kind, edges, want in (("guarded", guarded, True), ("bare", bare, False)):
        for a, b in edges:
            hit = any(geom.polygon_area(geom.clip_convex(f, _probe(ctx, a, b))) > geom.AREA_EPS for f in guard)
            check(hit == want, "%s: the %s edge %s to %s has %s guard" % (label, kind, a, b, "a" if want else "no"))
    par = ctx.objects[stage.PARAPET_ID]["geometry"]
    top = max(c[2] for p in r.parts if p["source"] == stage.GUARD_ID for c in p["corners"])
    check(abs(top - ctx.z(dims.STAGE_TOP + par["z_max"] - par["z_min"])) <= stage.LENGTH_TOL,
          "%s: the guard tops at the parapet's height over the deck" % label)


def square_edges(record: dict[str, Any]) -> tuple[list, list]:
    """The square opening's edges: guarded, then the step-off side (its outward normal at stepOffYaw)."""
    p = record[stage.REC_OPENINGS][stage.REC_STAIR][0]
    edges = [(p[i], p[(i + 1) % 4]) for i in range(4)]
    yaw = math.radians(record[stage.REC_OPENINGS][stage.REC_STEP_OFF_YAW])

    def facing(e: tuple[geom.Point, geom.Point]) -> float:
        u = ((e[1][0] - e[0][0]) / math.dist(*e), (e[1][1] - e[0][1]) / math.dist(*e))
        return u[1] * math.cos(yaw) - u[0] * math.sin(yaw)

    open_edge = max(edges, key=facing)
    return [e for e in edges if e != open_edge], [open_edge]


def u_edges() -> tuple[list, list]:
    """The fake U's outline edges beside the deck (CCW, the opening on the left): guarded, then bare (the step-off
    side, one piece's edge; the straight edge running on past it is guarded)."""
    xs, ys = facade_test.SPIRAL_XS, facade_test.SPIRAL_YS

    def at(i: int, j: int) -> geom.Point:
        return (xs[i], ys[j])

    guarded = [(at(1, 2), at(2, 2)), (at(2, 2), at(2, 1)), (at(2, 1), at(1, 1)), (at(1, 1), at(1, 0)),
               (at(1, 0), at(3, 0)), (at(3, 0), at(3, 3)), (at(3, 3), at(0, 3)), (at(0, 3), at(0, 2))]
    return guarded, [(at(0, 2), at(1, 2))]


def test_names(ctx: Any, r: stage.Recorder) -> None:
    for s in gear.set_geoms(ctx):
        named = [i for i, name in r.names.items() if name == stage.TASK_LIGHT % s.n]
        tasks = [p for p in r.parts if p["model"] == stage.MODEL_SET % s.n and p["component"] == gear.C_TASK]
        check(len(named) > 0 and len(named) == len(tasks), "%s names every task strip part of set %d" % (
            stage.TASK_LIGHT % s.n, s.n))


def test_failures(ctx: Any) -> None:
    check(not all(ok for ok, _ in stage.checks(ctx, {})), "the checks fail without build's record")
    moved = openings(ctx, FAR_SHIFT)
    centre = ctx.xy(0.0, 0.0)
    reach = max(math.dist(centre, p) for p in moved[stage.OPENINGS_KEY][0])
    check(reach > ctx.studs(dims.OPENINGS_INSIDE_R), "the moved stair opening reaches past r")
    far = stage.build(ctx, ctx.rows(), moved)
    results = stage.checks(ctx, far)
    check(any(not ok and "inside r" in msg for ok, msg in results), "the checks fail on an opening outside r")
    tri = openings(ctx)
    tri[stage.OPENINGS_KEY][0] = tri[stage.OPENINGS_KEY][0][:3]
    try:
        stage.build(ctx, ctx.rows(), tri)
        check(False, "build refuses a stair opening that is not a rectangle")
    except ValueError:
        pass
    unstepped = heads_openings(ctx)
    del unstepped[facade.OPEN_DECK_STEPS]
    try:
        stage.build(ctx, ctx.rows(), unstepped)
        check(False, "build refuses a stair opening without its step-off")
    except ValueError:
        pass


def run(ctx: Any, ops: dict[str, Any], label: str) -> dict[str, Any]:
    """Builds the stage on `ops` and checks it; returns build's record."""
    w = ctx.rows()
    tables = stage.build(ctx, w, ops)
    record = tables[stage.RECORD_KEY]
    for ok, msg in stage.checks(ctx, tables):
        print(("PASS " if ok else "FAIL ") + label + ": " + msg)
        if not ok:
            failures.append(msg)
    d = w.decoded()
    unlocked = rows.unlocked_rows(d[rows.KEY_MODELS], d[rows.KEY_PARTS])
    check(len(unlocked) == 0, "%s: every Stage, Set and Reveal part is written locked (%d of %d rows without the flag: "
          "%s)" % (label, len(unlocked), w.count(), unlocked[:stage.MAX_LISTED]))
    r = stage.rebuild(ctx, record)
    check(len(r.parts) == w.count(), "%s: the rebuild matches the build (%d and %d parts)" % (label, len(r.parts),
                                                                                            w.count()))
    for name, count in stage.model_counts(r).items():
        print("%s: %s %d parts" % (label, name, count))
    test_interpenetration(r)
    test_desk(ctx, r)
    test_desk_on_counter(ctx, r)
    test_deck_area(ctx, r, ops, label)
    return record


def main() -> int:
    objects, constants, _ = seoul_plan.load_archive()
    ctx = seoul_plan.Ctx(objects, constants)
    record = run(ctx, openings(ctx), "square opening")
    test_guard(ctx, stage.rebuild(ctx, record), *square_edges(record), "square opening")
    test_names(ctx, stage.rebuild(ctx, record))
    heads = run(ctx, heads_openings(ctx), "s5's heads")
    test_guard(ctx, stage.rebuild(ctx, heads), *u_edges(), "s5's heads")
    check(heads[stage.REC_OPENINGS][stage.REC_STEP_OFF_YAW] == facade_test.SPIRAL_STEP[2],
          "s5's heads: the open side faces the step-off's way (%g)" % heads[stage.REC_OPENINGS][stage.REC_STEP_OFF_YAW])
    test_failures(ctx)
    check(len(record[stage.REC_SETS]) == len(dims.DJ_SETS), "the record lists every DJ set")
    if len(failures) > 0:
        print("%d FAILED" % len(failures))
        return 1
    print("ALL PASS")
    return 0


if __name__ == "__main__":
    sys.exit(main())
