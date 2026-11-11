#!/usr/bin/env python3
"""The tower kit's open stair (studio/context/seoul_towerkit_stair.py) on the terrace's rise: a foot on a lobby floor,
a top at the drum's top (the collar's, through the plan core's ctx), a CLEAR_PRIMARY walk, placed off the origin and
turned so nothing leans on the axes. Each check names the failure it catches: two equal flights whose risers are no
taller than the house's and add up to the rise exactly; the landing at half the rise; the last riser arriving at the top
where the top landing starts; the footprint plan_size gives; the guard's rail GUARD_H plumb over the nosing line; no two
pieces overlapping (seoul_stadium_checks.solids) or sharing a face plane where both show (coplanar), so the guard's runs
meet flush at the landing; a caller's landing on the right turns the switchback to the right and builds the same
stair mirrored; a landing off flight 1's end raises.
Run from the repo root:
    python3 studio/context/tests/seoul_towerkit_stair_test.py
Prints PASS or FAIL per check, then ALL PASS or the failure count; exits 1 on a failure.
"""
from __future__ import annotations

import math
import runpy
import sys
from pathlib import Path

CONTEXT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(CONTEXT))
PLAN = runpy.run_path(str(CONTEXT / "seoul_plan.py"), run_name="notmain")
import seoul_rows as SR  # noqa: E402
import seoul_stadium_checks as SC  # noqa: E402
import seoul_stadium_dims as SDIMS  # noqa: E402
import seoul_towerkit_sink as SK  # noqa: E402
import seoul_towerkit_stair as S  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402
import seoul_towers_values as TV  # noqa: E402

TOL = 1e-6                    # studs: float agreement
FOOT = (120.0, -35.0, 0.0)    # off the origin, on the street's floor
HEADING = 25.0                # turned off the axes
WIDTH = TV.CP["P"]["CLEAR_PRIMARY"]   # a primary walk
_P = {c: i for i, c in enumerate(SR.FIELDS[SR.KEY_PARTS])}
_COMPONENT = SR.FIELDS[SR.KEY_META].index("component")
results = []


def check(ok, what):
    results.append(bool(ok))
    print(("PASS " if ok else "FAIL ") + what)


def build(top, landing=None):
    rows = SR.RowWriter()
    sink = SK.Sink(rows, TR.HouseIds(), 0, "Stair", SR.STREAM_ATOMIC)
    out = S.stair(sink, FOOT, HEADING, top, width=WIDTH, landing=landing)
    metas = rows.decoded()[SR.KEY_META]
    role = {i: metas[rows.part(i)[_P["meta"]] - 1][_COMPONENT] for i in out.parts}
    return rows, out, role


def _along(p):
    r = math.radians(HEADING)
    return (p[0] - FOOT[0]) * math.cos(r) + (p[1] - FOOT[1]) * math.sin(r)


def _across(p):
    r = math.radians(HEADING)
    return -(p[0] - FOOT[0]) * math.sin(r) + (p[1] - FOOT[1]) * math.cos(r)


def flight_cases(top, rows, out, role):
    rise = top - FOOT[2]
    n = out.risers
    check(n == math.ceil(rise / (2 * S.STAIR_RISER) - S.ON_END) and out.riser <= S.STAIR_RISER + TOL
          and abs(2 * n * out.riser - rise) <= TOL,
          f"two flights of {n} risers, each {out.riser:.4f} (no taller than {S.STAIR_RISER}), adding to {rise:.3f}")
    tops = sorted(t for _, t in out.treads[:-1])
    steps = {round(b - a, 9) for a, b in zip(tops, tops[1:])}
    check(len(out.treads) == 2 * (n - 1) + 1 and abs(out.landing[2] - (FOOT[2] + n * out.riser)) <= TOL
          and len(steps) <= 2 and min(steps) > 0,
          f"{len(out.treads) - 1} treads and the landing at {out.landing[2]:.3f}, half the rise")
    check(abs(out.top_landing[2] - top) <= TOL and abs(_along(out.top_landing)) <= TOL
          and abs(max(tops) + out.riser - top) <= TOL,
          "flight 2's last riser arrives at the top over the foot's line, where the top landing starts")
    length, width = S.plan_size(rise, WIDTH)
    along = [_along(p) for p in out.footprint]
    across = [_across(p) for p in out.footprint]
    check(abs(max(along) - min(along) - length) <= TOL and abs(max(across) - min(across) - width) <= TOL,
          f"the footprint {max(along) - min(along):.2f} by {max(across) - min(across):.2f}, plan_size's")
    rails = [i for i in out.parts if role[i] == S.ROLE_GUARD and rows.part(i)[_P["finish"]] == S.V.BAND_LINE]
    tops_ok = []
    for i in rails:
        hi = max(p[2] for p in rows.corners(i))
        a = max(_along(p) for p in rows.corners(i) if p[2] >= hi - TOL)
        tops_ok.append(hi > FOOT[2] + S.GUARD_H - TOL and a >= -TOL)
    check(len(rails) > 0 and all(tops_ok), f"{len(rails)} rail runs, each topping out GUARD_H or more over the floor")
    decoded = rows.decoded()[SR.KEY_PARTS]
    mine = [decoded[i - 1] for i in out.parts]
    got, flat = SC.solids(mine, SR.corners), SC.coplanar(mine, SR.corners)
    pairs = sorted({tuple(sorted((role[out.parts[a - 1]], role[out.parts[b - 1]])))
                    for a, b, *_ in got["offenders"] + flat["offenders"]})
    check(len(got["offenders"]) == 0 and len(flat["offenders"]) == 0,
          f"no two pieces overlap or share a face plane where both show, the guards' joints among them "
          f"({got['checked']} checked, {len(got['offenders'])} overlapping and {len(flat['offenders'])} coplanar "
          f"pairs: {pairs})")


def landing_cases(top, out):
    land = out.landing
    mirrored = (FOOT[0] + _along(land) * math.cos(math.radians(HEADING)) + _across(land) * math.sin(math.radians(
        HEADING)), FOOT[1] + _along(land) * math.sin(math.radians(HEADING)) - _across(land) * math.cos(
        math.radians(HEADING)), land[2])
    _, out_r, _ = build(top, landing=mirrored)
    check(abs(_across(out_r.top_landing) + _across(out.top_landing)) <= TOL
          and abs(_across(out_r.landing) + _across(out.landing)) <= TOL and len(out_r.parts) == len(out.parts),
          "a caller's landing to the right builds the switchback mirrored")
    _, out_same, _ = build(top, landing=land)
    check(out_same.parts == out.parts and out_same.footprint == out.footprint,
          "a caller's landing where the switchback derives it builds the same stair")
    off = (land[0] + 1.0, land[1], land[2])
    try:
        build(top, landing=off)
        raised = False
    except ValueError:
        raised = True
    check(raised, "a landing off flight 1's end raises")


def main():
    ctx = PLAN["Ctx"](*PLAN["load_archive"]()[:2])
    top = ctx.z(SDIMS.DRUM_TOP)
    rows, out, role = build(top)
    flight_cases(top, rows, out, role)
    landing_cases(top, out)
    failed = results.count(False)
    print("ALL PASS" if failed == 0 else f"{failed} FAILED")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
