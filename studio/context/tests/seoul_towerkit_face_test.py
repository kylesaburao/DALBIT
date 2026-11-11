#!/usr/bin/env python3
"""The shared tower kit's face query (studio/context/seoul_towerkit_face.py) on fake specs built from
seoul_towerkit_form.chamfered blocks (no tower module needed): the rhythm on a face, the frustum rule, a collar's
union, two legs, the signed distance, both cut modes, the z range and a tower module's loading.
Run from the repo root:
    python3 studio/context/tests/seoul_towerkit_face_test.py
Prints PASS or FAIL per check, then ALL PASS or the failure count; exits 1 on a failure.
"""
from __future__ import annotations

import math
import sys
import tempfile
from pathlib import Path

CONTEXT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(CONTEXT))
import seoul_towerkit_face as FACE  # noqa: E402
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_rhythm as R  # noqa: E402
import seoul_towerkit_spec as SP  # noqa: E402
import seoul_towerkit_values as V  # noqa: E402

# Test data (a fake tower, not a Kit value): the brief's 560 x 430 block, GUST's 15% chamfer, a tall shaft.
W, D, CHAMFER, H = 560.0, 430.0, 0.15, 900.0
CENTRE = (1000.0, -500.0)
MID = H / 2
COLLAR_TOP = H / 4      # a collar's top inside the block (the brief's example is the drum's top)
TAPER = 0.8             # the tapering block's top as a share of its bottom
TOL = 1e-6

fails = 0


def check(ok: bool, label: str) -> None:
    global fails
    print(("PASS " if ok else "FAIL ") + label)
    if not ok:
        fails += 1


def block(centre=CENTRE, w=W, d=D, top_share=1.0, z0=0.0, z1=H) -> F.Block:
    return F.Block(F.chamfered(centre, w, d, CHAMFER, 0.0), F.chamfered(centre, w * top_share, d * top_share,
                                                                         CHAMFER, 0.0), z0, z1)


def spec(blocks, proud=(), cuts=(), bands=()) -> SP.TowerSpec:
    return SP.TowerSpec(V.TOWER_GUST, F.Form(tuple(blocks)), tuple(bands), V.PATTERN_BITSAL, None, tuple(proud),
                        tuple(cuts))


def offset(outline: F.Outline, by: float) -> F.Outline:
    """outline (CCW, convex) pushed out by `by`, mitred."""
    n = len(outline)
    lines = []
    for i in range(n):
        a, b = outline[i], outline[(i + 1) % n]
        nx, ny = F.edge_normal(a, b)
        lines.append(((a[0] + nx * by, a[1] + ny * by), (b[0] - a[0], b[1] - a[1])))
    out = []
    for i in range(n):
        (p, r), (q, s) = lines[i - 1], lines[i]
        t = ((q[0] - p[0]) * s[1] - (q[1] - p[1]) * s[0]) / (r[0] * s[1] - r[1] * s[0])
        out.append((p[0] + r[0] * t, p[1] + r[1] * t))
    return tuple(out)


def recess_on(section: FACE.FaceSection, a: F.Point2, b: F.Point2) -> list[tuple[float, float]]:
    """The recess stretches lying on segment a -> b, as spans from a."""
    u = ((b[0] - a[0]) / math.dist(a, b), (b[1] - a[1]) / math.dist(a, b))
    on = [e for e in section.edges if e.kind == FACE.EDGE_RECESS
          and all(FACE._seg_dist(q, a, b) < TOL for q in (e.a, e.b))]
    return sorted(((e.a[0] - a[0]) * u[0] + (e.a[1] - a[1]) * u[1], (e.b[0] - a[0]) * u[0] + (e.b[1] - a[1]) * u[1])
                  for e in on)


def same_spans(xs, ys) -> bool:
    return len(xs) == len(ys) and all(abs(x0 - y0) < TOL and abs(x1 - y1) < TOL for (x0, x1), (y0, y1) in zip(xs, ys))


def same_outline(xs: F.Outline, ys: F.Outline) -> bool:
    return len(xs) == len(ys) and all(min(math.dist(p, q) for q in ys) < TOL for p in xs)


def main_faces(b: F.Block, z: float):
    sh = b.shape_at(z)
    n = len(sh.points)
    return [(i, sh.points[i], sh.points[(i + 1) % n]) for i in range(n) if sh.kinds[i] == F.FACE_MAIN]


# --- the rhythm on a prism: every main face's recess stretches are rhythm.slots of its length, each GLASS_SET deep
# (catches a slot run that isn't centred, a pier/slot swap, or a lost stretch)
prism = spec([block()])
sec = FACE.face_section(prism, MID)
b0 = prism.form.blocks[0]
check(len(sec.outlines) == 1 and len(sec.outlines[0]) == len(b0.bottom.points), "a prism's section is its outline")
check(all(same_spans(recess_on(sec, a, b), R.slots(math.dist(a, b))) for _, a, b in main_faces(b0, MID)),
      "each main face's recess stretches match rhythm.slots exactly")
