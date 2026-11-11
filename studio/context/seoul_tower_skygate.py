#!/usr/bin/env python3
"""하늘문 SKY GATE (brief 60 item 8, "Corrections and later answers" and "The layered material palette";
docs/detail-notes/60-towers/kit.md): the tower's numbers as data, its spec for the face query and the core
(seoul_towers_kit's tower module contract) and its build (add), which only composes the shared tower kit's calls. A
change to how a piece looks is a kit change, not one here. Pure Python 3 over the kit and the plan sources it reads.

Units: plan studs; z is above the street. Outlines are counter-clockwise.

The tower (the user's numbers, brief 60 item 8)
- Block 0, BASE_W x BASE_D from 0 to BASE_TOP; block 1, SLAB_W x SLAB_D from BASE_TOP to SLAB_TOP; both chamfered
  CHAMFER (the cut leg's share of the shorter side) and concentric. The W sides run across the bearing, the D sides
  along it, so the broad faces face the drum and away from it.
- Above SLAB_TOP an opening OPENING_W wide runs through the slab's depth to LINTEL_FOOT, its axis on the bearing
  (facing the drum's centre): the slab's outline split by two cut lines OPENING_W apart leaves two legs of
  (SLAB_W - OPENING_W) / 2 each, their outer faces the slab's own (its chamfered outer corners), their inner faces
  (the opening's sides) square. The lintel is the slab's outline from LINTEL_FOOT to the top.
- The top: the archive's 800 m, ctx.z(seoul_towers_crown_gate.TOP_M).
- Bands: one on each BANDED block's top (band() round the block's top Shape, so its chamfers lift): block 0's,
  block 1's and the lintel's (the roof band); and one round each FOOT_BANDED block's foot Shape with its top BAND_H
  up: the lintel's, from LINTEL_FOOT, on the lintel's own faces and across the opening's two mouths. The legs carry
  none: their skins run to LINTEL_FOOT, and the brackets under the lintel's foot band stand on the legs' outer faces'
  piers only (opening_side). TowerSpec.bands are the bands' tops; the lintel's skin starts on its foot band.
- Caps: STONE on the tops (where block 1 steps in at BASE_TOP, the opening's sill at SLAB_TOP, the roof), SOFFIT
  under the lintel over the opening (its underside at LINTEL_FOOT).
- The planted ledge: LEDGE_W x LEDGE_D, centred in the opening on the sill's cap (seoul_towerkit_planter, a solid bed).
- The seal: on the arrival-side leg's main face whose normal leans most toward the arrival (seoul_towers_loft
  axis_side ALONG_AXIS), centred on it at SEAL_Z; the skin leaves a stone surround one rhythm PIER_W wide round it.
- The collar: round block 0 from the street to the drum's top (seoul_stadium_dims.DRUM_TOP via ctx.studs), meeting
  the drum (seoul_towerkit_form.place_on_pad, MEETS_COLLAR). Two openings through it: the drum-side one, the Quad of
  seoul_stadium_joint_block.opening from the street to DRUM_TOP, passed to the collar as it is; and the street door,
  plain, seoul_towers_layout.ENTRANCE_W wide (the lobby's entrance), centred on block 0's main face leaning most away
  from the drum, from the street to the collar's head (its top less seoul_towerkit_collar.HEAD_H). The door is a
  spec.Cut on that shaft face (site(ctx).door, which the lobby's hall reads, and one of the spec's cuts); the collar
  takes it moved out COLLAR_PROUD onto its outer face. Both doors and the joint opening's shaft edge are CUT_OPEN in
  the spec's cuts (the skin builds nothing inside an open cut); the seal's and the pilaster's are CUT_STONE.
- The terrace door: seoul_towers_terrace_ledge.default_site's door moved onto block 0's nearest main face, ENTRANCE_W
  or more from its ends (terrace_site; the default can fall on a chamfer, where no open cut builds), as an open cut
  from the collar's top: seoul_towers_terrace_plan.door_row's cut for a door DOOR_H tall (terrace_cut).
- Rig columns 004 and 003 (HOUSED_COLUMNS): each housed in a stone pilaster (seoul_towerkit_fin.pilaster, FIN) on block
  0's main face nearest it, from the collar's top to the column's shaft envelope's top + PILASTER_COVER; its cut runs to
  the cap's top, and the spec carries it as proud stone (an EDGE_FIN Proud, seoul_towerkit_fin.pilaster_plan's outline,
  from the collar's top to the cap's top). The bronze tie from NEEDLE lands on 004's side. The collar's deck has no hole
  for the columns: each pilaster stands on the collar's top over its column's footprint, so the column passes through
  stone there (the rig rule's housed case).
- The lattice pattern: tteulsal.
- The sky floor: an empty shell in the lintel, its floor's slab standing on LINTEL_FOOT, so the floor's level is
  LINTEL_FOOT plus the sky shell's slab (seoul_towers_sky_values.SLAB_T); seoul_towers_sky_floor.design_level reads it
  (sky_z).

The palette (brief 60 "The layered material palette"): each piece writes its values role. The collar's stone is
PLINTH (the collar's own role) with SKY GATE's accent metal (V.accent_metal) on its eave's lip, the piers through the
skin STONE on blocks 0 and 1 and FIN on the legs and the lintel (FIN_PIERED, the skin's pier_finish), the pilasters
FIN, the bands carry the accent metal, the caps STONE on tops and SOFFIT under the lintel, the seal's frame the accent
metal. The skin spans from V.grade_z(SKY GATE) up are graded (their reveals the skin's graded finish); every skin uses
one joint pitch, V.joint_pitch of the tower's joint parts at V.JOINT_PITCH.

API
    KEY: the tower key. RUN_COUNTS: {role: lines} add() returns, per seoul_towers_kit's contract.
    form_at(centre, bearing_deg, toward, top_z) -> Form: the form about centre, its D axis on bearing_deg (plan
        degrees, outward) and its arrival-side leg on the side the plan direction `toward` points; build_form(ctx) ->
        bearing_deg -> Form about the origin (place_on_pad's build_form).
    placement(ctx) -> (centre, bearing_deg): seoul_towerkit_form.place_on_pad with MEETS_COLLAR.
    frame(ctx) -> Frame(centre, bearing, turn_deg, along, out): the placement, the blocks' turn (chamfered's), the
        unit plan direction of the W axis and of the D axis pointing away from the drum.
    form(ctx) -> Form: placed; blocks in BLOCKS order.
    top(ctx) -> z; arrival(ctx) -> Point2: the unit plan direction toward the arrival (the boulevard).
    sky_z(ctx) -> z: the sky floor's level (above; seoul_towers_sky_floor.SKY_Z_FN).
    clip(shape, origin, normal) -> Shape: a convex Shape's part on the side of the line through origin that normal
        points away from (its edge kinds kept; the cut edge FACE_MAIN).
    opening(form) -> Outline: the opening's plan rectangle (the slab less both legs), the sill's and soffit's outline.
    ledge_outline(form, along) -> Outline: the planted ledge's plan, centred in the opening.
    seal_face(ctx, form) -> Face; seal_point(face) -> Point3; seal_cut(face) -> Cut.
    housed_column(ctx, column_id) -> Column(id, envelope, top): a HOUSED_IDS column's shaft envelope's plan corners and
        top (seoul_production.rig_envelopes, role ENVELOPE_COLUMN); ValueError unless exactly one.
    pilaster_face(form, column) -> Face: block 0's main face nearest the column's centre (ValueError on a chamfer).
    in_front(face, envelope) -> Outline: the envelope's corners, those behind the face's line moved square onto it.
    pilaster(ctx, form, column_id) -> Pilaster(face, envelope, z0, z1, plan): a housed column's pilaster's inputs and
        its plan (seoul_towerkit_fin.pilaster_plan: spec() has no sink); pilasters(ctx, form) -> (Pilaster, ...): one
        per HOUSED_IDS column, in that order; pilaster_cut(plan) -> Cut.
    joint_bearing(ctx) -> plan degrees: the joint's axis, its pad's gallery (seoul_towers_joint's rule).
    joint_quad(ctx, form, centre) -> seoul_stadium_joint_block.Quad: the collar's drum-side opening.
    door_face(form, out) -> Face: block 0's main face whose normal leans most along out (the plan direction away from
        the drum); street_door(face, head) -> Cut: the street door on it (above); collar_door(door, face) -> Cut: the
        door moved out COLLAR_PROUD onto the collar's outer face.
    site(ctx) -> Site(frame, form, door, terrace, joint): SKY GATE placed, its street door (a Cut on block 0's face,
        what the lobby's hall reads as site(ctx).door), its terrace door's cut and its joint's Quad; spec() and add()
        share it.
    terrace_cut(ctx, form, door) -> Cut: a TerraceDoor's open cut (above).
    pilaster_proud(plan, z0) -> Proud: a pilaster as proud stone (above).
    base_spec(ctx) -> TowerSpec: the form, the band tops, the pattern, the collar's heights, the proud solids (the
        collar and the pilasters, their outlines callables) and SKY GATE's own cuts (the seal's, the pilasters' raised
        to its cap's top, the joint opening's shaft edge, the street door, the terrace door); no cut another module
        exports. spec(ctx) -> TowerSpec: base_spec, since SKY GATE takes no exported cuts.
    rings(form, z) -> [Shape]: the shapes a band whose top is z rings: the foot shapes of the FOOT_BANDED blocks whose
        foot is BAND_H under z, then the top shapes of the BANDED blocks whose top is z.
    band_tops(form) -> (z, ...): the bands' tops, ascending.
    opening_side(form, i, face) -> bool: whether face is a leg's inner face (no band runs over it).
    skin_spans(spec) -> [(block, z0, z1)]: each block's skin: from its foot (the collar's top on block 0, the cap's top
        on a block standing on a cap) to its band's underside, or its top when it has no band.
    joints_at_base(spec) -> int; joint_pitch(spec) -> float: the tower's joint parts at V.JOINT_PITCH (every skin run on
        a dropped writer), and V.joint_pitch of them.
    terrace_site(ctx) -> TerraceSite: the terrace's default door (seoul_towers_terrace_ledge.default_site: where the
        line along plan x from the lift hall's mouth meets block 0's face), the lift laid out from the tower's centre.
    add(ctx, rows, ids, parent_model, stream) -> AddOut(counts, eave_lines, chamfer_lines): the tower through its own
        seoul_towerkit_sink.Sink (prefix KEY): the collar with its two openings, the skins and brackets, the bands, the
        caps, the ledge, the pilasters and the seal. The show lines are returned for the core's show step: an eave line
        per band ring (RUN_COUNTS: one per BANDED block) and a chamfer line per chamfer face.
    BLOCKS: BLOCK_BASE, BLOCK_SLAB, BLOCK_LEG_ARRIVAL, BLOCK_LEG_FAR, BLOCK_LINTEL (the form's block indices).

The suite: python3 studio/context/tests/seoul_tower_skygate_test.py
"""
from __future__ import annotations

