#!/usr/bin/env python3
"""하늘문 SKY GATE (brief 60 item 8 and "Corrections and later answers"; docs/detail-notes/60-towers/kit.md): the
tower's numbers as data, its spec for the face query (spec(ctx) -> seoul_towerkit_spec.TowerSpec) and its build
(add), which only composes the shared tower kit's calls. A change to how a piece looks is a kit change, not one here.

Units: plan studs; z is above the street. Outlines are counter-clockwise.

The tower (the user's numbers, brief 60 item 8)
- Block 0, BASE_W x BASE_D from 0 to BASE_TOP; block 1, SLAB_W x SLAB_D from BASE_TOP to SLAB_TOP; both chamfered
  CHAMFER (the cut leg's share of the shorter side) and concentric. The W sides run along the drum, the D sides
  toward it, so the broad faces face the drum and away from it.
- Above SLAB_TOP an opening OPENING_W wide runs through the slab's depth to LINTEL_FOOT, its axis on the line from
  the drum's centre through the tower's: the slab's outline split by two cut lines OPENING_W apart leaves two legs of
  (SLAB_W - OPENING_W) / 2 each, their outer faces the slab's own (its chamfered outer corners), their inner faces
  (the opening's sides) square. The lintel is the slab's outline from LINTEL_FOOT to the top.
- The top: the archive's 800 m, ctx.z(seoul_towers_crown_gate.TOP_M) (today's SKY GATE top, which the massing's
  2,667 rounds).
- Bands (each a fascia ringing the block it caps, its top on that block's top and BAND_H tall, as the massing's;
  TowerSpec.bands and band()'s z are band tops): block 0's top, block 1's top, the legs' tops (under the lintel, one
  band round each leg, inner faces included) and the lintel's top (the roof band, b2's implementer's call: the
  tower's top edge gets the eave like every block top).
- Caps: where block 1 steps in at BASE_TOP (block 0 less block 1), the opening's sill at SLAB_TOP and its soffit at
  LINTEL_FOOT (the legs' and lintel's reveals into the opening; the legs' inner faces themselves are skinned), and the
  roof at the top.
- The planted ledge: LEDGE_W x LEDGE_D, centred in the opening on its sill (as the massing's), built as today's SKY
  GATE ledge (seoul_towers_crown_gate.ledge's layering): a stone body LEDGE_H tall with a lawn top LAWN's inset in
  from its edge and SHRUBS shrubs evenly across it.
- The seal: on the arrival-side leg's main face whose normal leans most toward the arrival (seoul_towers_loft
  axis_side ALONG_AXIS, the boulevard), centred on it at SEAL_Z; the skin leaves a stone surround one pier wide round
  it (a Cut).
- The collar: round block 0 from the street to the drum's top (seoul_stadium_dims.DRUM_TOP via ctx.studs), meeting
  the drum.
- The lattice pattern: tteulsal.

Placement (centre; moves into seoul_towerkit_form.place later)
    The tower stands on today's pad bearing (seoul_towers_loft.pad_centre: answer 109's pad, answer 112's slide) from
    the drum's centre, its D axis on that bearing (so the opening faces the drum's centre), at the least distance
    where the collar's outline (block 0's moved COLLAR_PROUD out) clears the drum's outer line
    (seoul_towers_drum_line.outer_line) by seoul_towers_values.SET, by bisection to seoul_towers_loft.PLACE_TOL,
    rounded to FACADE_DIGITS.

API
    centre(ctx) -> Point2: the placed centre (above).
    frame(ctx) -> Frame(centre, turn_deg, along, out): the centre, the blocks' turn (chamfered's), the unit plan
        direction of the W axis and of the D axis pointing away from the drum.
    top(ctx) -> z: the tower's top.
    arrival(ctx) -> Point2: the unit plan direction toward the arrival (the boulevard).
    spec(ctx) -> TowerSpec: the form (blocks in BLOCKS order), the band tops, the pattern, the collar's heights,
        the proud solids (each band's ring outline and the collar's, moved out by BAND_PROUD and COLLAR_PROUD) and the
        seal's cut.
    opening(form) -> Outline: the opening's plan rectangle (the slab less both legs), the sill's and soffit's outline.
    seal_face(ctx, form) -> Face: the face the seal sits on; seal_point(face) -> Point3 its centre on the stone.
    rings(form, z) -> [Outline]: the top outlines of the blocks whose top is z (the outlines a band at z rings; a
        form's outlines_at(z) answers the block above instead).
    band_tops(form) -> (z, ...): a band on every block top, ascending.
    skin_spans(spec) -> [(block, z0, z1)]: where each block's faces are skinned: from the block's foot (the collar's
        top on block 0) to its band's underside (the band's top less BAND_H).
    clip(shape, origin, normal) -> Shape: a convex Shape's part on the side of the line through origin that normal
        points away from (its edge kinds kept; the cut edge FACE_MAIN).
    add(ctx, rows, ids, parent_model, stream) -> AddOut(counts, eave_lines, collar): the tower through a
        seoul_towerkit_sink.Sink (prefix KEY): the collar, the skins, the bands and their brackets, the caps, the
        ledge, the seal. The show lines (the bands' eave lines) are returned for the kit's show step.
    BLOCKS: BLOCK_BASE, BLOCK_SLAB, BLOCK_LEG_ARRIVAL, BLOCK_LEG_FAR, BLOCK_LINTEL (the form's block indices).

The suite: python3 studio/context/tests/seoul_tower_skygate_test.py
"""
from __future__ import annotations

