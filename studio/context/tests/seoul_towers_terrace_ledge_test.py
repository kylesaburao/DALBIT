#!/usr/bin/env python3
"""The terrace's ledge on the collar's top (studio/context/seoul_towers_terrace_ledge.py) and the terrace plan's bands,
rail, end planters, door and features on it (seoul_towers_terrace_plan.py), on a contract fixture: a GUST-sized
chamfered block (the kit's chamfered) placed off the plan core's root, the collar's edge the kit's (COLLAR_PROUD out),
the ledge at the collar's top (the drum's top through ctx.z), and a roof whose underside rises with the bearing's
offset so it clears TERRACE_HEADROOM at a known angle. Checks: the ledge LEDGE_W (the collar's proud) wide all round
and at the drum's top; each end the first bearing out from the joint's ray where the roof clears TERRACE_HEADROOM over
the ledge (clear on its ray, short a step back toward the bearing); the rail one continuous run from the face along
end 0's ray, round the collar's edge and back along end 1's ray to the face, its returns on the rays, no gap (the
doors stand in the face); a rig envelope across the edge breaks it in two; the end planters inside the returns; the
door on the face with its lane and the skin's cut; trees TREE_MIN to TREE_MAX apart and BENCHES_MIN to BENCHES_MAX
benches; the terrace's lift stop reads the user's 5층 테라스 TERRACE (Kit's storey, answer 67's at the drum's top).
Run from the repo root:
    python3 studio/context/tests/seoul_towers_terrace_ledge_test.py
Prints PASS or FAIL per check, then ALL PASS or the failure count; exits 1 on a failure.
"""
import math
import re
import runpy
import sys
from pathlib import Path

CONTEXT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(CONTEXT))
sys.path.insert(0, str(CONTEXT.parent / "gates"))
PLAN = runpy.run_path(str(CONTEXT / "seoul_plan.py"), run_name="notmain")
import seoul_stadium_dims as SDIMS  # noqa: E402
import seoul_towerkit_form as KF  # noqa: E402
import seoul_towerkit_values as KV  # noqa: E402
import seoul_towers_drum_line as DL  # noqa: E402
import seoul_towers_layout as LY  # noqa: E402
import seoul_towers_lift as LF  # noqa: E402
import seoul_towers_terrace_ledge as LG  # noqa: E402
import seoul_towers_terrace_names as TN  # noqa: E402
import seoul_towers_terrace_plan as TP  # noqa: E402
from kit_source import kit_text  # noqa: E402

W, D, SHARE = 560.0, 430.0, 0.15   # the fixture's block: GUST's first (brief 60 item 6)
DIST = 600.0             # the block's centre this far from the root (the ray at CLEAR_DEG still crosses it)
BEARING = 30.0           # the fixture's bearing, plan degrees about the root
HALF = 17.0              # the fixture joint's half angle
CLEAR_DEG = 28.0         # the fixture roof clears TERRACE_HEADROOM this far off the bearing
STEP_BACK = 0.01         # degrees: a ray this far back toward the bearing from an end lacks the headroom
ON_LINE = 1e-6           # studs: a point on a line
USER_LABEL = "5층 테라스 TERRACE"   # the user's words for the terrace's stop (brief 60's later answers)
UNIT = "층"              # the floor unit the lift HUD sets after a storey figure
results = []


def check(ok, what):
    results.append(bool(ok))
    print(("PASS " if ok else "FAIL ") + what)


def fixture():
    ctx = PLAN["Ctx"](*PLAN["load_archive"]()[:2])
    root = (ctx.root.x, ctx.root.y)
    r = math.radians(BEARING)
    centre = (root[0] + DIST * math.cos(r), root[1] + DIST * math.sin(r))
    face = tuple(KF.chamfered(centre, W, D, SHARE, BEARING).points)
    z = ctx.z(SDIMS.DRUM_TOP)

    def underside(p):
        off = abs(DL.wrap(math.degrees(math.atan2(p[1] - root[1], p[0] - root[0])) - BEARING))
        return z + LG.TERRACE_HEADROOM * off / CLEAR_DEG

    led = LG.ledge("Fixture", z, root, BEARING, HALF, centre, face, LG.collar_outline(face), underside)
    return ctx, led, underside


