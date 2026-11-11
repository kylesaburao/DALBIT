#!/usr/bin/env python3
"""하늘문 SKY GATE (studio/context/seoul_tower_skygate.py) on the plan core's real ctx: the form's sections (one block at
500, two legs at 2,000, the lintel at 2,600), the opening's width and its axis on the drum's centre measured from the
legs' facing edges, the legs' outer faces flush with the slab's, the placement on the slid pad with the collar meeting
the drum's joint line, the bands on the banded block tops and the lintel's foot (none on the legs), the street door
and the cuts' kinds, the seal's face on the arrival side and its cut, the tower module contract (seoul_towers_kit:
Cuts, callable Proud outlines, RUN_COUNTS against add's lines, base_spec), every finish add() writes a values role, the
pilasters round rig columns 004 and 003 and their proud stone, the piers' courses (FIN on the legs and the lintel,
STONE on block 0), the terrace's door and its open cut, and the sky floor's level in the lintel. Run from the repo root:
    python3 studio/context/tests/seoul_tower_skygate_test.py
Prints PASS or FAIL per check, then ALL PASS or the failure count; exits 1 on a failure.
"""
import dataclasses
import math
import runpy
import sys
from pathlib import Path

CONTEXT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(CONTEXT))
PLAN = runpy.run_path(str(CONTEXT / "seoul_plan.py"), run_name="notmain")
import seoul_rows as SR  # noqa: E402
import seoul_stadium_dims as SDIM  # noqa: E402
import seoul_tower_skygate as SG  # noqa: E402
import seoul_towerkit_collar as CL  # noqa: E402
import seoul_towerkit_face as FQ  # noqa: E402
import seoul_towerkit_fin as FN  # noqa: E402
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_spec as SP  # noqa: E402
import seoul_towerkit_values as V  # noqa: E402
import seoul_towers_drum_line as DL  # noqa: E402
import seoul_towers_kit as KT  # noqa: E402
import seoul_towers_layout as TLY  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402

ONE_BLOCK_Z, LEGS_Z, LINTEL_Z = 500.0, 2000.0, 2600.0   # the brief's sample heights: block 0, the legs, the lintel
FACING_DEG = 0.5        # degrees: the opening's axis against the drum's centre (the brief's tolerance)
ON_LINE = 1e-6          # studs: a leg's vertex on the slab's edge line, a width against the brief's (float only)
PARALLEL = 1e-9         # the sine of the angle between two edges taken as parallel (float only)
BEARING_DEG = 1e-6      # degrees: the centre on its placement bearing (float only)
# studs: how far the pilaster's sides must stand proud of the shaft's face for the bronze tie from NEEDLE to land on
# its side (b3's tie probe, brief 60's later answers: "about 11.3"); b3's tie module isn't on this base to read it from
TIE_SIDE_REACH = 11.3
PARTS_FINISH = SR.FIELDS[SR.KEY_PARTS].index("finish")
PARTS_AT = tuple(SR.FIELDS[SR.KEY_PARTS].index(k) for k in ("cx", "cy", "cz"))
# every finish a values role names (seoul_towerkit_values: the palette's roles, the shared finishes, the accent metal)
ROLES = set(V.FINISHES) | {V.PLINTH, V.STONE, V.FIN, V.BAND, V.SOFFIT, V.JOINT, V.accent_metal(SG.KEY)}

RESULTS = []


def check(ok, msg):
    RESULTS.append(ok)
    print(("PASS " if ok else "FAIL ") + msg)


def make_ctx():
    objects, constants, _ = PLAN["load_archive"]()
    return PLAN["Ctx"](objects, constants)


def _sub(a, b):
    return (a[0] - b[0], a[1] - b[1])


def _cross(a, b):
    return a[0] * b[1] - a[1] * b[0]


def _dot(a, b):
    return a[0] * b[0] + a[1] * b[1]


def _edges(outline):
    n = len(outline)
    return [(outline[i], outline[(i + 1) % n]) for i in range(n)]