import math
import sys
from dataclasses import dataclass
from pathlib import Path
from typing import Any, Callable, Tuple

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_production as SPD  # noqa: E402
import seoul_production_rig as PR  # noqa: E402
import seoul_production_rigtable as RT  # noqa: E402
import seoul_rows as SR  # noqa: E402
import seoul_stadium_dims as SDIM  # noqa: E402
import seoul_towerkit_band as BD  # noqa: E402
import seoul_towerkit_bracket as BR  # noqa: E402
import seoul_towerkit_cap as CP  # noqa: E402
import seoul_towerkit_collar as CL  # noqa: E402
import seoul_towerkit_face as FQ  # noqa: E402
import seoul_towerkit_fin as FN  # noqa: E402
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_glyphs as GL  # noqa: E402
import seoul_towerkit_planter as PL  # noqa: E402
import seoul_towerkit_rhythm as RH  # noqa: E402
import seoul_towerkit_seal as SL  # noqa: E402
import seoul_towerkit_show as SH  # noqa: E402
import seoul_towerkit_sink as SK  # noqa: E402
import seoul_towerkit_skin as SN  # noqa: E402
import seoul_towerkit_spec as SP  # noqa: E402
import seoul_towerkit_values as V  # noqa: E402
import seoul_towers_crown_gate as GATE  # noqa: E402
import seoul_towers_drum_line as DL  # noqa: E402
import seoul_towers_layout as TLY  # noqa: E402
import seoul_towers_lift as LF  # noqa: E402
import seoul_towers_loft as TL  # noqa: E402
import seoul_towers_roof_seat as SEAT  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402
import seoul_towers_terrace_ledge as TLG  # noqa: E402
import seoul_towers_values as TV  # noqa: E402

