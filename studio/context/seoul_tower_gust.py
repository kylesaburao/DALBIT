#!/usr/bin/env python3
"""바람 GUST, the pinwheel (brief 60 items 6, 10, 12 to 15 and the later answers): GUST's spec as frozen data and its
add(), which composes the shared tower kit's calls in kit.md's order ("Composition, for a tower module",
docs/detail-notes/60-towers/kit.md). How a piece looks is the kit's; this module holds GUST's numbers and the order of
its calls only. Pure Python 3 stdlib plus the kit and the plan sources it reads. Plan studs; z above the street.

The form (item 6): four chamfered blocks, each turned TURN_STEP anticlockwise seen from above on the one below, and
between blocks 3 and 4 the junction storey, a block of its own: block 3's outline inset by JUNCTION_INSET and turned
with block 3. Block 1's long side runs across the bearing, so its long faces face the drum. The junction is
MOONLIGHT's full storey (the user: "Full 92"), from MOONLIGHT's deck bottom to its deck top, its floor on MOONLIGHT's
lower floor, all read from Plan through context_plan. The blocks touch with no gap.

API
    SPEC: GustSpec, frozen: the blocks (BlockSpec w, d, z0, z1, turn, inset; the junction storey is the one with an
        inset), the chamfer, the junction (z0, z1, floor), the collar's top, the seal's centre height and the pattern
    shape_of(block, centre, bearing) -> Shape: a BlockSpec's chamfered outline about centre, moved in by its inset
        (each edge by the same distance, so a chamfer's leg shrinks by CUT_SHARE of it)
    form_at(centre, bearing) -> Form; placement(ctx) -> (centre, bearing): seoul_towerkit_form.place_on_pad with the
        collar meeting the drum (MEETS_COLLAR, the director's call) and answer 112's slide at the placed radius;
        form(ctx) -> Form: placed
    seal_face(ctx, form) -> Face: block 4's main face whose outward normal is nearest the arrival direction
        (seoul_towers_loft.axis_side ALONG_AXIS); a chamfer face is narrower than the seal, so it never takes it
    seal_cut(face) -> seoul_towerkit_spec.Cut: the seal's rectangle on its face, so the skin leaves stone behind it
    housed_columns(ctx) -> tuple[Column]: the rig columns GUST houses (HOUSED_COLUMNS, the director's call), each its
        shaft envelope's plan corners and top from seoul_production.rig_envelopes (role ENVELOPE_COLUMN: the foot to
        the cap plate's top), never typed; ValueError unless each has exactly one
    pilaster_face(f, column) -> int: the index of block 1's main face nearest the column's centre; ValueError when a
        chamfer face is nearer
    in_front(face, envelope) -> Outline: the envelope's corners, those behind the face's line moved square onto it
        (seoul_towerkit_face.EPS out, clear of float noise): the
        pilaster wraps the part in front of the face, and the stone the skin leaves behind the pilaster's cut (RECESS
        deep, seoul_towerkit_skin) houses the part behind it
    pilasters(ctx, f) -> tuple[Pilaster]: each housed column's pilaster on block 1 (column, face index, the envelope
        in front, z0 the collar's top, z1 the shaft's top + PILASTER_COVER) and its plan: seoul_towerkit_fin.pilaster
        run on a throwaway sink (outline, top, cut; no parts kept)
    pilaster_cut(out) -> Cut: a PilasterOut's cut from its foot to its top (its cap included), so the skin leaves
        stone behind the whole pilaster
    TerraceDoor(at, width), TerraceSite(doors, lift_side): STUB, b2's seoul_towers_terrace_ledge types (not on the
        kit or main yet): import them from there once it lands
    terrace_door(ctx, f) -> (lift_side, face index, at): the door from the lift hall onto the terrace: on the main face
        of block 1 whose outward normal faces lift_side most (seoul_towers_lift.lift_layout's s: +1 when the hall opens
        toward plan +x), at the foot of the square from the hall's mouth onto it (the hall's axis along plan x meets
        block 1 on a chamfer, since the core stays plan-square while block 1 turns); ValueError when the foot falls off
        the face
    terrace_site(ctx) -> TerraceSite: GUST's terrace for b2's terrace module (seoul_towers_terrace_plan.site_of):
        terrace_door's door, ENTRANCE_W wide (seoul_towers_layout, the default site's width), and its lift side
    door_cut(face, door) -> Cut: STUB, b2's seoul_towers_terrace_plan.door_row rule (use its cut once it lands): the
        door's opening and frame on the face, FIN2_W jambs each side, from the collar's top to DOOR_H + HEAD_H over it
    base_spec(ctx) -> seoul_towerkit_spec.TowerSpec: the placed form, the band tops (680, 1,340, the junction's band
        on block 3 at its foot, the top), the pattern, the collar (its outline place's meeting outline), the proud
        stone (the collar, and each pilaster as EDGE_FIN, pilaster_proud) and GUST's own cuts (the seal's, the
        pilasters', the terrace door's); it never reads the exporters (the face query's cuts=False path reads it, so
        spec -> exporters -> joints -> spec doesn't cycle)
    spec(ctx) -> TowerSpec: base_spec plus the exported cuts, the tie's and roof seat's shoes (shoe_cuts)
    pilaster_proud(f, pilaster) -> seoul_towerkit_spec.Proud: kind EDGE_FIN from the collar's top to the pilaster's
        capped top, its PilasterOut outline with the corners on block 1's face line moved TV.SET into the block
    skin_range(form, i) -> (z0, z1): block i's skin, to the bottom of its band, from: the collar's top on block 1 (no
        skin under the collar); its foot + CAP_T where the block below carries a top cap (its stone z to z + CAP_T);
        its foot over the junction storey (only the junction's soffit, below the foot)
    GRADE_Z: V.grade_z of GUST, block 4's foot; a skin span from it up is graded (skin(graded=True)).
    accent(piece) -> {ACCENT: V.accent_metal(GUST)} when the kit piece's signature takes ACCENT, else {}: band,
        junction and collar get it this way (the seal takes it always)
    joints_at_base(spec) -> int: GUST's joint parts at V.JOINT_PITCH, the skins run on a throwaway sink and their
        parts of Meta component seoul_towerkit_skin.COMPONENT_JOINT counted; joint_pitch(spec) -> float:
        V.joint_pitch of it, computed once per add() and passed to every skin
    RUN_COUNTS: {V.SHOW_EAVE: one per band top, V.SHOW_CHAMFER: one per chamfer face of each skinned block}: the show
        lines add() returns per role, whatever Kit switches on (seoul_towers_kit's contract), derived from SPEC's form
    add(ctx, rows, ids, parent_model, stream) -> GustOut(counts, eave_lines, chamfer_lines, pilasters): GUST through
        the kit on a seoul_towerkit_sink.Sink over rows (prefix the tower key) under parent_model: per block the skin of every
        face (its cuts seoul_towerkit_face.cuts_on over the skin's span, joint_pitch(spec), graded from GRADE_Z up),
        its brackets (none under the seal's width:
        the seal hangs as a plaque under block 4's band) and its band; the junction storey's shell, which builds block
        3's top band and the caps at the storey itself; a cap on each other block's top, a soffit under each overhang
        and the roof cap; the collar round block 1 from the street to its top (no holes: rig columns 005 and 006 rise
        through it, and the collar has no parameter for a member through its head); the pilasters
        (seoul_towerkit_fin.pilaster); the seal, in GUST's accent metal. Returns the sink's
        parts per piece, the show lines as lists of the kit's Nodes (the bands' eave lines, the junction's band's
        included, and the skin's chamfer lines; seoul_towers_kit publishes them) and the pilasters as built
    scratch(ctx, writer) -> None: add() into writer under a new Persistent model named for GUST (the scratch harness's
        entry point, seoul_tower_gust:scratch, which takes no return value); it draws no show lines
    checks(ctx) -> [(passed, message)]: the kit's form checks, then SPEC's laws on the placed form
    Site(face, door); site(ctx) -> Site: the street door (seoul_towers_lobby_hall reads site(ctx).door), a Cut of kind
        V.CUT_OPEN on block 1's face `face` at interior(ctx).lobby's entrance point, a before b along the face, from
        the street to the door's head, door_size() (seoul_towers_layout ENTRANCE_W by DOOR_H + FIN2_W, NEEDLE's
        door_size source); spec() never calls it (interior() reads the joint, which reads spec())
    street_door(face, at) -> Cut: that rule on any face point
    joint_bearing(ctx) -> degrees: GUST's joint axis, the gallery of the pad it stands on (seoul_towers_loft.PADS), as
        seoul_towers_joint.joint reads it
    joint_opening(ctx, f) -> seoul_stadium_joint_block.Quad: the drum-side passage through the collar
    collar_openings(ctx, f) -> (street, passage): the collar's openings: the street door moved out COLLAR_PROUD along
        its face's normal (NEEDLE's collar_opening rule, mirrored), and the passage. The street door takes no skin
        cut: the collar refuses a door reaching its head, and block 1's skin starts at the collar's top.
    The terrace door's cut (door_cut) is V.CUT_OPEN, so the skin leaves it open with stone reveals.

Not built here (later, other owners): the ground lobby and its lift rows, the terrace on the collar's top and its lift
stop (b2's terrace module), the sky-floor shell (empty until item 17), MOONLIGHT's move into the junction (item 18).

The suite: python3 studio/context/tests/seoul_tower_gust_test.py
"""
from __future__ import annotations