import math
import sys
from dataclasses import dataclass
from pathlib import Path
from typing import Any, Optional, Tuple

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_stadium_dims as SDIM  # noqa: E402
import seoul_towerkit_band as BD  # noqa: E402
import seoul_towerkit_bracket as BR  # noqa: E402
import seoul_towerkit_cap as CP  # noqa: E402
import seoul_towerkit_collar as CL  # noqa: E402
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_glyphs as GL  # noqa: E402
import seoul_towerkit_seal as SL  # noqa: E402
import seoul_towerkit_sink as SK  # noqa: E402
import seoul_towerkit_skin as SN  # noqa: E402
import seoul_towerkit_spec as SP  # noqa: E402
import seoul_towerkit_values as V  # noqa: E402
import seoul_towers_crown_gate as GATE  # noqa: E402
import seoul_towers_drum_line as DL  # noqa: E402
import seoul_towers_loft as TL  # noqa: E402
import seoul_towers_values as TV  # noqa: E402

KEY = V.TOWER_SKYGATE

# -------------------------------------------------------------------------------------------------- the user's numbers
BASE_W, BASE_D = 565.0, 395.0    # item 8: block 0 (W along the drum, D toward it)
BASE_TOP = 1000.0                # item 8: block 0's top, block 1's foot
SLAB_W, SLAB_D = 540.0, 375.0    # item 8: block 1, the legs' and the lintel's outline
SLAB_TOP = 1700.0                # item 8: block 1's top, the opening's foot
OPENING_W = 325.0                # item 8: the opening across
LINTEL_FOOT = 2560.0             # item 8: the opening's top, the lintel's foot
CHAMFER = 0.15                   # item 8 (as GUST's): each cut's leg, a share of the block's shorter side
LEDGE_W = OPENING_W              # item 8: the planted ledge spans the opening
LEDGE_D = 220.0                  # item 8: the ledge's depth through the opening
SEAL_Z = 2400.0                  # item 10: the seal's centre on the arrival-side leg

# ---------------------------------------------------------------------------------------------------- sources
TOP_M = GATE.TOP_M               # the archive's 800 m: today's SKY GATE top (seoul_towers_crown_gate)
LEDGE_H = GATE.LEDGE_H           # today's planted ledge: a guard's height
LAWN = GATE.LAWN                 # its lawn top: inset and height
SHRUBS, SHRUB = GATE.SHRUBS, GATE.SHRUB   # its shrubs: how many across, (side, height)
FIN_LAWN, FIN_SHRUB = GATE.FIN_LAWN, GATE.FIN_SHRUB
PIER_W = V.PIER_SLOTS * V.SLOT_W  # a stone pier's width: the seal's surround

# ---------------------------------------------------------------------------------------------------- names
BLOCK_BASE, BLOCK_SLAB, BLOCK_LEG_ARRIVAL, BLOCK_LEG_FAR, BLOCK_LINTEL = range(5)
BLOCKS = (BLOCK_BASE, BLOCK_SLAB, BLOCK_LEG_ARRIVAL, BLOCK_LEG_FAR, BLOCK_LINTEL)
ROLE_LEDGE, ROLE_LAWN, ROLE_SHRUB = "skygate_ledge", "skygate_lawn", "skygate_shrub"
COMPONENT_LEDGE = "skygate_ledge"
LEDGE_PIECE = V.PIECE_CAP        # the ledge's parts count with the caps until the kit names a planting piece

# ---------------------------------------------------------------------------------------------------- geometry
QUARTER_TURN = 90.0              # degrees: chamfered's D axis (local y) is a quarter turn from its W axis (local x)
HALF = 0.5


