#!/usr/bin/env python3
"""GUST's spec and composition (studio/context/seoul_tower_gust.py) on the plan core's real ctx, through the kit's real
placement, skin, junction and seal. The pieces whose bodies the kit doesn't have yet (band, cap, collar, brackets) are
recording doubles returning their documented shapes; the real skin and junction are wrapped to record their calls.
Each check names the failure it catches:
- the blocks rise and touch with no gap, the junction storey a block of its own (a gap or overlap that floats or
  z-fights a block);
- each block's long axis turns TURN_STEP anticlockwise on the one below, and the junction storey turns with block 3,
  measured on the placed outlines (a turn the wrong way, or a turn the outline drops); block 1's long axis across the
  placed bearing (long faces off the drum);
- the junction storey lies JUNCTION_INSET inside block 3 on every edge (a shell off the block below's line);
- the seal's z range clears GUST's sky floor, read from seoul_towers_sky_floor (the seal over the sky floor's glass);
- the collar's top is the drum's top, read from seoul_stadium_dims (a collar short of or over the drum);
- the junction runs from MOONLIGHT's deck bottom to its deck top and its floor lands on MOONLIGHT's lower floor in the
  world, read from Plan (the storey off MOONLIGHT's floor level);
- the seal sits on a main face of block 4, facing the arrival most (a seal on a chamfer it can't fit, or facing away);
- no slot the real skin builds lies behind the seal, and only the seal's face gets its cut (a seal on glass);
- no bracket lies under the seal's width (the director: the seal hangs as a plaque under block 4's band);
- each skin runs from the stone under it (the collar's top on block 1, CAP_T over a top cap, the foot over the
  junction) to under its band (a skin under the collar, or an end in a cap face's plane, z-fighting);
- the junction builds block 3's top band and the storey's caps, and add() builds no band or cap there (twice built);
- spec() gives the band tops, the collar and its proud solid, and the seal's cut (the face query reading GUST wrong);
- add() makes every call kit.md's composition names, the show lines are the kit's Nodes, and checks() passes.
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
import seoul_towerkit_band as KB  # noqa: E402
import seoul_towerkit_bracket as KBR  # noqa: E402
import seoul_towerkit_cap as KC  # noqa: E402
import seoul_towerkit_collar as KCO  # noqa: E402
import seoul_towerkit_form as KF  # noqa: E402
import seoul_towerkit_junction as KJ  # noqa: E402
import seoul_towerkit_skin as KSK  # noqa: E402
import seoul_towerkit_values as KV  # noqa: E402
import seoul_towers_loft as TL  # noqa: E402
import seoul_towers_sky_floor as SF  # noqa: E402
import seoul_towers_sky_values as SKY  # noqa: E402
import seoul_towers_values as TV  # noqa: E402

FAILS = []
CALLS = {}                 # piece name -> [(arguments, whether the junction made the call)], filled by the doubles
IN_JUNCTION = [False]      # set while the real junction runs, so its own band and caps are told apart


def check(passed, message):
    print(("PASS " if passed else "FAIL ") + message)
    if not passed:
        FAILS.append(message)


def make_ctx():
    objects, constants, _ = PLAN["load_archive"]()
    return PLAN["Ctx"](objects, constants)


# ---------------------------------------------------------------------------------------------------- doubles
def _record(name, value):
    CALLS.setdefault(name, []).append((value, IN_JUNCTION[0]))


def _nodes(outline, z):
    return [((p[0], p[1], z), (0.0, 0.0, 0.0)) for p in tuple(outline) + tuple(outline[:1])]


def fake_band(sink, outline, z):
    _record("band", z)
    nodes = _nodes(outline, z)
    return KB.BandOut([n[0] for n in nodes[:-1]], nodes)


def fake_cap(sink, outer, inner, z, *, soffit=False):
    _record("cap", (z, soffit))
    return []


def fake_collar(sink, outline, z0, z1, *, holes=()):
    _record("collar", (z0, z1))
    return KCO.CollarOut([], tuple(outline), [n[0] for n in _nodes(outline, z1)])


def fake_brackets(sink, piers, top_z):
    _record("brackets", (list(piers), top_z))
    return []


REAL_SKIN, REAL_JUNCTION = KSK.skin, KJ.junction


def wrapped_skin(sink, face, z0, z1, *, pattern, cuts=()):
    out = REAL_SKIN(sink, face, z0, z1, pattern=pattern, cuts=cuts)
    _record("skin", (face, tuple(cuts), z0, z1, out))
    return out


def wrapped_junction(sink, lower, upper, z0, z1):
    IN_JUNCTION[0] = True
    try:
        out = REAL_JUNCTION(sink, lower, upper, z0, z1)
    finally:
        IN_JUNCTION[0] = False
    _record("junction", (z0, z1))
    return out


DOUBLES = ((KB, "band", fake_band), (KC, "cap", fake_cap), (KCO, "collar", fake_collar),
           (KBR, "brackets", fake_brackets), (KSK, "skin", wrapped_skin), (KJ, "junction", wrapped_junction))


def install():
    for module, name, double in DOUBLES:
        setattr(module, name, double)


def gust_calls(name):
    """The calls add() made itself, not through the junction."""
    return [value for value, by_junction in CALLS.get(name, []) if not by_junction]


# ---------------------------------------------------------------------------------------------------- checks
def check_heights(form):
    j = form.blocks[G.JUNCTION]
    check((j.z0, j.z1) == G.SPEC.junction, "the junction storey is block %d, %g to %g" % (G.JUNCTION, j.z0, j.z1))
    check(form.blocks[0].z0 == G.STREET, "block 1 stands on the street (z %g)" % form.blocks[0].z0)
    for k, (below, above) in enumerate(zip(form.blocks, form.blocks[1:])):
        check(below.z0 < below.z1 and below.z1 == above.z0,
              "block %d rises %g to %g and meets block %d at %g" % (k, below.z0, below.z1, k + 1, above.z0))


def check_turns(ctx, form):
    for k, (below, above) in enumerate(zip(form.blocks, form.blocks[1:])):
        want = 0.0 if k + 1 == G.JUNCTION else G.TURN_STEP
        turn = G.axis_turn(below.top.points, above.bottom.points)
        check(math.isclose(turn, want, abs_tol=G.TURN_TOL),
              "block %d turns %.3f anticlockwise on block %d (law +%g)" % (k + 1, turn, k, want))
    yaw = TL.principal_yaw(list(form.blocks[0].bottom.points))
    tangential = G.placement(ctx)[1] + G.TANGENT
    off = math.fmod(yaw - tangential, TL.HALF_TURN)
    off = min(abs(off), TL.HALF_TURN - abs(off))
    check(off <= G.TURN_TOL, "block 1's long axis %.3f is across the bearing (%.3f)" % (yaw, tangential))
    insets = G.inset_of(form.blocks[G.JUNCTION - 1].top.points, form.blocks[G.JUNCTION].bottom.points)
    check(all(math.isclose(t, KV.JUNCTION_INSET) for t in insets),
          "the junction storey lies %.3f to %.3f inside block 3 (JUNCTION_INSET %g)"
          % (min(insets), max(insets), KV.JUNCTION_INSET))


def check_seal(ctx, form):
    sky = SF.level(ctx, G.SPEC.key, SKY.DESIGN_LEVEL_M)[0]
    sky_top = sky + SKY.BAND_H
    half = KV.SEAL_SIZE / 2
    lo, hi = G.SPEC.seal_z - half, G.SPEC.seal_z + half
    check(lo >= sky_top or hi <= sky, "the seal %g to %g clears GUST's sky floor %g to %g" % (lo, hi, sky, sky_top))
    face = G.seal_face(ctx, form)
    arrival = TL.axis_side(ctx, G.SPEC.key, TL.ALONG_AXIS)
    check(face.kind == KF.FACE_MAIN, "the seal's face is a main face (%s)" % face.kind)
    dots = [f.normal[0] * arrival[0] + f.normal[1] * arrival[1] for f in form.faces(G.TOP) if f.kind == KF.FACE_MAIN]
    own = face.normal[0] * arrival[0] + face.normal[1] * arrival[1]
    check(own > 0 and own == max(dots), "the seal's face faces the arrival most of block 4's main faces (cos %.3f)"
          % own)
    cut = G.seal_cut(face)
    s0, s1 = KF.face_span(face, cut.a, cut.b)
    width = math.dist(face.a0, face.b0)
    check(math.isclose(s1 - s0, KV.SEAL_SIZE) and math.isclose(s0 + half, width / 2) and (cut.z0, cut.z1) == (lo, hi),
          "the seal's cut spans %.1f to %.1f, %g to %g, centred on its %.1f face" % (s0, s1, cut.z0, cut.z1, width))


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


def _overlaps(a0, a1, b0, b1):
    return a0 < b1 and b0 < a1


def check_seal_skin(ctx, form, skins):
    face = G.seal_face(ctx, form)
    cut = G.seal_cut(face)
    s0, s1 = KF.face_span(face, cut.a, cut.b)
    on_seal = [(cuts, out) for f, cuts, _, _, out in skins if f == face]
    behind = [sl for _, out in on_seal for sl in out.slots
              if _overlaps(*KF.face_span(face, sl.a, sl.b), s0, s1) and _overlaps(sl.z0, sl.z1, cut.z0, cut.z1)]
    check(len(on_seal) == 1 and cut in on_seal[0][0] and not behind,
          "no slot behind the seal: its face's skin gets the seal's cut, %d slots behind it" % len(behind))
    stray = [f for f, cuts, _, _, _ in skins if f != face and cut in cuts]
    check(not stray, "no other face gets the seal's cut (%d)" % len(stray))
    piers = [p for _, out in on_seal for p in out.piers]
    under = [p for p in piers if p not in G.clear_of_seal(face, piers)]
    sent = [p for piers_sent, _ in gust_calls("brackets") for p in piers_sent]
    check(len(under) > 0 and not any(p in sent for p in under),
          "no bracket under the seal's width (%d piers left out, %d sent)" % (len(under), len(sent)))


def check_skin_ranges(form, skins):
    starts = sorted({(z0, z1) for _, _, z0, z1, _ in skins})
    expected = [(G.SPEC.collar_top, form.blocks[0].z1 - KV.BAND_H),
                (form.blocks[1].z0 + KV.CAP_T, form.blocks[1].z1 - KV.BAND_H),
                (form.blocks[2].z0 + KV.CAP_T, form.blocks[2].z1 - KV.BAND_H),
                (form.blocks[G.TOP].z0, form.blocks[G.TOP].z1 - KV.BAND_H)]
    check(starts == expected,
          "the skins run from the collar's top, CAP_T (%g) over each top cap and the junction's head, to under each "
          "band: %r" % (KV.CAP_T, starts))
    check(all(f.z0 != G.SPEC.junction[0] for f, _, _, _, _ in skins), "the junction storey gets no skin")


def check_add(ctx, form):
    CALLS.clear()
    out = G.scratch(ctx, ctx.rows())
    skins = gust_calls("skin")
    check_seal_skin(ctx, form, skins)
    check_skin_ranges(form, skins)
    bands = gust_calls("band")
    by_junction = [z for z, inside in CALLS["band"] if inside]
    check(bands == [z for z in G.band_tops() if z != G.SPEC.junction[0]] and by_junction == [G.SPEC.junction[0]],
          "GUST's bands at %r, block 3's by the junction at %r" % (bands, by_junction))
    caps = gust_calls("cap")
    tops = [z for z, soffit in caps if not soffit]
    check(tops == [form.blocks[0].z1, form.blocks[1].z1, form.top], "GUST's caps on blocks 1 and 2 and the roof %r"
          % tops)
    check(all(z not in G.SPEC.junction for z, _ in caps), "GUST builds no cap or soffit at the junction %r" % caps)
    check(gust_calls("junction") == [G.SPEC.junction] and gust_calls("collar") == [(G.STREET, G.SPEC.collar_top)],
          "one junction shell %r, one collar to %g" % (G.SPEC.junction, G.SPEC.collar_top))
    check(len(out.eave_lines) == len(G.band_tops()) and all(len(line) > 2 for line in out.eave_lines),
          "an eave line per band, the junction's included (%d)" % len(out.eave_lines))
    chamfers = sum(1 for f, _, _, _, _ in skins if f.kind == KF.FACE_CHAMFER)
    nodes = all(len(n) == 2 and len(n[0]) == 3 and len(n[1]) == 3 for line in out.chamfer_lines for n in line)
    check(len(out.chamfer_lines) == chamfers and nodes, "the skin's chamfer line Nodes, one per chamfer face (%d)"
          % len(out.chamfer_lines))


def check_spec(ctx):
    s = G.spec(ctx)
    check(s.bands == (680.0, 1340.0, G.SPEC.junction[0], s.form.top) and s.collar == (G.STREET, G.SPEC.collar_top),
          "spec: band tops %r, collar %r" % (s.bands, s.collar))
    kinds = [p.kind for p in s.proud]
    check(kinds == [KV.EDGE_COLLAR], "spec: the collar's proud solid (%r)" % kinds)
    check(G.seal_cut(G.seal_face(ctx, s.form)) in s.cuts, "spec: the seal's cut is among the spec's cuts")


def main():
    install()
    ctx = make_ctx()
    form = G.form(ctx)
    check_heights(form)
    check_turns(ctx, form)
    check_seal(ctx, form)
    check_collar_and_junction(ctx)
    check_add(ctx, form)
    check_spec(ctx)
    for passed, message in G.checks(ctx):
        check(passed, message)
    centre, bearing = G.placement(ctx)
    print("INFO GUST's bearing %.3f, centre (%.1f, %.1f), %.1f from the drum's centre"
          % (bearing, centre[0], centre[1], math.hypot(centre[0] - ctx.root.x, centre[1] - ctx.root.y)))
    print("ALL PASS" if not FAILS else "%d FAILED" % len(FAILS))
    sys.exit(1 if FAILS else 0)


if __name__ == "__main__":
    main()