import inspect
import math
import sys
from dataclasses import dataclass, replace
from pathlib import Path
from typing import Any

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_production as SPD  # noqa: E402
import seoul_production_rig as PR  # noqa: E402
import seoul_production_rigtable as RT  # noqa: E402
import seoul_rows as SR  # noqa: E402
import seoul_stadium_dims as dims  # noqa: E402
import seoul_stadium_wall_forks as FORKS  # noqa: E402
import seoul_towerkit_band as KB  # noqa: E402
import seoul_towerkit_bracket as KBR  # noqa: E402
import seoul_towerkit_cap as KC  # noqa: E402
import seoul_towerkit_collar as KCO  # noqa: E402
import seoul_towerkit_face as FQ  # noqa: E402
import seoul_towerkit_fin as KFI  # noqa: E402
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_junction as KJ  # noqa: E402
import seoul_towerkit_seal as KSE  # noqa: E402
import seoul_towerkit_show as KSH  # noqa: E402
import seoul_towerkit_sink as KSI  # noqa: E402
import seoul_towerkit_skin as KSK  # noqa: E402
import seoul_towerkit_spec as KSP  # noqa: E402
import seoul_towerkit_values as V  # noqa: E402
import seoul_towers_loft as TL  # noqa: E402
import seoul_towers_roof_seat as SEAT  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402
import seoul_towers_values as TV  # noqa: E402

