#!/usr/bin/env python3
"""GUST's spec and composition (studio/context/seoul_tower_gust.py) on the plan core's real ctx. Each check names the
failure it catches:
- the blocks rise and touch except across the junction storey (a gap or overlap that floats or z-fights a block);
- each block's long axis turns TURN_STEP anticlockwise on the one below, measured on the placed outlines (a turn the
  wrong way, or a turn the kit's outline drops);
- the seal's z range clears GUST's sky floor, read from seoul_towers_sky_floor (the seal over the sky floor's glass);
- the collar's top is the drum's top, read from seoul_stadium_dims (a collar short of or over the drum);
- the junction runs from MOONLIGHT's deck bottom to its deck top and its floor lands on MOONLIGHT's lower floor in the
  world, read from Plan (the storey off MOONLIGHT's floor level);
- the seal sits on a main face of block 4, facing the arrival more than any other main face (a seal on a chamfer it
  can't fit, or facing away);
- no slot lies behind the seal: add() hands the seal's face to the skin with a cut covering the seal's rectangle, which
  the skin leaves as stone (kit.md piece 9), and on no other face (a seal on glass, or a stray stone patch);
- add() runs through the kit, and its checks pass.
Run from the repo root:
    python3 studio/context/tests/seoul_tower_gust_test.py
Prints PASS or FAIL per check, then ALL PASS or the failure count; exits 1 on a failure.
"""
import math
import runpy
import sys
from pathlib import Path

CONTEXT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(CONTEXT))
PLAN = runpy.run_path(str(CONTEXT / "seoul_plan.py"), run_name="notmain")
import seoul_stadium_dims as SDIM  # noqa: E402
import seoul_tower_gust as G  # noqa: E402
import seoul_towerkit_form as KF  # noqa: E402
import seoul_towerkit_skin as KSK  # noqa: E402
import seoul_towerkit_values as KV  # noqa: E402
import seoul_towers_loft as TL  # noqa: E402
import seoul_towers_sky_floor as SF  # noqa: E402
import seoul_towers_sky_values as SKY  # noqa: E402
import seoul_towers_values as TV  # noqa: E402

FAILS = []


def check(passed, message):
    print(("PASS " if passed else "FAIL ") + message)
    if not passed:
        FAILS.append(message)


def make_ctx():
    objects, constants, _ = PLAN["load_archive"]()
    return PLAN["Ctx"](objects, constants)


def check_heights():
    blocks = G.SPEC.blocks
    check(blocks[0].z0 == G.STREET, "block 1 stands on the street (z %g)" % blocks[0].z0)
    for below, above in zip(blocks, blocks[1:]):
        check(below.z0 < below.z1, "block at %g rises (top %g)" % (below.z0, below.z1))
        touches = below.z1 == above.z0
        across = (below.z1, above.z0) == G.SPEC.junction
        check(touches or across, "block at %g to %g meets the next at %g, or the junction storey lies between"
              % (below.z0, below.z1, above.z0))
    gaps = [(b.z1, a.z0) for b, a in zip(blocks, blocks[1:]) if b.z1 != a.z0]
    check(gaps == [G.SPEC.junction], "the only gap between blocks is the junction storey: %r" % gaps)


def check_turns(ctx, form):
    for k, (below, above) in enumerate(zip(form.blocks, form.blocks[1:])):
        turn = G.axis_turn(below.top, above.bottom)
        check(math.isclose(turn, G.TURN_STEP, abs_tol=G.TURN_TOL),
              "block %d turns %.3f anticlockwise on block %d (law +%g)" % (k + 2, turn, k + 1, G.TURN_STEP))
    yaw = TL.principal_yaw(list(form.blocks[0].bottom))
    tangential = G.bearing(ctx) + G.TANGENT
    off = math.fmod(yaw - tangential, TL.HALF_TURN)
    off = min(abs(off), TL.HALF_TURN - abs(off))
    check(off <= G.TURN_TOL, "block 1's long axis %.3f is tangential to the bearing (%.3f)" % (yaw, tangential))


