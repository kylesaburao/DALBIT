#!/usr/bin/env python3
"""GUST's spec and composition (studio/context/seoul_tower_gust.py) on the plan core's real ctx, through the kit's real
placement, skin, junction, seal, pilaster, band, cap, brackets and collar, each wrapped to record its calls.
Each check names the failure it catches:
- the blocks rise and touch with no gap, block 4's foot at the junction's foot (a gap or overlap that floats or
  z-fights a block, or a junction storey of its own);
- each block's long axis turns TURN_STEP anticlockwise on the one below, measured on the placed outlines (a turn the
  wrong way, or a turn the outline drops); block 1's long axis across the placed bearing (long faces off the drum);
- the seal's z range clears GUST's sky floor, read from seoul_towers_sky_floor (the seal over the sky floor's glass);
- the collar's top is the drum's top, read from seoul_stadium_dims (a collar short of or over the drum);
- the junction runs from MOONLIGHT's deck bottom to its deck top and its floor lands on MOONLIGHT's lower floor in the
  world, read from Plan (the storey off MOONLIGHT's floor level);
- the seal sits on a main face of block 4, facing the arrival most (a seal on a chamfer it can't fit, or facing away);
- no slot the real skin builds lies behind the seal, and only the seal's face gets its cut (a seal on glass);
- no bracket lies under the seal's width (the director: the seal hangs as a plaque under block 4's band);
- each skin runs from the stone under it (the collar's top on block 1, CAP_T over a top cap) to under its band (a
  skin under the collar, or an end in a cap face's plane, z-fighting);
- add() builds every block's band and cap, block 3's at the junction's foot as at every step, and no band, cap or
  ledge inside the storey (the set-in storey's ledge back);
- in the storey, block 4's skin carries the X screens (two bars per screen stretch), no part is junction glazing,
  mullion or accent, and the junction's parts are its slabs, behind block 4's glass line by more than SET, and its
  spandrels (the old storey's glazing, or a slab touching the skin);
- every skin add() runs shares one joint pitch, V.joint_pitch of GUST's joint count at V.JOINT_PITCH, and the
  joints built stay within JOINT_CAP at the narrow pitch (a skin off the tower's joint lines, or a tower over its
  joint budget);
- at JOINT_PITCH, joints_at_base (seoul_towerkit_skin.joint_count summed over GUST's skins) is the joints add()
  builds (a count missing a span, a face or a cut's face, or counting what add() doesn't build, moving the pitch);
- a skin span is graded exactly when it starts at GRADE_Z or above, and both kinds occur (block 4's reveals not
  turning BAND, or a lower block's turning);
- the real collar's built outline is the outline placement meets the drum with (a collar off its placed line);
- spec() gives the band tops, the collar and its proud solid, and the seal's cut (the face query reading GUST wrong);
- add() makes every call kit.md's composition names, the eave lines are closed rings and the show lines the kit's
  Nodes (no line count: the kit may switch a role off), and checks() passes;
- add() returns as many show lines per role as RUN_COUNTS says, and seoul_towers_kit accepts RUN_COUNTS (the
  core's build refusing GUST's lines);
- terrace_site gives one door on a main face of block 1 facing the lift side, and no slot lies behind its cut, which
  is among spec()'s cuts (glass behind the terrace door, or a door off the face);
- scratch() returns None (seoul_scratch raises TypeError on a returned value);
- rig columns 005 and 006 (the director's call), read from rig_envelopes, each stand nearest a main face of block 1
  facing the drum, and add() builds exactly one pilaster for each with the plan spec() cut (a pilaster missing, on
  the wrong face, or built where the face query doesn't cut);
- every corner of each column's shaft envelope lies at least SET inside the built stone from the collar's top to the
  shaft's top: inside the pilaster in front of the face, or inside the stone the skin leaves RECESS deep behind the
  pilaster's cut, and the pilaster's top at least SET over the shaft's (a column poking out of its pilaster's sides,
  front, back or top);
- no slot of block 1's skin lies behind a pilaster or its cap, and only the pilaster's face gets its cut (glass
  behind the stone, or a stray cut on another face);
- each pilaster stands on the collar's top: its foot at the collar's top, every corner over the collar's built
  outline, its back on block 1's face line within the face (a pilaster floating over the collar or off the face);
- site(ctx).door lies on block 1's face plane at the lobby's entrance from z 0, the lobby's entrance size, open, and
  takes no skin cut under the skin; the terrace door's cut is open (a door off the face, floating, resized, or walled);
- the collar gets two openings: the street door moved COLLAR_PROUD out along its face's normal, and the passage on
  seoul_towers_joint's axis with its inner edge on block 1 (a missing opening, or the passage on the wrong axis);
- no part add() builds lies inside the street door's opening through the collar or inside the terrace door's opening
  RECESS deep behind the face (a collar or skin that walls a door);
- base_spec reads no exporter and spec is base_spec plus the shoes' cuts (the spec -> exporters -> joints -> spec
  cycle); the face section halfway up the pilasters holds each pilaster (a pilaster missing from the proud list);
- base_spec's zones are the skin's screens (two values); columns 005 and 006 rise in the joint passage, which clears
  the deck, each CLEAR_PRIMARY off its sides and the other below DOOR_H (a column walled in, or narrowing a route).
Run from the repo root: python3 studio/context/tests/seoul_tower_gust_test.py
Prints PASS or FAIL per check, then ALL PASS or the failure count; exits 1 on a failure.
"""
import functools
import math
import runpy
import sys
from pathlib import Path