Line = list[KSH.Node]

# ---------------------------------------------------------------------------------------------------- sources
_P = TV.CP["P"]                                  # Plan's scalars (context_plan.plan_scalars)
_STREET = -TV.CP["GROUND_Z"]                     # MOONLIGHT's datum (Plan z 0) above the street
M_PER_STUD = TV.CP["M_PER_STUD"]


def _studs(m: float) -> float:
    return round(m / M_PER_STUD, TV.FACADE_DIGITS)


# ---------------------------------------------------------------------------------------------------- GUST's numbers
TOP_M = 900.0            # item 4 ("Keep the heights"): GUST's archive top, 900 m
CHAMFER = 0.15           # item 6: chamfered 15% (the cut's leg, a share of the shorter side, kit.md)
TURN_STEP = 30.0         # item 6: each block turns 30 degrees further, anticlockwise seen from above
TANGENT = 90.0           # item 6 and the massing: block 1's long side runs a quarter turn from the bearing (tangential)
BLOCK1_TOP = 680.0       # item 6: block 1, 560 x 430, from the street to 680
BLOCK2_TOP = 1340.0      # item 6: block 2, 530 x 410, to 1,340
SIZES = ((560.0, 430.0), (530.0, 410.0), (495.0, 385.0), (445.0, 340.0))   # item 6: (long, short) per block
SEAL_Z = 2925.0          # the director's call (brief 60, later answers): the seal's centre, clear of the sky floor
JUNCTION_Z0 = _STREET + _P["Z_DECK_BOT"]         # the user ("Full 92"): MOONLIGHT's deck bottom
JUNCTION_Z1 = _STREET + _P["Z_DECK_TOP"]         # MOONLIGHT's deck top: block 4 starts here
JUNCTION_FLOOR = _STREET + _P["Z_LOWER"]         # the junction's floor on MOONLIGHT's lower floor
COLLAR_TOP = _studs(dims.DRUM_TOP)               # the user ("The drum's top, 67"): the collar from the street to it
STREET = 0.0
CUT_SHARE = 2 - math.sqrt(2)                     # a 45-degree cut's leg shrinks by this share of an inset
TURN_TOL = 10.0 ** -TV.FACADE_DIGITS             # degrees: principal_yaw rounds to FACADE_DIGITS places
ORIGIN: F.Point2 = (0.0, 0.0)
HOUSED_COLUMNS = (5, 6)  # the director's call (brief 60): rig columns 005 and 006 housed in pilasters on block 1
HOUSED_IDS = tuple(RT.RIG_ID % (RT.Role.MEGACOLUMN, n) for n in HOUSED_COLUMNS)


@dataclass(frozen=True)
class BlockSpec:
    w: float             # the long side, tangential on block 1
    d: float             # the short side
    z0: float
    z1: float
    turn: float          # degrees anticlockwise from block 1's yaw
    inset: float         # the junction storey's inset inside the block below; 0 for a block


@dataclass(frozen=True)
class GustSpec:
    key: str
    blocks: tuple[BlockSpec, ...]
    chamfer: float
    junction: tuple[float, float]
    junction_floor: float
    collar_top: float
    seal_z: float
    pattern: str


def _blocks() -> tuple[BlockSpec, ...]:
    (w1, d1), (w2, d2), (w3, d3), (w4, d4) = SIZES
    return (BlockSpec(w1, d1, STREET, BLOCK1_TOP, 0.0, 0.0),
            BlockSpec(w2, d2, BLOCK1_TOP, BLOCK2_TOP, TURN_STEP, 0.0),
            BlockSpec(w3, d3, BLOCK2_TOP, JUNCTION_Z0, 2 * TURN_STEP, 0.0),
            BlockSpec(w3, d3, JUNCTION_Z0, JUNCTION_Z1, 2 * TURN_STEP, V.JUNCTION_INSET),   # turned with block 3
            BlockSpec(w4, d4, JUNCTION_Z1, _studs(TOP_M), 3 * TURN_STEP, 0.0))


SPEC = GustSpec(key=V.TOWER_GUST, blocks=_blocks(), chamfer=CHAMFER, junction=(JUNCTION_Z0, JUNCTION_Z1),
                junction_floor=JUNCTION_FLOOR, collar_top=COLLAR_TOP, seal_z=SEAL_Z, pattern=V.PATTERN_BITSAL)
JUNCTION = next(i for i, b in enumerate(SPEC.blocks) if b.inset > 0)   # the junction storey's block index
TOP = len(SPEC.blocks) - 1                                              # block 4, the seal's
GRADE_Z = V.grade_z(SPEC.key)     # height grading: a skin span from here up is graded (its piers' reveals BAND)
ACCENT = "accent"                 # the kit pieces' keyword for the tower's accent metal (V.accent_metal)
PARTS_META = SR.FIELDS[SR.KEY_PARTS].index("meta")         # seoul_rows' Parts column naming a part's Meta row
META_COMPONENT = SR.FIELDS[SR.KEY_META].index("component")  # seoul_rows' Meta column naming its component