@dataclass(frozen=True)
class Frame:
    centre: F.Point2
    turn_deg: float
    along: F.Point2
    out: F.Point2


@dataclass(frozen=True)
class AddOut:
    counts: dict
    eave_lines: list
    collar: Any


def _dot(a: F.Point2, b: F.Point2) -> float:
    return a[0] * b[0] + a[1] * b[1]


def _sub(a: F.Point2, b: F.Point2) -> F.Point2:
    return (a[0] - b[0], a[1] - b[1])


def _bearing(ctx: Any) -> F.Point2:
    """The unit plan direction from the drum's centre to today's pad (seoul_towers_loft.pad_centre)."""
    pad = TL.pad_centre(ctx, KEY)
    dx, dy = pad[0] - ctx.root.x, pad[1] - ctx.root.y
    n = math.hypot(dx, dy)
    return (dx / n, dy / n)


def _turn(out: F.Point2) -> float:
    return math.degrees(math.atan2(out[1], out[0])) - QUARTER_TURN


def _collar_outline(c: F.Point2, turn_deg: float) -> F.Outline:
    base = F.chamfered(c, BASE_W, BASE_D, CHAMFER, turn_deg)
    return tuple(tuple(p) for p in DL.offset(list(base.points), V.COLLAR_PROUD))


def centre(ctx: Any) -> F.Point2:
    """The placed centre (module docstring "Placement")."""
    out = _bearing(ctx)
    turn = _turn(out)
    root = (ctx.root.x, ctx.root.y)
    drum = DL.outer_line(ctx)
    origin = _collar_outline((0.0, 0.0), turn)

    def at(s: float) -> F.Point2:
        return (root[0] + s * out[0], root[1] + s * out[1])

    def clear(s: float) -> bool:
        c = at(s)
        return DL.clears([(c[0] + p[0], c[1] + p[1]) for p in origin], drum, TV.SET)

    far = (max(math.dist(p, root) for p in drum) + max(math.hypot(p[0], p[1]) for p in origin) + 2 * TV.SET)
    if not clear(far):
        raise ValueError("seoul_tower_skygate: the collar doesn't clear the drum even %.1f from its centre" % far)
    near = 0.0
    while far - near > TL.PLACE_TOL:
        mid = (near + far) * HALF
        near, far = (near, mid) if clear(mid) else (mid, far)
    c = at(far)
    return (round(c[0], TV.FACADE_DIGITS), round(c[1], TV.FACADE_DIGITS))


def frame(ctx: Any) -> Frame:
    out = _bearing(ctx)
    turn = _turn(out)
    along = (math.cos(math.radians(turn)), math.sin(math.radians(turn)))
    return Frame(centre(ctx), turn, along, out)


def top(ctx: Any) -> float:
    return ctx.z(TOP_M)


def arrival(ctx: Any) -> F.Point2:
    return TL.axis_side(ctx, KEY, TL.ALONG_AXIS)


def clip(shape: F.Shape, origin: F.Point2, normal: F.Point2) -> F.Shape:
    """The part of a convex shape where (p - origin) . normal <= 0, its edge kinds kept, the cut edge FACE_MAIN."""
    pts, kinds = shape.points, shape.kinds
    n = len(pts)
    side = [_dot(_sub(p, origin), normal) for p in pts]
    out_pts: list[F.Point2] = []
    out_kinds: list[str] = []
    for i in range(n):
        j = (i + 1) % n
        p, q, sp, sq = pts[i], pts[j], side[i], side[j]
        if sp <= 0:
            out_pts.append(p)
            out_kinds.append(kinds[i])
        if (sp <= 0) != (sq <= 0):
            t = sp / (sp - sq)
            out_pts.append((p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t))
            out_kinds.append(F.FACE_MAIN if sp <= 0 else kinds[i])
    return F.shape(tuple(out_pts), tuple(out_kinds))


def _legs(slab: F.Shape, fr: Frame, toward_arrival: float) -> Tuple[F.Shape, F.Shape]:
    """(arrival-side leg, far leg): the slab beyond each of the opening's side lines."""
    half = OPENING_W * HALF
    c, a = fr.centre, fr.along
    plus = clip(slab, (c[0] + a[0] * half, c[1] + a[1] * half), (-a[0], -a[1]))
    minus = clip(slab, (c[0] - a[0] * half, c[1] - a[1] * half), a)
    return (plus, minus) if toward_arrival > 0 else (minus, plus)


def _prism(sh: F.Shape, z0: float, z1: float) -> F.Block:
    return F.Block(sh, sh, z0, z1)