def _on_line(p, a, b):
    """The distance from p to the line through a and b."""
    d = _sub(b, a)
    return abs(_cross(d, _sub(p, a))) / math.hypot(*d)


def _facing_edges(leg_a, leg_b):
    """Each leg's edge facing the other leg: its outward normal points most toward the other leg's vertex mean."""
    out = []
    for mine, other in ((leg_a, leg_b), (leg_b, leg_a)):
        mid = (sum(p[0] for p in other) / len(other), sum(p[1] for p in other) / len(other))
        out.append(max(_edges(mine), key=lambda e: _dot(F.edge_normal(*e), _sub(mid, e[0]))))
    return out


def test_sections(ts):
    """Catches a form whose blocks overlap or leave a gap at the brief's heights (a lost leg, a lintel too low)."""
    for z, want in ((ONE_BLOCK_Z, 1), (LEGS_Z, 2), (LINTEL_Z, 1)):
        got = len(ts.form.outlines_at(z))
        check(got == want, "%d outline(s) at %.0f (%d)" % (want, z, got))
    bad = [m for ok, m in F.checks(ts.form) if not ok]
    check(len(bad) == 0, "the kit's form checks pass %s" % bad)


def test_opening(ctx, ts):
    """Catches an opening of the wrong width, legs that aren't parallel, or an opening that misses the drum's centre
    (measured from the legs' facing edges, not the module's own numbers)."""
    a, b = (tuple(o) for o in ts.form.outlines_at(LEGS_Z))
    ea, eb = _facing_edges(a, b)
    da, db = _sub(ea[1], ea[0]), _sub(eb[1], eb[0])
    sin = abs(_cross(da, db)) / (math.hypot(*da) * math.hypot(*db))
    check(sin <= PARALLEL, "the legs' facing edges are parallel (sine %.2e)" % sin)
    width = _on_line(eb[0], *ea)
    check(abs(width - SG.OPENING_W) <= ON_LINE, "the opening is %.4f wide (brief %.1f)" % (width, SG.OPENING_W))
    mid = ((ea[0][0] + ea[1][0] + eb[0][0] + eb[1][0]) / 4, (ea[0][1] + ea[1][1] + eb[0][1] + eb[1][1]) / 4)
    to_root = _sub((ctx.root.x, ctx.root.y), mid)
    off = math.degrees(math.asin(min(1.0, abs(_cross(da, to_root)) / (math.hypot(*da) * math.hypot(*to_root)))))
    check(off <= FACING_DEG, "the opening's axis is %.4f deg off the drum's centre (at most %.1f)" % (off, FACING_DEG))


def test_flush(ts):
    """Catches legs built narrower, wider or re-chamfered: every leg edge but its facing edge lies on one of the
    540x375 slab's edges, and each leg's width across the opening's direction is the slab's less the opening, halved."""
    slab = ts.form.blocks[SG.BLOCK_SLAB].bottom.points
    legs = [tuple(o) for o in ts.form.outlines_at(LEGS_Z)]
    facing = _facing_edges(*legs)
    for k, leg in enumerate(legs):
        outer = [e for e in _edges(leg) if e != facing[k]]
        worst = max(min(max(_on_line(p, *s) for p in e) for s in _edges(slab)
                        if abs(_cross(_sub(e[1], e[0]), _sub(s[1], s[0]))) <= PARALLEL * math.dist(*e) * math.dist(*s))
                    for e in outer)
        check(worst <= ON_LINE, "leg %d's outer faces lie on the slab's faces (worst %.2e)" % (k, worst))
        d = _sub(facing[k][1], facing[k][0])
        across = (-d[1] / math.hypot(*d), d[0] / math.hypot(*d))
        span = [_dot(p, across) for p in leg]
        want = (SG.SLAB_W - SG.OPENING_W) / 2
        check(abs(max(span) - min(span) - want) <= ON_LINE,
              "leg %d is %.4f across (the slab less the opening, halved: %.2f)" % (k, max(span) - min(span), want))