@dataclass(frozen=True)
class Column:
    id: str
    envelope: F.Outline   # the shaft envelope's plan corners
    top: float            # the shaft envelope's top


@dataclass(frozen=True)
class Pilaster:
    column: Column
    face: int             # block 1's face index
    envelope: F.Outline   # the column's envelope in front of the face (in_front)
    z0: float
    z1: float
    plan: KFI.PilasterOut


@dataclass(frozen=True)
class GustOut:
    counts: dict[str, int]
    eave_lines: list[Line]
    chamfer_lines: list[Line]
    pilasters: tuple[KFI.PilasterOut, ...]


@dataclass(frozen=True)
class TerraceDoor:
    """STUB: seoul_towers_terrace_ledge.TerraceDoor (b2-60-terrace): at its middle on the face's line, its width."""
    at: F.Point2
    width: float


@dataclass(frozen=True)
class TerraceSite:
    """STUB: seoul_towers_terrace_ledge.TerraceSite (b2-60-terrace): its doors and the lift hall's side along x."""
    doors: tuple[TerraceDoor, ...]
    lift_side: int


# ---------------------------------------------------------------------------------------------------- the form
def shape_of(b: BlockSpec, centre: F.Point2, bearing_deg: float) -> F.Shape:
    leg = SPEC.chamfer * min(b.w, b.d) - b.inset * CUT_SHARE
    w, d = b.w - 2 * b.inset, b.d - 2 * b.inset
    return F.chamfered(centre, w, d, leg / min(w, d), bearing_deg + TANGENT + b.turn)


def form_at(centre: F.Point2, bearing_deg: float) -> F.Form:
    blocks = []
    for b in SPEC.blocks:
        s = shape_of(b, centre, bearing_deg)
        blocks.append(F.Block(s, s, b.z0, b.z1))
    return F.Form(tuple(blocks))


def placement(ctx: Any) -> tuple[F.Point2, float]:
    return F.place_on_pad(ctx, SPEC.key, lambda bearing_deg: form_at(ORIGIN, bearing_deg), F.MEETS_COLLAR)


def form(ctx: Any) -> F.Form:
    return form_at(*placement(ctx))


def band_tops() -> tuple[float, ...]:
    return tuple(b.z1 for i, b in enumerate(SPEC.blocks) if i != JUNCTION)


# ---------------------------------------------------------------------------------------------------- the seal
def seal_face(ctx: Any, f: F.Form) -> F.Face:
    arrival = TL.axis_side(ctx, SPEC.key, TL.ALONG_AXIS)
    mains = [face for face in f.faces(TOP) if face.kind == F.FACE_MAIN]
    return max(mains, key=lambda face: face.normal[0] * arrival[0] + face.normal[1] * arrival[1])


def seal_centre(face: F.Face) -> F.Point3:
    return ((face.a0[0] + face.b0[0]) / 2, (face.a0[1] + face.b0[1]) / 2, SPEC.seal_z)


def seal_cut(face: F.Face) -> KSP.Cut:
    cx, cy, cz = seal_centre(face)
    length, half = math.dist(face.a0, face.b0), V.SEAL_SIZE / 2
    tx, ty = (face.b0[0] - face.a0[0]) / length, (face.b0[1] - face.a0[1]) / length
    return KSP.Cut((cx - tx * half, cy - ty * half), (cx + tx * half, cy + ty * half), cz - half, cz + half)


def clear_of_seal(face: F.Face, piers: list[KSK.Pier]) -> list[KSK.Pier]:
    """The piers whose span stays off the seal's width (the director: no brackets over the seal)."""
    cut = seal_cut(face)
    s0, s1 = F.face_span(face, cut.a, cut.b)

    def span(p: KSK.Pier) -> tuple[float, float]:
        s = F.face_span(face, (p.centre[0], p.centre[1]), (p.centre[0], p.centre[1]))[0]
        return (s - p.width / 2, s + p.width / 2)

    return [p for p in piers if span(p)[1] <= s0 or span(p)[0] >= s1]


# ---------------------------------------------------------------------------------------------------- the pilasters
def housed_columns(ctx: Any) -> tuple[Column, ...]:
    shafts = [e for e in SPD.rig_envelopes(ctx)
              if e[SEAT.ENV_ROLE] == PR.ENVELOPE_COLUMN and e[SEAT.ENV_ID] in HOUSED_IDS]
    out = []
    for cid in HOUSED_IDS:
        mine = [e for e in shafts if e[SEAT.ENV_ID] == cid]
        if len(mine) != 1:
            raise ValueError("seoul_tower_gust: %s has %d shaft envelopes, not one" % (cid, len(mine)))
        out.append(Column(cid, tuple(SEAT.box_rect(mine[0])), SEAT.box_z(mine[0])[1]))
    return tuple(out)


def _segment_distance(p: F.Point2, a: F.Point2, b: F.Point2) -> float:
    ab = (b[0] - a[0], b[1] - a[1])
    t = ((p[0] - a[0]) * ab[0] + (p[1] - a[1]) * ab[1]) / (ab[0] ** 2 + ab[1] ** 2)
    t = min(1.0, max(0.0, t))
    return math.dist(p, (a[0] + ab[0] * t, a[1] + ab[1] * t))