def _dist_to(p, outline):
    return min(LY.seg_dist(p, outline[k], outline[(k + 1) % len(outline)]) for k in range(len(outline)))


def ledge_cases(ctx, led, underside):
    widths = LG.widths(led)
    check(TP.LEDGE_W == KV.COLLAR_PROUD and all(abs(w - KV.COLLAR_PROUD) <= ON_LINE for w in widths),
          f"the ledge {min(widths):.4f} to {max(widths):.4f} wide square to each of the face's {len(widths)} edges "
          f"(COLLAR_PROUD {KV.COLLAR_PROUD})")
    check(led.z == ctx.z(SDIMS.DRUM_TOP), f"the ledge at z {led.z:.3f}, the collar's top (the drum's top)")
    for k, e in enumerate(led.ends):
        sign = 1 if k == 1 else -1
        back = LG.LedgeEnd(e.deg - sign * STEP_BACK, *_cross(led, e.deg - sign * STEP_BACK))
        head, head_back = LG.least_headroom(e, led.z, underside), LG.least_headroom(back, led.z, underside)
        off = abs(DL.wrap(e.deg - BEARING))
        check(head >= LG.TERRACE_HEADROOM > head_back and abs(off - CLEAR_DEG) <= STEP_BACK,
              f"end {k}: {off:.4f} degrees off the bearing (the roof clears at {CLEAR_DEG}), headroom {head:.3f} on "
              f"its ray and {head_back:.3f} {STEP_BACK} degrees back (at least {LG.TERRACE_HEADROOM})")
    mid_face = DL.ray_hits(list(led.face), led.root, BEARING)
    near = (led.root[0] + mid_face[0] * math.cos(math.radians(BEARING)) - KV.COLLAR_PROUD / 2,
            led.root[1] + mid_face[0] * math.sin(math.radians(BEARING)))
    check(led.dropped(near) and not led.dropped(led.centre),
          "the drum side between the ends is dropped; the far side is not")


def _cross(led, deg):
    out = []
    for poly in (led.face, led.collar):
        h = DL.ray_hits(list(poly), led.root, deg)
        out.append((led.root[0] + h[0] * math.cos(math.radians(deg)), led.root[1] + h[0] * math.sin(math.radians(deg))))
    return out


def _off_ray(led, k, p):
    nrm, c = led.cut(k, 0.0)
    return nrm[0] * p[0] + nrm[1] * p[1] - c


def rail_cases(led):
    rail = led.rail(TP.GUARD_W / 2)
    on_face = [_dist_to(p, led.face) for p in (rail[0], rail[-1])]
    returns = [_off_ray(led, 0, rail[0]), _off_ray(led, 0, rail[1]), _off_ray(led, 1, rail[-2]),
               _off_ray(led, 1, rail[-1])]
    middle = [_dist_to(p, led.collar) for p in rail[1:-1]]
    check(all(d <= ON_LINE for d in on_face) and all(abs(r - TP.GUARD_W / 2) <= ON_LINE for r in returns)
          and all(abs(d - TP.GUARD_W / 2) <= ON_LINE for d in middle),
          f"the rail's line: from the face along end 0's ray, round the collar's edge, back along end 1's ray to the "
          f"face, GUARD_W / 2 in from each ({len(rail)} points)")
    runs = TP.rail_runs(led, [])
    check(len(runs) == 1 and LY.Chain(runs[0]).length == LY.Chain(rail).length,
          f"the rail one continuous run, no gap (the doors stand in the face): {len(runs)} run(s)")
    p, _, t = LY.Chain(rail).point(LY.Chain(rail).length / 2)
    env = TP._rect(p, t, (t[1], -t[0]), -TP.WALK_W / 2, TP.WALK_W / 2, -TP.WALK_W / 2, TP.WALK_W / 2)
    keep = TP.keep_outs(led, {TP.DP.RIG: [dict(id="test.column", poly=env, z0=0.0, z1=TP.terrace_top(led))]})
    check(len(TP.rail_runs(led, keep)) == 2, "a rig envelope across the edge breaks the rail in two (answer 117)")
    planters = TP.end_planters(led)
    inside = all(all(led.kept(q, TP.GUARD_W - LY.SET) for q in quad) and any(not led.kept(q, TP.TRIM + LY.SET)
                                                                             for q in quad) for quad in planters)
    check(len(planters) == 2 and inside, "an end planter across the ledge inside each return, GUARD_W to TRIM in")


