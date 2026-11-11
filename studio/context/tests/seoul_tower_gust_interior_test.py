#!/usr/bin/env python3
"""GUST's interior provider and fit check (studio/context/seoul_tower_gust_interior.py) on the real ctx and GUST's form.
Each check names the failure it catches:
- the core inside every block's inner outline (the skin glass's inner face) at its stop heights and each block's foot
  and middle, the junction storey's included: catches a core that a block's turn or the junction's inset leaves
  outside the glass, so a landing no longer stacks;
- the stops: Lobby at the form's foot, Terrace at the drum's top (the collar's top, the user's answer), SkyFloor on the
  floor line nearest GUST's design level, in that order, the terrace's storey Kit's (the user's 5층), the others by
  answer 67's rule, none in the junction storey:
  catches a terrace stop left at the old foot ring's height or a stop in the shell;
- the terrace ledge COLLAR_PROUD wide on the drum-free side: each block-1 edge's midpoint along the ledge's inner
  edge stands that far from the collar's outer edge: catches a ledge built off the wrong outline or turn;
- the megacolumns inside the collar's outer edge below its top: catches a column the collar doesn't enclose.
It prints the measured numbers: the columns' clearances (block 1's face, the collar, the rail and the face above the
terrace, against the aisle standard CLEAR_AISLE), and the roof's and the tie's shoes on block 1 with their face cuts.
Run from the repo root:
    python3 studio/context/tests/seoul_tower_gust_interior_test.py
Prints PASS or FAIL per check, then ALL PASS or the failure count; exits 1 on a failure.
"""
import math
import runpy
import sys
from pathlib import Path

CONTEXT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(CONTEXT))
PLAN = runpy.run_path(str(CONTEXT / "seoul_plan.py"), run_name="notmain")
import seoul_stadium_dims as sdims  # noqa: E402
import seoul_tower_gust as GUST  # noqa: E402
import seoul_tower_gust_interior as GI  # noqa: E402
import seoul_towerkit_values as KV  # noqa: E402
import seoul_towers_layout as LY  # noqa: E402
import seoul_towers_lift as LF  # noqa: E402
import seoul_towers_sky_floor as SF  # noqa: E402
import seoul_towers_sky_values as SV  # noqa: E402
import seoul_towers_terrace_names as TN  # noqa: E402
import seoul_towers_values as TV  # noqa: E402

TOL = 1e-6     # studs: the same rule read two ways (float error only)
results = []


def check(ok, what):
    results.append(bool(ok))
    print(("PASS " if ok else "FAIL ") + what)


def pt(p):
    return f"({p[0]:.2f}, {p[1]:.2f})"


def seg_distance(p, a, b):
    ex, ey = b[0] - a[0], b[1] - a[1]
    u = max(0.0, min(1.0, ((p[0] - a[0]) * ex + (p[1] - a[1]) * ey) / (ex * ex + ey * ey)))
    return math.dist(p, (a[0] + ex * u, a[1] + ey * u))


def test_core(ctx, it, form):
    margins = GI.core_margins(form, it.lift.core, GI.check_heights(it, form))
    least = min(margins, key=lambda m: m[1])
    check(least[1] > 0, f"the core stays inside every block's inner outline at {len(margins)} heights (stops, each "
                        f"block's foot and middle, the junction's included): least margin {least[1]:.2f} at z "
                        f"{least[0]:.2f}")


def test_stops(ctx, it, form):
    stops = it.lift.stops
    want = ((LY.FLOOR_LOBBY, form.bottom), (TN.FLOOR_TERRACE, ctx.z(sdims.DRUM_TOP)),
            (LY.FLOOR_SKY, SF.level(ctx, it.key, SV.DESIGN_LEVEL_M)[0]))
    storeys = [GI.kit_storey(f) if f in GI.KIT_STOREY_FLOORS else LF.storey(z) for f, z in want]
    same = len(stops) == len(want) and all(s.floor == f and math.isclose(s.z, z, abs_tol=TOL) and s.storey == n
                                           for s, (f, z), n in zip(stops, want, storeys))
    j0, j1 = GUST.SPEC.junction
    check(same and not any(j0 <= s.z <= j1 for s in stops),
          "the stops are the lobby at the foot, the terrace at the drum's top and the sky floor on its floor line, none "
          f"in the junction storey {j0} to {j1}: " + ", ".join(f"{s.floor} z {s.z:.2f} storey {s.storey}" for s in stops))