CONTEXT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(CONTEXT))
PLAN = runpy.run_path(str(CONTEXT / "seoul_plan.py"), run_name="notmain")
import seoul_rows as SR  # noqa: E402
import seoul_stadium_dims as SDIM  # noqa: E402
import seoul_tower_gust as G  # noqa: E402
import seoul_towerkit_band as KB  # noqa: E402
import seoul_towerkit_bracket as KBR  # noqa: E402
import seoul_towerkit_cap as KC  # noqa: E402
import seoul_towerkit_collar as KCO  # noqa: E402
import seoul_towerkit_fin as KFI  # noqa: E402
import seoul_towerkit_form as KF  # noqa: E402
import seoul_towerkit_junction as KJ  # noqa: E402
import seoul_towerkit_lattice as KL  # noqa: E402
import seoul_towerkit_skin as KSK  # noqa: E402
import seoul_towerkit_values as KV  # noqa: E402
import seoul_production as SPD  # noqa: E402
import seoul_towerkit_prism as KPR  # noqa: E402
import seoul_towers_kit as KT  # noqa: E402
import seoul_towers_layout as LY  # noqa: E402
import seoul_towers_roof_seat as SEAT  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402
import seoul_towers_loft as TL  # noqa: E402
import seoul_towers_sky_floor as SF  # noqa: E402
import seoul_towers_sky_values as SKY  # noqa: E402
import seoul_towers_values as TV  # noqa: E402

FAILS = []
CALLS = {}                 # piece name -> [(arguments, the piece making the call or None)], filled by the doubles
OWNER = [None]             # the kit piece running (BY_JUNCTION, BY_PILASTER), so its own bands and caps are told apart
BY_JUNCTION, BY_PILASTER, BY_PLAN = "junction", "pilaster", "plan"   # BY_PLAN: spec()'s pilaster plan
BY_COUNT = "count"         # skins on another writer than check_add's: scratch()'s
ADD_ROWS = [None]          # check_add's row writer: a piece writing into it is add()'s own
SKIN_KEYS = []             # (z0, joint_pitch, graded) of each skin add() runs


def check(passed, message):
    print(("PASS " if passed else "FAIL ") + message)
    if not passed:
        FAILS.append(message)


def make_ctx():
    objects, constants, _ = PLAN["load_archive"]()
    return PLAN["Ctx"](objects, constants)


# ---------------------------------------------------------------------------------------------------- doubles
def _record(name, value):
    CALLS.setdefault(name, []).append((value, OWNER[0]))


def _as(owner, run):
    """run() with OWNER set to owner (unless a piece already owns the calls)."""
    outer = OWNER[0]
    OWNER[0] = owner if outer is None else outer
    try:
        return run()
    finally:
        OWNER[0] = outer


def _on_add(sink):
    return ADD_ROWS[0] is not None and sink.rows is ADD_ROWS[0]


def _nodes(outline, z):
    return [((p[0], p[1], z), (0.0, 0.0, 0.0)) for p in tuple(outline) + tuple(outline[:1])]


REAL_SKIN, REAL_JUNCTION, REAL_PILASTER = KSK.skin, KJ.junction, KFI.pilaster
REAL_BAND, REAL_CAP, REAL_BRACKETS, REAL_COLLAR = KB.band, KC.cap, KBR.brackets, KCO.collar
BUILT_COLLARS = []         # each CollarOut the real collar returned
BUILT_JUNCTIONS = []       # each junction call's outline, slots and JunctionOut
BUILT_ROWS = []            # check_add's row writer, kept for the doors' checks


@functools.wraps(REAL_COLLAR)
def wrapped_collar(sink, outline, z0, z1, **kw):
    out = REAL_COLLAR(sink, outline, z0, z1, **kw)
    _record("collar", (z0, z1))
    _record("collar_openings", tuple(kw.get("openings", ())))
    BUILT_COLLARS.append(out)
    return out


@functools.wraps(REAL_BAND)
def wrapped_band(sink, shape, z, **kw):
    _record("band", z)
    return REAL_BAND(sink, shape, z, **kw)


@functools.wraps(REAL_CAP)
def wrapped_cap(sink, outer, inner, z, **kw):
    _record("cap", (z, kw.get("soffit", False)))
    return REAL_CAP(sink, outer, inner, z, **kw)


def wrapped_brackets(sink, piers, top_z):
    piers = list(piers)
    _record("brackets", (piers, top_z))
    return REAL_BRACKETS(sink, piers, top_z)


@functools.wraps(REAL_SKIN)
def wrapped_skin(sink, face, z0, z1, *, pattern, joint_pitch, graded=False, cuts=(), **kw):
    out = REAL_SKIN(sink, face, z0, z1, pattern=pattern, joint_pitch=joint_pitch, graded=graded, cuts=cuts, **kw)
    if _on_add(sink):
        SKIN_KEYS.append((z0, joint_pitch, graded))
    _as(None if _on_add(sink) else BY_COUNT, lambda: _record("skin", (face, tuple(cuts), z0, z1, out)))
    return out


@functools.wraps(REAL_JUNCTION)
def wrapped_junction(sink, outline, z0, z1, **kw):
    out = _as(BY_JUNCTION, lambda: REAL_JUNCTION(sink, outline, z0, z1, **kw))
    _record("junction", (z0, z1))
    BUILT_JUNCTIONS.append((outline, kw.get("slots", ()), out))
    return out


