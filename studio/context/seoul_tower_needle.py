#!/usr/bin/env python3
"""바늘 NEEDLE, the stone obelisk with buttress fins (brief 60 item 7): the order of the kit's calls that builds it.
Its numbers are seoul_tower_needle_spec's (the compass of its fins is stated there), its plan geometry
seoul_tower_needle_plan's; every piece's look is the kit's (seoul_towerkit_*). Pure Python 3: writes only through a
seoul_towerkit_sink.Sink.

Units: plan studs, z above the street.

The composition (docs/detail-notes/60-towers/kit.md "Composition"):
1. the form (one frustum per block between the roof stones) placed against the drum on NEEDLE's pad bearing, the
   collar meeting the drum (seoul_towerkit_form.place);
2. per block, the skin (ajasal) on each face from its foot to the roof stone over it, the fins' footprints, the east
   door, the seal and the injected cuts left as stone; the bracket row under each roof stone, one over each pier;
3. the fins, per block, each tapering from its projection at its foot to 0 at its top;
4. the roof stones at ROOF_STONE_Z, each wrapping the fins standing there;
5. the crown: the three octagonal tiers, a cap where each steps (a soffit where the first overhangs the shaft) and the
   bronze finial;
6. the collar round the shaft's foot from the street to the drum's top;
7. the seal on the drum-side face, facing the arrival;
8. the show lines (item 14): a chamfer line up each chamfer face per block, through `runs` (a seoul_towers_lines.Runs
   for the tower); without runs none are built and a NOTE says so.

API
    Inputs(joint=(), ties=(), shoes=()): WorldCuts (seoul_tower_needle_plan) the skin leaves as stone: the shared
        lobby's joint opening on the drum side (b3's collar-drum module), the tie plates
        (seoul_stadium_wall_forks.face_cuts(ctx)[TOWER_KEY]) and the roof's spring shoes.
    DoorSize(w, h): the east door's opening; door_size() reads the lobby's entrance (seoul_towers_layout ENTRANCE_W,
        DOOR_H and the head, FIN2_W).
    pad_bearing(ctx) -> degrees: the bearing of NEEDLE's pad from the drum's centre (seoul_towers_loft.pad_centre)
    add(ctx, sink, runs=None, *, inputs=Inputs(), bearing=None, door=None) -> NeedleOut
    NeedleOut(centre, bearing, form, collar, fins, door, chamfer_lines, eave_lines): what other sections read: the
        centre, the placed form, the collar's out (its outline is the placement outline), the fin pieces built
        (FinPiece(k, z0, z1, face)), the door's WorldCut and the show polylines.
    scratch(ctx, writer): the shared scratch-build harness's entry ("seoul_tower_needle:scratch"): wraps writer in a
        Sink and calls add.
"""
from __future__ import annotations

import math
import sys
from dataclasses import dataclass
from pathlib import Path
from typing import Any, Optional, Tuple

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_rows as SR  # noqa: E402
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
import seoul_towerkit_values as KV  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402

SCRATCH_PARENT = 0             # the Sink's parent model in a scratch build: the section's own model
NOTE_NO_RUNS = "NOTE seoul_tower_needle: no Runs given, so NEEDLE's %d show lines are not built"
NOTE_EAVES = "NOTE seoul_tower_needle: the collar's eave line has no nodes for show_line yet, so it is not a run"


@dataclass(frozen=True)
class Inputs:
    joint: Tuple[P.WorldCut, ...] = ()
    ties: Tuple[P.WorldCut, ...] = ()
    shoes: Tuple[P.WorldCut, ...] = ()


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


@dataclass(frozen=True)
class NeedleOut:
    centre: F.Point2
    bearing: float
    form: F.Form
    collar: COL.CollarOut
    fins: Tuple[FinPiece, ...]
    door: P.WorldCut
    chamfer_lines: list[list[P.Node]]
    eave_lines: list[list[F.Point3]]


def door_size() -> DoorSize:
    import seoul_towers_layout as LAY   # loaded here: the layout loads the towers' section

    return DoorSize(LAY.ENTRANCE_W, LAY.DOOR_H + LAY.FIN2_W)


def pad_bearing(ctx: Any) -> float:
    import seoul_towers_loft as TL      # loaded here: the loft loads the towers' section

    x, y = TL.pad_centre(ctx, S.TOWER_KEY)
    return math.degrees(math.atan2(y - ctx.root.y, x - ctx.root.x))