check(all(e.depth == V.GLASS_SET for e in sec.edges if e.kind == FACE.EDGE_RECESS)
      and all(e.depth == 0 for e in sec.edges if e.kind != FACE.EDGE_RECESS), "recess depth GLASS_SET, else 0")
chamfers = [(a, b) for i, a, b in [(i, p, b0.bottom.points[(i + 1) % 8]) for i, p in enumerate(b0.bottom.points)]
            if b0.bottom.kinds[i] == F.FACE_CHAMFER]
check(all(any(e.kind == FACE.EDGE_STONE and math.dist(e.a, a) < TOL and math.dist(e.b, b) < TOL for e in sec.edges)
          for a, b in chamfers), "each chamfer face is one stone edge")
check(all(abs(math.hypot(*e.normal) - 1) < TOL for e in sec.edges), "every edge has a unit normal")

# --- the frustum rule: within a band span the slot count comes from the narrower end and slots keep SLOT_W; the
# run stays centred (catches a count read at z, which makes slots appear mid-span, or stretched slots)
taper = spec([block(top_share=TAPER)], bands=(MID,))
tb = taper.form.blocks[0]
lo, hi = FACE.span_at(taper, 0, MID / 2)
check((lo, hi) == (0.0, MID - V.BAND_H), "span_at: a band's bottom (its top - BAND_H) ends the span below it")
check(FACE.span_at(taper, 0, MID - V.BAND_H / 2) == (MID - V.BAND_H, MID)
      and FACE.span_at(taper, 0, MID + 1) == (MID, H), "span_at: the band is a span, its top starts the next")
fi, a, b = main_faces(tb, 0.0)[0]
narrow = math.dist(*[tb.outline_at(hi)[k % 8] for k in (fi, fi + 1)])
for z in (0.0, MID / 2, MID - V.BAND_H - 1):
    got = FACE.slots_at(taper, 0, fi, z)
    pts = tb.outline_at(z)
    length = math.dist(pts[fi], pts[(fi + 1) % 8])
    check(len(got) == len(R.slots(narrow)) and all(abs(s1 - s0 - V.SLOT_W) < TOL for s0, s1 in got)
          and abs(got[0][0] - (length - got[-1][1])) < TOL,
          "frustum at z %.0f: %d slots from the narrower end, SLOT_W wide, centred" % (z, len(got)))

# --- a collar: below its top the section is the offset outline, all collar; above it the shaft's own face
# (catches a union that keeps hidden shaft edges or drops the collar)
collar = SP.Proud(V.EDGE_COLLAR, 0.0, COLLAR_TOP, lambda z: [offset(b0.outline_at(z), V.COLLAR_PROUD)])
cs = spec([block()], proud=[collar])
below, above = FACE.face_section(cs, COLLAR_TOP / 2), FACE.face_section(cs, COLLAR_TOP + 1)
check(len(below.outlines) == 1 and same_outline(below.outlines[0], offset(b0.outline_at(0.0), V.COLLAR_PROUD))
      and all(e.kind == FACE.EDGE_COLLAR and e.depth == 0 for e in below.edges),
      "below the collar's top the outline is the offset outline, every edge collar")
check(len(above.outlines) == 1 and same_outline(above.outlines[0], b0.outline_at(0.0))
      and not any(e.kind == FACE.EDGE_COLLAR for e in above.edges), "above the collar's top it isn't")

# --- a band proud on one face's middle: the union is non-convex, band edges outside, the hidden slots gone
# (catches a union that keeps edges inside another solid or loses the step)
fi0, a0, c0 = main_faces(b0, MID)[0]
n0 = F.edge_normal(a0, c0)
m0 = ((a0[0] + c0[0]) / 2, (a0[1] + c0[1]) / 2)
u0 = ((c0[0] - a0[0]) / math.dist(a0, c0), (c0[1] - a0[1]) / math.dist(a0, c0))
half = R.PITCH


def strip(z: float) -> list[F.Outline]:
    def at(s, out):
        return (m0[0] + u0[0] * s + n0[0] * out, m0[1] + u0[1] * s + n0[1] * out)
    return [(at(-half, V.BAND_PROUD), at(half, V.BAND_PROUD), at(half, -V.BAND_PROUD), at(-half, -V.BAND_PROUD))]


bs = spec([block()], proud=[SP.Proud(V.EDGE_BAND, MID - V.BAND_H, MID + V.BAND_H, strip)])
bsec = FACE.face_section(bs, MID)
band_edges = [e for e in bsec.edges if e.kind == FACE.EDGE_BAND]
check(len(bsec.outlines) == 1 and len(bsec.outlines[0]) == len(b0.bottom.points) + 4 and len(band_edges) == 3,
      "a band strip adds a step: three band edges, four more corners")
