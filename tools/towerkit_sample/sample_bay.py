#!/usr/bin/env python3
"""Brief 60's sample bay (docs/detail-notes/60-towers/kit.md "Sample bay"): a free-standing two-block mock tower at
true scale, built entirely through the shared tower kit's calls, for the user's acceptance in TestPlace2. It is a
scratch model: nothing here reaches SeoulPlan, and no show runs are made.

Run by the scratch harness as module:function, `sample_bay(ctx, writer)`: ctx is the Seoul plan core's ctx
(studio/context/seoul_plan.py), writer a seoul_rows.RowWriter. Units: plan studs; z above the street.

What it builds, every part through one seoul_towerkit_sink.Sink under one Model SAMPLE_MODEL (STREAM persistent):
- the form: block 1 BLOCK1_W x BLOCK1_D, chamfer CHAMFER, from 0 to STEP_Z; block 2 BLOCK2_W x BLOCK2_D, the same
  chamfer, from STEP_Z to TOP_Z; both about SAMPLE_CENTRE, no turn;
- the collar round block 1 from 0 to the drum's top (seoul_stadium_dims.DRUM_TOP, through ctx.studs);
- a band on each block's outline with its top at the block's top (STEP_Z, TOP_Z), and the cap where block 2 steps in;
- the skin on each block's faces between the collar or the cap and the band's underside: the main faces in order take
  FACE_PATTERNS (face 0 bitsal, 1 ajasal, 2 tteulsal, 3 bitsal); a chamfer face takes the pattern of the main face
  before it (the skin builds a chamfer as stone);
- the seal (NAME_GUST) as a plaque on block 2's main face SEAL_FACE, centred on it, its top SEAL_GAP under the top
  band's underside; that face's skin gets the seal's rect as a cut (seoul_towerkit_form.face_span), so the seal sits
  on stone;
- brackets under each band, one over every pier of the block below it, but none whose pier's centre lies within
  the seal's width;
- the show lines (the band's eave lines, the chamfer lines) are skipped: seoul_towerkit_show builds only show runs,
  which a scratch model doesn't get. The run prints that it skipped them.
It prints the Sink's part count per piece at the end (the estimate input) and returns it.

Placement (SAMPLE_CENTRE): the Seoul site's ground, measured on the plan core's sections at 2aba2d14 (the scratch
dump of every Site, Stadium, Towers and Roof row's plan bounds, the district's roadways, ctx.plate_openings() and
ctx.footprints()). No patch near the arrival boulevard is clear: west of the site are the district's blocks and
context towers, and the site between the boulevard and the towers is narrower than the bay. SAMPLE_CENTRE is the
middle of the larger clear patch on the site's paving, south of NEEDLE and east of the service road's ramp.

    python3 tools/towerkit_sample/sample_bay.py --dry     runs sample_bay on the real ctx with a scratch RowWriter
                                                          (once every kit piece it calls is written)
"""
from __future__ import annotations

import math
import runpy
import sys
from pathlib import Path
from typing import Any, Tuple

REPO = Path(__file__).resolve().parents[2]
CONTEXT = REPO / "studio" / "context"
sys.path.insert(0, str(CONTEXT))
import seoul_rows as SR  # noqa: E402
import seoul_stadium_dims as SD  # noqa: E402
import seoul_towerkit_band as BA  # noqa: E402
import seoul_towerkit_bracket as BR  # noqa: E402
import seoul_towerkit_cap as CA  # noqa: E402
import seoul_towerkit_collar as CO  # noqa: E402
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_glyphs as G  # noqa: E402
import seoul_towerkit_seal as SE  # noqa: E402
import seoul_towerkit_sink as SK  # noqa: E402
import seoul_towerkit_skin as SN  # noqa: E402
import seoul_towerkit_values as V  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402

SAMPLE_MODEL = "SampleBay60"          # the one parent Model; also the Sink's prefix (its chunks, the skin's seed)
STREAM = SR.STREAM_PERSISTENT
DRY_FLAG = "--dry"

# The centre on the plan (module docstring "Placement"). The bay's outermost extent at the ground is block 1's half
# sizes plus COLLAR_PROUD; from there it stands at least 114 clear of every row, roadway, opening and footprint
# measured: NEEDLE's footprint 127 north, the stadium's and roof's rows 132, the GoodsLiftPlaza opening 115, the
# service road (HY) 146, the Site's standing rows 133; the site's paving lies under the whole of it.
SAMPLE_CENTRE: F.Point2 = (2150.0, -660.0)

# The mock tower (the director's sample: GUST's two lower blocks at true band spacing, kit.md question 6, no turn).
BLOCK1_W, BLOCK1_D = 300.0, 240.0
BLOCK2_W, BLOCK2_D = 270.0, 215.0
CHAMFER = 0.15                        # each corner's cut leg, a share of the shorter side (both blocks)
TURN = 0.0
STEP_Z = 680.0                        # block 1's top: the lower band's top and the cap where block 2 steps in
TOP_Z = 1340.0                        # block 2's top: the upper band's top

FACE_PATTERNS = (V.PATTERN_BITSAL, V.PATTERN_AJASAL, V.PATTERN_TTEULSAL, V.PATTERN_BITSAL)   # main faces 0..3
SEAL_FACE = 3                         # the main face of block 2 the seal hangs on
SEAL_NAME = G.NAME_GUST
SEAL_GAP = V.BRACKET_TIER_H           # the seal's top stands one bracket tier under the band's underside
HALF = 0.5

SHOW_SKIP = ("sample_bay: %d show lines skipped (%d eave, %d chamfer): seoul_towerkit_show builds show runs only, "
             "which a scratch model doesn't get")
