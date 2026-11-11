#!/usr/bin/env python3
"""바늘 NEEDLE, the stone obelisk with buttress fins (brief 60 item 7): the order of the kit's calls that builds it,
and its TowerSpec for the face query. Its numbers are seoul_tower_needle_spec's (the compass of its fins is stated
there), its plan geometry seoul_tower_needle_plan's; every piece's look is the kit's (seoul_towerkit_*). Pure Python 3:
writes only through a seoul_towerkit_sink.Sink.

Units: plan studs, z above the street.

The composition (docs/detail-notes/60-towers/kit.md "Composition"):
1. the form (one frustum per block between the roof stones) placed on NEEDLE's pad against the drum, the collar
   meeting it (seoul_towerkit_form.place_on_pad, MEETS_COLLAR);
2. per block, the skin (ajasal) on each face from its foot to the roof stone over it, given the world cuts on that face
   (the fins' footprints, the east door, the seal, the joint opening, the tie plates and the roof's shoes); the bracket
   row under each roof stone, one over each pier;
3. the fins, per block, each tapering from its projection at its foot to 0 at its top;
4. the roof stones at ROOF_STONE_Z, each wrapping the fins that project past it there (spec.roof_wraps; their FinOut
   footprints);
5. the crown: the three octagonal tiers (each from the one below's z1, rising through its roof stone), a cap at each step (the top where the upper piece steps in, the soffit where it
   overhangs: both are asked at every step, the kit builds what each leaves) and the bronze finial;
6. the collar from the street to the drum's top round the shaft, wrapping the three outer fins (their footprints at
   the street), with the east door and
   the joint opening through it;
7. the seal on the drum-side face, facing the arrival;
8. the show lines (item 14): the chamfer line the skin gives up each chamfer face per block and the eave lines of the roof stones, the
   tiers and the collar, through `runs` (a seoul_towers_lines.Runs for the tower); without runs none are built and a
   NOTE says so.

The TowerSpec (seoul_towerkit_spec): the placed form; no `bands` (NEEDLE's bands are its roof stones, whose
projection isn't a band's BAND_PROUD: they are proud solids instead); the ajasal pattern; the collar's heights; the
proud solids (seoul_tower_needle_plan.proud: the collar, the four fins, the three roof stones); the same world cuts
the skin is given.

API
    Inputs(joint=(), ties=(), shoes=()): seoul_towerkit_spec.Cuts on the shaft's faces: the shared lobby's joint
        opening on the drum side (b3's collar-drum design; a skin cut, and moved out COLLAR_PROUD the collar's opening), the tie plates
        (seoul_stadium_wall_forks.face_cuts(ctx)[TOWER_KEY]) and the roof's spring shoes (skin cuts).
    DoorSize(w, h): the east door's opening; door_size() reads the lobby's entrance (seoul_towers_layout ENTRANCE_W,
        DOOR_H and the head, FIN2_W).
    build_form(bearing) -> Form: NEEDLE's form about the origin, turned for bearing (place_on_pad's builder)
    placed(ctx) -> (centre, bearing): place_on_pad's answer for NEEDLE
    cuts(centre, bearing, inputs, door) -> (Cut, ...): every world cut the skin and the spec read
    spec_at(centre, bearing, cuts) -> TowerSpec; spec(ctx, inputs=Inputs()) -> TowerSpec (SPEC_FN: the face query's
        entry)
    add(ctx, sink, runs=None, *, inputs=Inputs(), door=None) -> NeedleOut
    NeedleOut(centre, bearing, form, collar, fins, door, chamfer_lines, eave_lines): what other sections read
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
import seoul_towerkit_show as SHOW  # noqa: E402
import seoul_towerkit_sink as SK  # noqa: E402
import seoul_towerkit_skin as SKN  # noqa: E402
import seoul_towerkit_spec as SP  # noqa: E402
import seoul_towerkit_values as KV  # noqa: E402

ORIGIN = (0.0, 0.0)            # build_form's centre: place_on_pad translates the form from there
NOTE_NO_RUNS = "NOTE seoul_tower_needle: no Runs given, so NEEDLE's %d show lines are not built"
Cuts = Tuple[SP.Cut, ...]


@dataclass(frozen=True)
class Inputs:
    joint: Cuts = ()
    ties: Cuts = ()
    shoes: Cuts = ()


@dataclass(frozen=True)
class DoorSize:
    w: float
    h: float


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

    return DoorSize(LAY.ENTRANCE_W, LAY.DOOR_H + LAY.FIN2_W)


def build_form(bearing: float) -> F.Form:
    return P.form(ORIGIN, bearing)


def placed(ctx: Any) -> Tuple[F.Point2, float]:
    return F.place_on_pad(ctx, S.TOWER_KEY, build_form, F.MEETS_COLLAR)


def cuts(centre: F.Point2, bearing: float, inputs: Inputs, door: SP.Cut) -> Cuts:
    fins = tuple(P.fin_cut(centre, bearing, k, z0, z1)
                 for k in range(len(S.FIN_TOPS)) for _, z0, z1 in P.fin_segments(k))
    return fins + (door, P.seal_cut(centre, bearing)) + inputs.joint + inputs.ties + inputs.shoes


def spec_at(centre: F.Point2, bearing: float, all_cuts: Cuts) -> SP.TowerSpec:
    return SP.TowerSpec(S.TOWER_KEY, P.form(centre, bearing), (), S.PATTERN, (S.COLLAR_Z0, S.COLLAR_TOP),
                        tuple(P.proud(centre, bearing)), all_cuts)


def spec(ctx: Any, inputs: Inputs = Inputs()) -> SP.TowerSpec:
    centre, bearing = placed(ctx)
    size = door_size()
    return spec_at(centre, bearing, cuts(centre, bearing, inputs, P.door_cut(centre, bearing, size.w, size.h)))


def _skins(sink: SK.Sink, fm: F.Form, all_cuts: Cuts) -> Tuple[list[list[SKN.Pier]], list[list[P.Node]]]:
    """Step 2's skin, per block; returns each block's piers and every chamfer face's line."""
    piers, chamfers = [], []
    for i, (z0, z1) in enumerate(S.skin_spans()):
        on_face = P.face_cuts(fm, i, all_cuts, z0, z1)
        row: list[SKN.Pier] = []
        for face in fm.faces(i):
            out = SKN.skin(sink, face, z0, z1, pattern=S.PATTERN, cuts=tuple(on_face.get(face.index, ())))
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
        eaves.append(RS.roof_stone(sink, fm.shapes_at(top)[0], z, wraps=wraps).eave_line)
    return eaves


