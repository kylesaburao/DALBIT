#!/usr/bin/env python3
"""바늘 NEEDLE, the stone obelisk with buttress fins (brief 60 item 7): the order of the kit's calls that builds it,
and its TowerSpec for the face query. Its numbers are seoul_tower_needle_spec's (the compass of its fins is stated
there), its plan geometry seoul_tower_needle_plan's; every piece's look is the kit's (seoul_towerkit_*). Pure Python 3:
writes only through a seoul_towerkit_sink.Sink.

Units: plan studs, z above the street.

The composition (docs/detail-notes/60-towers/kit.md "Composition"):
1. the form (one frustum per block between the roof stones) placed on NEEDLE's pad against the drum, the collar
   meeting it (seoul_towerkit_form.place_on_pad, MEETS_COLLAR);
2. per block, the skin (ajasal) on each face from its foot (the lowest from the collar's top: below it the solid
   collar is the wall, the street door and the joint passage its openings) to the roof stone over it, at one joint
   pitch for the tower (seoul_towerkit_values.joint_pitch of the joint count at JOINT_PITCH) and graded from GRADE_Z
   up, given the world cuts on that face (the fins' footprints, the terrace door, the seal, the tie plates and the
   roof's shoes); the bracket row under each roof stone, one over each pier;
3. the fins, per block, each tapering from its projection at its foot to 0 at its top;
4. the roof stones at ROOF_STONE_Z, each round the shaft's Shape and wrapping the fins that project past it there
   (spec.roof_wraps; their FinOut footprints), with NEEDLE's accent metal;
5. the crown: the three octagonal tiers (each from the one below's z1, rising through its roof stone), a cap at each
   step (the top where the upper piece steps in, the soffit where it overhangs: both are asked at every step, the kit
   builds what each leaves) and the bronze finial, with NEEDLE's accent metal;
6. the collar from the street to the drum's top round the shaft, wrapping the three outer fins (their footprints at
   the street), with the street door and the joint's opening (seoul_stadium_joint_block.opening) through it;
7. the seal on the drum-side face, facing the arrival;
8. the show lines (item 14) are returned, not built: the chamfer line the skin gives up each chamfer face per block and
   the eave lines of the roof stones, the tiers and the collar; the Towers core (seoul_towers_kit) publishes them.

The TowerSpec (seoul_towerkit_spec): the placed form; no `bands` (NEEDLE's bands are its roof stones, whose
projection isn't a band's BAND_PROUD: they are proud solids instead); the ajasal pattern; the collar's heights; the
proud solids (seoul_tower_needle_plan.proud: the collar, the four fins, the three roof stones); the same world cuts
the skin is given.

API
    Inputs(ties=(), shoes=()): seoul_towerkit_spec.Cuts on the shaft's faces: the tie plates
        (seoul_stadium_wall_forks.face_cuts(ctx)[TOWER_KEY]) and the roof's spring shoes (skin cuts).
    DoorSize(w, h, terrace_h): the street and terrace doors' width, the street door's height (with its head) and the
        terrace door's; door_size() reads the lobby's entrance (seoul_towers_layout ENTRANCE_W, DOOR_H, FIN2_W).
    build_form(bearing) -> Form: NEEDLE's form about the origin, turned for bearing (place_on_pad's builder)
    placed(ctx) -> (centre, bearing): place_on_pad's answer for NEEDLE
    joint_quad(ctx, form, centre, bearing) -> Quad: the collar's opening over the drum span
    joint_soffit(ctx) -> z: the joint block's underside
    site(ctx, inputs=Inputs(), door=None) -> Site(centre, bearing, form, door, terrace, joint, joint_soffit, cuts):
        NEEDLE placed
        with every world cut the skin and the spec read; add() and spec() share it
    spec_of(site) -> TowerSpec; spec(ctx, inputs=Inputs()) -> TowerSpec (SPEC_FN: the face query's entry)
    terrace_site(ctx) -> TerraceSite: the terrace's door (seoul_tower_needle_plan.terrace_door) and the lift's side
        (seoul_towers_terrace_plan's SITE_FN)
    build(ctx, sink, *, inputs=Inputs(), door=None) -> NeedleOut: the composition through sink
    NeedleOut(centre, bearing, form, collar, fins, door, chamfer_lines, eave_lines): what other sections read
    add(ctx, rows, ids, parent_model, stream) -> AddOut(counts, eave_lines, chamfer_lines): the Towers core's entry
        (seoul_towers_kit's contract): build on a Sink of rows under parent_model
    RUN_COUNTS {role: lines}: the show lines add() returns per role
    scratch(ctx, writer): the shared scratch-build harness's entry ("seoul_tower_needle:scratch"):
        seoul_tower_needle_scratch.run (a Sink round writer, the kit's stubs skipped while SKIP_STUBS).
"""
from __future__ import annotations