def wrapped_pilaster(sink, face, envelope, z0, z1):
    out = _as(BY_PILASTER if _on_add(sink) else BY_PLAN, lambda: REAL_PILASTER(sink, face, envelope, z0, z1))
    if _on_add(sink):
        _record("pilaster", (face, out))
    return out


DOUBLES = ((KB, "band", wrapped_band), (KC, "cap", wrapped_cap), (KCO, "collar", wrapped_collar),
           (KBR, "brackets", wrapped_brackets), (KSK, "skin", wrapped_skin), (KJ, "junction", wrapped_junction),
           (KFI, "pilaster", wrapped_pilaster))


def install():
    for module, name, double in DOUBLES:
        setattr(module, name, double)


def gust_calls(name):
    """The calls add() made itself, not through another piece or spec()'s plan."""
    return [value for value, owner in CALLS.get(name, []) if owner is None]


# ---------------------------------------------------------------------------------------------------- checks
def check_heights(form):
    top = form.blocks[G.TOP]
    check(top.z0 == G.SPEC.junction[0] and G.SPEC.junction[1] < top.z1,
          "block 4 starts at the junction's foot %g, the storey to %g inside it" % (top.z0, G.SPEC.junction[1]))
    check(form.blocks[0].z0 == G.STREET, "block 1 stands on the street (z %g)" % form.blocks[0].z0)
    for k, (below, above) in enumerate(zip(form.blocks, form.blocks[1:])):
        check(below.z0 < below.z1 and below.z1 == above.z0,
              "block %d rises %g to %g and meets block %d at %g" % (k, below.z0, below.z1, k + 1, above.z0))


def check_turns(ctx, form):
    for k, (below, above) in enumerate(zip(form.blocks, form.blocks[1:])):
        want = G.TURN_STEP
        turn = G.axis_turn(below.top.points, above.bottom.points)
        check(math.isclose(turn, want, abs_tol=G.TURN_TOL),
              "block %d turns %.3f anticlockwise on block %d (law +%g)" % (k + 1, turn, k, want))
    yaw = TL.principal_yaw(list(form.blocks[0].bottom.points))
    tangential = G.placement(ctx)[1] + G.TANGENT
    off = math.fmod(yaw - tangential, TL.HALF_TURN)
    off = min(abs(off), TL.HALF_TURN - abs(off))
    check(off <= G.TURN_TOL, "block 1's long axis %.3f is across the bearing (%.3f)" % (yaw, tangential))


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
                (form.blocks[G.TOP].z0 + KV.CAP_T, form.blocks[G.TOP].z1 - KV.BAND_H)]
    check(starts == expected,
          "the skins run from the collar's top and CAP_T (%g) over each top cap, block 3's at the junction's foot "
          "included, to under each band: %r" % (KV.CAP_T, starts))


def check_joints_and_grading(ctx, rows):
    s = G.spec(ctx)
    base, pitch = G.joints_at_base(s), G.joint_pitch(s)
    metas = rows.decoded()[SR.KEY_META]
    built = sum(1 for i in range(1, rows.count() + 1)
                if metas[rows.part(i)[G.PARTS_META] - 1][G.META_COMPONENT] == KSK.COMPONENT_JOINT)
    pitches = {p for _, p, _ in SKIN_KEYS}
    within = built <= KV.JOINT_CAP if pitch == KV.JOINT_PITCH else base > KV.JOINT_CAP
    check(pitches == {pitch} and pitch == KV.joint_pitch(base) and within,
          "every skin's joint pitch %r is V.joint_pitch of %d joints at JOINT_PITCH (%g), %d joints built, JOINT_CAP %d"
          % (sorted(pitches), base, KV.JOINT_PITCH, built, KV.JOINT_CAP))
    check(pitch != KV.JOINT_PITCH or built == base,
          "joints_at_base %d is the %d joints add() built at pitch %g (checked at JOINT_PITCH %g)"
          % (base, built, pitch, KV.JOINT_PITCH))
    graded = [g for _, _, g in SKIN_KEYS]
    check(all(g == (z0 >= G.GRADE_Z) for z0, _, g in SKIN_KEYS) and any(graded) and not all(graded),
          "the skins from GRADE_Z %g up are graded (%d of %d)" % (G.GRADE_Z, sum(graded), len(graded)))


def _z_extent(rows, i):
    zs = [c[2] for c in rows.corners(i)]
    return min(zs), max(zs)