def test_placement(ctx, ts):
    """Catches a tower off its slid pad's bearing, standing clear of the drum's joint line or crossing it, or a collar
    not to the drum's top."""
    c, bearing = SG.placement(ctx)
    root = (ctx.root.x, ctx.root.y)
    radius = math.dist(c, root)
    want = F.bearing(ctx, SG.KEY, radius)
    check(abs(DL.wrap(bearing - want)) <= math.degrees(F.PLACE_TOL / radius) + BEARING_DEG,
          "the placement bearing %.4f is the slid pad's at its radius (%.4f)" % (bearing, want))
    on = math.degrees(math.atan2(c[1] - root[1], c[0] - root[0]))
    check(abs(DL.wrap(on - bearing)) <= BEARING_DEG, "the centre (%.3f, %.3f) is on that bearing" % c)
    collar = [p for p in ts.proud if p.kind == V.EDGE_COLLAR]
    check(len(collar) == 1 and ts.collar == (collar[0].z0, collar[0].z1),
          "one collar proud solid, on the spec's collar")
    check(ts.collar[1] == ctx.studs(SDIM.DRUM_TOP), "the collar's top is the drum's (%.2f)" % ts.collar[1])
    line, need = F.meeting_line(ctx)
    gap = DL.clearance(list(collar[0].outlines(ts.collar[0])[0]), line)
    check(need < gap <= need + F.PLACE_TOL, "the collar meets the drum's joint line: %.6f off it" % gap)


def test_bands(ts):
    """Catches a band off a banded block top, a band on the legs (their inner faces are the opening's sides), the
    lintel's foot band missing or round another shape, a skin running into a band, or brackets on the opening's
    sides."""
    lintel = ts.form.blocks[SG.BLOCK_LINTEL]
    foot = SG.LINTEL_FOOT + V.BAND_H
    tops = sorted({ts.form.blocks[i].z1 for i in SG.BANDED} | {foot})
    check(list(ts.bands) == tops, "a band on each banded block's top and the lintel's foot %s"
          % [round(z, 3) for z in ts.bands])
    check(SG.rings(ts.form, foot) == [lintel.bottom] and SG.rings(ts.form, SG.LINTEL_FOOT) == [],
          "one band round the lintel's foot outline, its top at %.0f, none round the legs" % foot)
    spans = {i: (z0, z1) for i, z0, z1 in SG.skin_spans(ts)}
    ends = [spans[i][1] for i in SG.LEGS]
    check(ends == [SG.LINTEL_FOOT] * len(SG.LEGS), "the legs' skins run to the lintel's foot %s" % ends)
    start = spans[SG.BLOCK_LINTEL][0]
    check(start == foot, "the lintel's skin starts on its foot band (%.2f)" % start)
    sides = [sum(1 for f in ts.form.faces(i) if SG.opening_side(ts.form, i, f)) for i in SG.LEGS]
    check(sides == [1] * len(SG.LEGS), "one opening side per leg, no brackets on it %s" % sides)