check(not any(e.kind == FACE.EDGE_RECESS and FACE._seg_dist(e.a, a0, c0) < TOL
              and abs((e.a[0] - m0[0]) * u0[0] + (e.a[1] - m0[1]) * u0[1]) < half - TOL
              for e in bsec.edges), "no recess edge survives under the band")

# --- spec.bands: from a band's top - BAND_H to its top the section is the outline pushed out BAND_PROUD, every edge
# band; at its top it isn't (catches bands read as bottoms, the eave tips read, or the band left out)
banded = spec([block()], bands=(MID,))
inband, atop = FACE.face_section(banded, MID - V.BAND_H), FACE.face_section(banded, MID)
check(len(inband.outlines) == 1 and same_outline(inband.outlines[0], offset(b0.outline_at(0.0), V.BAND_PROUD))
      and all(e.kind == FACE.EDGE_BAND and e.depth == 0 for e in inband.edges),
      "inside a band the outline is pushed out BAND_PROUD, every edge band")
check(same_outline(atop.outlines[0], b0.outline_at(0.0)) and not any(e.kind == FACE.EDGE_BAND for e in atop.edges),
      "at the band's top the shaft's own face")
check(same_outline(FACE.face_section(banded, MID - V.BAND_H - 1).outlines[0], b0.outline_at(0.0)),
      "under the band's bottom the shaft's own face")

# --- two side-by-side blocks (SKY GATE's legs) give two outlines (catches a chain that joins them)
legs = spec([block(centre=(CENTRE[0] - W, CENTRE[1])), block(centre=(CENTRE[0] + W, CENTRE[1]))])
check(len(FACE.face_section(legs, MID).outlines) == 2, "two side-by-side blocks give two outlines")
check(len(FACE.face_section(legs, H).outlines) == 2, "the top z is valid")

# --- the signed distance, through solid_distance with the module lookup replaced by the fake spec
real_tower_spec = FACE.tower_spec
FACE.tower_spec = lambda ctx, key: prism   # type: ignore[assignment]
try:
    slot0 = FACE.slots_at(prism, 0, fi0, MID)[0]
    centre_s = (slot0[0] + slot0[1]) / 2

    def on_face(s: float, back: float) -> tuple[float, float, float]:
        return (a0[0] + u0[0] * s - n0[0] * back, a0[1] + u0[1] * s - n0[1] * back, MID)

    sd = lambda p: FACE.solid_distance(None, V.TOWER_GUST, p)  # noqa: E731
    check(sd((CENTRE[0], CENTRE[1], MID)) < 0, "negative at the centre")
    check(abs(sd(on_face(slot0[0] / 2, 0.0))) < TOL, "0 on a pier face")
    check(abs(sd(on_face(centre_s, V.GLASS_SET))) < TOL, "0 on a slot's glass line, GLASS_SET behind the pier plane")
    check(V.GLASS_SET / 2 < V.SLOT_W / 2 and abs(sd(on_face(centre_s, V.GLASS_SET / 2)) - V.GLASS_SET / 2) < TOL,
          "in a slot's pocket, positive: the distance to the glass line")
    check(sd(on_face(centre_s, V.GLASS_SET + 1)) < 0, "behind the glass line, inside")
    check(abs(sd(on_face(centre_s, 0.0)) - min(V.GLASS_SET, V.SLOT_W / 2)) < TOL,
          "at a slot's mouth: the nearer of the glass line and the jambs")
finally:
    FACE.tower_spec = real_tower_spec   # type: ignore[assignment]

# --- cuts: cuts=True turns every slot a cut overlaps to stone; cuts=False ignores them (catches cuts applied to the
# wrong face, a partly overlapped slot left open, or cuts leaking into placement)
designed = FACE.slots_at(prism, 0, fi0, MID)
k = len(designed) // 2
cut_a = (a0[0] + u0[0] * (designed[k][1] - 1), a0[1] + u0[1] * (designed[k][1] - 1))
cut_b = (a0[0] + u0[0] * (designed[k + 1][0] + 1), a0[1] + u0[1] * (designed[k + 1][0] + 1))
cut = SP.Cut(cut_a, cut_b, MID - 1, MID + 1)
cut_spec = spec([block()], cuts=[cut])
with_cuts = FACE.slots_at(cut_spec, 0, fi0, MID)
check(same_spans(FACE.slots_at(cut_spec, 0, fi0, MID, cuts=False), designed), "cuts=False: the designed slots")
check(same_spans(with_cuts, designed[:k] + designed[k + 2:]), "cuts=True: both slots the cut overlaps are stone")
check(all(same_spans(FACE.slots_at(cut_spec, 0, i, MID), FACE.slots_at(prism, 0, i, MID))
          for i, _, _ in main_faces(b0, MID) if i != fi0), "the cut touches only its own face")