def check_seal(ctx, form):
    sky = SF.level(ctx, G.SPEC.key, SKY.DESIGN_LEVEL_M)[0]
    sky_top = sky + SKY.BAND_H
    half = KV.SEAL_SIZE / 2
    lo, hi = G.SPEC.seal_z - half, G.SPEC.seal_z + half
    check(lo >= sky_top or hi <= sky, "the seal %g to %g clears GUST's sky floor %g to %g" % (lo, hi, sky, sky_top))
    face = G.seal_face(ctx, form)
    arrival = TL.axis_side(ctx, G.SPEC.key, TL.ALONG_AXIS)
    check(face.kind == KF.KIND_MAIN, "the seal's face is a main face (%s)" % face.kind)
    dots = [f.normal[0] * arrival[0] + f.normal[1] * arrival[1]
            for f in form.faces(form.blocks[-1]) if f.kind == KF.KIND_MAIN]
    own = face.normal[0] * arrival[0] + face.normal[1] * arrival[1]
    check(own > 0 and own == max(dots), "the seal's face faces the arrival most of block 4's main faces (cos %.3f)"
          % own)
    length = math.hypot(face.b0[0] - face.a0[0], face.b0[1] - face.a0[1])
    check(length >= KV.SEAL_SIZE, "the seal's face, %.1f wide, holds the seal (%g)" % (length, KV.SEAL_SIZE))


def check_collar_and_junction(ctx):
    drum_top = round(SDIM.DRUM_TOP / ctx.M_PER_STUD, TV.FACADE_DIGITS)
    check(G.SPEC.collar_top == drum_top, "the collar's top %g is the drum's top %g" % (G.SPEC.collar_top, drum_top))
    p = TV.CP["P"]
    street = -ctx.GROUND_Z
    want = (street + p["Z_DECK_BOT"], street + p["Z_DECK_TOP"])
    check(G.SPEC.junction == want, "the junction %r runs MOONLIGHT's deck bottom to its deck top %r"
          % (G.SPEC.junction, want))
    world = ctx.root.z + G.SPEC.junction_floor
    check(world == p["Z_LOWER"], "the junction's floor lands on world Y %g, MOONLIGHT's lower floor %g"
          % (world, p["Z_LOWER"]))


def covers(cut, rect):
    return cut[0] <= rect[0] and rect[1] <= cut[1] and cut[2] <= rect[2] and rect[3] <= cut[3]


def check_seal_cut(ctx, form):
    """Runs add() with the skin recorded: the seal's face gets a cut covering the seal, no other face one."""
    face = G.seal_face(ctx, form)
    rect = G.seal_cut(face)
    half = KV.SEAL_SIZE / 2
    width = math.hypot(face.b0[0] - face.a0[0], face.b0[1] - face.a0[1])
    check(math.isclose(rect[1] - rect[0], KV.SEAL_SIZE) and math.isclose(rect[0] + half, width / 2)
          and (rect[2], rect[3]) == (G.SPEC.seal_z - half, G.SPEC.seal_z + half),
          "the seal's cut %r is the seal's rectangle, centred on its %.1f face" % (rect, width))
    calls = []
    real = KSK.skin

    def record(sink, f, z0, z1, *, pattern, cuts=()):
        calls.append((f, tuple(cuts)))
        return real(sink, f, z0, z1, pattern=pattern, cuts=cuts)

    G.KSK.skin = record
    try:
        G.scratch(ctx, ctx.rows())
    finally:
        G.KSK.skin = real
    on_seal = [cuts for f, cuts in calls if f == face]
    check(len(on_seal) == 1 and any(covers(c, rect) for c in on_seal[0]),
          "no slot behind the seal: its face's skin is cut over the seal %r" % (rect,))
    stray = [f for f, cuts in calls if f != face and any(covers(c, rect) and c[2] > G.SPEC.junction[1] for c in cuts)]
    check(not stray, "no other face is cut at the seal (%d)" % len(stray))


def main():
    ctx = make_ctx()
    form = G.form(ctx)
    check_heights()
    check_turns(ctx, form)
    check_seal(ctx, form)
    check_collar_and_junction(ctx)
    check_seal_cut(ctx, form)
    out = G.scratch(ctx, ctx.rows())
    check(len(out.eave_lines) == len(G.SPEC.blocks), "add() gives one eave line per block (%d)" % len(out.eave_lines))
    for passed, message in G.checks(ctx):
        check(passed, message)
    centre = KF.place(ctx, G.form_at(G.ORIGIN, G.bearing(ctx)), G.bearing(ctx))
    print("INFO GUST's bearing %.3f, centre (%.1f, %.1f), %.1f from the drum's centre"
          % (G.bearing(ctx), centre[0], centre[1], math.hypot(centre[0] - ctx.root.x, centre[1] - ctx.root.y)))
    print("ALL PASS" if not FAILS else "%d FAILED" % len(FAILS))
    sys.exit(1 if FAILS else 0)


if __name__ == "__main__":
    main()