def test_door(ctx, ts):
    """Catches a street door the lobby can't read (site(ctx).door not a Cut), of another width than the lobby's
    entrance, off block 0's face that turns most from the drum, too near the face's ends for its leaves, not from the
    street to the collar's head, or missing from the spec's cuts."""
    door = SG.site(ctx).door
    check(isinstance(door, SP.Cut), "site(ctx).door is a Cut")
    width = math.dist(door.a, door.b)
    check(abs(width - TLY.ENTRANCE_W) <= ON_LINE, "the door is %.4f wide (ENTRANCE_W %.1f)" % (width, TLY.ENTRANCE_W))
    root = (ctx.root.x, ctx.root.y)
    centre = SG.placement(ctx)[0]
    away = _sub(centre, root)
    face = max((f for f in ts.form.faces(SG.BLOCK_BASE) if f.kind == F.FACE_MAIN), key=lambda f: _dot(f.normal, away))
    worst = max(_on_line(p, face.a0, face.b0) for p in (door.a, door.b))
    check(worst <= ON_LINE, "the door lies on block 0's face turned most from the drum (%.2e)" % worst)
    mid = ((door.a[0] + door.b[0]) / 2, (door.a[1] + door.b[1]) / 2)
    room = min(math.dist(mid, face.a0), math.dist(mid, face.b0))
    check(room >= TLY.ENTRANCE_W,
          "the door's middle stands %.2f from its face's ends (ENTRANCE_W for its leaves)" % room)
    head = ts.collar[1] - CL.HEAD_H
    check(door.z0 == ts.collar[0] and door.z1 == head,
          "the door runs from the street to the collar's head (%.2f to %.2f)" % (door.z0, door.z1))
    check(door in ts.cuts, "the door is one of the spec's cuts")
    check(door.kind == V.CUT_OPEN, "the door is an open cut")


def test_kinds(ctx, ts):
    """Catches the seal's or a pilaster's cut left open (the skin would build nothing there), or the joint
    opening's shaft edge as stone."""
    fm = ts.form
    stone = [SG.seal_cut(SG.seal_face(ctx, fm))] + [SG.pilaster_cut(p.plan) for p in SG.pilasters(ctx, fm)]
    check(all(c in ts.cuts and c.kind == V.CUT_STONE for c in stone), "the seal's and the pilasters' cuts are stone")
    quad = SG.site(ctx).joint
    joint = [c for c in ts.cuts if (c.a, c.b) == (quad.shaft_a, quad.shaft_b)]
    check(len(joint) == 1 and joint[0].kind == V.CUT_OPEN, "the joint opening's shaft edge is an open cut")
    base = SG.base_spec(ctx)
    check(base.cuts == ts.cuts, "base_spec carries the spec's own cuts (SKY GATE takes no exported ones)")


def test_seal(ctx, ts):
    """Catches the seal on the far leg, on a face turned from the arrival, too narrow for it, or off its height."""
    face = SG.seal_face(ctx, ts.form)
    toward = SG.arrival(ctx)
    lean = math.degrees(math.acos(_dot(face.normal, toward)))
    check(_dot(face.normal, toward) > 0, "the seal's face leans %.1f deg from the arrival" % lean)
    far = ts.form.blocks[SG.BLOCK_LEG_FAR].bottom.points
    near = ts.form.blocks[SG.BLOCK_LEG_ARRIVAL].bottom.points
    mean = [sum(_dot(p, toward) for p in leg) / len(leg) for leg in (near, far)]
    check(mean[0] > mean[1], "the seal's leg is the arrival-side one")
    check(math.dist(face.a0, face.b0) >= V.SEAL_SIZE, "the seal's face holds SEAL_SIZE")
    half = V.SEAL_SIZE / 2
    cuts = FQ.cuts_on(ts, SG.BLOCK_LEG_ARRIVAL, face.index, SG.SEAL_Z - half, SG.SEAL_Z + half)
    check(len(cuts) == 1 and cuts[0].z0 < SG.SEAL_Z - half and SG.SEAL_Z + half < cuts[0].z1,
          "the skin's cut on the seal's face surrounds the seal at %.0f" % SG.SEAL_Z)


def test_contract(ctx, ts):
    """Catches a spec the core can't read: a Cut not of (a, b, z0, z1), a Proud whose outlines isn't callable, a spec
    the core's registry refuses, or RUN_COUNTS naming other roles."""
    fields = [f.name for f in dataclasses.fields(SP.Cut)]
    check(all(isinstance(c, SP.Cut) for c in ts.cuts) and fields == ["a", "b", "z0", "z1", "kind"],
          "%d cuts, each a Cut%s" % (len(ts.cuts), tuple(fields)))
    check(all(callable(p.outlines) and len(p.outlines(p.z0)) > 0 for p in ts.proud),
          "every Proud's outlines is a callable giving outlines")
    core = KT.spec(ctx, SG.KEY)
    check(core is not None and core.key == SG.KEY and len(KT.collar_outline(core)) > 0,
          "the core reads SKY GATE's spec and its collar outline")
    check(KT.run_counts(SG.KEY) == SG.RUN_COUNTS, "RUN_COUNTS names each kit show role %r" % SG.RUN_COUNTS)


