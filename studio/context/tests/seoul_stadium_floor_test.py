#!/usr/bin/env python3
"""Offline test of studio/context/seoul_stadium_floor.py on the plan core's real ctx and rows writer, with its own
openings (apart from the facade's): the eight risers (basement.production_shaft.00n's centres, sizes and turns) with
the wells, the arrival well and their step-offs of a fake seoul_below.stadium_heads record
(seoul_stadium_test.fake_heads: s5's values today).

It runs the module's own verify (the slab's area less the openings, nothing over an opening, the archive ids, no
coplanar overlap and no interpenetration among the floor's parts, nothing above the inlays in the lanes round the well
heads, each model under its cap, a sign per well, the part count), then checks what verify doesn't: every inlay, guard,
nosing, trim and plate stands on or above the slab's top, none sunk into it; each well's guard stands on three sides and
leaves open the edge its step-off stands on; each sign faces the approach with the house's text, font and colour;
wells without their step-offs are refused; and the module's checks(ctx, tables) pass on the facade's openings. Prints
the parts per model.
Run from the repo root: python3 studio/context/tests/seoul_stadium_floor_test.py
Prints one FAIL line per failed check and exits 1, or prints ALL PASS last.
"""
from __future__ import annotations

import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import seoul_plan  # noqa: E402
import seoul_rows as rows  # noqa: E402
import seoul_stadium as facade  # noqa: E402
import seoul_stadium_dims as dims  # noqa: E402
import seoul_stadium_floor as fl  # noqa: E402
import seoul_stadium_geom as geom  # noqa: E402
import seoul_stadium_test as facade_test  # noqa: E402  (fake_heads)

SHAFT_ROLE = "production_shaft"

FACING_DOT = 1.0 - 1e-9   # a sign's face and its approach point the same way
POINT_TOL = 1e-6          # studs: two computed points are one
PROBE = 0.5               # studs: the band beyond each well edge where the guard is looked for, past its reach

failures: list[str] = []


def check(ok: bool, what: str) -> None:
    if not ok:
        failures.append(what)
        print("FAIL " + what)


def risers(ctx: seoul_plan.Ctx) -> list[list[geom.Point]]:
    out = []
    for obj in ctx.role(SHAFT_ROLE):
        (cx, cy, _), (sx, sy, _), yaw = ctx.box(obj)
        out.append(geom.rect(cx, cy, sx, sy, yaw))
    return out


def col(key: str, name: str) -> int:
    return rows.FIELDS[key].index(name)


def source_of(w: rows.RowWriter, metas: list[list], i: int) -> str:
    meta = w.part(i)[col(rows.KEY_PARTS, "meta")]
    return metas[meta - 1][col(rows.KEY_META, "sourceId")] if meta > 0 else ""


def check_standing(ctx: seoul_plan.Ctx, w: rows.RowWriter, rec: fl.FloorRecord) -> None:
    """The slab spans its depth; every other row stands on or above its top, none sunk into it."""
    top, bottom = ctx.z(dims.SLAB_TOP), ctx.z(dims.SLAB_BOTTOM)
    tiling = set(rec.tiling)
    bad = []
    for i in range(rec.first, rec.last + 1):
        zs = [p[2] for p in w.corners(i)]
        if i in tiling:
            ok = abs(min(zs) - bottom) < geom.LENGTH_EPS and abs(max(zs) - top) < geom.LENGTH_EPS
        else:
            ok = min(zs) > top - POINT_TOL and max(zs) > top
        if not ok:
            bad.append(i)
    check(len(bad) == 0, "the slab spans its depth and no other part sinks into it (%d off: %s)" % (len(bad), bad[:5]))


def edge_bands(poly: list[geom.Point]) -> list[list[geom.Point]]:
    """A probe band just outside each edge, inset from the corners, out past the guard's reach."""
    out = []
    reach = fl.STEP + fl.SHOE_D + PROBE
    for i in range(len(poly)):
        p, q = poly[i], poly[(i + 1) % len(poly)]
        d = ((q[0] - p[0]) / math.dist(p, q), (q[1] - p[1]) / math.dist(p, q))
        n = (d[1], -d[0])  # outward for a CCW polygon
        mid = ((p[0] + q[0]) / 2 + n[0] * reach / 2, (p[1] + q[1]) / 2 + n[1] * reach / 2)
        out.append(geom.rect(mid[0], mid[1], math.dist(p, q) / 2, reach, math.degrees(math.atan2(d[1], d[0]))))
    return out


def check_step_side(n: int, spec: fl.HeadSpec, k: int) -> None:
    """The open side is the edge s5's step-off stands on."""
    a, b = spec.poly[k], spec.poly[(k + 1) % len(spec.poly)]
    step = (spec.step.x, spec.step.y)
    on = abs(math.dist(a, step) + math.dist(step, b) - math.dist(a, b)) < POINT_TOL
    check(on, "well %d's open side is the edge its step-off stands on" % n)