KEY = V.TOWER_SKYGATE

# -------------------------------------------------------------------------------------------------- the user's numbers
BASE_W, BASE_D = 565.0, 395.0    # item 8: block 0 (W across the bearing, D along it)
BASE_TOP = 1000.0                # item 8: block 0's top, block 1's foot
SLAB_W, SLAB_D = 540.0, 375.0    # item 8: block 1, the legs' and the lintel's outline
SLAB_TOP = 1700.0                # item 8: block 1's top, the opening's foot
OPENING_W = 325.0                # item 8: the opening across
LINTEL_FOOT = 2560.0             # item 8: the opening's top, the lintel's foot
CHAMFER = 0.15                   # item 8 (as GUST's): each cut's leg, a share of the block's shorter side
LEDGE_W = OPENING_W              # item 8: the planted ledge spans the opening
LEDGE_D = 220.0                  # item 8: the ledge's depth through the opening
SEAL_Z = 2400.0                  # item 10: the seal's centre on the arrival-side leg
HOUSED_COLUMNS = (4,)            # brief 60's later answers (b2): rig column 004 housed in a stone pilaster

# ---------------------------------------------------------------------------------------------------- sources
TOP_M = GATE.TOP_M               # the archive's 800 m: today's SKY GATE top (seoul_towers_crown_gate)
PIER_W = RH.PIER_W               # a stone pier's width: the seal's surround
GRADE_Z = V.grade_z(KEY)         # height grading: a skin span from here up is graded
ACCENT_METAL = V.accent_metal(KEY)
HOUSED_IDS = tuple(RT.RIG_ID % (RT.Role.MEGACOLUMN, n) for n in HOUSED_COLUMNS)
STREET = 0.0

# ---------------------------------------------------------------------------------------------------- names
BLOCK_BASE, BLOCK_SLAB, BLOCK_LEG_ARRIVAL, BLOCK_LEG_FAR, BLOCK_LINTEL = range(5)
BLOCKS = (BLOCK_BASE, BLOCK_SLAB, BLOCK_LEG_ARRIVAL, BLOCK_LEG_FAR, BLOCK_LINTEL)
LEGS = (BLOCK_LEG_ARRIVAL, BLOCK_LEG_FAR)
ON_CAP = (BLOCK_SLAB,) + LEGS    # the blocks standing on a cap (block 0's step, the sill): their skins start on it
BANDED = (BLOCK_BASE, BLOCK_SLAB, BLOCK_LINTEL)   # the blocks with a band on their top (module docstring "Bands")
FOOT_BANDED = (BLOCK_LINTEL,)    # the blocks with a band on their foot, its top BAND_H up (the lintel's, over the legs)
FIN_PIERED = LEGS + (BLOCK_LINTEL,)  # the blocks whose skin's piers are FIN (module docstring "The palette")
PARTS_META = SR.FIELDS[SR.KEY_PARTS].index("meta")          # seoul_rows' Parts column naming a part's Meta row
META_COMPONENT = SR.FIELDS[SR.KEY_META].index("component")  # seoul_rows' Meta column naming its component
TOWER_KEY_COL, TOWER_GALLERY_COL = 0, 7                     # seoul_towers_values.TOWERS columns: key, gallery
# seoul_towers_terrace_plan.door_spot's fields door_row reads, and its row's skin cut {ax, ay, bx, by, z0, z1}
SPOT_AT, SPOT_T, SPOT_N, SPOT_WIDTH, SPOT_FACET, SPOT_Z0, SPOT_Z1 = "at", "t", "n", "width", "facet", "z0", "z1"
ROW_CUT, CUT_AX, CUT_AY, CUT_BX, CUT_BY, CUT_Z0, CUT_Z1 = "cut", "ax", "ay", "bx", "by", "z0", "z1"
# seoul_towers_lift.lift_layout's fields the terrace's default door reads
LAY_SIDE, LAY_X, LAY_MOUTH, LAY_CY, LAY_V0, LAY_V1 = "s", "x", "um", "cy", "v0", "v1"