def pilaster_face(f: F.Form, column: Column) -> int:
    n = len(column.envelope)
    c = (sum(p[0] for p in column.envelope) / n, sum(p[1] for p in column.envelope) / n)
    faces = f.faces(0)
    k = min(range(len(faces)), key=lambda j: _segment_distance(c, faces[j].a0, faces[j].b0))
    if faces[k].kind != F.FACE_MAIN:
        raise ValueError("seoul_tower_gust: %s stands nearest block 1's chamfer face %d, not a main face"
                         % (column.id, k))
    return k


def in_front(face: F.Face, envelope: F.Outline) -> F.Outline:
    a, b = KFI.face_line(face, face.z0)
    n = F.edge_normal(a, b)
    out = []
    for p in envelope:
        d = (p[0] - a[0]) * n[0] + (p[1] - a[1]) * n[1] - FQ.EPS   # FQ.EPS out: the pilaster's check sees no noise
        out.append((p[0] - n[0] * d, p[1] - n[1] * d) if d < 0 else p)
    return tuple(out)


def _pilaster_plan(face: F.Face, envelope: F.Outline, z0: float, z1: float) -> KFI.PilasterOut:
    """The pilaster's outline, top and cut for spec(), which has no sink: the real pilaster on a throwaway sink."""
    dry = KSI.Sink(SR.RowWriter(), TR.HouseIds(), 0, SPEC.key, SR.STREAM_PERSISTENT)
    out = KFI.pilaster(dry, face, envelope, z0, z1)
    return KFI.PilasterOut(out.outline, out.top, out.cut, ())


def pilasters(ctx: Any, f: F.Form) -> tuple[Pilaster, ...]:
    out = []
    for column in housed_columns(ctx):
        k = pilaster_face(f, column)
        face = f.faces(0)[k]
        envelope = in_front(face, column.envelope)
        z0, z1 = SPEC.collar_top, column.top + V.PILASTER_COVER
        out.append(Pilaster(column, k, envelope, z0, z1, _pilaster_plan(face, envelope, z0, z1)))
    return tuple(out)


def pilaster_cut(out: KFI.PilasterOut) -> KSP.Cut:
    """The pilaster's cut raised to its top, so the stone behind its cap is stone too."""
    return KSP.Cut(out.cut.a, out.cut.b, out.cut.z0, out.top)


# ---------------------------------------------------------------------------------------------------- the spec
def shoe_cuts(ctx: Any) -> list[KSP.Cut]:
    """The tie's and the roof seat's shoes on GUST's faces, as world cuts."""
    rects = list(FORKS.face_cuts(ctx).get(SPEC.key, [])) + list(SEAT.face_cuts(ctx).get(SPEC.key, []))
    return [KSP.Cut(a, b, z0, z1) for a, b, z0, z1 in rects]


# ---------------------------------------------------------------------------------------------------- the terrace
def terrace_door(ctx: Any, f: F.Form) -> tuple[int, int, F.Point2]:
    import seoul_towers_lift as LF   # lazily: it imports seoul_towers, whose kit glue loads this module

    block1 = f.blocks[0].bottom.points
    centre = (sum(p[0] for p in block1) / len(block1), sum(p[1] for p in block1) / len(block1))
    lay = LF.lift_layout(ctx, None, centre=centre)   # lift_layout reads the tower only when no centre is given
    mouth = (lay["x"](lay["um"]), lay["cy"] + (lay["v0"] + lay["v1"]) / 2)   # the hall's mouth, mid bank
    side = int(lay["s"])
    faces = f.faces(0)
    k = max((j for j, face in enumerate(faces) if face.kind == F.FACE_MAIN), key=lambda j: faces[j].normal[0] * side)
    a, b = faces[k].a0, faces[k].b0
    ln = math.dist(a, b)
    s = ((mouth[0] - a[0]) * (b[0] - a[0]) + (mouth[1] - a[1]) * (b[1] - a[1])) / ln
    if not 0 <= s <= ln:
        raise ValueError("seoul_tower_gust: the lift hall's mouth %r squares onto block 1's face %d at %.2f, off its "
                         "%.2f" % (mouth, k, s, ln))
    return side, k, (a[0] + (b[0] - a[0]) * s / ln, a[1] + (b[1] - a[1]) * s / ln)


def _terrace_site(ctx: Any, f: F.Form) -> tuple[TerraceSite, int]:
    import seoul_towers_layout as LY   # lazily: it imports seoul_towers, whose kit glue loads this module

    side, k, at = terrace_door(ctx, f)
    return TerraceSite((TerraceDoor(at, LY.ENTRANCE_W),), side), k


def terrace_site(ctx: Any) -> TerraceSite:
    return _terrace_site(ctx, form(ctx))[0]


def door_cut(face: F.Face, door: TerraceDoor) -> KSP.Cut:
    import seoul_towers_layout as LY   # lazily, as _terrace_site
    import seoul_towers_lobby as LOBBY

    a, b = KFI.face_line(face, face.z0)
    length = math.dist(a, b)
    t = ((b[0] - a[0]) / length, (b[1] - a[1]) / length)
    half = door.width / 2 + LY.FIN2_W
    z0 = SPEC.collar_top
    return KSP.Cut((door.at[0] - t[0] * half, door.at[1] - t[1] * half),
                   (door.at[0] + t[0] * half, door.at[1] + t[1] * half), z0, z0 + LY.DOOR_H + LOBBY.HEAD_H, V.CUT_OPEN)


