#!/usr/bin/env python3
"""Offline test of studio/context/seoul_stadium_floor.py on the plan core's real ctx and rows writer, with its own
openings (the facade's are provisional): the three concourse wells (archive 60, 180 and 300 degrees, r 64.7 to 69.0 m,
19.8 m long), the arrival well (archive 270 degrees, r 74.0 to 56.0 m, 4.3 m wide) and the eight risers
(basement.production_shaft.00n's centres, sizes and turns).

It runs the module's own verify (the slab's area less the openings, nothing over an opening, the archive ids, no
coplanar overlap, each model under its cap, a sign per well, the part budget), then checks what verify doesn't: every
inlay, guard, nosing, trim and plate stands above the slab's top with no face in its plane (never coplanar with it); each well's
guard stands on three sides and leaves the step-off side open; each sign faces the approach with the house's text,
font and colour; and the module's checks(ctx, tables) pass on the facade's openings. Prints the parts per model.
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

# The brief's openings (archive metres and degrees).
WELL_DEGS = (60.0, 180.0, 300.0)
WELL_R0, WELL_R1, WELL_LEN = 64.7, 69.0, 19.8
ARRIVAL_DEG = dims.ARRIVAL[1]
ARRIVAL_R0, ARRIVAL_R1, ARRIVAL_W = 56.0, 74.0, 4.3
SHAFT_ROLE = "production_shaft"

FACING_DOT = 1.0 - 1e-9   # a sign's face and its approach point the same way
POINT_TOL = 1e-6          # studs: two computed points are one
PROBE = 0.5               # studs: the band beyond each well edge where the guard is looked for, past its reach

failures: list[str] = []


def check(ok: bool, what: str) -> None:
    if not ok:
        failures.append(what)
        print("FAIL " + what)


def radial_rect(ctx: seoul_plan.Ctx, deg: float, r0: float, r1: float, across: float) -> list[geom.Point]:
    r = (r0 + r1) / 2
    a = math.radians(deg)
    cx, cy = ctx.xy(r * math.cos(a), r * math.sin(a))
    return geom.rect(cx, cy, ctx.studs(abs(r1 - r0)), ctx.studs(across), ctx.yaw(deg))


def openings(ctx: seoul_plan.Ctx) -> dict[str, list[list[geom.Point]]]:
    risers = []
    for obj in ctx.role(SHAFT_ROLE):
        (cx, cy, _), (sx, sy, _), yaw = ctx.box(obj)
        risers.append(geom.rect(cx, cy, sx, sy, yaw))
    return {facade.OPEN_RISERS: risers,
            facade.OPEN_WELLS: [radial_rect(ctx, d, WELL_R0, WELL_R1, WELL_LEN) for d in WELL_DEGS],
            facade.OPEN_ARRIVAL: [radial_rect(ctx, ARRIVAL_DEG, ARRIVAL_R1, ARRIVAL_R0, ARRIVAL_W)]}


def col(key: str, name: str) -> int:
    return rows.COLUMNS[key].index(name)


def source_of(w: rows.RowWriter, metas: list[list], i: int) -> str:
    meta = w.part(i)[col(rows.KEY_PARTS, "meta")]
    return metas[meta - 1][col(rows.KEY_META, "sourceId")] if meta > 0 else ""


def check_standing(ctx: seoul_plan.Ctx, w: rows.RowWriter, rec: fl.FloorRecord) -> None:
    """The slab spans its depth; every other row stands above its top and never rests a face in its plane (one on
    the slab sits from inside it; the glass and cap rails stand on the shoes)."""
    top, bottom = ctx.z(dims.SLAB_TOP), ctx.z(dims.SLAB_BOTTOM)
    tiling = set(rec.tiling)
    bad = []
    for i in range(rec.first, rec.last + 1):
        zs = [p[2] for p in w.corners(i)]
        if i in tiling:
            ok = abs(min(zs) - bottom) < geom.LENGTH_EPS and abs(max(zs) - top) < geom.LENGTH_EPS
        else:
            ok = abs(min(zs) - top) > POINT_TOL and bottom < min(zs) and top < max(zs)
        if not ok:
            bad.append(i)
    check(len(bad) == 0, "the slab spans its depth and no other part rests a face on its top (%d off: %s)"
          % (len(bad), bad[:5]))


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


def check_guards(ctx: seoul_plan.Ctx, w: rows.RowWriter, rec: fl.FloorRecord, ops: dict) -> None:
    metas = w.tables()[rows.KEY_META]
    heads = [(p, fl.STEP_OFF_CCW) for p in ops[facade.OPEN_WELLS]]
    heads += [(p, fl.STEP_OFF_OUTER) for p in ops[facade.OPEN_ARRIVAL]]
    centre = ctx.xy(0.0, 0.0)
    for n, (poly, rule) in enumerate(heads, start=1):
        guard_id = fl.HOUSE_ID % (fl.ROLE_GUARD, n)
        mine = [i for i in range(rec.first, rec.last + 1) if source_of(w, metas, i) == guard_id]
        feet = [fl._footprint(w, i) for i in mine]
        k = fl._open_edge(poly, centre, rule)
        for e, band in enumerate(edge_bands(poly)):
            hit = any(fl._overlap(f, band) > geom.AREA_EPS for f in feet)
            check(hit != (e == k), "well %d edge %d: %s" % (n, e, "open (the step-off side)" if e == k
                                                            else "guarded"))
        if rule == fl.STEP_OFF_OUTER:
            mid = ((poly[k][0] + poly[(k + 1) % 4][0]) / 2, (poly[k][1] + poly[(k + 1) % 4][1]) / 2)
            check(abs(math.dist(mid, centre) - ctx.studs(ARRIVAL_R1)) < POINT_TOL,
                  "the arrival well's step-off side is its portal end (r %.1f m)" % ARRIVAL_R1)


def check_signs(w: rows.RowWriter, rec: fl.FloorRecord, ops: dict, ctx: seoul_plan.Ctx) -> None:
    signs = w.tables().get(rows.KEY_SIGNS, [])
    check(len(signs) == rec.wells, "%d signs for %d wells" % (len(signs), rec.wells))
    heads = [(p, fl.STEP_OFF_CCW) for p in ops[facade.OPEN_WELLS]]
    heads += [(p, fl.STEP_OFF_OUTER) for p in ops[facade.OPEN_ARRIVAL]]
    for (poly, rule), sign in zip(heads, signs):
        part, face, text, font, colour = (sign[col(rows.KEY_SIGNS, c)]
                                          for c in ("part", "face", "text", "font", "colour"))
        check((face, text, font, colour) == (fl.SIGN_FACE, fl.SIGN_TEXT, fl.SIGN_FONT, fl.F_BRASS),
              "sign on part %d: %s %r %s %s" % (part, face, text, font, colour))
        h = fl._head(poly, fl._open_edge(poly, ctx.xy(0.0, 0.0), rule))
        cs = w.corners(part)
        front = [cs[j] for j in range(8) if j % 2 == 0]   # local -Z, rows' box corner order
        back = [cs[j] for j in range(8) if j % 2 == 1]
        f = (sum(p[0] for p in front) - sum(p[0] for p in back), sum(p[1] for p in front) - sum(p[1] for p in back))
        f = (f[0] / math.hypot(*f), f[1] / math.hypot(*f))
        check(-(f[0] * h.a[0] + f[1] * h.a[1]) > FACING_DOT, "sign on part %d faces the approach" % part)


def main() -> int:
    objects, constants, _ = seoul_plan.load_archive()
    ctx = seoul_plan.Ctx(objects, constants)
    ops = openings(ctx)
    w = ctx.rows()
    rec = fl.floor(ctx, w, ops)
    for ok, message in fl.verify(ctx, w, rec):
        check(ok, message)
    check_standing(ctx, w, rec)
    check_guards(ctx, w, rec, ops)
    check_signs(w, rec, ops, ctx)
    check(fl.build(ctx, ctx.rows(), ops) == {}, "build returns no extra tables")
    for ok, message in fl.checks(ctx, {}):
        check(ok, "checks on the facade's openings: " + message)
    names = {i + 1: m[col(rows.KEY_MODELS, "name")] for i, m in enumerate(w.tables()[rows.KEY_MODELS])}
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