def check_guards(ctx: seoul_plan.Ctx, w: rows.RowWriter, rec: fl.FloorRecord, ops: dict) -> None:
    metas = w.decoded()[rows.KEY_META]
    for n, spec in enumerate(fl.head_specs(ops), start=1):
        guard_id = fl.HOUSE_ID % (fl.ROLE_GUARD, n)
        mine = [i for i in range(rec.first, rec.last + 1) if source_of(w, metas, i) == guard_id]
        feet = [fl._footprint(w, i) for i in mine]
        k = fl.step_side(ctx, spec)
        for e, band in enumerate(edge_bands(spec.poly)):
            hit = any(fl._overlap(f, band) > geom.AREA_EPS for f in feet)
            check(hit != (e == k), "well %d edge %d: %s" % (n, e, "open (the step-off side)" if e == k
                                                            else "guarded"))
        check_step_side(n, spec, k)


def check_signs(w: rows.RowWriter, rec: fl.FloorRecord, ops: dict, ctx: seoul_plan.Ctx) -> None:
    signs = w.decoded().get(rows.KEY_SIGNS, [])
    check(len(signs) == rec.wells, "%d signs for %d wells" % (len(signs), rec.wells))
    for spec, sign in zip(fl.head_specs(ops), signs):
        part, face, text, font, colour = (sign[col(rows.KEY_SIGNS, c)]
                                          for c in ("part", "face", "text", "font", "colour"))
        check((face, text, font, colour) == (fl.SIGN_FACE, fl.SIGN_TEXT, fl.SIGN_FONT, fl.F_BRASS),
              "sign on part %d: %s %r %s %s" % (part, face, text, font, colour))
        h = fl._head(spec.poly, fl.step_side(ctx, spec))
        cs = w.corners(part)
        front = [cs[j] for j in range(8) if j % 2 == 0]   # local -Z, rows' box corner order
        back = [cs[j] for j in range(8) if j % 2 == 1]
        f = (sum(p[0] for p in front) - sum(p[0] for p in back), sum(p[1] for p in front) - sum(p[1] for p in back))
        f = (f[0] / math.hypot(*f), f[1] / math.hypot(*f))
        check(-(f[0] * h.a[0] + f[1] * h.a[1]) > FACING_DOT, "sign on part %d faces the approach" % part)


def check_floor(ctx: seoul_plan.Ctx, ops: dict, label: str) -> tuple[rows.RowWriter, fl.FloorRecord]:
    """The floor built on `ops`: verify's checks, the standing, the guards and the signs."""
    w = ctx.rows()
    rec = fl.floor(ctx, w, ops)
    for ok, message in fl.verify(ctx, w, rec):
        check(ok, "%s: %s" % (label, message))
    check_standing(ctx, w, rec)
    check_guards(ctx, w, rec, ops)
    check_signs(w, rec, ops, ctx)
    return w, rec


def heads_openings(ctx: seoul_plan.Ctx) -> dict:
    """This test's risers with the wells, the arrival well and their step-offs from the fake stadium_heads."""
    ops = dict(facade.heads_openings(facade_test.fake_heads(ctx)))
    ops[facade.OPEN_RISERS] = risers(ctx)
    return ops


def check_steps_required(ctx: seoul_plan.Ctx, heads: dict) -> None:
    """Wells without their step-offs are refused: the floor has no rule of its own for the open side."""
    for key in (facade.OPEN_WELL_STEPS, facade.OPEN_ARRIVAL_STEPS):
        ops = dict(heads)
        del ops[key]
        try:
            fl.floor(ctx, ctx.rows(), ops)
            check(False, "wells without openings[%r] are refused" % key)
        except ValueError:
            pass


def main() -> int:
    objects, constants, _ = seoul_plan.load_archive()
    ctx = seoul_plan.Ctx(objects, constants)
    heads = heads_openings(ctx)
    w, rec = check_floor(ctx, heads, "s5's heads")
    check(rec.wells == len(heads[facade.OPEN_WELL_STEPS]) + len(heads[facade.OPEN_ARRIVAL_STEPS]),
          "s5's heads: a head per well with a step-off (%d)" % rec.wells)
    check_steps_required(ctx, heads)
    check(fl.build(ctx, ctx.rows(), heads) == {}, "build returns no extra tables")
    for ok, message in fl.checks(ctx, {}):
        check(ok, "checks on the facade's openings: " + message)
    names = {i + 1: m[col(rows.KEY_MODELS, "name")] for i, m in enumerate(w.decoded()[rows.KEY_MODELS])}
    for model, n in sorted(rec.models.items()):
        print("%s %d parts" % (names[model], n))
    print("floor %d parts" % (rec.last - rec.first + 1))
    if len(failures) > 0:
        print("%d FAILED" % len(failures))
        return 1
    print("ALL PASS")
    return 0


if __name__ == "__main__":
    sys.exit(main())