def door_cuts(ctx: Any, f: F.Form) -> list[KSP.Cut]:
    site, k = _terrace_site(ctx, f)
    return [door_cut(f.faces(0)[k], d) for d in site.doors]


def base_spec(ctx: Any) -> KSP.TowerSpec:
    f = form(ctx)
    collar = F.meeting_outlines(f, F.MEETS_COLLAR)
    proud = KSP.Proud(V.EDGE_COLLAR, STREET, SPEC.collar_top, lambda z: list(collar))
    plans = pilasters(ctx, f)
    fins = tuple(pilaster_proud(f, p) for p in plans)
    cuts = (seal_cut(seal_face(ctx, f)),) + tuple(pilaster_cut(p.plan) for p in plans) + tuple(door_cuts(ctx, f))
    return KSP.TowerSpec(SPEC.key, f, band_tops(), SPEC.pattern, (STREET, SPEC.collar_top), (proud,) + fins, cuts)


def spec(ctx: Any) -> KSP.TowerSpec:
    s = base_spec(ctx)
    return replace(s, cuts=s.cuts + tuple(shoe_cuts(ctx)))


# ---------------------------------------------------------------------------------------------------- add
def accent(piece: Any) -> dict[str, str]:
    """The accent keyword for a kit piece that takes it (ACCENT in its signature), else none: band, junction and
    collar gain the keyword in the kit's next branches."""
    return {ACCENT: V.accent_metal(SPEC.key)} if ACCENT in inspect.signature(piece).parameters else {}


def skin_range(f: F.Form, i: int) -> tuple[float, float]:
    b = f.blocks[i]
    if i == 0:
        z0 = SPEC.collar_top
    elif i - 1 == JUNCTION:
        z0 = b.z0
    else:
        z0 = b.z0 + V.CAP_T
    return (z0, b.z1 - V.BAND_H)


def _skin_blocks() -> list[int]:
    return [i for i in range(len(SPEC.blocks)) if i != JUNCTION]


def _skin(sink: Any, s: KSP.TowerSpec, i: int, k: int, pitch: float) -> KSK.SkinOut:
    """Block i's face k skinned over skin_range, graded from GRADE_Z up, its joints at pitch."""
    face = s.form.faces(i)[k]
    z0, z1 = skin_range(s.form, i)
    cuts = FQ.cuts_on(s, i, k, z0, z1) if face.kind == F.FACE_MAIN else ()
    return KSK.skin(sink, face, z0, z1, pattern=SPEC.pattern, joint_pitch=pitch, graded=z0 >= GRADE_Z, cuts=cuts)


def joints_at_base(s: KSP.TowerSpec) -> int:
    """GUST's joint parts at V.JOINT_PITCH: every skin run on a throwaway sink, its parts under a Meta of component
    seoul_towerkit_skin.COMPONENT_JOINT counted (the skin places the joints; GUST counts what it builds)."""
    rows = SR.RowWriter()
    dry = KSI.Sink(rows, TR.HouseIds(), 0, SPEC.key, SR.STREAM_PERSISTENT)
    for i in _skin_blocks():
        for k in range(len(s.form.faces(i))):
            _skin(dry, s, i, k, V.JOINT_PITCH)
    metas = rows.decoded()[SR.KEY_META]
    joint = {m + 1 for m, row in enumerate(metas) if row[META_COMPONENT] == KSK.COMPONENT_JOINT}
    return sum(1 for p in range(1, rows.count() + 1) if rows.part(p)[PARTS_META] in joint)


def joint_pitch(s: KSP.TowerSpec) -> float:
    """GUST's panel joints' pitch: V.joint_pitch of its joint count at V.JOINT_PITCH."""
    return V.joint_pitch(joints_at_base(s))


def _block(sink: Any, s: KSP.TowerSpec, i: int, seal_at: F.Face, pitch: float) -> tuple[Line | None, list[Line]]:
    """One block's skin and brackets, and its band unless the junction builds it (block 3's); its eave line (None
    for block 3's) and chamfer lines."""
    f = s.form
    skin_top = skin_range(f, i)[1]
    piers: list[KSK.Pier] = []
    chamfers: list[Line] = []
    for k, face in enumerate(f.faces(i)):
        out = _skin(sink, s, i, k, pitch)
        piers.extend(clear_of_seal(face, out.piers) if face == seal_at else out.piers)
        if face.kind == F.FACE_CHAMFER:
            chamfers.append(out.chamfer_line)
    KBR.brackets(sink, piers, skin_top)
    if i == JUNCTION - 1:
        return None, chamfers
    return KB.band(sink, f.blocks[i].top, f.blocks[i].z1, **accent(KB.band)).eave_line, chamfers   # the Shape: its chamfers lift


def overhangs(upper: F.Outline, lower: F.Outline) -> bool:
    """Whether any point of upper lies outside the convex CCW outline lower (by more than TV.SET)."""
    n = len(lower)
    normals = [F.edge_normal(lower[k], lower[(k + 1) % n]) for k in range(n)]
    return any((p[0] - lower[k][0]) * normals[k][0] + (p[1] - lower[k][1]) * normals[k][1] > TV.SET
               for p in upper for k in range(n))


