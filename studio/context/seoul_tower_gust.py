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
    spec(ctx) -> seoul_towerkit_spec.TowerSpec: the placed form, the band tops (680, 1,340, the junction's band on
        block 3 at its foot, the top), the pattern, the collar (its outline place's meeting outline) and the cuts (the
        seal's and the tie's and roof seat's shoes)
    skin_range(form, i) -> (z0, z1): block i's skin, to the bottom of its band, from: the collar's top on block 1 (no
        skin under the collar); its foot + CAP_T where the block below carries a top cap (its stone z to z + CAP_T);
        its foot over the junction storey (only the junction's soffit, below the foot)
    span_cuts(spec, i, k, z0, z1) -> tuple[Cut]: the cuts seoul_towerkit_face.cuts_on gives face k of block i over the
        skin span z0 to z1, read at the span's mid-height and at the mid-height of each cut's overlap with the span (a
        cut shorter than the span need not hold its middle)
    add(ctx, sink) -> GustOut(eave_lines, chamfer_lines): GUST through the kit: per block the skin of every face, its
        brackets (none under the seal's width: the seal hangs as a plaque under block 4's band) and its band; the
        junction storey's shell, which builds block 3's top band and the caps at the storey itself; a cap on each
        other block's top, a soffit under each overhang and the roof cap; the collar; the seal. Returns the show lines
        as the kit's Nodes: the bands' eave lines (the junction's band's included) and the skin's chamfer lines
    show(sink, runs, out): out's lines as show runs (seoul_towerkit_show.show_line; runs a seoul_towers_lines Runs)
    scratch(ctx, writer) -> GustOut: add() into writer through a Sink on a new Persistent model named for GUST, its
        prefix the tower key (the scratch harness's entry point, seoul_tower_gust:scratch); it draws no show lines
    checks(ctx) -> [(passed, message)]: the kit's form checks, then SPEC's laws on the placed form

Not built here (later, other owners): the ground lobby and its lift rows, the terrace on the collar's top and its lift
stop (b2's terrace module), the sky-floor shell (empty until item 17), MOONLIGHT's move into the junction (item 18).

The suite: python3 studio/context/tests/seoul_tower_gust_test.py
"""
from __future__ import annotations

import math
import sys
from dataclasses import dataclass
from pathlib import Path
from typing import Any

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_rows as SR  # noqa: E402
import seoul_stadium_dims as dims  # noqa: E402
import seoul_stadium_wall_forks as FORKS  # noqa: E402
import seoul_towerkit_band as KB  # noqa: E402
import seoul_towerkit_bracket as KBR  # noqa: E402
import seoul_towerkit_cap as KC  # noqa: E402
import seoul_towerkit_collar as KCO  # noqa: E402
import seoul_towerkit_face as FQ  # noqa: E402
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


@dataclass(frozen=True)
class GustOut:
    eave_lines: tuple[Line, ...]
    chamfer_lines: tuple[Line, ...]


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


# ---------------------------------------------------------------------------------------------------- the spec
def shoe_cuts(ctx: Any) -> list[KSP.Cut]:
    """The tie's and the roof seat's shoes on GUST's faces, as world cuts."""
    rects = list(FORKS.face_cuts(ctx).get(SPEC.key, [])) + list(SEAT.face_cuts(ctx).get(SPEC.key, []))
    return [KSP.Cut(a, b, z0, z1) for a, b, z0, z1 in rects]


def spec(ctx: Any) -> KSP.TowerSpec:
    f = form(ctx)
    collar = F.meeting_outlines(f, F.MEETS_COLLAR)
    proud = KSP.Proud(V.EDGE_COLLAR, STREET, SPEC.collar_top, lambda z: list(collar))
    cuts = (seal_cut(seal_face(ctx, f)),) + tuple(shoe_cuts(ctx))
    return KSP.TowerSpec(SPEC.key, f, band_tops(), SPEC.pattern, (STREET, SPEC.collar_top), (proud,), cuts)


# ---------------------------------------------------------------------------------------------------- add
def skin_range(f: F.Form, i: int) -> tuple[float, float]:
    b = f.blocks[i]
    if i == 0:
        z0 = SPEC.collar_top
    elif i - 1 == JUNCTION:
        z0 = b.z0
    else:
        z0 = b.z0 + V.CAP_T
    return (z0, b.z1 - V.BAND_H)


def span_cuts(s: KSP.TowerSpec, i: int, k: int, z0: float, z1: float) -> tuple[KSP.Cut, ...]:
    heights = [(z0 + z1) / 2] + [(max(z0, c.z0) + min(z1, c.z1)) / 2 for c in s.cuts if c.z0 < z1 and c.z1 > z0]
    out: list[KSP.Cut] = []
    for h in heights:
        out.extend(c for c in FQ.cuts_on(s, i, k, h) if c not in out)
    return tuple(out)


def _skin_blocks() -> list[int]:
    return [i for i in range(len(SPEC.blocks)) if i != JUNCTION]


def _block(sink: Any, s: KSP.TowerSpec, i: int, seal_at: F.Face) -> tuple[Line | None, list[Line]]:
    """One block's skin and brackets, and its band unless the junction builds it (block 3's); its eave line (None
    for block 3's) and chamfer lines."""
    f = s.form
    skin_z0, skin_top = skin_range(f, i)
    piers: list[KSK.Pier] = []
    chamfers: list[Line] = []
    for k, face in enumerate(f.faces(i)):
        cuts = span_cuts(s, i, k, skin_z0, skin_top) if face.kind == F.FACE_MAIN else ()
        out = KSK.skin(sink, face, skin_z0, skin_top, pattern=SPEC.pattern, cuts=cuts)
        piers.extend(clear_of_seal(face, out.piers) if face == seal_at else out.piers)
        if len(out.chamfer_line) > 1:
            chamfers.append(out.chamfer_line)
    KBR.brackets(sink, piers, skin_top)
    if i == JUNCTION - 1:
        return None, chamfers
    return KB.band(sink, f.blocks[i].top.points, f.blocks[i].z1).eave_line, chamfers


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


def add(ctx: Any, sink: Any) -> GustOut:
    s = spec(ctx)
    f = s.form
    seal_at = seal_face(ctx, f)
    eaves: list[Line] = []
    chamfers: list[Line] = []
    for i in _skin_blocks():
        eave, lines = _block(sink, s, i, seal_at)
        if eave is not None:
            eaves.append(eave)
        chamfers.extend(lines)
    j = f.blocks[JUNCTION]
    shell = KJ.junction(sink, f.blocks[JUNCTION - 1].top.points, f.blocks[JUNCTION + 1].bottom.points, j.z0, j.z1)
    eaves.append(shell.band.eave_line)                      # block 3's top band, the junction's
    _caps(sink, f)
    KCO.collar(sink, f.blocks[0].bottom.points, STREET, SPEC.collar_top)
    KSE.seal(sink, seal_centre(seal_at), seal_at.normal, SPEC.key)
    return GustOut(tuple(eaves), tuple(chamfers))


def show(sink: Any, runs: Any, out: GustOut) -> None:
    for line in out.eave_lines:
        KSH.show_line(sink, runs, V.SHOW_EAVE, line)
    for line in out.chamfer_lines:
        KSH.show_line(sink, runs, V.SHOW_CHAMFER, line)


def scratch(ctx: Any, writer: Any) -> GustOut:
    model = writer.model(SPEC.key, stream=SR.STREAM_PERSISTENT)
    return add(ctx, KSI.Sink(writer, TR.HouseIds(), model, SPEC.key, SR.STREAM_PERSISTENT))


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
    out.append((z0 <= SPEC.seal_z - half and SPEC.seal_z + half <= z1,
                "GUST: the seal %g to %g on block 4's skin %g to %g" % (SPEC.seal_z - half, SPEC.seal_z + half, z0, z1)))
    return out


def checks(ctx: Any) -> list[tuple[bool, str]]:
    f = form(ctx)
    return F.checks(f) + spec_checks(f)