def door_cases(ctx, led):
    lay = dict(s=1)
    site = LG.default_site(led.face, led.centre, lay["s"], LY.ENTRANCE_W)
    spots = [TP.door_spot(led, d) for d in site.doors]
    row = TP.door_row(spots[0])
    cut_w = math.dist((row["cut"]["ax"], row["cut"]["ay"]), (row["cut"]["bx"], row["cut"]["by"]))
    check(len(spots) == 1 and _dist_to(spots[0]["at"], led.face) <= ON_LINE and spots[0]["z0"] == led.z
          and abs(cut_w - (LY.ENTRANCE_W + 2 * LY.FIN2_W)) <= ON_LINE,
          f"the default door on the face at the ledge's z, its skin cut {cut_w:.2f} wide (the door and its jambs)")
    fe = TP.features(led, spots, [])
    mid = LY.Chain(TP.terrace_chain(led, sum(TP.bands()[TP.BAND_BAYS]) / 2))
    s = sorted(mid.nearest(p) for p, _ in fe[TP.TREES])
    gaps = [b - a for a, b in zip(s, s[1:])]
    check(len(gaps) > 0 and all(TP.TREE_MIN - LY.SET <= g <= TP.TREE_MAX + LY.SET for g in gaps)
          and TP.BENCHES_MIN <= len(fe[TP.BENCHES]) <= TP.BENCHES_MAX,
          f"answer 107 on the ledge: {len(fe[TP.TREES])} trees {min(gaps):.1f} to {max(gaps):.1f} apart, "
          f"{len(fe[TP.BENCHES])} benches, {len(fe[TP.BOLLARDS])} bollards, {len(fe[TP.BEDS])} beds")
    feet = [poly for _, poly in TP.footprints(fe)] + fe[TP.BEDS]
    check(all(all(led.kept(q, TP.TRIM) for q in f) for f in feet), "every bed, tree, bench and bollard TRIM or more "
                                                                   "in from the ends' rays")


def label_cases(ctx):
    block = re.search(r"^Kit\.Lifts\.TowerFloors = \{$(.*?)^\}", kit_text(), re.M | re.S).group(1)
    names = re.search(r'^\t' + TN.FLOOR_TERRACE + r' = \{ ko = "([^"]+)", en = "([^"]+)"', block, re.M)
    z = ctx.z(SDIMS.DRUM_TOP)
    figure = LF.floor_storey(TN.FLOOR_TERRACE, z)
    label = f"{figure}{UNIT} {names.group(1)} {names.group(2)}"
    check(label == USER_LABEL and figure == LF.TERRACE_STOREY == LF.storey(z),
          f"the terrace's stop reads {label} (Kit's storey {LF.TERRACE_STOREY}, answer 67's {LF.storey(z)} at z "
          f"{z:.2f})")


def main():
    ctx, led, underside = fixture()
    ledge_cases(ctx, led, underside)
    rail_cases(led)
    door_cases(ctx, led)
    label_cases(ctx)
    failed = results.count(False)
    print("ALL PASS" if failed == 0 else f"{failed} FAILED")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
