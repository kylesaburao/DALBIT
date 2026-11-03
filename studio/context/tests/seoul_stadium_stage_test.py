#!/usr/bin/env python3
"""Offline test of studio/context/seoul_stadium_stage.py (the DJ platform) on the plan core's real ctx and rows
writer, with faked deck openings (the archive lift footprint, stage.access_lift.001's 2.6 x 2.7 m at (1.6, -1.0), and
a 3.6 m square stair opening at (-2.6, -1.0)): the module's own checks all pass; no two parts interpenetrate; the deck
covers the 60-gon less the trimmed openings exactly; the guard stays off the step-off side; every counter's task
strip is named; and the checks fail on a missing record and on openings outside dims.OPENINGS_INSIDE_R, and build
refuses a stair opening that is not a rectangle. Prints the parts per model.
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
import seoul_stadium_dims as dims  # noqa: E402
import seoul_stadium_geom as geom  # noqa: E402
import seoul_stadium_stage as stage  # noqa: E402

LIFT_ID = "stage.access_lift.001"
STAIR_CENTRE = (-2.6, -1.0)  # the brief's fake spiral opening (archive metres)
STAIR_SIDE = 3.6
FAR_SHIFT = -3.0  # metres: moves the stair opening west until its far corners pass OPENINGS_INSIDE_R
REL_AREA_TOL = 1e-6
VOLUME_EPS = 1e-6  # studs: z spans and areas this small are contact, not interpenetration

failures: list[str] = []


def check(ok: bool, what: str) -> None:
    if not ok:
        failures.append(what)
        print("FAIL " + what)


def openings(ctx: Any, shift: float = 0.0) -> dict[str, Any]:
    lift = ctx.outline(ctx.objects[LIFT_ID])
    x, y = ctx.xy(STAIR_CENTRE[0] + shift, STAIR_CENTRE[1])
    side = ctx.studs(STAIR_SIDE)
    return {stage.OPENINGS_KEY: [lift, geom.rect(x, y, side, side, ctx.yaw(0.0))]}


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


def test_deck_area(ctx: Any, r: stage.Recorder, ops: dict[str, Any]) -> None:
    cx, cy = ctx.xy(0.0, 0.0)
    outer = geom.regular_polygon(cx, cy, ctx.studs(dims.PARAPET_INNER_R), dims.STAGE_FACETS, ctx.yaw(0.0))
    holes = [stage._offset(p, ctx.studs(stage.TRIM_W)) for p in ops[stage.OPENINGS_KEY]]
    want = geom.polygon_area(outer) - sum(geom.polygon_area(h) for h in holes)
    got = sum(geom.polygon_area(prism(p)[0]) for p in r.parts if p["component"] == stage.C_DECK)
    check(abs(got - want) <= REL_AREA_TOL * want, "the deck covers the 60-gon less the trimmed openings (%.4f of "
          "%.4f sq studs)" % (got, want))
    trims = sum(geom.polygon_area(prism(p)[0]) for p in r.parts if p["component"] == stage.C_TRIM)
    want_trim = sum(geom.polygon_area(h) - geom.polygon_area(o) for h, o in zip(holes, ops[stage.OPENINGS_KEY]))
    check(abs(trims - want_trim) <= REL_AREA_TOL * want_trim, "the trims fill the bands round the openings")


def test_guard(ctx: Any, r: stage.Recorder, record: dict[str, Any]) -> None:
    """No guard part stands past the stair opening's step-off edge; the guard rail tops at the parapet's height."""
    stair = record["openings"]["stair"]
    yaw = math.radians(record["openings"]["stepOffYaw"])
    n = (math.cos(yaw), math.sin(yaw))
    edge = max(p[0] * n[0] + p[1] * n[1] for p in stair) + ctx.studs(stage.TRIM_W)
    guard = [p for p in r.parts if p["source"] == stage.GUARD_ID]
    past = [p for p in guard if max(c[0] * n[0] + c[1] * n[1] for c in p["corners"]) > edge + stage.LENGTH_TOL]
    check(len(guard) > 0 and len(past) == 0, "the guard stays off the step-off side (%d of %d past it)" % (
        len(past), len(guard)))
    par = ctx.objects[stage.PARAPET_ID]["geometry"]
    top = max(c[2] for p in guard for c in p["corners"])
    check(abs(top - ctx.z(dims.STAGE_TOP + par["z_max"] - par["z_min"])) <= stage.LENGTH_TOL,
          "the guard tops at the parapet's height over the deck")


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


def main() -> int:
    objects, constants, _ = seoul_plan.load_archive()
    ctx = seoul_plan.Ctx(objects, constants)
    ops = openings(ctx)
    w = ctx.rows()
    tables = stage.build(ctx, w, ops)
    record = tables[stage.RECORD_KEY]
    for ok, msg in stage.checks(ctx, tables):
        print(("PASS " if ok else "FAIL ") + msg)
        if not ok:
            failures.append(msg)
    r = stage.rebuild(ctx, record)
    check(len(r.parts) == w.count(), "the rebuild matches the build (%d and %d parts)" % (len(r.parts), w.count()))
    for name, count in stage.model_counts(r).items():
        print("%s %d parts" % (name, count))
    test_interpenetration(r)
    test_deck_area(ctx, r, ops)
    test_guard(ctx, r, record)
    test_names(ctx, r)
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