def test_add(ctx):
    """Catches add() lines that disagree with RUN_COUNTS, a part in a finish no values role names, or the pilaster in
    another finish than FIN."""
    rows = SR.RowWriter()
    out = SG.add(ctx, rows, TR.HouseIds(), 0, SR.STREAM_PERSISTENT)
    print("INFO parts by piece %s (%d)" % (out.counts, sum(out.counts.values())))
    lines = KT.show_lines(out)
    got = {role: len(lines[role]) for role in V.SHOW_ROLES}
    check(got == SG.RUN_COUNTS, "add's show lines by role %r are RUN_COUNTS" % got)
    used = {rows.part(p)[PARTS_FINISH] for p in range(1, rows.count() + 1)}
    check(used <= ROLES, "every finish add() writes is a values role (others: %s)" % sorted(used - ROLES))
    check(V.FIN in used, "the pilaster writes FIN")
    return rows


def _mean(outline):
    return (sum(p[0] for p in outline) / len(outline), sum(p[1] for p in outline) / len(outline))


def _block_of(ts, spans, at):
    """The block whose skin span holds the part's height; of blocks sharing it (the legs), the one whose outline's
    vertex mean is nearest the part's plan point."""
    held = [i for i, z0, z1 in spans if z0 <= at[2] <= z1]
    return min(held, key=lambda i: math.dist(at[:2], _mean(ts.form.blocks[i].bottom.points)), default=None)


def test_piers(rows, ts):
    """Catches the legs' or the lintel's pier courses in another finish than FIN, or block 0's in another than STONE:
    the finishes of the skin's slot parts (its Meta component the piece itself: the courses, heads, sills, fills and
    the slots' screens) by the block whose span holds them, FIN among each leg's and the lintel's, block 0's STONE and
    no FIN."""
    metas = rows.decoded()[SR.KEY_META]
    spans = SG.skin_spans(ts)
    finishes = {}
    for p in range(1, rows.count() + 1):
        part = rows.part(p)
        meta = part[SG.PARTS_META]
        if meta == 0 or metas[meta - 1][SG.META_COMPONENT] != V.PIECE_SLOT:
            continue
        block = _block_of(ts, spans, tuple(part[k] for k in PARTS_AT))
        finishes.setdefault(block, set()).add(part[PARTS_FINISH])
    fin = SG.LEGS + (SG.BLOCK_LINTEL,)
    base = finishes.get(SG.BLOCK_BASE, set())
    check(all(V.FIN in finishes.get(i, set()) for i in fin) and V.STONE in base and V.FIN not in base,
          "the legs' and lintel's pier courses are %s, block 0's %s (by block: %s)"
          % (V.FIN, V.STONE, {i: sorted(f) for i, f in sorted(finishes.items(), key=lambda kv: str(kv[0]))}))