def check_junction(form, rows):
    """The storey inside block 4: the X screens, no old glazing, the slabs behind the glass line."""
    if len(BUILT_JUNCTIONS) != 1:
        check(False, "one junction built (%d)" % len(BUILT_JUNCTIONS))
        return
    outline, slots, out = BUILT_JUNCTIONS[0]
    j0, j1 = G.SPEC.junction
    check(outline == form.blocks[G.TOP].bottom.points, "the junction takes block 4's outline")
    metas = rows.decoded()[SR.KEY_META]
    comp = {i: metas[rows.part(i)[G.PARTS_META] - 1][G.META_COMPONENT] for i in range(1, rows.count() + 1)}
    own = set(out.parts)
    stray = [i for i in own if comp[i] not in (KJ.ROLE_SLAB, KJ.ROLE_SPANDREL)]
    check(not stray and len(out.spandrels) > 0, "the junction builds only slabs and spandrels (%d parts, %d other)"
          % (len(own), len(stray)))
    storey = [x for x in slots if j0 <= x.z0 and x.z1 <= j1]
    lattice = [i for i, c in comp.items() if c == KV.PIECE_LATTICE and j0 <= _z_extent(rows, i)[0]
               and _z_extent(rows, i)[1] <= j1]
    bars = len(KL.bars(KV.PATTERN_X, 1.0, 1.0))
    check(len(storey) > 0 and len(lattice) == bars * len(storey),
          "block 4's skin carries the X screens in the storey: %d bars for %d screen stretches" % (len(lattice),
                                                                                                len(storey)))
    line = KV.GLASS_SET + KV.GLASS_T + KJ.SET
    slabs = [i for i in own if comp[i] == KJ.ROLE_SLAB]
    sides = [(outline[k], KF.edge_normal(outline[k], outline[(k + 1) % len(outline)])) for k in range(len(outline))]
    worst = max((c[0] - a[0]) * n[0] + (c[1] - a[1]) * n[1] for i in slabs for c in rows.corners(i) for a, n in sides)
    check(len(slabs) > 0 and worst <= -line, "the slabs sit behind block 4's glass line by more than SET (%.3f in, "
          "the line %.3f)" % (-worst, line))
    print("INFO the junction's parts: %d (%d slabs, %d spandrels)" % (len(own), len(slabs), len(out.spandrels)))


def check_add(ctx, form):
    CALLS.clear()
    SKIN_KEYS.clear()
    BUILT_COLLARS.clear()
    BUILT_JUNCTIONS.clear()
    rows = ctx.rows()
    model = rows.model(G.SPEC.key, stream=SR.STREAM_PERSISTENT)
    ADD_ROWS[0] = rows
    out = G.add(ctx, rows, TR.HouseIds(), model, SR.STREAM_PERSISTENT)
    ADD_ROWS[0] = None
    BUILT_ROWS[:] = [rows]
    counts = out.counts
    print("INFO GUST's parts from the sink: %d, %s"
          % (sum(counts.values()), ", ".join("%s %d" % kv for kv in sorted(counts.items()))))
    check_joints_and_grading(ctx, rows)
    meets = KF.meeting_outlines(form, KF.MEETS_COLLAR)
    built = BUILT_COLLARS[0].outline if len(BUILT_COLLARS) == 1 else ()
    off = max((math.dist(p, q) for p, q in zip(built, meets[0])), default=math.inf)
    check(len(meets) == 1 and len(built) == len(meets[0]) and off <= TV.SET,
          "the built collar's outline is the one placement meets the drum with (corners %.4f apart, SET %g)"
          % (off, TV.SET))
    skins = gust_calls("skin")
    check_seal_skin(ctx, form, skins)
    check_skin_ranges(form, skins)
    bands = gust_calls("band")
    j0, j1 = G.SPEC.junction
    check(bands == list(G.band_tops()) and j0 in bands and all(owner is None for _, owner in CALLS["band"]),
          "GUST builds every band itself, block 3's at the junction's foot %g: %r" % (j0, bands))
    caps = gust_calls("cap")
    tops = [z for z, soffit in caps if not soffit]
    check(tops == [b.z1 for b in form.blocks[:-1]] + [form.top],
          "GUST's caps on blocks 1 to 3 (block 3's at the junction's foot) and the roof %r" % tops)
    inside = [z for z in bands + [z for z, _ in caps] if j0 < z <= j1]
    check(not inside, "no band, cap or ledge inside the storey %g to %g: %r" % (j0, j1, inside))
    check(gust_calls("junction") == [G.SPEC.junction] and gust_calls("collar") == [(G.STREET, G.SPEC.collar_top)],
          "one junction %r, one collar to %g" % (G.SPEC.junction, G.SPEC.collar_top))
    check_junction(form, rows)
    rings = all(len(line) > 2 and line[0] == line[-1] for line in out.eave_lines)
    nodes = all(len(n) == 2 and len(n[0]) == 3 and len(n[1]) == 3
                for line in out.eave_lines + out.chamfer_lines for n in line)
    check(rings and nodes, "the eave lines are closed rings and every show line is the kit's Nodes")
    got = {KV.SHOW_EAVE: len(out.eave_lines), KV.SHOW_CHAMFER: len(out.chamfer_lines)}
    check(got == G.RUN_COUNTS and KT.run_counts(G.SPEC.key) == G.RUN_COUNTS,
          "add's show lines by role %r are RUN_COUNTS %r, which seoul_towers_kit accepts" % (got, G.RUN_COUNTS))
    return out, skins


# ---------------------------------------------------------------------------------------------------- the pilasters
def _frame(face):
    """The face's line at its foot: its start, its unit direction and its outward unit normal."""
    a, b = face.a0, face.b0
    length = math.dist(a, b)
    u = ((b[0] - a[0]) / length, (b[1] - a[1]) / length)
    return a, u, KF.edge_normal(a, b)


def _local(face, p):
    """p as (along the face, out of the face) from the face's foot line."""
    a, u, n = _frame(face)
    d = (p[0] - a[0], p[1] - a[1])
    return d[0] * u[0] + d[1] * u[1], d[0] * n[0] + d[1] * n[1]


def _inside_convex(outline, p):
    """The least depth of p inside a convex CCW outline (negative: outside)."""
    n = len(outline)
    return min(-_local_edge(outline[k], outline[(k + 1) % n], p) for k in range(n))


def _local_edge(a, b, p):
    nx, ny = KF.edge_normal(a, b)
    return (p[0] - a[0]) * nx + (p[1] - a[1]) * ny