import sys
from dataclasses import dataclass
from pathlib import Path
from typing import Any, Optional, Tuple

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_tower_needle_plan as P  # noqa: E402
import seoul_tower_needle_spec as S  # noqa: E402
import seoul_towerkit_bracket as BR  # noqa: E402
import seoul_towerkit_cap as CAP  # noqa: E402
import seoul_towerkit_collar as COL  # noqa: E402
import seoul_towerkit_crown as CR  # noqa: E402
import seoul_towerkit_fin as FIN  # noqa: E402
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_roofstone as RS  # noqa: E402
import seoul_towerkit_seal as SEAL  # noqa: E402
import seoul_towerkit_sink as SK  # noqa: E402
import seoul_towerkit_skin as SKN  # noqa: E402
import seoul_towerkit_spec as SP  # noqa: E402
import seoul_towerkit_values as KV  # noqa: E402
import seoul_towers_terrace_ledge as TLG  # noqa: E402

ORIGIN = (0.0, 0.0)            # build_form's centre: place_on_pad translates the form from there
NOTE_TERRACE_CUT = ("NOTE seoul_tower_needle: the terrace door is a stone-surround skin cut until the skin's open cut "
                    "kind lands (b1, on b2's ruling)")
NOTE_JOINT_RECT = ("NOTE seoul_tower_needle: the collar takes rect openings, so the joint's opening goes as its quad's "
                   "face edge, up to the joint block's soffit, until the collar takes the Quad (b2)")
Cuts = Tuple[SP.Cut, ...]


@dataclass(frozen=True)
class Inputs:
    ties: Cuts = ()
    shoes: Cuts = ()


@dataclass(frozen=True)
class DoorSize:
    w: float
    h: float
    terrace_h: float


@dataclass(frozen=True)
class Site:
    """NEEDLE placed, with everything cut into its faces: what add() and spec() share."""

    centre: F.Point2
    bearing: float
    form: F.Form
    door: SP.Cut
    terrace: TLG.TerraceDoor
    joint: Any                  # seoul_stadium_joint_block.Quad
    joint_soffit: float         # the joint block's underside (the passage's lintel)
    cuts: Cuts


@dataclass(frozen=True)
class AddOut:
    """add()'s answer to the Towers core (seoul_towers_kit): parts per piece and the show lines by role."""

    counts: dict[str, int]
    eave_lines: list[list[P.Node]]
    chamfer_lines: list[list[P.Node]]


@dataclass(frozen=True)
class FinPiece:
    k: int
    z0: float
    z1: float
    face: F.Face
    out: FIN.FinOut


@dataclass(frozen=True)
class NeedleOut:
    centre: F.Point2
    bearing: float
    form: F.Form
    collar: COL.CollarOut
    fins: Tuple[FinPiece, ...]
    door: SP.Cut
    chamfer_lines: list[list[P.Node]]
    eave_lines: list[list[P.Node]]


def door_size() -> DoorSize:
    import seoul_towers_layout as LAY   # loaded here: the layout loads the towers' section

    return DoorSize(LAY.ENTRANCE_W, LAY.DOOR_H + LAY.FIN2_W, LAY.DOOR_H)


def build_form(bearing: float) -> F.Form:
    return P.form(ORIGIN, bearing)


def placed(ctx: Any) -> Tuple[F.Point2, float]:
    return F.place_on_pad(ctx, S.TOWER_KEY, build_form, F.MEETS_COLLAR)


