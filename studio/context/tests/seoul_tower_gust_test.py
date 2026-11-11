#!/usr/bin/env python3
"""GUST's spec and composition (studio/context/seoul_tower_gust.py) on the plan core's real ctx. The kit's piece
bodies and its placement are replaced here by recording doubles that return the kit's documented shapes (the pier
spans from seoul_towerkit_rhythm, the real rule), so the suite tests GUST's numbers and the order of its calls, not the
kit. Each check names the failure it catches:
- the blocks rise and touch with no gap, the junction storey a block of its own (a gap or overlap that floats or
  z-fights a block);
- each block's long axis turns TURN_STEP anticlockwise on the one below, and the junction storey turns with block 3,
  measured on the placed outlines (a turn the wrong way, or a turn the outline drops);
- the junction storey lies JUNCTION_INSET inside block 3 on every edge (a shell off the block below's line);
- the seal's z range clears GUST's sky floor, read from seoul_towers_sky_floor (the seal over the sky floor's glass);
- the collar's top is the drum's top, read from seoul_stadium_dims (a collar short of or over the drum);
- the junction runs from MOONLIGHT's deck bottom to its deck top and its floor lands on MOONLIGHT's lower floor in the
  world, read from Plan (the storey off MOONLIGHT's floor level);
- the seal sits on a main face of block 4, facing the arrival most (a seal on a chamfer it can't fit, or facing away);
- no slot lies behind the seal: its face's skin gets a cut covering the seal, which the skin leaves as stone, and no
  other face one (a seal on glass);
- no bracket lies under the seal's width (the director: the seal hangs as a plaque under block 4's band);
- spec() gives the band tops, the collar and a proud solid per band and the collar (the face query reading GUST
  wrong);
- each skin starts above the cap stone under its block (KC.CAP_T, read from the cap module) and stops under its band
  (a skin end in a cap face's plane, z-fighting);
- the junction storey builds block 3's top band and its own caps, so add() builds no band and no cap there (each
  built twice);
- add() makes every call kit.md's composition names, and checks() passes.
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
import seoul_towerkit_rhythm as RH  # noqa: E402
import seoul_towerkit_seal as KSE  # noqa: E402
import seoul_towerkit_skin as KSK  # noqa: E402
import seoul_towerkit_values as KV  # noqa: E402
import seoul_towers_drum_line as DL  # noqa: E402
import seoul_towers_loft as TL  # noqa: E402
import seoul_towers_sky_floor as SF  # noqa: E402
import seoul_towers_sky_values as SKY  # noqa: E402
import seoul_towers_values as TV  # noqa: E402

FAILS = []
CALLS = {}     # piece name -> [arguments], filled by the doubles


def check(passed, message):
    print(("PASS " if passed else "FAIL ") + message)
    if not passed:
        FAILS.append(message)


def make_ctx():
    objects, constants, _ = PLAN["load_archive"]()
    return PLAN["Ctx"](objects, constants)


# ---------------------------------------------------------------------------------------------------- doubles
def _closed(outline, z):
    return [(p[0], p[1], z) for p in tuple(outline) + tuple(outline[:1])]


def fake_place(ctx, form, bearing, meets):
    """On the bearing slid by the loft's pad_slide, the base clear of the drum's widest vertex (a circle bound)."""
    CALLS.setdefault("place", []).append(meets)
    turned = bearing + TL.pad_slide(ctx, G.SPEC.key)
    drum = max(math.hypot(p[0] - ctx.root.x, p[1] - ctx.root.y) for p in DL.outer_line(ctx))
    s = drum + max(math.hypot(*p) for p in form.blocks[0].bottom.points) + KV.COLLAR_PROUD
    r = math.radians(turned)
    return (ctx.root.x + s * math.cos(r), ctx.root.y + s * math.sin(r))


def fake_skin(sink, face, z0, z1, *, pattern, cuts=()):
    """Piers between the rhythm's slots on a main face (cuts ignored), none on a chamfer."""
    CALLS.setdefault("skin", []).append((face, tuple(cuts), pattern, z0, z1))
    if face.kind != KF.FACE_MAIN:
        return KSK.SkinOut([], [])
    length = math.hypot(face.b0[0] - face.a0[0], face.b0[1] - face.a0[1])
    edges = [0.0] + [s for span in RH.slots(length) for s in span] + [length]
    piers = []
    for s0, s1 in zip(edges[::2], edges[1::2]):
        t = (s0 + s1) / 2 / length
        x, y = face.a0[0] + (face.b0[0] - face.a0[0]) * t, face.a0[1] + (face.b0[1] - face.a0[1]) * t
        piers.append(KSK.Pier((x, y, z1), s1 - s0, face.normal))
    return KSK.SkinOut(piers, [])


def fake_band(sink, outline, z):
    CALLS.setdefault("band", []).append(z)
    return KB.BandOut(_closed(outline, z)[:-1], _closed(outline, z))


def fake_collar(sink, outline, z0, z1, *, holes=()):
    CALLS.setdefault("collar", []).append((z0, z1))
    return KCO.CollarOut([], tuple(outline), _closed(outline, z1))


def fake_junction(sink, lower, upper, z0, z1):
    CALLS.setdefault("junction", []).append((z0, z1))
    band = KB.BandOut(_closed(lower, z0)[:-1], _closed(lower, z0))
    return KJ.JunctionOut((), (z0, z0), (z1, z1), band, (), [])