def check_pilaster_columns(ctx, form, out):
    columns = G.housed_columns(ctx)
    check([c.id for c in columns] == ["rigging.portal_column.005", "rigging.portal_column.006"],
          "GUST houses rig columns 005 and 006 (%r)" % [c.id for c in columns])
    drum = (ctx.root.x, ctx.root.y)
    plans = G.pilasters(ctx, form)
    for p in plans:
        face = form.faces(0)[p.face]
        mid = ((face.a0[0] + face.b0[0]) / 2, (face.a0[1] + face.b0[1]) / 2)
        toward = (drum[0] - mid[0]) * face.normal[0] + (drum[1] - mid[1]) * face.normal[1]
        check(face.kind == KF.FACE_MAIN and toward > 0, "%s's pilaster on block 1's main face %d, facing the drum"
              % (p.column.id, p.face))
    built = gust_calls("pilaster")
    caps = [z for z, owner in CALLS.get("cap", []) if owner == BY_PILASTER]
    check(len(caps) == len(built), "each built pilaster caps itself (%d caps)" % len(caps))
    check(len(built) == len(columns) == len(out.pilasters), "one pilaster per housed column (%d built)" % len(built))
    spec_cuts = G.spec(ctx).cuts
    for p, (face, b) in zip(plans, built):
        check(face == form.faces(0)[p.face] and b.outline == p.plan.outline and b.cut == p.plan.cut
              and b.top == p.plan.top and G.pilaster_cut(b) in spec_cuts,
              "%s's built pilaster is the plan spec() cuts to its top %g" % (p.column.id, b.top))
    return plans, built


def check_housed(ctx, plans, built):
    for p, (face, b) in zip(plans, built):
        along = [_local(face, q)[0] for q in b.outline]
        front = max(_local(face, q)[1] for q in b.outline)
        s0, s1 = min(along), max(along)
        depths = []
        for q in p.column.envelope:
            s, d = _local(face, q)
            depths.append(min(s - s0, s1 - s, front - d, d + KSK.RECESS))
        least = min(depths)
        top = b.top - p.column.top
        check(least >= TV.SET and top >= TV.SET and p.z0 == G.SPEC.collar_top,
              "%s lies %.3f inside its pilaster and the stone behind its cut (SET %g), its top %.3f under the "
              "pilaster's, from the collar's top %g" % (p.column.id, least, TV.SET, top, p.z0))


def check_no_slot_behind(form, built, skins):
    for face, b in built:
        cut = G.pilaster_cut(b)
        s0, s1 = KF.face_span(face, cut.a, cut.b)
        on_face = [(cuts, sk) for f, cuts, _, _, sk in skins if f == face]
        behind = [sl for _, sk in on_face for sl in sk.slots
                  if _overlaps(*KF.face_span(face, sl.a, sl.b), s0, s1) and _overlaps(sl.z0, sl.z1, cut.z0, b.top)]
        stray = [f for f, cuts, _, _, _ in skins if f != face and cut in cuts]
        check(len(on_face) == 1 and cut in on_face[0][0] and not behind and not stray,
              "no slot behind the pilaster and its cap at %.1f to %.1f, z %g to %g on its face (%d), no other face "
              "gets its cut (%d)" % (s0, s1, cut.z0, b.top, len(behind), len(stray)))


def check_on_collar(form, built):
    collar = KF.meeting_outlines(form, KF.MEETS_COLLAR)
    for face, b in built:
        over = min(max(_inside_convex(o, q) for o in collar) for q in b.outline)
        backs = [_local(face, q) for q in b.outline if abs(_local(face, q)[1]) <= TV.SET]
        length = math.dist(face.a0, face.b0)
        on_face = len(backs) == 2 and all(0 <= s <= length for s, _ in backs)
        check(b.cut.z0 == G.SPEC.collar_top and over >= 0 and on_face,
              "the pilaster stands on the collar's top %g (foot %g), %.3f inside the collar's outline, its back on "
              "block 1's face" % (G.SPEC.collar_top, b.cut.z0, over))


def check_terrace(ctx, form, skins):
    site = G.terrace_site(ctx)
    faces = form.faces(0)
    door = site.doors[0] if len(site.doors) == 1 else None
    k = min(range(len(faces)), key=lambda j: abs(_local(faces[j], door.at)[1])) if door is not None else -1
    along, out = _local(faces[k], door.at) if door is not None else (math.nan, math.nan)
    check(door is not None and faces[k].kind == KF.FACE_MAIN and abs(out) <= TV.SET
          and 0 <= along <= math.dist(faces[k].a0, faces[k].b0) and site.lift_side in (1, -1)
          and faces[k].normal[0] * site.lift_side > 0,
          "terrace_site: one door on block 1's main face %d, %.2f along it, facing its lift side %r"
          % (k, along, site.lift_side))
    if door is None:
        return
    cut = G.door_cut(faces[k], door)
    s0, s1 = KF.face_span(faces[k], cut.a, cut.b)
    on_face = [(cuts, sk) for f, cuts, _, _, sk in skins if f == faces[k]]
    behind = [sl for _, sk in on_face for sl in sk.slots
              if _overlaps(*KF.face_span(faces[k], sl.a, sl.b), s0, s1) and _overlaps(sl.z0, sl.z1, cut.z0, cut.z1)]
    check(cut in G.spec(ctx).cuts and len(on_face) == 1 and cut in on_face[0][0] and not behind
          and cut.z0 == G.SPEC.collar_top,
          "no slot behind the terrace door's cut at %.1f to %.1f, z %g to %g, in spec's cuts (%d behind)"
          % (s0, s1, cut.z0, cut.z1, len(behind)))