check(same_spans(recess_on(FACE.face_section(cut_spec, MID), a0, c0), with_cuts)
      and same_spans(recess_on(FACE.face_section(cut_spec, MID, cuts=False), a0, c0), designed),
      "face_section follows slots_at in both modes")
check(same_spans(FACE.slots_at(cut_spec, 0, fi0, MID + 2), designed), "a cut holds only its own heights")
FACE.tower_spec = lambda ctx, key: cut_spec   # type: ignore[assignment]
try:
    s_cut = (designed[k][0] + designed[k][1]) / 2
    glass = (a0[0] + u0[0] * s_cut - n0[0] * V.GLASS_SET, a0[1] + u0[1] * s_cut - n0[1] * V.GLASS_SET, MID)
    check(abs(FACE.solid_distance(None, V.TOWER_GUST, glass, cuts=False)) < TOL
          and FACE.solid_distance(None, V.TOWER_GUST, glass, cuts=True) < 0,
          "solid_distance: a cut slot's glass line is the surface with cuts=False, inside stone with cuts=True")
finally:
    FACE.tower_spec = real_tower_spec   # type: ignore[assignment]

# --- open cuts: cuts=True reads an open cut's stretch, snapped out to whole slots and piers, as one EDGE_RECESS
# SLOT_RECESS deep (the skin's pocket depth), its slots gone; cuts=False ignores it (catches an open cut read as stone,
# a stretch not snapped out, or the wrong depth)
open_lo, open_hi = designed[k - 1][1] + 1, designed[k + 1][1] - 1     # from inside a pier to inside a slot
open_cut = SP.Cut((a0[0] + u0[0] * open_lo, a0[1] + u0[1] * open_lo),
                  (a0[0] + u0[0] * open_hi, a0[1] + u0[1] * open_hi), MID - 1, MID + 1, V.CUT_OPEN)
open_spec = spec([block()], cuts=[open_cut])
snapped = (designed[k - 1][1], designed[k + 1][1])
open_sec = FACE.face_section(open_spec, MID)
deep = [e for e in open_sec.edges if e.kind == FACE.EDGE_RECESS and e.depth == V.SLOT_RECESS]
check(same_spans(recess_on(open_sec, a0, c0), designed[:k] + [snapped] + designed[k + 2:]) and len(deep) == 1,
      "cuts=True: an open cut is one recess SLOT_RECESS deep over the whole slots and piers it overlaps")
check(same_spans(FACE.slots_at(open_spec, 0, fi0, MID), designed[:k] + designed[k + 2:])
      and same_spans(recess_on(FACE.face_section(open_spec, MID, cuts=False), a0, c0), designed),
      "an open cut drops the slots it overlaps; cuts=False ignores it")

# --- the z range (catches a query below the street or over the top answering silently)
for z in (-1.0, H + 1):
    try:
        FACE.face_section(prism, z)
        check(False, "z %r raises" % z)
    except ValueError:
        check(True, "z %r raises" % z)
try:
    FACE.face_section(spec([block(z0=MID)]), MID / 2)
    check(False, "a z no block covers raises")
except ValueError:
    check(True, "a z no block covers raises")

# --- loading a tower module (catches a missing module passing silently or spec(ctx) not called)
with tempfile.TemporaryDirectory() as tmp:
    missing = Path(tmp) / FACE.TOWER_MODULES[V.TOWER_GUST]
    try:
        FACE.load_spec(None, missing)
        check(False, "a missing tower module raises")
    except FileNotFoundError as err:
        check(missing.name in str(err), "a missing tower module raises, naming it")
    module = Path(tmp) / "fake_tower.py"
    module.write_text("import sys\nsys.path.insert(0, %r)\nimport seoul_towerkit_form as F\n"
                      "import seoul_towerkit_spec as SP\nimport seoul_towerkit_values as V\n"
                      "def spec(ctx):\n"
                      "    return SP.TowerSpec(V.TOWER_GUST, F.Form((F.Block(ctx, ctx, 0.0, 1.0),)), (),"
                      " V.PATTERN_BITSAL, None, ())\n" % str(CONTEXT))
    shape = F.chamfered(CENTRE, W, D, CHAMFER, 0.0)
    loaded = FACE.load_spec(shape, module)
    check(isinstance(loaded, SP.TowerSpec) and loaded.form.blocks[0].bottom == shape, "load_spec calls spec(ctx)")
try:
    FACE.tower_spec(None, "Nowhere")
    check(False, "an unknown tower key raises")
except ValueError:
    check(True, "an unknown tower key raises")

print("ALL PASS" if fails == 0 else "%d FAILED" % fails)
sys.exit(1 if fails else 0)