def _crown(sink: SK.Sink, fm: F.Form, centre: F.Point2, bearing: float) -> list[list[P.Node]]:
    eaves = [CR.tier(sink, centre, w, z0, z1, turn_deg=bearing).eave_line for w, z0, z1 in S.TIERS]
    pieces = ([fm.outlines_at(S.TOP_Z)[0]] + [P.tier_outline(centre, bearing, w) for w, _, _ in S.TIERS]
              + [P.tier_outline(centre, bearing, S.FINIAL_D)])
    steps = [S.TOP_Z] + [z1 for _, _, z1 in S.TIERS]
    for lower, upper, z in zip(pieces, pieces[1:], steps):
        CAP.cap(sink, lower, upper, z)
        CAP.cap(sink, upper, lower, z, soffit=True)
    CR.finial(sink, centre, S.FINIAL_D, S.FINIAL_Z0, S.FINIAL_TOP, S.FINIAL_RING_D, turn_deg=bearing)
    return eaves


def _collar(sink: SK.Sink, fm: F.Form, fins: Tuple[FinPiece, ...], inputs: Inputs, door: SP.Cut,
            bearing: float) -> COL.CollarOut:
    wraps = tuple(_footprint(fins, k, S.COLLAR_Z0) for k in range(len(S.FIN_TOPS)) if S.fin_start(k) == S.COLLAR_Z0)
    return COL.collar(sink, fm.outlines_at(S.COLLAR_Z0)[0], S.COLLAR_Z0, S.COLLAR_TOP,
                      openings=_openings(inputs, door, bearing), wraps=wraps)


def _openings(inputs: Inputs, door: SP.Cut, bearing: float) -> Tuple[COL.Opening, ...]:
    """The east door and the joint, on the collar's outer face."""
    drum = S.fin_normal(S.FIN_DRUM, bearing)
    return ((P.collar_opening(door, S.fin_normal(S.DOOR_FIN, bearing)),)
            + tuple(P.collar_opening(c, drum) for c in inputs.joint))


def _show(sink: SK.Sink, runs: Any, chamfers: list[list[P.Node]], eaves: list[list[P.Node]]) -> None:
    if runs is None:
        print(NOTE_NO_RUNS % (len(chamfers) + len(eaves)))
        return
    for line in chamfers:
        SHOW.show_line(sink, runs, KV.SHOW_CHAMFER, line)
    for line in eaves:
        SHOW.show_line(sink, runs, KV.SHOW_EAVE, line)


def add(ctx: Any, sink: SK.Sink, runs: Any = None, *, inputs: Inputs = Inputs(),
        door: Optional[DoorSize] = None) -> NeedleOut:
    centre, brg = placed(ctx)
    size = door_size() if door is None else door
    fm = P.form(centre, brg)
    door_cut = P.door_cut(centre, brg, size.w, size.h)
    piers, chamfers = _skins(sink, fm, cuts(centre, brg, inputs, door_cut))
    for z, row in zip(S.ROOF_STONE_Z, piers):
        BR.brackets(sink, row, z)
    fins = _fins(sink, fm, brg)
    eaves = _roof_stones(sink, fm, fins)
    eaves += _crown(sink, fm, centre, brg)
    collar = _collar(sink, fm, fins, inputs, door_cut, brg)
    SEAL.seal(sink, P.seal_point(centre, brg), S.fin_normal(S.FIN_DRUM, brg), S.NAME_KEY)
    eaves.append(collar.eave_line)
    _show(sink, runs, chamfers, eaves)
    return NeedleOut(centre, brg, fm, collar, fins, door_cut, chamfers, eaves)


def scratch(ctx: Any, writer: Any) -> None:
    import seoul_tower_needle_scratch as SC   # loaded here: it reads this module's add

    SC.run(ctx, writer, add)