def form(ctx: Any) -> F.Form:
    fr = frame(ctx)
    base = F.chamfered(fr.centre, BASE_W, BASE_D, CHAMFER, fr.turn_deg)
    slab = F.chamfered(fr.centre, SLAB_W, SLAB_D, CHAMFER, fr.turn_deg)
    leg_a, leg_f = _legs(slab, fr, _dot(fr.along, arrival(ctx)))
    blocks = {BLOCK_BASE: _prism(base, 0.0, BASE_TOP), BLOCK_SLAB: _prism(slab, BASE_TOP, SLAB_TOP),
              BLOCK_LEG_ARRIVAL: _prism(leg_a, SLAB_TOP, LINTEL_FOOT),
              BLOCK_LEG_FAR: _prism(leg_f, SLAB_TOP, LINTEL_FOOT),
              BLOCK_LINTEL: _prism(slab, LINTEL_FOOT, top(ctx))}
    return F.Form(tuple(blocks[i] for i in BLOCKS))


def opening(fm: F.Form) -> F.Outline:
    """The slab's outline less both legs: the rectangle between the legs' inner faces, through the slab."""
    slab = fm.blocks[BLOCK_SLAB].bottom
    out = slab
    for leg in (fm.blocks[BLOCK_LEG_ARRIVAL].bottom, fm.blocks[BLOCK_LEG_FAR].bottom):
        inner = _inner_edge(leg, fm)
        a, b = inner
        nrm = F.edge_normal(a, b)
        out = clip(out, a, (-nrm[0], -nrm[1]))
    return out.points


def _inner_edge(leg: F.Shape, fm: F.Form) -> F.Segment2:
    """A leg's inner face (the opening's side): its edge whose outward normal points most toward the slab's centre."""
    centre = _mean(fm.blocks[BLOCK_SLAB].bottom.points)
    pts = leg.points
    n = len(pts)
    best = max(range(n), key=lambda i: _dot(F.edge_normal(pts[i], pts[(i + 1) % n]),
                                            _unit(_sub(centre, pts[i]))))
    return (pts[best], pts[(best + 1) % n])


def _mean(pts: F.Outline) -> F.Point2:
    return (sum(p[0] for p in pts) / len(pts), sum(p[1] for p in pts) / len(pts))


def _unit(v: F.Point2) -> F.Point2:
    n = math.hypot(v[0], v[1])
    return (v[0] / n, v[1] / n)


def band_tops(fm: F.Form) -> Tuple[float, ...]:
    """A band on every block top (the two legs share one height)."""
    return tuple(sorted({b.z1 for b in fm.blocks}))


def rings(fm: F.Form, z: float) -> list[F.Outline]:
    return [b.top.points for b in fm.blocks if b.z1 == z]


def seal_face(ctx: Any, fm: F.Form) -> F.Face:
    """The arrival-side leg's main face leaning most toward the arrival; it must hold the seal."""
    toward = arrival(ctx)
    faces = [f for f in fm.faces(BLOCK_LEG_ARRIVAL) if f.kind == F.FACE_MAIN]
    face = max(faces, key=lambda f: _dot(f.normal, toward))
    if math.dist(face.a0, face.b0) < V.SEAL_SIZE:
        raise ValueError("seoul_tower_skygate: the seal's face is %.1f wide, under SEAL_SIZE"
                         % math.dist(face.a0, face.b0))
    return face


def seal_point(face: F.Face) -> F.Point3:
    return ((face.a0[0] + face.b0[0]) * HALF, (face.a0[1] + face.b0[1]) * HALF, SEAL_Z)


def _seal_cut(face: F.Face) -> SP.Cut:
    mid, reach = math.dist(face.a0, face.b0) * HALF, V.SEAL_SIZE * HALF + PIER_W
    return SP.Cut(BLOCK_LEG_ARRIVAL, face.index, mid - reach, mid + reach, SEAL_Z - reach, SEAL_Z + reach)


def _proud(kind: str, z0: float, z1: float, outlines: list, d: float) -> SP.Proud:
    return SP.Proud(kind, z0, z1, tuple(tuple(tuple(p) for p in DL.offset(list(o), d)) for o in outlines))


def spec(ctx: Any) -> SP.TowerSpec:
    fm = form(ctx)
    bands = band_tops(fm)
    collar = (0.0, ctx.studs(SDIM.DRUM_TOP))
    proud = [_proud(V.EDGE_BAND, z - V.BAND_H, z, rings(fm, z), V.BAND_PROUD) for z in bands]
    proud.append(_proud(V.EDGE_COLLAR, collar[0], collar[1], fm.outlines_at(collar[0]), V.COLLAR_PROUD))
    return SP.TowerSpec(KEY, fm, bands, V.PATTERN_TTEULSAL, collar, tuple(proud), (_seal_cut(seal_face(ctx, fm)),))