def _skins(sink: SK.Sink, fm: F.Form, cuts: Tuple[P.WorldCut, ...]) -> list[list[SKN.Pier]]:
    """Step 2's skin, per block; returns each block's piers."""
    piers = []
    for i, (z0, z1) in enumerate(S.skin_spans()):
        on_face = P.face_cuts(fm, i, cuts, z0, z1)
        row: list[SKN.Pier] = []
        for face in fm.faces(i):
            out = SKN.skin(sink, face, z0, z1, pattern=S.PATTERN, cuts=tuple(on_face.get(face.index, ())))
            row += out.piers
        piers.append(row)
    return piers


def _fin_cuts(centre: F.Point2, bearing: float) -> list[P.WorldCut]:
    """Each fin's footprint on its face, per block, left as stone behind the fin."""
    out = []
    for k in range(len(S.FIN_TOPS)):
        for _, z0, z1 in P.fin_segments(k):
            out.append(P.fin_cut(centre, bearing, k, z0, z1))
    return out


def _fins(sink: SK.Sink, fm: F.Form, bearing: float) -> Tuple[FinPiece, ...]:
    out = []
    for k, top in enumerate(S.FIN_TOPS):
        for i, z0, z1 in P.fin_segments(k):
            face = P.main_face(fm, i, S.fin_normal(k, bearing))
            FIN.fin(sink, face, z0, z1, S.FIN_THICK, S.fin_proj(top, z0), S.fin_proj(top, z1))
            out.append(FinPiece(k, z0, z1, face))
    return tuple(out)


def _roof_stones(sink: SK.Sink, fm: F.Form, centre: F.Point2, bearing: float) -> None:
    for z in S.ROOF_STONE_Z:
        wraps = tuple(P.fin_outline(centre, bearing, k, z) for k in S.fins_at(z))
        RS.roof_stone(sink, fm.outlines_at(z)[0], z, wraps=wraps)


def _crown(sink: SK.Sink, fm: F.Form, centre: F.Point2, bearing: float) -> None:
    for w, z0, z1 in S.TIERS:
        CR.tier(sink, centre, w, z0, z1)
    tiers = [P.tier_outline(centre, bearing, w) for w, _, _ in S.TIERS]
    CAP.cap(sink, tiers[0], fm.outlines_at(S.TOP_Z)[0], S.TOP_Z, soffit=True)
    finial = P.tier_outline(centre, bearing, S.FINIAL_D)
    for k, (_, _, z1) in enumerate(S.TIERS):
        CAP.cap(sink, tiers[k], tiers[k + 1] if k + 1 < len(tiers) else finial, z1)
    CR.finial(sink, centre, S.FINIAL_D, S.FINIAL_Z0, S.FINIAL_TOP, S.FINIAL_RING_D)


def _show(sink: SK.Sink, runs: Any, lines: list[list[P.Node]]) -> None:
    if runs is None:
        print(NOTE_NO_RUNS % len(lines))
        return
    for line in lines:
        SHOW.show_line(sink, runs, KV.SHOW_CHAMFER, line)
    print(NOTE_EAVES)


def add(ctx: Any, sink: SK.Sink, runs: Any = None, *, inputs: Inputs = Inputs(), bearing: Optional[float] = None,
        door: Optional[DoorSize] = None) -> NeedleOut:
    brg = pad_bearing(ctx) if bearing is None else bearing
    size = door_size() if door is None else door
    centre = F.place(ctx, P.form((0.0, 0.0), brg), brg, KV.EDGE_COLLAR)
    fm = P.form(centre, brg)
    door_cut = P.door_cut(centre, brg, size.w, size.h)
    cuts = (inputs.joint + inputs.ties + inputs.shoes + (door_cut, P.seal_cut(centre, brg))
            + tuple(_fin_cuts(centre, brg)))
    piers = _skins(sink, fm, cuts)
    for z, row in zip(S.ROOF_STONE_Z, piers):
        BR.brackets(sink, row, z)
    fins = _fins(sink, fm, brg)
    _roof_stones(sink, fm, centre, brg)
    _crown(sink, fm, centre, brg)
    collar = COL.collar(sink, fm.outlines_at(S.COLLAR_Z0)[0], S.COLLAR_Z0, S.COLLAR_TOP)
    SEAL.seal(sink, P.seal_point(centre, brg), S.fin_normal(S.FIN_DRUM, brg), S.NAME_KEY)
    lines = P.chamfer_lines(fm, S.skin_spans())
    _show(sink, runs, lines)
    return NeedleOut(centre, brg, fm, collar, fins, door_cut, lines, [collar.eave_line])


def scratch(ctx: Any, writer: Any) -> None:
    add(ctx, SK.Sink(writer, TR.HouseIds(), SCRATCH_PARENT, S.TOWER_KEY, SR.STREAM_PERSISTENT))