COUNTS_LINE = "sample_bay: %s parts %d"
TOTAL_LINE = "sample_bay: total parts %d in %d chunk models"


def _form() -> F.Form:
    b1 = F.chamfered(SAMPLE_CENTRE, BLOCK1_W, BLOCK1_D, CHAMFER, TURN)
    b2 = F.chamfered(SAMPLE_CENTRE, BLOCK2_W, BLOCK2_D, CHAMFER, TURN)
    form = F.Form((F.Block(b1, b1, 0.0, STEP_Z), F.Block(b2, b2, STEP_Z, TOP_Z)))
    failed = [msg for ok, msg in F.checks(form) if not ok]
    if len(failed) > 0:
        raise ValueError("sample_bay: the form fails its checks: %s" % "; ".join(failed))
    return form


def _main_faces(form: F.Form, block: int) -> list[F.Face]:
    return [f for f in form.faces(block) if f.kind == F.FACE_MAIN]


def _pattern(form: F.Form, block: int, face: F.Face) -> str:
    """A main face's pattern by its order among the block's main faces; a chamfer face takes the one before it."""
    faces = form.faces(block)
    k = face.index
    while faces[k].kind != F.FACE_MAIN:
        k -= 1
    return FACE_PATTERNS[[f.index for f in _main_faces(form, block)].index(faces[k].index)]


def _seal_place(face: F.Face, top: float) -> Tuple[F.Point3, SN.Cut]:
    """The seal's centre on the face's middle, its top `top`, and its rect as a cut on that face."""
    ux, uy = face.b0[0] - face.a0[0], face.b0[1] - face.a0[1]
    n = math.hypot(ux, uy)
    ux, uy = ux / n, uy / n
    mx, my = (face.a0[0] + face.b0[0]) * HALF, (face.a0[1] + face.b0[1]) * HALF
    h = V.SEAL_SIZE * HALF
    zc = top - h
    s0, s1 = F.face_span(face, (mx - ux * h, my - uy * h), (mx + ux * h, my + uy * h))
    return (mx, my, zc), (s0, s1, zc - h, zc + h)


def _clear_of(face: F.Face, piers: list[SN.Pier], span: Tuple[float, float]) -> list[SN.Pier]:
    """The piers whose centre along the face (where a bracket hangs) lies outside the span (s0, s1)."""
    out = []
    for p in piers:
        s = F.face_span(face, (p.centre[0], p.centre[1]), (p.centre[0], p.centre[1]))[0]
        if s < span[0] or s > span[1]:
            out.append(p)
    return out


def _skin_block(sink: SK.Sink, form: F.Form, block: int, z0: float, z1: float,
                seal: Tuple[F.Face, SN.Cut] | None) -> Tuple[list[SN.Pier], int]:
    """Every face of the block between z0 and z1; the piers brackets go over and the chamfer lines skipped."""
    piers: list[SN.Pier] = []
    chamfers = 0
    for face in form.faces(block):
        cuts: Tuple[SN.Cut, ...] = ()
        if seal is not None and face.index == seal[0].index:
            cuts = (seal[1],)
        out = SN.skin(sink, face, z0, z1, pattern=_pattern(form, block, face), cuts=cuts)
        if seal is not None and face.index == seal[0].index:
            cut = seal[1]
            piers += _clear_of(face, out.piers, (cut[0], cut[1]))
        else:
            piers += out.piers
        chamfers += 1 if face.kind == F.FACE_CHAMFER else 0
    return piers, chamfers


def sample_bay(ctx: Any, writer: Any) -> dict[str, int]:
    """Builds the sample bay into writer (module docstring); returns the Sink's part count per piece."""
    form = _form()
    lower, upper = form.blocks
    model = writer.model(SAMPLE_MODEL, stream=STREAM)
    sink = SK.Sink(writer, TR.HouseIds(), model, SAMPLE_MODEL, STREAM)
    collar_top = ctx.studs(SD.DRUM_TOP)

    CO.collar(sink, lower.outline_at(lower.z0), lower.z0, collar_top)
    bands = [BA.band(sink, lower.outline_at(STEP_Z), STEP_Z), BA.band(sink, upper.outline_at(TOP_Z), TOP_Z)]
    CA.cap(sink, lower.outline_at(STEP_Z), upper.outline_at(STEP_Z), STEP_Z)

    seal_face = _main_faces(form, 1)[SEAL_FACE]
    seal_centre, seal_cut = _seal_place(seal_face, TOP_Z - V.BAND_H - SEAL_GAP)
    piers1, chamfers1 = _skin_block(sink, form, 0, collar_top, STEP_Z - V.BAND_H, None)
    piers2, chamfers2 = _skin_block(sink, form, 1, STEP_Z, TOP_Z - V.BAND_H, (seal_face, seal_cut))
    SE.seal(sink, seal_centre, seal_face.normal, SEAL_NAME)
    BR.brackets(sink, piers1, STEP_Z - V.BAND_H)
    BR.brackets(sink, piers2, TOP_Z - V.BAND_H)

    eaves, chamfers = len(bands), chamfers1 + chamfers2
    print(SHOW_SKIP % (eaves + chamfers, eaves, chamfers))
    counts = sink.counts()
    for piece in V.PIECES:
        if piece in counts:
            print(COUNTS_LINE % (piece, counts[piece]))
    print(TOTAL_LINE % (sum(counts.values()), len(sink.chunks())))
    return counts


def main(argv: list[str]) -> int:
    if DRY_FLAG not in argv:
        print(__doc__)
        return 0
    plan = runpy.run_path(str(CONTEXT / "seoul_plan.py"), run_name="notmain")
    objects, constants, _ = plan["load_archive"]()
    ctx = plan["Ctx"](objects, constants)
    sample_bay(ctx, ctx.rows())
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