# the show lines add() returns (seoul_towers_kit's contract): an eave line per band ring (one per BANDED block and one
# per FOOT_BANDED block), and a chamfer line per chamfer face: CORNERS on a whole chamfered block (base, slab, lintel),
# half of them on each leg (the opening takes the inner ones)
CORNERS = 4
WHOLE_BLOCKS = (BLOCK_BASE, BLOCK_SLAB, BLOCK_LINTEL)
RUN_COUNTS = {V.SHOW_EAVE: len(BANDED) + len(FOOT_BANDED),
              V.SHOW_CHAMFER: CORNERS * len(WHOLE_BLOCKS) + CORNERS // 2 * len(LEGS)}

# ---------------------------------------------------------------------------------------------------- geometry
QUARTER_TURN = 90.0              # degrees: chamfered's D axis (local y) is a quarter turn from its W axis (local x)
HALF = 0.5
ORIGIN: F.Point2 = (0.0, 0.0)    # build_form's centre: place_on_pad translates the form from there

Line = list[SH.Node]


@dataclass(frozen=True)
class Frame:
    centre: F.Point2
    bearing: float
    turn_deg: float
    along: F.Point2
    out: F.Point2


@dataclass(frozen=True)
class Column:
    id: str
    envelope: F.Outline
    top: float


@dataclass(frozen=True)
class Pilaster:
    face: F.Face
    envelope: F.Outline
    z0: float
    z1: float
    plan: FN.PilasterOut


@dataclass(frozen=True)
class Site:
    """SKY GATE placed, with its street door and its joint's opening: what spec() and add() share."""

    frame: Frame
    form: F.Form
    door: SP.Cut                 # the street door on block 0's face (the lobby's hall reads it), CUT_OPEN
    terrace: SP.Cut              # the terrace door's cut on block 0's face over the collar, CUT_OPEN
    joint: Any                   # seoul_stadium_joint_block.Quad: the collar's drum-side opening


@dataclass(frozen=True)
class AddOut:
    counts: dict[str, int]
    eave_lines: list[Line]
    chamfer_lines: list[Line]


def _dot(a: F.Point2, b: F.Point2) -> float:
    return a[0] * b[0] + a[1] * b[1]


def _sub(a: F.Point2, b: F.Point2) -> F.Point2:
    return (a[0] - b[0], a[1] - b[1])


def _unit(v: F.Point2) -> F.Point2:
    n = math.hypot(v[0], v[1])
    return (v[0] / n, v[1] / n)


def _mean(pts: F.Outline) -> F.Point2:
    return (sum(p[0] for p in pts) / len(pts), sum(p[1] for p in pts) / len(pts))


def _dropped_sink() -> Tuple[SR.RowWriter, SK.Sink]:
    """A sink over a row writer that is then dropped: for counting or planning without building."""
    rows = SR.RowWriter()
    return rows, SK.Sink(rows, TR.HouseIds(), 0, KEY, SR.STREAM_PERSISTENT)


# ---------------------------------------------------------------------------------------------------- the form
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


def _axes(bearing_deg: float) -> Tuple[float, F.Point2, F.Point2]:
    """(turn_deg, along, out): chamfered's turn for a D axis on the bearing, the W axis and the D axis (outward)."""
    turn = bearing_deg - QUARTER_TURN
    along = (math.cos(math.radians(turn)), math.sin(math.radians(turn)))
    out = (math.cos(math.radians(bearing_deg)), math.sin(math.radians(bearing_deg)))
    return turn, along, out


def _legs(slab: F.Shape, centre: F.Point2, along: F.Point2, toward: F.Point2) -> Tuple[F.Shape, F.Shape]:
    """(arrival-side leg, far leg): the slab beyond each of the opening's side lines."""
    half = OPENING_W * HALF
    c, a = centre, along
    plus = clip(slab, (c[0] + a[0] * half, c[1] + a[1] * half), (-a[0], -a[1]))
    minus = clip(slab, (c[0] - a[0] * half, c[1] - a[1] * half), a)
    return (plus, minus) if _dot(along, toward) > 0 else (minus, plus)


def _prism(sh: F.Shape, z0: float, z1: float) -> F.Block:
    return F.Block(sh, sh, z0, z1)


def form_at(centre: F.Point2, bearing_deg: float, toward: F.Point2, top_z: float) -> F.Form:
    turn, along, _ = _axes(bearing_deg)
    base = F.chamfered(centre, BASE_W, BASE_D, CHAMFER, turn)
    slab = F.chamfered(centre, SLAB_W, SLAB_D, CHAMFER, turn)
    leg_a, leg_f = _legs(slab, centre, along, toward)
    blocks = {BLOCK_BASE: _prism(base, STREET, BASE_TOP), BLOCK_SLAB: _prism(slab, BASE_TOP, SLAB_TOP),
              BLOCK_LEG_ARRIVAL: _prism(leg_a, SLAB_TOP, LINTEL_FOOT),
              BLOCK_LEG_FAR: _prism(leg_f, SLAB_TOP, LINTEL_FOOT),
              BLOCK_LINTEL: _prism(slab, LINTEL_FOOT, top_z)}
    return F.Form(tuple(blocks[i] for i in BLOCKS))


def top(ctx: Any) -> float:
    return ctx.z(TOP_M)


def sky_z(ctx: Any) -> float:
    """The sky floor's level: its slab (the sky shell's SLAB_T) on the lintel's foot."""
    import seoul_towers_sky_values as SKV   # loaded here: it loads the towers' records

    return LINTEL_FOOT + SKV.SLAB_T


def arrival(ctx: Any) -> F.Point2:
    return TL.axis_side(ctx, KEY, TL.ALONG_AXIS)


def build_form(ctx: Any) -> Callable[[float], F.Form]:
    """place_on_pad's build_form: the form about the origin for a bearing."""
    toward, top_z = arrival(ctx), top(ctx)
    return lambda bearing_deg: form_at(ORIGIN, bearing_deg, toward, top_z)


def placement(ctx: Any) -> Tuple[F.Point2, float]:
    return F.place_on_pad(ctx, KEY, build_form(ctx), F.MEETS_COLLAR)


def frame(ctx: Any) -> Frame:
    centre, bearing = placement(ctx)
    turn, along, out = _axes(bearing)
    return Frame(centre, bearing, turn, along, out)


def _form_of(ctx: Any, fr: Frame) -> F.Form:
    return form_at(fr.centre, fr.bearing, arrival(ctx), top(ctx))


def form(ctx: Any) -> F.Form:
    return _form_of(ctx, frame(ctx))


def _inner_edge(leg: F.Shape, fm: F.Form) -> F.Segment2:
    """A leg's inner face (the opening's side): its edge whose outward normal points most toward the slab's centre."""
    centre = _mean(fm.blocks[BLOCK_SLAB].bottom.points)
    pts = leg.points
    n = len(pts)
    best = max(range(n), key=lambda i: _dot(F.edge_normal(pts[i], pts[(i + 1) % n]),
                                            _unit(_sub(centre, pts[i]))))
    return (pts[best], pts[(best + 1) % n])


def opening(fm: F.Form) -> F.Outline:
    """The slab's outline less both legs: the rectangle between the legs' inner faces, through the slab."""
    out = fm.blocks[BLOCK_SLAB].bottom
    for leg in LEGS:
        a, b = _inner_edge(fm.blocks[leg].bottom, fm)
        nrm = F.edge_normal(a, b)
        out = clip(out, a, (-nrm[0], -nrm[1]))
    return out.points


def ledge_outline(fm: F.Form, along: F.Point2) -> F.Outline:
    """The planted ledge's plan: LEDGE_W along the W axis by LEDGE_D, centred in the opening."""
    c = _mean(opening(fm))
    a, d = along, (-along[1], along[0])
    hw, hd = LEDGE_W * HALF, LEDGE_D * HALF
    return tuple((c[0] + a[0] * s * hw + d[0] * t * hd, c[1] + a[1] * s * hw + d[1] * t * hd)
                 for s, t in ((-1, -1), (1, -1), (1, 1), (-1, 1)))


def _foot_band_top(b: F.Block) -> float:
    return b.z0 + V.BAND_H


def band_tops(fm: F.Form) -> Tuple[float, ...]:
    return tuple(sorted({fm.blocks[i].z1 for i in BANDED} | {_foot_band_top(fm.blocks[i]) for i in FOOT_BANDED}))


def rings(fm: F.Form, z: float) -> list[F.Shape]:
    return ([fm.blocks[i].bottom for i in FOOT_BANDED if _foot_band_top(fm.blocks[i]) == z]
            + [fm.blocks[i].top for i in BANDED if fm.blocks[i].z1 == z])


def opening_side(fm: F.Form, i: int, face: F.Face) -> bool:
    """Whether the face is a leg's inner face (the opening's side): no band runs over it."""
    return i in LEGS and (face.a0, face.b0) == _inner_edge(fm.blocks[i].bottom, fm)


# ---------------------------------------------------------------------------------------------------- the seal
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


def seal_cut(face: F.Face) -> SP.Cut:
    """The seal's square and a pier's surround round it, on its face."""
    reach = V.SEAL_SIZE * HALF + PIER_W
    u = _unit(_sub(face.b0, face.a0))
    c = seal_point(face)
    return SP.Cut((c[0] - u[0] * reach, c[1] - u[1] * reach), (c[0] + u[0] * reach, c[1] + u[1] * reach),
                  SEAL_Z - reach, SEAL_Z + reach)


# ---------------------------------------------------------------------------------------------------- the pilaster
def housed_column(ctx: Any, column_id: str) -> Column:
    mine = [e for e in SPD.rig_envelopes(ctx) if e[SEAT.ENV_ROLE] == PR.ENVELOPE_COLUMN and e[SEAT.ENV_ID] == column_id]
    if len(mine) != 1:
        raise ValueError("seoul_tower_skygate: %s has %d shaft envelopes, not one" % (column_id, len(mine)))
    return Column(column_id, tuple(SEAT.box_rect(mine[0])), SEAT.box_z(mine[0])[1])


def _segment_distance(p: F.Point2, a: F.Point2, b: F.Point2) -> float:
    ab = _sub(b, a)
    t = min(1.0, max(0.0, _dot(_sub(p, a), ab) / _dot(ab, ab)))
    return math.dist(p, (a[0] + ab[0] * t, a[1] + ab[1] * t))


def pilaster_face(fm: F.Form, column: Column) -> F.Face:
    c = _mean(column.envelope)
    face = min(fm.faces(BLOCK_BASE), key=lambda f: _segment_distance(c, f.a0, f.b0))
    if face.kind != F.FACE_MAIN:
        raise ValueError("seoul_tower_skygate: %s stands nearest block 0's chamfer face %d, not a main face"
                         % (column.id, face.index))
    return face


def in_front(face: F.Face, envelope: F.Outline) -> F.Outline:
    """The envelope's corners, those behind the face's line moved square onto it (the skin's stone behind the
    pilaster's cut houses the part behind the face)."""
    a, b = FN.face_line(face, face.z0)
    n = F.edge_normal(a, b)
    out = []
    for p in envelope:
        d = _dot(_sub(p, a), n)
        out.append((p[0] - n[0] * d, p[1] - n[1] * d) if d < 0 else p)
    return tuple(out)


def pilaster(ctx: Any, fm: F.Form, column_id: str) -> Pilaster:
    column = housed_column(ctx, column_id)
    face = pilaster_face(fm, column)
    envelope = in_front(face, column.envelope)
    z0, z1 = ctx.studs(SDIM.DRUM_TOP), column.top + V.PILASTER_COVER
    return Pilaster(face, envelope, z0, z1, FN.pilaster_plan(face, envelope, z0, z1))


def pilasters(ctx: Any, fm: F.Form) -> Tuple[Pilaster, ...]:
    return tuple(pilaster(ctx, fm, cid) for cid in HOUSED_IDS)


def pilaster_proud(plan: FN.PilasterOut, z0: float) -> SP.Proud:
    """The pilaster as proud stone (EDGE_FIN) from z0 to its cap's top, its plan pilaster_plan's outline."""
    outline = tuple(plan.outline)
    return SP.Proud(V.EDGE_FIN, z0, plan.top, lambda z: [outline])


def pilaster_cut(out: FN.PilasterOut) -> SP.Cut:
    """The pilaster's cut raised to its cap's top, so the stone behind the cap is stone too."""
    return SP.Cut(out.cut.a, out.cut.b, out.cut.z0, out.top)


# ---------------------------------------------------------------------------------------------------- the joint
def joint_bearing(ctx: Any) -> float:
    """The joint's axis about ctx.root: the gallery of the archive tower whose pad SKY GATE stands on
    (seoul_towers_loft.PADS, seoul_stadium_dims.GALLERIES), as seoul_towers_joint reads it."""
    gallery = next(row[TOWER_GALLERY_COL] for row in TV.TOWERS if row[TOWER_KEY_COL] == TL.PADS[KEY])
    return DL.archive_dir(ctx, dict((g[0], g[1]) for g in SDIM.GALLERIES)[gallery])


def joint_quad(ctx: Any, fm: F.Form, centre: F.Point2) -> Any:
    """The collar's opening over the drum span (seoul_stadium_joint_block.opening)."""
    import seoul_stadium_joint_block as JB   # loaded here: it loads the towers' layout

    shaft = fm.outlines_at(STREET)[0]
    return JB.opening(ctx, JB.Joint(CL.outer_outline(shaft), shaft, centre, joint_bearing(ctx)))


# ---------------------------------------------------------------------------------------------------- the street door
def door_face(fm: F.Form, out: F.Point2) -> F.Face:
    """Block 0's main face whose outward normal leans most along out (away from the drum)."""
    return max((f for f in fm.faces(BLOCK_BASE) if f.kind == F.FACE_MAIN), key=lambda f: _dot(f.normal, out))


def street_door(face: F.Face, head: float) -> SP.Cut:
    """The street door: ENTRANCE_W wide, centred on the face's bottom edge, from the street to head."""
    u = _unit(_sub(face.b0, face.a0))
    mid = ((face.a0[0] + face.b0[0]) * HALF, (face.a0[1] + face.b0[1]) * HALF)
    half = TLY.ENTRANCE_W * HALF
    return SP.Cut((mid[0] - u[0] * half, mid[1] - u[1] * half), (mid[0] + u[0] * half, mid[1] + u[1] * half),
                  STREET, head, V.CUT_OPEN)


def collar_door(door: SP.Cut, face: F.Face) -> SP.Cut:
    """The door moved out COLLAR_PROUD along its face's normal: the collar's opening on its outer face."""
    n, k = face.normal, V.COLLAR_PROUD
    return SP.Cut((door.a[0] + n[0] * k, door.a[1] + n[1] * k), (door.b[0] + n[0] * k, door.b[1] + n[1] * k),
                  door.z0, door.z1, door.kind)


# ---------------------------------------------------------------------------------------------------- the spec
def _collar_heights(ctx: Any) -> Tuple[float, float]:
    return (STREET, ctx.studs(SDIM.DRUM_TOP))


def site(ctx: Any) -> Site:
    fr = frame(ctx)
    fm = _form_of(ctx, fr)
    head = _collar_heights(ctx)[1] - CL.HEAD_H
    terrace = terrace_cut(ctx, fm, _terrace_site(ctx, fr, fm).doors[0])
    return Site(fr, fm, street_door(door_face(fm, fr.out), head), terrace, joint_quad(ctx, fm, fr.centre))


def _spec_of(ctx: Any, st: Site) -> SP.TowerSpec:
    fm, quad = st.form, st.joint
    collar = _collar_heights(ctx)
    meets = F.meeting_outlines(fm, F.MEETS_COLLAR)
    pils = pilasters(ctx, fm)
    proud = (SP.Proud(V.EDGE_COLLAR, collar[0], collar[1], lambda z: list(meets)),
             *(pilaster_proud(p.plan, p.z0) for p in pils))
    cuts = (seal_cut(seal_face(ctx, fm)), *(pilaster_cut(p.plan) for p in pils),
            SP.Cut(quad.shaft_a, quad.shaft_b, quad.z0, quad.z1, V.CUT_OPEN), st.door, st.terrace)
    return SP.TowerSpec(KEY, fm, band_tops(fm), V.PATTERN_TTEULSAL, collar, proud, cuts)


def base_spec(ctx: Any) -> SP.TowerSpec:
    return _spec_of(ctx, site(ctx))


def spec(ctx: Any) -> SP.TowerSpec:
    """base_spec: SKY GATE takes no cuts other modules export."""
    return base_spec(ctx)


def skin_spans(ts: SP.TowerSpec) -> list[Tuple[int, float, float]]:
    """(block, z0, z1) per block: from its foot (the collar's top where the collar covers it, the cap's top on a block
    standing on a cap, its foot band's top) to its band's bottom, or its top when it has none."""
    out = []
    for i, b in enumerate(ts.form.blocks):
        z0 = b.z0
        if ts.collar is not None and ts.collar[0] <= b.z0 < ts.collar[1]:
            z0 = ts.collar[1]
        elif i in ON_CAP:
            z0 = b.z0 + V.CAP_T
        elif i in FOOT_BANDED:
            z0 = _foot_band_top(b)
        out.append((i, z0, b.z1 - V.BAND_H if i in BANDED else b.z1))
    return out


# ---------------------------------------------------------------------------------------------------- the build
def _skin(sink: SK.Sink, ts: SP.TowerSpec, i: int, face: F.Face, z0: float, z1: float,
          pitch: float) -> SN.SkinOut:
    cuts = FQ.cuts_on(ts, i, face.index, z0, z1) if face.kind == F.FACE_MAIN else ()
    finish = V.FIN if i in FIN_PIERED else V.STONE
    return SN.skin(sink, face, z0, z1, pattern=ts.pattern, joint_pitch=pitch, graded=z0 >= GRADE_Z, cuts=cuts,
                   pier_finish=finish)


def joints_at_base(ts: SP.TowerSpec) -> int:
    """The tower's joint parts at V.JOINT_PITCH: every skin run on a dropped writer, its parts under a Meta of
    component seoul_towerkit_skin.COMPONENT_JOINT counted."""
    rows, dry = _dropped_sink()
    for i, z0, z1 in skin_spans(ts):
        for face in ts.form.faces(i):
            _skin(dry, ts, i, face, z0, z1, V.JOINT_PITCH)
    metas = rows.decoded()[SR.KEY_META]
    joint = {m + 1 for m, row in enumerate(metas) if row[META_COMPONENT] == SN.COMPONENT_JOINT}
    return sum(1 for p in range(1, rows.count() + 1) if rows.part(p)[PARTS_META] in joint)


def joint_pitch(ts: SP.TowerSpec) -> float:
    return V.joint_pitch(joints_at_base(ts))


def _skins(sink: SK.Sink, ts: SP.TowerSpec) -> Tuple[dict[float, list[SN.Pier]], list[Line]]:
    """Every block's faces skinned at one joint pitch; the piers under each band (by its underside; not the legs'
    inner faces, which no band runs over), the chamfer faces' lines."""
    pitch = joint_pitch(ts)
    piers: dict[float, list[SN.Pier]] = {}
    chamfers: list[Line] = []
    for i, z0, z1 in skin_spans(ts):
        for face in ts.form.faces(i):
            got = _skin(sink, ts, i, face, z0, z1, pitch)
            if not opening_side(ts.form, i, face):
                piers.setdefault(z1, []).extend(got.piers)
            if face.kind == F.FACE_CHAMFER:
                chamfers.append(got.chamfer_line)
    return piers, chamfers


def _caps(sink: SK.Sink, fm: F.Form) -> None:
    """STONE on the tops (block 0's step, the sill, the roof), SOFFIT under the lintel over the opening."""
    gap = opening(fm)
    CP.cap(sink, fm.blocks[BLOCK_BASE].top.points, fm.blocks[BLOCK_SLAB].bottom.points, BASE_TOP, finish=V.STONE)
    CP.cap(sink, gap, None, SLAB_TOP, finish=V.STONE)
    CP.cap(sink, gap, None, LINTEL_FOOT, soffit=True, finish=V.SOFFIT)
    CP.cap(sink, fm.blocks[BLOCK_LINTEL].top.points, None, fm.top, finish=V.STONE)


def _collar(sink: SK.Sink, ctx: Any, st: Site) -> CL.CollarOut:
    """The collar round block 0 with the accent metal, the joint's opening and the street door through it."""
    z0, z1 = _collar_heights(ctx)
    door = collar_door(st.door, door_face(st.form, st.frame.out))
    return CL.collar(sink, st.form.outlines_at(STREET)[0], z0, z1, accent=ACCENT_METAL, openings=(st.joint, door))


def _ledge(sink: SK.Sink, fr: Frame, fm: F.Form) -> None:
    """The planted ledge, a solid bed standing on the sill's cap."""
    outline = ledge_outline(fm, fr.along)
    PL.planter(sink, outline, SLAB_TOP + V.CAP_T + V.PLANTER_H, depth=PL.least_width(outline) * HALF)


def add(ctx: Any, rows: Any, ids: Any, parent_model: int, stream: str) -> AddOut:
    """SKY GATE through the kit (module docstring)."""
    st = site(ctx)
    fr, fm = st.frame, st.form
    ts = _spec_of(ctx, st)
    sink = SK.Sink(rows, ids, parent_model, KEY, stream)
    _collar(sink, ctx, st)
    piers, chamfers = _skins(sink, ts)
    eaves: list[Line] = []
    for z in ts.bands:
        BR.brackets(sink, piers.get(z - V.BAND_H, []), z - V.BAND_H)
        for shape in rings(fm, z):
            eaves.append(BD.band(sink, shape, z, accent=ACCENT_METAL).eave_line)
    _caps(sink, fm)
    _ledge(sink, fr, fm)
    for p in pilasters(ctx, fm):
        FN.pilaster(sink, p.face, p.envelope, p.z0, p.z1)
    face = seal_face(ctx, fm)
    SL.seal(sink, seal_point(face), face.normal, GL.NAME_SKYGATE, accent=ACCENT_METAL)
    return AddOut(sink.counts(), eaves, chamfers)


# ---------------------------------------------------------------------------------------------------- the terrace
def _on_main_face(fm: F.Form, p: F.Point2) -> F.Point2:
    """p moved onto block 0's nearest main face, ENTRANCE_W or more from its ends (a door's leaves park beside it)."""
    face = min((f for f in fm.faces(BLOCK_BASE) if f.kind == F.FACE_MAIN),
               key=lambda f: _segment_distance(p, f.a0, f.b0))
    a, b = face.a0, face.b0
    u = _unit(_sub(b, a))
    s = min(max(_dot(_sub(p, a), u), TLY.ENTRANCE_W), math.dist(a, b) - TLY.ENTRANCE_W)
    return (a[0] + u[0] * s, a[1] + u[1] * s)


def _terrace_site(ctx: Any, fr: Frame, fm: F.Form) -> TLG.TerraceSite:
    lay = LF.lift_layout(ctx, None, centre=fr.centre)
    mouth = (lay[LAY_X](lay[LAY_MOUTH]), lay[LAY_CY] + (lay[LAY_V0] + lay[LAY_V1]) * HALF)
    face = fm.outlines_at(ctx.studs(SDIM.DRUM_TOP))[0]
    default = TLG.default_site(face, mouth, lay[LAY_SIDE], TLY.ENTRANCE_W)
    doors = tuple(TLG.TerraceDoor(_on_main_face(fm, d.at), d.width) for d in default.doors)
    return TLG.TerraceSite(doors, default.lift_side)


def terrace_site(ctx: Any) -> TLG.TerraceSite:
    """The terrace's door: seoul_towers_terrace_ledge.default_site's (the lift hall laid out from the tower's centre:
    seoul_towers_lift.lift_layout reads no tower record when given the centre) moved onto block 0's nearest main face,
    ENTRANCE_W or more from its ends, so its open cut lies on a main face (the default may fall on a chamfer)."""
    fr = frame(ctx)
    return _terrace_site(ctx, fr, _form_of(ctx, fr))


def terrace_cut(ctx: Any, fm: F.Form, door: TLG.TerraceDoor) -> SP.Cut:
    """The terrace door's open cut on block 0's face: seoul_towers_terrace_plan.door_row's cut (the door, its jambs
    and its head) for a door from the collar's top DOOR_H tall."""
    import seoul_towers_terrace_plan as TP   # loaded here: it loads the lobby and the towers' layout

    face = fm.outlines_at(ctx.studs(SDIM.DRUM_TOP))[0]
    k, _ = TLG.nearest_edge(face, door.at)
    t = _unit(_sub(face[(k + 1) % len(face)], face[k]))
    z0 = _collar_heights(ctx)[1]
    spot = {SPOT_AT: door.at, SPOT_T: t, SPOT_N: (t[1], -t[0]), SPOT_WIDTH: door.width, SPOT_FACET: k,
            SPOT_Z0: z0, SPOT_Z1: z0 + TLY.DOOR_H}
    cut = TP.door_row(spot)[ROW_CUT]
    return SP.Cut((cut[CUT_AX], cut[CUT_AY]), (cut[CUT_BX], cut[CUT_BY]), cut[CUT_Z0], cut[CUT_Z1], V.CUT_OPEN)