def check_spec(ctx):
    s = G.spec(ctx)
    check(s.bands == (680.0, 1340.0, G.SPEC.junction[0], s.form.top) and s.collar == (G.STREET, G.SPEC.collar_top),
          "spec: band tops %r, collar %r" % (s.bands, s.collar))
    kinds = [p.kind for p in s.proud]
    check(kinds == [KV.EDGE_COLLAR] + [KV.EDGE_FIN] * len(G.HOUSED_COLUMNS),
          "spec: the collar's proud solid and one EDGE_FIN per pilaster (%r)" % kinds)
    check(G.seal_cut(G.seal_face(ctx, s.form)) in s.cuts, "spec: the seal's cut is among the spec's cuts")


# ---------------------------------------------------------------------------------------------------- the doors
def _box(face, s0, s1, d0, d1):
    """The plan rectangle over s0..s1 along face's line at its foot and d0..d1 out along its normal."""
    a, u, n = _frame(face)
    return [(a[0] + u[0] * s + n[0] * d, a[1] + u[1] * s + n[1] * d) for s, d in ((s0, d0), (s1, d0), (s1, d1),
                                                                                    (s0, d1))]


def _parts_in(rows, poly, z0, z1):
    """add()'s parts whose plan hull overlaps poly by more than a sliver and whose heights overlap z0..z1 by more than
    SET: each part's corners (seoul_rows.corners), as seoul_stadium_joints reads a section's solids."""
    import seoul_stadium_checks as SC
    import seoul_stadium_drum_checks as DC
    import seoul_stadium_geom as GEOM

    found = []
    for p in range(1, rows.count() + 1):
        pts = SR.corners(rows.part(p))
        lo, hi = min(q[2] for q in pts), max(q[2] for q in pts)
        if min(hi, z1) - max(lo, z0) <= TV.SET:
            continue
        hull = DC.hull([(q[0], q[1]) for q in pts])
        if len(hull) >= 3 and GEOM.polygon_area(GEOM.clip_convex(poly, hull)) > SC.SLIVER_AREA:
            found.append(p)
    return found


def check_site(ctx, form):
    """site(ctx).door: on block 1's face plane at the lobby's entrance, from the street, the lobby's entrance size,
    open; no skin cut for it (catches a door off the face, floating, off the lobby's axis or resized)."""
    import seoul_tower_gust_interior as GI
    import seoul_towers_layout as LY

    st = G.site(ctx)
    door, entrance = st.door, GI.interior(ctx).lobby.entrance
    face = form.faces(0)[st.face]
    sa, da = _local(face, door.a)
    sb, db = _local(face, door.b)
    mid = ((door.a[0] + door.b[0]) / 2, (door.a[1] + door.b[1]) / 2)
    check(st.face == entrance.face and max(abs(da), abs(db)) <= TV.SET and 0 <= sa < sb <= math.dist(face.a0, face.b0)
          and door.z0 == G.STREET and math.dist(mid, entrance.point) <= TV.SET,
          "site: the street door on block 1's face %d plane (off it %.4f, %.4f), a before b (%.2f, %.2f), from z %g, "
          "at the lobby's entrance (%.4f off)" % (st.face, da, db, sa, sb, door.z0, math.dist(mid, entrance.point)))
    check(math.isclose(sb - sa, LY.ENTRANCE_W) and math.isclose(door.z1 - door.z0, LY.DOOR_H + LY.FIN2_W)
          and door.kind == KV.CUT_OPEN,
          "site: the street door %.2f by %.2f, the lobby's entrance (ENTRANCE_W by DOOR_H + FIN2_W), kind %s"
          % (sb - sa, door.z1 - door.z0, door.kind))
    s = G.spec(ctx)
    check(door.z1 <= G.skin_range(form, 0)[0] and door not in s.cuts,
          "the street door's head %g under block 1's skin from %g: no skin cut" % (door.z1, G.skin_range(form, 0)[0]))
    site, faces = G.terrace_site(ctx), form.faces(0)
    k = min(range(len(faces)), key=lambda j: abs(_local(faces[j], site.doors[0].at)[1]))
    terrace = G.door_cut(faces[k], site.doors[0])
    check(terrace.kind == KV.CUT_OPEN and terrace in s.cuts,
          "the terrace door's cut is open (%s) and among spec's cuts, so the skin leaves it clear" % terrace.kind)