def recorder(name):
    def record(*args, **kwargs):
        CALLS.setdefault(name, []).append((args, kwargs))
        return []
    return record


DOUBLES = ((KF, "place", fake_place), (KSK, "skin", fake_skin), (KB, "band", fake_band),
           (KCO, "collar", fake_collar), (KBR, "brackets", recorder("brackets")), (KC, "cap", recorder("cap")),
           (KJ, "junction", fake_junction), (KSE, "seal", recorder("seal")))


def install():
    for module, name, double in DOUBLES:
        setattr(module, name, double)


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
    tangential = DL.angle_of(ctx, G.placement(ctx)[0]) + G.TANGENT
    off = math.fmod(yaw - tangential, TL.HALF_TURN)
    off = min(abs(off), TL.HALF_TURN - abs(off))
    check(off <= G.TURN_TOL, "block 1's long axis %.3f is tangential to the bearing (%.3f)" % (yaw, tangential))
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
    width = math.hypot(face.b0[0] - face.a0[0], face.b0[1] - face.a0[1])
    rect = G.seal_cut(face)
    check(math.isclose(rect[1] - rect[0], KV.SEAL_SIZE) and math.isclose(rect[0] + half, width / 2)
          and (rect[2], rect[3]) == (lo, hi), "the seal's cut %r is the seal, centred on its %.1f face" % (rect, width))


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


def check_add(ctx, form):
    """add() through the doubles: the calls, the seal's cut and the brackets clear of the seal."""
    CALLS.clear()
    out = G.scratch(ctx, ctx.rows())
    skins = list(CALLS["skin"])               # before the seal's piers are re-derived below
    face = G.seal_face(ctx, form)
    rect = G.seal_cut(face)
    on_seal = [c[1] for c in skins if c[0] == face]
    check(len(on_seal) == 1 and any(covers(c, rect) for c in on_seal[0]),
          "no slot behind the seal: its face's skin is cut over the seal %r" % (rect,))
    stray = [c[0] for c in skins if c[0] != face and any(covers(cut, rect) for cut in c[1])]
    check(not stray, "no other face is cut at the seal (%d)" % len(stray))
    skinned = [c[0] for c in skins]
    check(all(f.z0 != G.SPEC.junction[0] for f in skinned), "the junction storey gets no skin (its shell is its own)")
    under = [p for f in [face] for p in fake_skin(None, face, 0, 0, pattern="").piers
             if not (G.pier_span(face, p)[1] <= rect[0] or G.pier_span(face, p)[0] >= rect[1])]
    sent = [p for (args, _) in CALLS["brackets"] for p in args[1]]
    check(len(under) > 0 and not any(p in sent for p in under),
          "no bracket under the seal's width (%d piers left out, %d sent)" % (len(under), len(sent)))
    want = [z for z in G.band_tops() if z != G.SPEC.junction[0]]
    check(CALLS["band"] == want, "a band at each block's top but block 3's, the junction's %r" % (CALLS["band"],))
    check(CALLS["junction"] == [G.SPEC.junction] and CALLS["collar"] == [(G.STREET, G.SPEC.collar_top)]
          and len(CALLS["seal"]) == 1 and CALLS["place"] == [G.MEETS],
          "one junction shell, one collar to %g, one seal, placed with the collar meeting the drum" % G.SPEC.collar_top)
    caps = [(args[3], kw.get("soffit", False)) for args, kw in CALLS["cap"]]
    tops = [z for z, soffit in caps if not soffit]
    check(tops == [680.0, 1340.0, form.top], "a cap on blocks 1 and 2 and the roof, none at the junction %r" % tops)
    check(all(z not in G.SPEC.junction for z, _ in caps), "no cap or soffit at the junction storey %r" % caps)
    starts = [(c[3], c[4]) for c in skins]
    blocks = [b for i, b in enumerate(form.blocks) if i != G.JUNCTION for _ in form.faces(i)]
    check(all(z0 == (b.z0 if b.z0 == G.STREET else b.z0 + KC.CAP_T) and z1 == b.z1 - KV.BAND_H
              for (z0, z1), b in zip(starts, blocks)) and len(starts) == len(blocks),
          "each skin runs from the cap stone below (CAP_T %g) to under its band" % KC.CAP_T)
    check(len(out.eave_lines) == len(G.band_tops()) + 1 and all(len(line) > 2 for line in out.eave_lines),
          "an eave line per band and the collar's (%d)" % len(out.eave_lines))
    chamfers = sum(1 for f in skinned if f.kind == KF.FACE_CHAMFER)
    check(len(out.chamfer_lines) == chamfers, "a line up each chamfer face (%d)" % len(out.chamfer_lines))


def check_spec(ctx):
    s = G.spec(ctx)
    check(s.bands == (680.0, 1340.0, G.SPEC.junction[0], s.form.top) and s.collar == (G.STREET, G.SPEC.collar_top),
          "spec: band tops %r, collar %r" % (s.bands, s.collar))
    kinds = [p.kind for p in s.proud]
    check(kinds.count(KV.EDGE_BAND) == len(s.bands) and kinds.count(KV.EDGE_COLLAR) == 1,
          "spec: a proud solid per band and the collar (%r)" % kinds)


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
    print("INFO GUST's bearing %.3f, centre (%.1f, %.1f) by the test's placement double"
          % (bearing, centre[0], centre[1]))
    print("ALL PASS" if not FAILS else "%d FAILED" % len(FAILS))
    sys.exit(1 if FAILS else 0)


if __name__ == "__main__":
    main()