def joint_quad(ctx: Any, fm: F.Form, centre: F.Point2, bearing: float) -> Any:
    """The collar's opening over the drum span (seoul_stadium_joint_block.opening) on NEEDLE's drum side."""
    import seoul_stadium_joint_block as JB   # loaded here: it loads the towers' layout

    shaft = fm.outlines_at(S.COLLAR_Z0)[0]
    collar = COL.outer_outline(shaft, P.collar_wraps(fm, bearing))
    return JB.opening(ctx, JB.Joint(collar, shaft, centre, P.joint_bearing(ctx)))


def joint_soffit(ctx: Any) -> float:
    import seoul_stadium_joint_block as JB   # loaded here: it loads the towers' layout

    return JB.block_z(ctx)[0]


def site(ctx: Any, inputs: Inputs = Inputs(), door: Optional[DoorSize] = None) -> Site:
    centre, bearing = placed(ctx)
    size = door_size() if door is None else door
    fm = P.form(centre, bearing)
    street = P.door_cut(centre, bearing, size.w, size.h)
    terrace = P.terrace_door(centre, bearing, size.w)
    quad = joint_quad(ctx, fm, centre, bearing)
    fins = tuple(P.fin_cut(centre, bearing, k, z0, z1)
                 for k in range(len(S.FIN_TOPS)) for _, z0, z1 in P.fin_segments(k))
    own = (P.terrace_cut(terrace, bearing, size.terrace_h), P.seal_cut(centre, bearing))
    return Site(centre, bearing, fm, street, terrace, quad, joint_soffit(ctx), fins + own + inputs.ties + inputs.shoes)


def spec_of(st: Site) -> SP.TowerSpec:
    return SP.TowerSpec(S.TOWER_KEY, st.form, (), S.PATTERN, (S.COLLAR_Z0, S.COLLAR_TOP),
                        tuple(P.proud(st.centre, st.bearing)), st.cuts)


def spec(ctx: Any, inputs: Inputs = Inputs()) -> SP.TowerSpec:
    return spec_of(site(ctx, inputs))


def terrace_site(ctx: Any) -> TLG.TerraceSite:
    """The terrace's inputs (seoul_towers_terrace_plan's SITE_FN): its door on the east face and the lift's side."""
    st = site(ctx)
    return TLG.TerraceSite((st.terrace,), P.lift_side(ctx, st.centre))


def _skins(sink: SK.Sink, fm: F.Form, all_cuts: Cuts) -> Tuple[list[list[SKN.Pier]], list[list[P.Node]]]:
    """Step 2's skin, per block, at one joint pitch for the tower and graded from GRADE_Z up; returns each block's
    piers and every chamfer face's line."""
    spans = S.skin_spans()
    pitch = KV.joint_pitch(P.joints_at_base(fm, spans))
    piers, chamfers = [], []
    for i, (z0, z1) in enumerate(spans):
        on_face = P.face_cuts(fm, i, all_cuts, z0, z1)
        row: list[SKN.Pier] = []
        for face in fm.faces(i):
            out = SKN.skin(sink, face, z0, z1, pattern=S.PATTERN, joint_pitch=pitch, graded=z0 >= S.GRADE_Z,
                           cuts=tuple(on_face.get(face.index, ())))
            row += out.piers
            if len(out.chamfer_line) > 0:
                chamfers.append(out.chamfer_line)
        piers.append(row)
    return piers, chamfers


def _fins(sink: SK.Sink, fm: F.Form, bearing: float) -> Tuple[FinPiece, ...]:
    out = []
    for k, top in enumerate(S.FIN_TOPS):
        for i, z0, z1 in P.fin_segments(k):
            face = P.main_face(fm, i, S.fin_normal(k, bearing))
            built = FIN.fin(sink, face, z0, z1, S.FIN_THICK, S.fin_proj(top, z0), S.fin_proj(top, z1))
            out.append(FinPiece(k, z0, z1, face, built))
    return tuple(out)


def _footprint(fins: Tuple[FinPiece, ...], k: int, z: float) -> F.Outline:
    """Fin k's footprint at z, from its piece holding z."""
    return next(f.out.footprint(z) for f in fins if f.k == k and f.z0 <= z <= f.z1)