def _caps(sink: Any, f: F.Form) -> None:
    """A cap on each lower block's top, a soffit under each overhang, the roof cap; none at the junction storey,
    whose caps the junction builds."""
    steps = [(f.blocks[k], f.blocks[k + 1]) for k in range(len(f.blocks) - 1) if JUNCTION not in (k, k + 1)]
    for below, above in steps:
        KC.cap(sink, below.top.points, above.bottom.points, below.z1)
        if overhangs(above.bottom.points, below.top.points):
            KC.cap(sink, above.bottom.points, below.top.points, below.z1, soffit=True)
    KC.cap(sink, f.blocks[-1].top.points, None, f.top)


def _run_counts() -> dict[str, int]:
    f = form_at(ORIGIN, 0.0)
    chamfers = sum(1 for i in _skin_blocks() for face in f.faces(i) if face.kind == F.FACE_CHAMFER)
    return {V.SHOW_EAVE: len(band_tops()), V.SHOW_CHAMFER: chamfers}


RUN_COUNTS = _run_counts()


def add(ctx: Any, rows: Any, ids: Any, parent_model: int, stream: str) -> GustOut:
    sink = KSI.Sink(rows, ids, parent_model, SPEC.key, stream)
    s = spec(ctx)
    f = s.form
    seal_at = seal_face(ctx, f)
    pitch = joint_pitch(s)
    eaves: list[Line] = []
    chamfers: list[Line] = []
    for i in _skin_blocks():
        eave, lines = _block(sink, s, i, seal_at, pitch)
        if eave is not None:
            eaves.append(eave)
        chamfers.extend(lines)
    j = f.blocks[JUNCTION]
    shell = KJ.junction(sink, f.blocks[JUNCTION - 1].top.points, f.blocks[JUNCTION + 1].bottom.points, j.z0, j.z1,
                        **accent(KJ.junction))
    eaves.append(shell.band.eave_line)                      # block 3's top band, the junction's
    _caps(sink, f)
    KCO.collar(sink, f.blocks[0].bottom.points, STREET, SPEC.collar_top, openings=collar_openings(ctx, f),
               **accent(KCO.collar))
    built = tuple(KFI.pilaster(sink, f.faces(0)[p.face], p.envelope, p.z0, p.z1) for p in pilasters(ctx, f))
    KSE.seal(sink, seal_centre(seal_at), seal_at.normal, SPEC.key, accent=V.accent_metal(SPEC.key))
    return GustOut(sink.counts(), eaves, chamfers, built)


def scratch(ctx: Any, writer: Any) -> None:
    model = writer.model(SPEC.key, stream=SR.STREAM_PERSISTENT)
    add(ctx, writer, TR.HouseIds(), model, SR.STREAM_PERSISTENT)


# ---------------------------------------------------------------------------------------------------- checks
def axis_turn(below: F.Outline, above: F.Outline) -> float:
    """The turn of above's long axis on below's (seoul_towers_loft.principal_yaw), degrees in (-90, 90]: an axis has
    no sign, so a turn is taken modulo half a turn."""
    ya, yb = TL.principal_yaw(list(below)), TL.principal_yaw(list(above))
    if ya is None or yb is None:
        raise ValueError("seoul_tower_gust: a block outline has no long axis")
    turn = math.fmod(yb - ya, TL.HALF_TURN)
    if turn <= -TL.HALF_TURN / 2:
        return turn + TL.HALF_TURN
    return turn - TL.HALF_TURN if turn > TL.HALF_TURN / 2 else turn


def inset_of(outer: F.Outline, inner: F.Outline) -> list[float]:
    """Per edge, how far inner's edge lies inside outer's (the same vertex order)."""
    n = len(outer)
    out = []
    for k in range(n):
        nx, ny = F.edge_normal(outer[k], outer[(k + 1) % n])
        out.append((outer[k][0] - inner[k][0]) * nx + (outer[k][1] - inner[k][1]) * ny)
    return out


def spec_checks(f: F.Form) -> list[tuple[bool, str]]:
    """SPEC's laws on a form: the blocks touch; each turns as SPEC says on the one below; the junction storey is
    block 3 inset JUNCTION_INSET and holds its floor; the seal on block 4's skin."""
    out = []
    for k, (below, above) in enumerate(zip(f.blocks, f.blocks[1:])):
        out.append((below.z1 == above.z0, "GUST: block %d's top %g meets block %d at %g"
                    % (k, below.z1, k + 1, above.z0)))
        want = SPEC.blocks[k + 1].turn - SPEC.blocks[k].turn
        turn = axis_turn(below.top.points, above.bottom.points)
        out.append((math.isclose(turn, want, abs_tol=TURN_TOL), "GUST: block %d turns %.3f on block %d (law %g)"
                    % (k + 1, turn, k, want)))
    insets = inset_of(f.blocks[JUNCTION - 1].top.points, f.blocks[JUNCTION].bottom.points)
    out.append((all(math.isclose(t, V.JUNCTION_INSET) for t in insets),
                "GUST: the junction storey lies %.3f to %.3f inside block 3 (JUNCTION_INSET %g)"
                % (min(insets), max(insets), V.JUNCTION_INSET)))
    j = f.blocks[JUNCTION]
    out.append(((j.z0, j.z1) == SPEC.junction and j.z0 < SPEC.junction_floor < j.z1,
                "GUST: the junction storey %g to %g holds its floor %g" % (j.z0, j.z1, SPEC.junction_floor)))
    z0, z1 = skin_range(f, TOP)
    half = V.SEAL_SIZE / 2
    lo, hi = SPEC.seal_z - half, SPEC.seal_z + half
    out.append((z0 <= lo and hi <= z1, "GUST: the seal %g to %g on block 4's skin %g to %g" % (lo, hi, z0, z1)))
    return out


