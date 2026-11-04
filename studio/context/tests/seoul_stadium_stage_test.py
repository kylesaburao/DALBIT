#!/usr/bin/env python3
"""Offline test of studio/context/seoul_stadium_stage.py (the DJ platform) on the plan core's real ctx and rows
writer, with faked deck openings (the archive lift footprint, stage.access_lift.001's 2.6 x 2.7 m at (1.6, -1.0), and
a 3.6 m square stair opening at (-2.6, -1.0), its step-off the middle of its archive-west side), then again with the
deck of a fake seoul_below.stadium_heads record (seoul_stadium_test.fake_heads: s5's values today, the spiral's opening a U of six rectangles wrapped round the lift
head's footprint, its step-off on the U's edge beside the lift): each time the module's own checks all pass; the
rebuild matches; no two parts interpenetrate; the deck covers the 60-gon less the openings' trimmed union exactly and
the trims fill the band; the guard stands beside every guarded stretch of the stair opening's outline and beside none
of the step-off side or the lift's open side, and tops at the parapet's height. Every counter's task strip is named;
the checks fail on a missing record and on openings outside dims.OPENINGS_INSIDE_R; build refuses a stair opening
that is not a rectangle, and one without its step-off. Prints the parts per model.
Run from the repo root: python3 studio/context/tests/seoul_stadium_stage_test.py
Prints one FAIL line per failed check and exits 1, or prints ALL PASS last.
"""
from __future__ import annotations

import math
import os
import sys
from typing import Any

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import seoul_plan  # noqa: E402
import seoul_stadium as facade  # noqa: E402
import seoul_stadium_dims as dims  # noqa: E402
import seoul_stadium_geom as geom  # noqa: E402
import seoul_stadium_stage as stage  # noqa: E402
import seoul_stadium_test as facade_test  # noqa: E402  (fake_heads and its grid)

LIFT_ID = "stage.access_lift.001"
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
    lift = ctx.outline(ctx.objects[LIFT_ID])
    x, y = ctx.xy(STAIR_CENTRE[0] + shift, STAIR_CENTRE[1])
    side = ctx.studs(STAIR_SIDE)
    sx, sy = ctx.xy(STAIR_CENTRE[0] + shift - STAIR_SIDE / 2, STAIR_CENTRE[1])   # the west side's middle
    return {stage.OPENINGS_KEY: [lift, geom.rect(x, y, side, side, ctx.yaw(0.0))],
            facade.OPEN_DECK_STEPS: [facade.StepOff(sx, sy, ctx.yaw(0.0))]}   # stepping down eastward


def heads_openings(ctx: Any) -> dict[str, Any]:
    """The deck's openings and the spiral's step-off from the fake stadium_heads."""
    ops = facade.heads_openings(facade_test.fake_heads(ctx))
    return {stage.OPENINGS_KEY: ops[facade.OPEN_DECK], facade.OPEN_DECK_STEPS: ops[facade.OPEN_DECK_STEPS]}


def prism(p: dict[str, Any]) -> tuple[list, float, float]:
    zs = [c[2] for c in p["corners"]]
    return stage._footprint(p["corners"]), min(zs), max(zs)


def test_interpenetration(r: stage.Recorder) -> None:
    """No two parts share volume (every part is an upright prism: its footprint by its z span)."""
    solids = [prism(p) for p in r.parts]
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
                bad.append((r.parts[i]["component"], r.parts[j]["component"]))
    check(len(bad) == 0, "no two parts interpenetrate (%d pairs: %s)" % (len(bad), bad[:stage.MAX_LISTED]))


def _union_area(polys: list[list[geom.Point]]) -> float:
    """The area of a union of convex polygons: each less the ones before it."""
    return sum(geom.pieces_area([pc for t in geom.strip_fill(p, holes=polys[:k]) for pc in geom.trapezoid_pieces(t)])
               for k, p in enumerate(polys))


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
    p = record["openings"]["stair"][0]
    edges = [(p[i], p[(i + 1) % 4]) for i in range(4)]
    yaw = math.radians(record["openings"]["stepOffYaw"])

    def facing(e: tuple[geom.Point, geom.Point]) -> float:
        u = ((e[1][0] - e[0][0]) / math.dist(*e), (e[1][1] - e[0][1]) / math.dist(*e))
        return u[1] * math.cos(yaw) - u[0] * math.sin(yaw)

    open_edge = max(edges, key=facing)
    return [e for e in edges if e != open_edge], [open_edge]


def u_edges() -> tuple[list, list]:
    """The fake U's outline edges beside the deck (CCW, the opening on the left): guarded, then bare (the step-off
    side, and the lift's open side beside the U's end)."""
    xs, ys = facade_test.SPIRAL_XS, facade_test.SPIRAL_YS

    def at(i: int, j: int) -> geom.Point:
        return (xs[i], ys[j])

    guarded = [(at(1, 1), at(1, 0)), (at(1, 0), at(3, 0)), (at(3, 0), at(3, 3)), (at(3, 3), at(0, 3)),
               (at(0, 3), at(0, 2))]
    return guarded, [(at(0, 2), at(1, 2)), (at(1, 2), at(1, 1))]


def test_names(ctx: Any, r: stage.Recorder) -> None:
    for n in range(1, len(ctx.role(stage.ROLE_COUNTER)) + 1):
        named = [i for i, name in r.names.items() if name == stage.TASK_LIGHT % n]
        tasks = [p for p in r.parts if p["model"] == stage.MODEL_COUNTER % n and p["component"] == stage.C_TASK]
        check(len(named) > 0 and len(named) == len(tasks), "%s names every task strip part of station %d" % (
            stage.TASK_LIGHT % n, n))


def test_failures(ctx: Any) -> None:
    check(not all(ok for ok, _ in stage.checks(ctx, {})), "the checks fail without build's record")
    moved = openings(ctx, FAR_SHIFT)
    centre = ctx.xy(0.0, 0.0)
    reach = max(math.dist(centre, p) for p in moved[stage.OPENINGS_KEY][stage.OPENING_STAIR])
    check(reach > ctx.studs(dims.OPENINGS_INSIDE_R), "the moved stair opening reaches past r")
    far = stage.build(ctx, ctx.rows(), moved)
    results = stage.checks(ctx, far)
    check(any(not ok and "inside r" in msg for ok, msg in results), "the checks fail on an opening outside r")
    tri = openings(ctx)
    tri[stage.OPENINGS_KEY][stage.OPENING_STAIR] = tri[stage.OPENINGS_KEY][stage.OPENING_STAIR][:3]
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
    r = stage.rebuild(ctx, record)
    check(len(r.parts) == w.count(), "%s: the rebuild matches the build (%d and %d parts)" % (label, len(r.parts),
                                                                                            w.count()))
    for name, count in stage.model_counts(r).items():
        print("%s: %s %d parts" % (label, name, count))
    test_interpenetration(r)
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
    check(heads["openings"]["stepOffYaw"] == facade_test.SPIRAL_STEP[2],
          "s5's heads: the open side faces the step-off's way (%g)" % heads["openings"]["stepOffYaw"])
    test_failures(ctx)
    check(len(record["stations"]) == len(ctx.role(stage.ROLE_COUNTER)),
          "the record lists every station")
    if len(failures) > 0:
        print("%d FAILED" % len(failures))
        return 1
    print("ALL PASS")
    return 0


if __name__ == "__main__":
    sys.exit(main())