def _roof_stones(sink: SK.Sink, fm: F.Form, fins: Tuple[FinPiece, ...]) -> list[list[P.Node]]:
    """Each roof stone round the shaft's chamfered Shape and its wrapped fins, both taken at the stone's top (the kit's
    rule for a leaning shaft)."""
    eaves = []
    for z in S.ROOF_STONE_Z:
        top = z + KV.ROOF_STONE_T
        wraps = tuple(_footprint(fins, k, top) for k in S.roof_wraps(z))
        eaves.append(RS.roof_stone(sink, fm.shapes_at(top)[0], z, accent=S.ACCENT, wraps=wraps).eave_line)
    return eaves


def _crown(sink: SK.Sink, fm: F.Form, centre: F.Point2, bearing: float) -> list[list[P.Node]]:
    eaves = [CR.tier(sink, centre, w, z0, z1, accent=S.ACCENT, turn_deg=bearing).eave_line for w, z0, z1 in S.TIERS]
    pieces = ([fm.outlines_at(S.TOP_Z)[0]] + [P.tier_outline(centre, bearing, w) for w, _, _ in S.TIERS]
              + [P.tier_outline(centre, bearing, S.FINIAL_D)])
    steps = [S.TOP_Z] + [z1 for _, _, z1 in S.TIERS]
    for lower, upper, z in zip(pieces, pieces[1:], steps):
        CAP.cap(sink, lower, upper, z)
        CAP.cap(sink, upper, lower, z, soffit=True)
    CR.finial(sink, centre, S.FINIAL_D, S.FINIAL_Z0, S.FINIAL_TOP, S.FINIAL_RING_D, accent=S.ACCENT, turn_deg=bearing)
    return eaves


def _collar(sink: SK.Sink, st: Site) -> COL.CollarOut:
    """The collar round the shaft and the outer fins, the street door and the joint through it."""
    street = P.collar_opening(st.door, S.fin_normal(S.DOOR_FIN, st.bearing))
    print(NOTE_JOINT_RECT)
    joint = (st.joint.face_a, st.joint.face_b, st.joint.z0, min(st.joint.z1, st.joint_soffit))
    return COL.collar(sink, st.form.outlines_at(S.COLLAR_Z0)[0], S.COLLAR_Z0, S.COLLAR_TOP,
                      openings=(street, joint), wraps=P.collar_wraps(st.form, st.bearing))


def build(ctx: Any, sink: SK.Sink, *, inputs: Inputs = Inputs(), door: Optional[DoorSize] = None) -> NeedleOut:
    """The composition (module docstring) through sink."""
    st = site(ctx, inputs, door)
    fm, centre, brg = st.form, st.centre, st.bearing
    print(NOTE_TERRACE_CUT)
    piers, chamfers = _skins(sink, fm, st.cuts)
    for z, row in zip(S.ROOF_STONE_Z, piers):
        BR.brackets(sink, row, z)
    fins = _fins(sink, fm, brg)
    eaves = _roof_stones(sink, fm, fins)
    eaves += _crown(sink, fm, centre, brg)
    collar = _collar(sink, st)
    SEAL.seal(sink, P.seal_point(centre, brg), S.fin_normal(S.FIN_DRUM, brg), S.NAME_KEY, accent=S.ACCENT)
    eaves.append(collar.eave_line)
    return NeedleOut(centre, brg, fm, collar, fins, st.door, chamfers, eaves)


def add(ctx: Any, rows: Any, ids: Any, parent_model: int, stream: str) -> AddOut:
    """The Towers core's entry (seoul_towers_kit): build on a Sink of the core's writer under parent_model."""
    sink = SK.Sink(rows, ids, parent_model, S.TOWER_KEY, stream)
    out = build(ctx, sink)
    return AddOut(sink.counts(), out.eave_lines, out.chamfer_lines)


# the show lines add() returns per role (seoul_towers_kit's RUN_COUNTS): an eave line per roof stone, per tier and the
# collar's; a chamfer line per chamfer face per block
RUN_COUNTS = {
    KV.SHOW_EAVE: len(S.ROOF_STONE_Z) + len(S.TIERS) + 1,
    KV.SHOW_CHAMFER: sum(1 for kind in P.shaft(ORIGIN, 0.0, S.COLLAR_Z0).kinds if kind == F.FACE_CHAMFER)
    * len(S.BLOCKS),
}


def scratch(ctx: Any, writer: Any) -> None:
    import seoul_tower_needle_scratch as SC   # loaded here: it reads this module's add

    SC.run(ctx, writer, build)