def test_pilaster(ctx, ts):
    """Catches a housed column without its pilaster, the tie's pilaster (004's) too shallow for the tie to land on its
    side, a pilaster off the collar's top or short of its column, or its cut or proud stone missing from the spec."""
    pils = SG.pilasters(ctx, ts.form)
    fins = [q for q in ts.proud if q.kind == V.EDGE_FIN]
    check(len(pils) == len(SG.HOUSED_IDS) == len(fins), "one pilaster and one EDGE_FIN proud solid per housed column %s"
          % (SG.HOUSED_IDS,))
    tie = pils[0]   # HOUSED_IDS' first, 004: the bronze tie from NEEDLE lands on its side
    a, b = FN.face_line(tie.face, tie.face.z0)
    n = F.edge_normal(a, b)
    depth = min(_dot(_sub(q, a), n) for q in tie.plan.outline[:2])
    check(depth >= TIE_SIDE_REACH, "004's pilaster's sides stand %.3f proud of the shaft's face (the tie needs %.1f)"
          % (depth, TIE_SIDE_REACH))
    for cid, p in zip(SG.HOUSED_IDS, pils):
        column = SG.housed_column(ctx, cid)
        check(p.z0 == ts.collar[1] and p.z1 == column.top + V.PILASTER_COVER,
              "%s's pilaster runs from the collar's top %.2f to the column's top + PILASTER_COVER %.2f"
              % (cid, p.z0, p.z1))
        cut = SG.pilaster_cut(p.plan)
        check(cut in ts.cuts and cut.z1 == p.plan.top, "%s's pilaster's cut, to its cap's top, is in the spec's cuts"
              % cid)
        check(any((q.z0, q.z1) == (p.z0, p.plan.top) and q.outlines(p.z0) == [tuple(p.plan.outline)] for q in fins),
              "%s's pilaster is an EDGE_FIN proud solid, its plan's outline from %.2f to its cap's top" % (cid, p.z0))


def test_terrace(ctx, ts):
    """Catches a terrace door off block 0's main faces at the collar's top (on a chamfer no open cut builds), or its
    cut missing, stone, narrower than the door or not from the collar's top."""
    site = SG.terrace_site(ctx)
    face = ts.form.outlines_at(ts.collar[1])[0]
    door = site.doors[0]
    mains = [f for f in ts.form.faces(SG.BLOCK_BASE) if f.kind == F.FACE_MAIN]
    worst = min(_on_line(door.at, f.a0, f.b0) for f in mains)
    check(len(site.doors) == 1 and worst <= ON_LINE,
          "the terrace's door stands on a main face of block 0 (%.2e)" % worst)
    cut = SG.site(ctx).terrace
    on = max(min(_on_line(p, *e) for e in _edges(face)) for p in (cut.a, cut.b))
    check(cut in ts.cuts and cut.kind == V.CUT_OPEN and on <= ON_LINE,
          "the terrace door's open cut is in the spec's cuts, on block 0's face (%.2e)" % on)
    check(math.dist(cut.a, cut.b) > door.width and cut.z0 == ts.collar[1] and cut.z1 > cut.z0,
          "the cut spans the door (%.2f over %.2f) from the collar's top %.2f" % (math.dist(cut.a, cut.b), door.width,
                                                                                cut.z0))


def test_sky(ctx, ts):
    """Catches a sky floor off the lintel: its slab not standing on the lintel's foot, or its floor at or over the
    top."""
    import seoul_towers_sky_values as SKV

    z = SG.sky_z(ctx)
    check(z - SKV.SLAB_T == SG.LINTEL_FOOT and z < ts.form.top,
          "the sky floor's slab stands on the lintel's foot %.0f, its floor at %.2f under the top %.2f"
          % (SG.LINTEL_FOOT, z, ts.form.top))


def main():
    ctx = make_ctx()
    ts = SG.spec(ctx)
    print("INFO placement %s top %.3f" % (SG.placement(ctx), SG.top(ctx)))
    test_sections(ts)
    test_opening(ctx, ts)
    test_flush(ts)
    test_placement(ctx, ts)
    test_bands(ts)
    test_door(ctx, ts)
    test_kinds(ctx, ts)
    test_seal(ctx, ts)
    test_contract(ctx, ts)
    rows = test_add(ctx)
    test_piers(rows, ts)
    test_pilaster(ctx, ts)
    test_terrace(ctx, ts)
    test_sky(ctx, ts)
    failed = RESULTS.count(False)
    print("ALL PASS" if failed == 0 else "%d FAILED" % failed)
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