def check_collar_openings(ctx, form):
    """The collar gets the street door pushed COLLAR_PROUD out along its face's normal and b3's joint passage, lined up
    with seoul_towers_joint's opening (catches a missing opening, a door left on the shaft's face, or the passage on
    another axis than the joint's, such as GUST's own gallery instead of its pad's)."""
    import seoul_towers_drum_line as DL
    import seoul_towers_joint as TJ
    import seoul_towers_roof_seat as RS

    got = [o for o, owner in CALLS.get("collar_openings", []) if owner is None]
    openings = got[0] if len(got) > 0 else ()   # check_add's add(), the first collar since it cleared CALLS
    check(len(openings) == 2, "the collar gets two openings (%d)" % len(openings))
    if len(openings) != 2:
        return
    street, passage = openings
    st = G.site(ctx)
    n = form.faces(0)[st.face].normal
    want = [(p[0] + n[0] * KV.COLLAR_PROUD, p[1] + n[1] * KV.COLLAR_PROUD) for p in (st.door.a, st.door.b)]
    off = max(math.dist(p, q) for p, q in zip((street.a, street.b), want))
    check(off <= TV.SET and (street.z0, street.z1) == (st.door.z0, st.door.z1),
          "the collar's street opening is the door moved COLLAR_PROUD %g out (%.4f off)" % (KV.COLLAR_PROUD, off))
    edges = TJ.joint(ctx, RS.NAME_EN[G.SPEC.key])[TJ.J_OPENING][TJ.O_EDGES]

    def bisector(p, q):
        a, b = DL.angle_of(ctx, p), DL.angle_of(ctx, q)
        return a + DL.wrap(b - a) / 2

    turn = abs(DL.wrap(bisector(passage.face_a, passage.face_b) - bisector(*edges)))
    faces = form.faces(0)
    on_face = max(min(abs(_local(f, p)[1]) for f in faces if 0 <= _local(f, p)[0] <= math.dist(f.a0, f.b0))
                  for p in (passage.shaft_a, passage.shaft_b))
    check(turn <= G.TURN_TOL and on_face <= TV.SET and passage.z0 == G.STREET
          and math.isclose(passage.z1, G.SPEC.collar_top, abs_tol=TV.SET),
          "the passage's axis lies %.5f degrees off seoul_towers_joint's opening, its inner edge on block 1 (%.4f off), "
          "z %g to %g" % (turn, on_face, passage.z0, passage.z1))


def check_doors_clear(ctx, form):
    """No part add() builds lies inside the street door's opening through the collar, or inside the terrace door's
    opening behind block 1's face to the skin's reveal depth RECESS, inside its reveals (catches a collar or skin that
    walls a door: a stone cut, a dropped opening, a slot left in it)."""
    rows = BUILT_ROWS[0]
    st = G.site(ctx)
    face = form.faces(0)[st.face]
    s0, s1 = sorted(_local(face, p)[0] for p in (st.door.a, st.door.b))
    e = TV.SET
    street = _parts_in(rows, _box(face, s0 + e, s1 - e, -KSK.RECESS + e, KV.COLLAR_PROUD - e), st.door.z0 + e,
                       st.door.z1 - e)
    check(not street, "no part inside the street door's opening through the collar (%d: %r)"
          % (len(street), street[:5]))
    site, faces = G.terrace_site(ctx), form.faces(0)
    k = min(range(len(faces)), key=lambda j: abs(_local(faces[j], site.doors[0].at)[1]))
    cut = G.door_cut(faces[k], site.doors[0])
    t0, t1 = sorted(_local(faces[k], p)[0] for p in (cut.a, cut.b))
    inset = KSK.REVEAL_W + e
    terrace = _parts_in(rows, _box(faces[k], t0 + inset, t1 - inset, -KSK.RECESS + e, -e), cut.z0 + e, cut.z1 - e)
    check(not terrace, "no part inside the terrace door's opening, RECESS %g deep behind the face (%d: %r)"
          % (KSK.RECESS, len(terrace), terrace[:5]))


def check_base_spec(ctx):
    """base_spec never reads the exporters (the forks' and the roof seat's face_cuts), and spec is base_spec plus
    exactly their cuts (catches the cycle spec -> exporters -> joints -> spec through the face query's cuts=False
    path, or an exported cut missing from spec or leaking into base_spec)."""
    def refuse(_ctx):
        raise AssertionError("base_spec read an exporter")

    real = G.FORKS.face_cuts, G.SEAT.face_cuts
    G.FORKS.face_cuts, G.SEAT.face_cuts = refuse, refuse
    try:
        base, why = G.base_spec(ctx), ""
    except AssertionError as e:
        base, why = None, str(e)
    finally:
        G.FORKS.face_cuts, G.SEAT.face_cuts = real
    check(base is not None, "base_spec reads no exporter %s" % why)
    if base is None:
        return
    full = G.spec(ctx)
    same = [(q.kind, q.z0, q.z1) for q in full.proud] == [(q.kind, q.z0, q.z1) for q in base.proud]
    check(full.cuts == base.cuts + tuple(G.shoe_cuts(ctx)) and same,
          "spec is base_spec plus the shoes' cuts (%d own, %d in all)" % (len(base.cuts), len(full.cuts)))


def check_zones(ctx):
    """base_spec carries zones(): the junction storey, keeping every KEEP_EVERY-th pier; the skin's screens are those
    zones with their heights and keep_every (catches the face query and the skin reading two values)."""
    base = G.base_spec(ctx)
    zones = G.zones()
    check(base.zones == zones and [(z.z0, z.z1, z.keep_every) for z in zones] == [G.SPEC.junction + (G.KEEP_EVERY,)],
          "base_spec's zones are zones(), the junction storey keeping one pier in %d (%r)" % (G.KEEP_EVERY, zones))
    screens = G.screens(base)
    check([(s.z0, s.z1, s.keep_every) for s in screens] == [(z.z0, z.z1, z.keep_every) for z in base.zones]
          and all((s.pattern, s.role) == (G.JUNCTION_PATTERN, G.JUNCTION_ROLE) for s in screens),
          "the skin's screens are the spec's zones in GUST's pattern and role (%r)" % (screens,))


def _segment_gap(p, a, b):
    """p's distance to the segment a b."""
    ab = (b[0] - a[0], b[1] - a[1])
    t = max(0.0, min(1.0, ((p[0] - a[0]) * ab[0] + (p[1] - a[1]) * ab[1]) / (ab[0] ** 2 + ab[1] ** 2)))
    return math.dist(p, (a[0] + ab[0] * t, a[1] + ab[1] * t))