def test_terrace(ctx, it):
    t = it.terrace
    mids = [((a[0] + b[0]) / 2, (a[1] + b[1]) / 2) for a, b in zip(t.face, t.face[1:])]
    widths = [min(seg_distance(m, a, b) for a, b in zip(t.rail, t.rail[1:])) for m in mids]
    check(bool(widths) and all(abs(w - KV.COLLAR_PROUD) <= TOL for w in widths),
          f"the terrace ledge is COLLAR_PROUD {KV.COLLAR_PROUD} wide on the drum-free side at {len(widths)} face edges "
          f"({min(widths):.3f} to {max(widths):.3f})")
    for i, e in enumerate(t.ends):
        print(f"INFO terrace end {i}: inner {pt(e.inner)}, outer {pt(e.outer)}, {e.drum_gap:.2f} outside the drum's "
              f"outer line")


def test_columns(ctx, it):
    fits = GI.column_fits(ctx, it)
    check(bool(fits) and all(f.collar_in > 0 for f in fits),
          f"the megacolumns stay inside the collar's outer edge below its top z {it.terrace.z:.2f}: " +
          ", ".join(f"{f.id} {f.collar_in:.2f}" for f in fits))
    for f in fits:
        print(f"INFO {f.id}: block 1's face clear {f.face_clear:.2f} (negative: into the stone); above z "
              f"{it.terrace.z:.2f} to {f.top:.2f}: {f.rail_gap:.2f} to the rail, {f.face_gap:.2f} to the face (aisle "
              f"{SV.CLEAR_AISLE}); on the ledge: {f.on_ledge}")


def print_shoes(ctx, it, form):
    for kind, shoes in (("roof", GI.roof_shoes(ctx, it)), ("tie", GI.tie_shoes(ctx, it))):
        for s in shoes:
            (a, b, z0, z1) = s.rect
            print(f"INFO {kind} shoe {s.source}: moved {s.moved:.2f}, rect {pt(a)} to {pt(b)} z {z0:.2f} to {z1:.2f}")
    for key, rects in GI.shoe_rects(ctx).items():
        for f, s0, s1, z0, z1 in GI.face_cuts(form.faces(0), rects):
            print(f"INFO {key} face cut: face {f.index} {f.kind}, s {s0:.2f} to {s1:.2f}, z {z0:.2f} to {z1:.2f}")


def main():
    objects, constants, _ = PLAN["load_archive"]()
    ctx = PLAN["Ctx"](objects, constants)
    form = GUST.form(ctx)
    it = GI.interior(ctx)
    print(f"INFO GUST centre {pt(it.centre)}; core {pt(it.lift.core[0])} to {pt(it.lift.core[2])}; lobby inner "
          f"outline {len(it.lobby.inner)} points, opening half {it.lobby.half_deg:.3f} deg, width "
          f"{it.lobby.width:.2f}, entrance face {it.lobby.entrance.face} at {pt(it.lobby.entrance.point)}; sky floor z "
          f"{it.sky.z:.2f} to {it.sky.z_ceiling:.2f}; glass inner face GLASS_SET {KV.GLASS_SET} + GLASS_T, SET {TV.SET}")
    test_core(ctx, it, form)
    test_stops(ctx, it, form)
    test_terrace(ctx, it)
    test_columns(ctx, it)
    print_shoes(ctx, it, form)
    failed = results.count(False)
    print("ALL PASS" if failed == 0 else f"{failed} FAILED")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
