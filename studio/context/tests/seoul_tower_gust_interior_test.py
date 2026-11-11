#!/usr/bin/env python3
"""GUST's interior provider and fit check (studio/context/seoul_tower_gust_interior.py) on the real ctx and GUST's form.
Each check names the failure it catches:
- the core inside every block's inner outline (the skin glass's inner face) at its stop heights and each block's foot
  and middle, the junction storey's included: catches a core that a block's turn or the junction's inset leaves
  outside the glass, so a landing no longer stacks;
- the stops: Lobby at the form's foot, Terrace at the drum's top (the collar's top, the user's answer), SkyFloor on the
  floor line nearest GUST's design level, in that order, the terrace's storey Kit's (the user's 5층; the stand-in
  while Kit names none), the others by answer 67's rule, none in the junction storey:
  catches a terrace stop left at the old foot ring's height or a stop in the shell;
- the terrace's door on a main face of block 1, square out from the lift hall's mouth, facing the hall's side and away
  from the drum: catches a door on the wrong side of the core, on a chamfer, or off the face;
- GUST's megacolumns are the portal columns standing in its collar's footprint, the housed ones, the same with no
  rig member Exposed: catches a column chosen by another tower's decision (a column another tower houses counted as
  GUST's) or a column standing in GUST that it doesn't house;
- each megacolumn housed in the collar below its top (its corners inside the collar's outer edge) and in its pilaster
  from the collar's top to its top (its corners at least SET inside the built stone, the pilaster's top at least SET
  over it): catches a column the collar or its pilaster doesn't enclose.
It prints the measured numbers: the columns' housing, and the roof's and the tie's shoes on block 1 with their face
cuts.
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
import seoul_production as SPD  # noqa: E402
import seoul_production_rigtable as RT  # noqa: E402
import seoul_stadium_dims as sdims  # noqa: E402
import seoul_tower_gust as GUST  # noqa: E402
import seoul_tower_gust_interior as GI  # noqa: E402
import seoul_towerkit_form as KF  # noqa: E402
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
    storeys = [LF.storey(z) if f not in GI.KIT_STOREY_FLOORS else
               TN.TERRACE_STOREY if GI.kit_storey(f) is None else GI.kit_storey(f) for f, z in want]
    same = len(stops) == len(want) and all(s.floor == f and math.isclose(s.z, z, abs_tol=TOL) and s.storey == n
                                           for s, (f, z), n in zip(stops, want, storeys))
    j0, j1 = GUST.SPEC.junction
    check(same and not any(j0 <= s.z <= j1 for s in stops),
          "the stops are the lobby at the foot, the terrace at the drum's top and the sky floor on its floor line, none "
          f"in the junction storey {j0} to {j1}: " + ", ".join(f"{s.floor} z {s.z:.2f} storey {s.storey}" for s in stops))


def test_terrace(ctx, it, form):
    t = it.terrace
    door = t.door
    face = form.faces(0)[door.face]
    on = seg_distance(door.point, face.a0, face.b0)
    mid = ((face.a0[0] + face.b0[0]) / 2, (face.a0[1] + face.b0[1]) / 2)
    away = (mid[0] - ctx.root.x) * face.normal[0] + (mid[1] - ctx.root.y) * face.normal[1]
    check(t.z == GUST.SPEC.collar_top and face.kind == KF.FACE_MAIN and on <= TOL and door.normal[0] * t.side > 0
          and away > 0, f"the terrace door at z {t.z:g} on block 1's main face {door.face} at {pt(door.point)} "
          f"({on:.2e} off it), facing the lift hall's side {t.side:+d} and away from the drum")


def test_columns(ctx, it):
    fits = GI.column_fits(ctx, it)
    check([f.id for f in fits] == list(GUST.HOUSED_IDS), "GUST's megacolumns are the housed ones %r: %r"
          % (GUST.HOUSED_IDS, [f.id for f in fits]))
    bare = [{k: v for k, v in e.items() if k != RT.EXPOSED_KEY} for e in SPD.rig_envelopes(ctx)]
    picked = sorted(GI.gust_columns(bare, it.collar))
    check(picked == list(GUST.HOUSED_IDS), "GUST's megacolumns come from its collar's footprint, not the rig's Exposed "
                                           "towers: with no member Exposed, still %r" % picked)
    for f in fits:
        check(f.collar_in > 0, f"{f.id} is housed in the collar below its top z {it.terrace.z:.2f}: "
                               f"{f.collar_in:.2f} inside its outer edge")
        check(f.pilaster_in >= TV.SET and f.cover_top >= TV.SET,
              f"{f.id} is housed in its pilaster from z {it.terrace.z:.2f} to its top {f.top:.2f}: {f.pilaster_in:.3f} "
              f"inside the stone, the pilaster's top {f.cover_top:.3f} over it (SET {TV.SET})")
        print(f"INFO {f.id}: block 1's face clear {f.face_clear:.2f} (negative: into the stone)")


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
    test_terrace(ctx, it, form)
    test_columns(ctx, it)
    print_shoes(ctx, it, form)
    failed = results.count(False)
    print("ALL PASS" if failed == 0 else f"{failed} FAILED")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