def _outline_gap(p, q):
    """The least distance between two outlines that don't overlap: corner to edge, both ways."""
    def to_edges(points, outline):
        n = len(outline)
        return min(_segment_gap(c, outline[k], outline[(k + 1) % n]) for c in points for k in range(n))

    return min(to_edges(p, q), to_edges(q, p))


def _walk_envelopes(ctx, form, passage):
    """Each housed column's envelopes standing below DOOR_H over the passage's floor (the shaft and its foot), each
    the part in front of its pilaster's face (G.in_front), by column id."""
    columns = {c.id: c for c in G.housed_columns(ctx)}
    out = {cid: [] for cid in columns}
    for e in SPD.rig_envelopes(ctx):
        cid = e[SEAT.ENV_ID]
        z0, z1 = SEAT.box_z(e)
        if cid in columns and z0 < passage.z0 + LY.DOOR_H and z1 > passage.z0:
            face = form.faces(0)[G.pilaster_face(form, columns[cid])]
            out[cid].append(G.in_front(face, tuple(SEAT.box_rect(e))))
    return out


def check_passage_columns(ctx, form):
    """Rig columns 005 and 006 rise inside the joint passage, which reaches the collar's top and so clears the deck
    round them; in plan each column (its shaft and foot below DOOR_H) leaves CLEAR_PRIMARY to the nearer side of the
    passage, and the two columns stand CLEAR_PRIMARY apart (catches a column through a whole deck, or one narrowing
    the passage under the towers' primary route)."""
    passage = G.joint_opening(ctx, form)
    quad = KPR.ccw((passage.face_a, passage.face_b, passage.shaft_b, passage.shaft_a))
    for column in G.housed_columns(ctx):
        envelope = G.in_front(form.faces(0)[G.pilaster_face(form, column)], column.envelope)
        depth = min(_inside_convex(quad, p) for p in envelope)
        check(depth > 0 and math.isclose(passage.z1, G.SPEC.collar_top, abs_tol=TV.SET),
              "%s rises inside the joint passage (%.2f in), which clears the deck to the collar's top %g"
              % (column.id, depth, passage.z1))
    walks = _walk_envelopes(ctx, form, passage)
    sides = ((passage.face_a, passage.shaft_a), (passage.face_b, passage.shaft_b))
    for cid, envelopes in walks.items():
        gap = min(min(_segment_gap(p, a, b) for env in envelopes for p in env) for a, b in sides)
        check(len(envelopes) > 0 and gap >= LY.CLEAR_PRIMARY,
              "%s (%d envelopes below DOOR_H %g) leaves %.2f to the passage's nearer side (CLEAR_PRIMARY %g)"
              % (cid, len(envelopes), LY.DOOR_H, gap, LY.CLEAR_PRIMARY))
    first, second = walks.values()
    apart = min(_outline_gap(p, q) for p in first for q in second)
    check(apart >= LY.CLEAR_PRIMARY, "the two columns stand %.2f apart in the passage (CLEAR_PRIMARY %g)"
          % (apart, LY.CLEAR_PRIMARY))


def check_pilaster_section(ctx, form):
    """The face query's section halfway up the lower pilaster holds each pilaster's footprint: its middle inside the
    stone and every corner within SET of it (catches a pilaster missing from spec's proud list, so the roof's edge
    and deck would run through it)."""
    import seoul_towerkit_face as FQ

    plans = G.pilasters(ctx, form)
    z = (G.SPEC.collar_top + min(p.plan.top for p in plans)) / 2
    section = FQ.face_section(G.spec(ctx), z)
    for p in plans:
        pts = p.plan.outline
        mid = (sum(q[0] for q in pts) / len(pts), sum(q[1] for q in pts) / len(pts))
        worst = max(FQ.section_distance(section, q) for q in pts)
        check(FQ.section_distance(section, mid) < 0 and worst <= TV.SET,
              "the face section at z %.1f holds %s's pilaster (its corners at most %.4f outside, SET %g)"
              % (z, p.column.id, worst, TV.SET))


def main():
    install()
    ctx = make_ctx()
    form = G.form(ctx)
    check_heights(form)
    check_turns(ctx, form)
    check_seal(ctx, form)
    check_collar_and_junction(ctx)
    out, skins = check_add(ctx, form)
    plans, built = check_pilaster_columns(ctx, form, out)
    check_housed(ctx, plans, built)
    check_no_slot_behind(form, built, skins)
    check_on_collar(form, built)
    check_terrace(ctx, form, skins)
    check(G.scratch(ctx, ctx.rows()) is None, "scratch returns None (seoul_scratch's harness takes no value)")
    check_spec(ctx)
    for passed, message in G.checks(ctx):
        check(passed, message)
    check_site(ctx, form)
    check_collar_openings(ctx, form)
    check_doors_clear(ctx, form)
    check_base_spec(ctx)
    check_pilaster_section(ctx, form)
    check_zones(ctx)
    check_passage_columns(ctx, form)
    centre, bearing = G.placement(ctx)
    print("INFO GUST's bearing %.3f, centre (%.1f, %.1f), %.1f from the drum's centre"
          % (bearing, centre[0], centre[1], math.hypot(centre[0] - ctx.root.x, centre[1] - ctx.root.y)))
    print("ALL PASS" if not FAILS else "%d FAILED" % len(FAILS))
    sys.exit(1 if FAILS else 0)


if __name__ == "__main__":
    main()