def skin_spans(ts: SP.TowerSpec) -> list[Tuple[int, float, float]]:
    """(block, z0, z1) per block: from its foot (the collar's top where the collar covers it) to its band's bottom."""
    out = []
    for i, b in enumerate(ts.form.blocks):
        z0 = b.z0
        if ts.collar is not None and ts.collar[0] <= b.z0 < ts.collar[1]:
            z0 = ts.collar[1]
        under = [z - V.BAND_H for z in ts.bands if b.z0 < z <= b.z1]
        out.append((i, z0, max(under) if len(under) > 0 else b.z1))
    return out


# ---------------------------------------------------------------------------------------------------- the build
def _skins(sink: SK.Sink, ts: SP.TowerSpec) -> dict[float, list]:
    """Every block's faces skinned; the piers under each band height, for its brackets."""
    piers: dict[float, list] = {}
    for i, z0, z1 in skin_spans(ts):
        for face in ts.form.faces(i):
            cuts = tuple((c.s0, c.s1, c.z0, c.z1) for c in ts.cuts if c.block == i and c.face == face.index)
            got = SN.skin(sink, face, z0, z1, pattern=ts.pattern, cuts=cuts)
            piers.setdefault(z1, []).extend(got.piers)
    return piers


def _ledge(sink: SK.Sink, fr: Frame) -> None:
    """The planted ledge on the sill (seoul_towers_crown_gate.ledge's layering): stone body, lawn, shrubs."""
    yaw = fr.turn_deg
    (cx, cy), z_lawn, z_top = fr.centre, SLAB_TOP + LEDGE_H - LAWN["h"], SLAB_TOP + LEDGE_H
    sink.box(LEDGE_PIECE, cx, cy, (SLAB_TOP + z_lawn) * HALF, LEDGE_W, LEDGE_D, z_lawn - SLAB_TOP, yaw,
             finish=V.STONE, meta=sink.meta(ROLE_LEDGE, COMPONENT_LEDGE))
    inset = 2 * LAWN["inset"]
    sink.box(LEDGE_PIECE, cx, cy, (z_lawn + z_top) * HALF, LEDGE_W - inset, LEDGE_D - inset, LAWN["h"], yaw,
             finish=FIN_LAWN, meta=sink.meta(ROLE_LAWN, COMPONENT_LEDGE))
    side, height = SHRUB
    for k in range(SHRUBS):
        s = ((k + HALF) / SHRUBS - HALF) * (LEDGE_W - inset)
        sink.box(LEDGE_PIECE, cx + fr.along[0] * s, cy + fr.along[1] * s, z_top + height * HALF, side, side, height,
                 yaw, finish=FIN_SHRUB, meta=sink.meta(ROLE_SHRUB, COMPONENT_LEDGE))


def _caps(sink: SK.Sink, ts: SP.TowerSpec) -> None:
    fm = ts.form
    gap = opening(fm)
    CP.cap(sink, fm.blocks[BLOCK_BASE].top.points, fm.blocks[BLOCK_SLAB].bottom.points, BASE_TOP)
    CP.cap(sink, gap, None, SLAB_TOP)
    CP.cap(sink, gap, None, LINTEL_FOOT, soffit=True)
    CP.cap(sink, fm.blocks[BLOCK_LINTEL].top.points, None, fm.top)


def add(ctx: Any, rows: Any, ids: Any, parent_model: int, stream: str) -> AddOut:
    """SKY GATE through the kit (module docstring)."""
    ts = spec(ctx)
    fr = frame(ctx)
    sink = SK.Sink(rows, ids, parent_model, KEY, stream)
    collar: Optional[CL.CollarOut] = None
    if ts.collar is not None:
        collar = CL.collar(sink, ts.form.outlines_at(ts.collar[0])[0], ts.collar[0], ts.collar[1])
    piers = _skins(sink, ts)
    eaves = []
    for z in ts.bands:
        BR.brackets(sink, piers.get(z - V.BAND_H, []), z - V.BAND_H)
        for outline in rings(ts.form, z):
            eaves.append(BD.band(sink, outline, z).eave_line)
    _caps(sink, ts)
    _ledge(sink, fr)
    face = seal_face(ctx, ts.form)
    SL.seal(sink, seal_point(face), face.normal, GL.NAME_SKYGATE)
    return AddOut(sink.counts(), eaves, collar)