def checks(ctx: Any) -> list[tuple[bool, str]]:
    f = form(ctx)
    return F.checks(f) + spec_checks(f)


# ---------------------------------------------------------------------------------------------------- the doors
_TOWER_KEY, _TOWER_GALLERY = 0, 7   # seoul_towers_values.TOWERS columns: the tower key, its gallery (s2's axis)


@dataclass(frozen=True)
class Site:
    face: int             # block 1's face holding the street door
    door: KSP.Cut         # the street door on that face (seoul_towers_lobby_hall reads it as site(ctx).door)


def door_size() -> tuple[float, float]:
    """The street door's width and height with its head: the lobby's entrance, as NEEDLE's door_size reads it."""
    import seoul_towers_layout as LY   # lazily, as _terrace_site

    return LY.ENTRANCE_W, LY.DOOR_H + LY.FIN2_W


def street_door(face: F.Face, at: F.Point2) -> KSP.Cut:
    """The street door, door_size() wide and tall, centred on at on face's line, a before b along the face."""
    w, h = door_size()
    length = math.dist(face.a0, face.b0)
    t = ((face.b0[0] - face.a0[0]) / length, (face.b0[1] - face.a0[1]) / length)
    return KSP.Cut((at[0] - t[0] * w / 2, at[1] - t[1] * w / 2), (at[0] + t[0] * w / 2, at[1] + t[1] * w / 2),
                   STREET, STREET + h, V.CUT_OPEN)


def _site(ctx: Any, f: F.Form) -> Site:
    import seoul_tower_gust_interior as GI   # lazily: it imports this module

    entrance = GI.interior(ctx).lobby.entrance
    return Site(entrance.face, street_door(f.faces(0)[entrance.face], entrance.point))


def site(ctx: Any) -> Site:
    """The street door at the lobby's entrance. Never called from spec(): interior() reads the joint, whose kit
    tower reads spec()."""
    return _site(ctx, form(ctx))


def _collar_opening(cut: KSP.Cut, normal: F.Point2) -> KSP.Cut:
    """A cut on the shaft's face moved out COLLAR_PROUD along the face's normal, onto the collar's outer face: the
    rule of NEEDLE's seoul_tower_needle_plan.collar_opening (b3's, not importable here), mirrored."""
    p = V.COLLAR_PROUD
    return KSP.Cut((cut.a[0] + normal[0] * p, cut.a[1] + normal[1] * p),
                   (cut.b[0] + normal[0] * p, cut.b[1] + normal[1] * p), cut.z0, cut.z1, cut.kind)


def joint_bearing(ctx: Any) -> float:
    """GUST's joint axis about ctx.root: the gallery of the pad GUST stands on (seoul_towers_loft.PADS), the bearing
    seoul_towers_joint.joint reads (its rule mirrored: its _pad_gallery is private)."""
    import seoul_towers_drum_line as DL   # loaded here, as the doors' other readers are

    pad = TL.PADS[SPEC.key]
    gallery = next(row[_TOWER_GALLERY] for row in TV.TOWERS if row[_TOWER_KEY] == pad)
    return DL.archive_dir(ctx, dict((g[0], g[1]) for g in dims.GALLERIES)[gallery])


def joint_opening(ctx: Any, f: F.Form) -> Any:
    """The drum-side passage through the collar: seoul_stadium_joint_block.opening's Quad for GUST."""
    import seoul_stadium_joint_block as JB   # lazily: it loads the towers' layout

    shaft = f.blocks[0].bottom.points
    centre = (sum(p[0] for p in shaft) / len(shaft), sum(p[1] for p in shaft) / len(shaft))
    return JB.opening(ctx, JB.Joint(KCO.outer_outline(shaft), shaft, centre, joint_bearing(ctx)))


def collar_openings(ctx: Any, f: F.Form) -> tuple[Any, ...]:
    """The collar's openings: the street door pushed out to the collar's face, and the joint passage. The street door
    never needs a skin cut: the collar refuses a door reaching its head, and block 1's skin starts at its top."""
    st = _site(ctx, f)
    return (_collar_opening(st.door, f.faces(0)[st.face].normal), joint_opening(ctx, f))


# ---------------------------------------------------------------------------------------------------- the pilasters' stone
def pilaster_proud(f: F.Form, p: Pilaster) -> KSP.Proud:
    """A pilaster as proud stone for the face query (kind EDGE_FIN): its plan outline from the collar's top to its
    capped top, the corners on block 1's face line moved TV.SET (the house's coplanar step) into the block, so the
    outline reaches into the stone as seoul_towerkit_spec.Proud asks."""
    a, b = KFI.face_line(f.faces(0)[p.face], p.z0)
    n = F.edge_normal(a, b)
    outline = []
    for q in p.plan.outline:
        d = (q[0] - a[0]) * n[0] + (q[1] - a[1]) * n[1]
        outline.append((q[0] - n[0] * TV.SET, q[1] - n[1] * TV.SET) if abs(d) <= TV.SET else q)
    fixed = tuple(outline)
    return KSP.Proud(V.EDGE_FIN, p.z0, p.plan.top, lambda z: [fixed])
