#!/usr/bin/env python3
"""바람 GUST, the pinwheel (brief 60 items 6, 10, 12 to 15 and the later answers): GUST's spec as frozen data and its
add(), which composes the shared tower kit's calls in kit.md's order ("Composition, for a tower module",
docs/detail-notes/60-towers/kit.md). How a piece looks is the kit's; this module holds GUST's numbers and the order of
its calls only. Pure Python 3 stdlib plus the kit and the plan sources it reads. Plan studs; z above the street.

The form (item 6): four chamfered blocks, each turned TURN_STEP anticlockwise seen from above on the one below. Block 1
stands on the pad's bearing with its long side tangential, so its long faces face the drum. Block 3 stops at the
junction's foot and block 4 starts at its head: the junction is MOONLIGHT's full storey (the user: "Full 92"), from
MOONLIGHT's deck bottom to its deck top, its floor on MOONLIGHT's lower floor, all read from Plan through context_plan.

API
    SPEC: GustSpec, frozen: the blocks (BlockSpec w, d, z0, z1, turn), the chamfer, the junction (z0, z1, floor), the
        collar's top, the seal's centre height and the lattice pattern
    bearing(ctx) -> degrees: the plan bearing of GUST's pad from ctx.root (seoul_towers_loft.pad_centre: PADS and
        pad_slide, answers 109 and 112)
    form_at(centre, bearing) -> Form: SPEC's blocks about centre, block 1's long side across the bearing
    form(ctx) -> Form: placed against the drum (seoul_towerkit_form.place on bearing(ctx); the collar meets the drum)
    seal_cut(face) -> (s0, s1, z0, z1): the seal's rectangle on its face, the skin's cut behind the seal
    seal_face(ctx, form) -> Face: block 4's main face whose outward normal is nearest the arrival direction
        (seoul_towers_loft.axis_side ALONG_AXIS); a chamfer face is narrower than the seal, so it never takes it
    add(ctx, sink) -> GustOut(eave_lines, chamfer_lines): GUST through the kit: per block the skin of every face
        between its bands (cut at the collar, the junction, the tie's and roof seat's shoes and behind the seal), its band and brackets;
        a cap and a soffit where each block steps onto the turned block below (the blocks overhang each other), the
        roof cap on top; the junction, the collar and the seal. Returns the show polylines
    show(sink, runs, out): out's eave and chamfer lines as show runs (seoul_towerkit_show.show_line); runs is the
        section's seoul_towers_lines Runs, which add() doesn't hold
    scratch(ctx, writer) -> GustOut: add() into writer through a Sink on a new Persistent model named for GUST (the
        scratch harness's entry point, seoul_tower_gust:scratch); it draws no show lines (no runs)
    checks(ctx) -> [(passed, message)]: the kit's form checks, then SPEC's laws on the placed form

Not built here (later, other owners): the ground lobby and its lift rows, the terrace on the collar's top and its lift
stop, the sky-floor shell (empty until item 17), MOONLIGHT's move into the junction (item 18).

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
import seoul_towerkit_form as KF  # noqa: E402
import seoul_towerkit_junction as KJ  # noqa: E402
import seoul_towerkit_seal as KSE  # noqa: E402
import seoul_towerkit_show as KSH  # noqa: E402
import seoul_towerkit_sink as KSI  # noqa: E402
import seoul_towerkit_skin as KSK  # noqa: E402
import seoul_towerkit_values as KV  # noqa: E402
import seoul_towers_drum_line as DL  # noqa: E402
import seoul_towers_loft as TL  # noqa: E402
import seoul_towers_roof_seat as SEAT  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402
import seoul_towers_values as TV  # noqa: E402

Point = tuple[float, float]
Point3 = tuple[float, float, float]
Polyline = tuple[Point3, ...]
Cut = tuple[float, float, float, float]          # (s0, s1, z0, z1) on a face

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
TURN_TOL = 10.0 ** -TV.FACADE_DIGITS   # degrees: principal_yaw rounds to FACADE_DIGITS places
ORIGIN: Point = (0.0, 0.0)


@dataclass(frozen=True)
class BlockSpec:
    w: float             # the long side, tangential on block 1
    d: float             # the short side
    z0: float
    z1: float
    turn: float          # degrees anticlockwise from block 1's yaw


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
    zs = ((STREET, BLOCK1_TOP), (BLOCK1_TOP, BLOCK2_TOP), (BLOCK2_TOP, JUNCTION_Z0), (JUNCTION_Z1, _studs(TOP_M)))
    return tuple(BlockSpec(w, d, z0, z1, k * TURN_STEP) for k, ((w, d), (z0, z1)) in enumerate(zip(SIZES, zs)))


SPEC = GustSpec(key=KV.TOWER_GUST, blocks=_blocks(), chamfer=CHAMFER, junction=(JUNCTION_Z0, JUNCTION_Z1),
                junction_floor=JUNCTION_FLOOR, collar_top=COLLAR_TOP, seal_z=SEAL_Z, pattern=KV.PATTERN_BITSAL)


@dataclass(frozen=True)
class GustOut:
    eave_lines: tuple[Polyline, ...]
    chamfer_lines: tuple[Polyline, ...]


# ---------------------------------------------------------------------------------------------------- the form
def bearing(ctx: Any) -> float:
    return DL.angle_of(ctx, TL.pad_centre(ctx, SPEC.key))


def form_at(centre: Point, bearing_deg: float) -> KF.Form:
    blocks = []
    for b in SPEC.blocks:
        outline = KF.chamfered(centre, b.w, b.d, SPEC.chamfer, bearing_deg + TANGENT + b.turn)
        blocks.append(KF.Block(outline, outline, b.z0, b.z1))
    return KF.Form(blocks)


def form(ctx: Any) -> KF.Form:
    b = bearing(ctx)
    return form_at(KF.place(ctx, form_at(ORIGIN, b), b), b)


def seal_face(ctx: Any, f: KF.Form) -> KF.Face:
    arrival = TL.axis_side(ctx, SPEC.key, TL.ALONG_AXIS)
    mains = [face for face in f.faces(f.blocks[-1]) if face.kind == KF.KIND_MAIN]
    return max(mains, key=lambda face: face.normal[0] * arrival[0] + face.normal[1] * arrival[1])


def seal_centre(face: KF.Face) -> Point3:
    return ((face.a0[0] + face.b0[0]) / 2, (face.a0[1] + face.b0[1]) / 2, SPEC.seal_z)


def seal_cut(face: KF.Face) -> Cut:
    """The seal's rectangle on its face (KF.face_span of its plan ends), cut from the skin so the skin leaves whole
    piers round it and the seal sits on solid stone."""
    cx, cy, cz = seal_centre(face)
    length, half = _length(face), KV.SEAL_SIZE / 2
    tx, ty = (face.b0[0] - face.a0[0]) / length, (face.b0[1] - face.a0[1]) / length
    s0, s1 = KF.face_span(face, (cx - tx * half, cy - ty * half), (cx + tx * half, cy + ty * half))
    return (s0, s1, cz - half, cz + half)


# ---------------------------------------------------------------------------------------------------- cuts
def _length(face: KF.Face) -> float:
    return math.hypot(face.b0[0] - face.a0[0], face.b0[1] - face.a0[1])


def _off_plane(face: KF.Face, p: Point) -> float:
    return abs((p[0] - face.a0[0]) * face.normal[0] + (p[1] - face.a0[1]) * face.normal[1])


def shoe_rects(ctx: Any) -> list[tuple[Point, Point, float, float]]:
    """The tie's and the roof seat's shoes on GUST's faces, (a, b, z0, z1) on a face's plane."""
    return list(FORKS.face_cuts(ctx).get(SPEC.key, [])) + list(SEAT.face_cuts(ctx).get(SPEC.key, []))


def shoe_cut(face: KF.Face, z0: float, z1: float, shoe: tuple[Point, Point, float, float]) -> Cut | None:
    """A shoe's cut on the face over its skin z0 to z1, or None: its ends on the face's plane (within TV.SET, the
    coplanar set) and its span meeting the face."""
    a, b, sz0, sz1 = shoe
    length = _length(face)
    s0, s1 = KF.face_span(face, a, b)
    on = _off_plane(face, a) <= TV.SET and _off_plane(face, b) <= TV.SET
    if not (on and s0 < length and s1 > 0.0 and sz0 < z1 and sz1 > z0):
        return None
    return (max(s0, 0.0), min(s1, length), max(z0, sz0), min(z1, sz1))


def face_cuts(face: KF.Face, z0: float, z1: float, shoes: list[tuple[Point, Point, float, float]]) -> tuple[Cut, ...]:
    """The face's cuts over its skin z0 to z1: the collar zone and the junction storey across the face, then its
    shoes."""
    length = _length(face)
    zones = ((STREET, SPEC.collar_top), SPEC.junction)
    cuts = [(0.0, length, max(z0, a), min(z1, b)) for a, b in zones if a < z1 and b > z0]
    on_face = (shoe_cut(face, z0, z1, shoe) for shoe in shoes)
    return tuple(cuts + [c for c in on_face if c is not None])


def _check_shoes(shoes: list[tuple[Point, Point, float, float]], f: KF.Form) -> None:
    """Raises on a shoe that lands on no face's skin: it would get no stone surround."""
    for shoe in shoes:
        if not any(shoe_cut(face, b.z0, b.z1 - KV.BAND_H, shoe) is not None for b in f.blocks for face in f.faces(b)):
            raise ValueError("seoul_tower_gust: the shoe %r lands on none of GUST's faces" % (shoe,))


# ---------------------------------------------------------------------------------------------------- add
def _block(sink: Any, f: KF.Form, b: KF.Block, shoes: list, seal_at: KF.Face) -> list[Polyline]:
    """One block's skin, band and brackets (the seal's face cut behind the seal); its chamfer lines."""
    skin_top = b.z1 - KV.BAND_H
    piers: list[Any] = []
    lines: list[Polyline] = []
    for face in f.faces(b):
        cuts = face_cuts(face, b.z0, skin_top, shoes) + ((seal_cut(face),) if face == seal_at else ())
        out = KSK.skin(sink, face, b.z0, skin_top, pattern=SPEC.pattern, cuts=cuts)
        piers.extend(out.piers)
        if len(out.chamfer_line) > 1:
            lines.append(out.chamfer_line)
    KBR.brackets(sink, tuple(piers), skin_top)
    return lines


def add(ctx: Any, sink: Any) -> GustOut:
    f = form(ctx)
    shoes = shoe_rects(ctx)
    _check_shoes(shoes, f)
    seal_at = seal_face(ctx, f)
    eaves: list[Polyline] = []
    chamfers: list[Polyline] = []
    for b in f.blocks:
        chamfers.extend(_block(sink, f, b, shoes, seal_at))
        eaves.append(KB.band(sink, b.top, b.z1).eave_line)
    lower, upper = f.blocks[:-1], f.blocks[1:]
    for below, above in zip(lower, upper):
        if below.z1 == above.z0:            # a step: the turned blocks overhang, so a top and a soffit
            KC.cap(sink, below.top, above.bottom, below.z1)
            KC.cap(sink, above.bottom, below.top, below.z1, soffit=True)
        else:                               # the junction storey between them
            KJ.junction(sink, below.top, above.bottom, below.z1, above.z0)
    KC.cap(sink, f.blocks[-1].top, None, f.top)
    KCO.collar(sink, f.blocks[0].bottom, STREET, SPEC.collar_top)
    KSE.seal(sink, seal_centre(seal_at), seal_at.normal, SPEC.key)
    return GustOut(tuple(eaves), tuple(chamfers))


def show(sink: Any, runs: Any, out: GustOut) -> None:
    for line in out.eave_lines:
        KSH.show_line(sink, runs, KV.SHOW_EAVE, line)
    for line in out.chamfer_lines:
        KSH.show_line(sink, runs, KV.SHOW_CHAMFER, line)


ROLE_PREFIX = SPEC.key.lower() + "_"             # the scratch Sink's house role prefix


def scratch(ctx: Any, writer: Any) -> GustOut:
    model = writer.model(SPEC.key, stream=SR.STREAM_PERSISTENT)
    return add(ctx, KSI.Sink(writer, TR.HouseIds(), model, ROLE_PREFIX))


# ---------------------------------------------------------------------------------------------------- checks
def axis_turn(below: tuple[Point, ...], above: tuple[Point, ...]) -> float:
    """The turn of above's long axis on below's (seoul_towers_loft.principal_yaw), degrees in (-90, 90]: an axis has
    no sign, so a turn is taken modulo half a turn."""
    ya, yb = TL.principal_yaw(list(below)), TL.principal_yaw(list(above))
    if ya is None or yb is None:
        raise ValueError("seoul_tower_gust: a block outline has no long axis")
    turn = math.fmod(yb - ya, TL.HALF_TURN)
    if turn <= -TL.HALF_TURN / 2:
        return turn + TL.HALF_TURN
    return turn - TL.HALF_TURN if turn > TL.HALF_TURN / 2 else turn


def spec_checks(f: KF.Form) -> list[tuple[bool, str]]:
    """SPEC's laws on a form: the blocks rise and touch except across the junction storey; each turns TURN_STEP
    anticlockwise on the one below; the junction's floor inside it; the seal clear of block 4's band."""
    out = []
    for below, above in zip(f.blocks, f.blocks[1:]):
        gap = (below.z1, above.z0)
        out.append((below.z0 < below.z1 and (below.z1 == above.z0 or gap == SPEC.junction),
                    "GUST: block at %g to %g meets the next at %g (only the junction storey %g to %g between)"
                    % (below.z0, below.z1, above.z0, *SPEC.junction)))
        turn = axis_turn(below.top, above.bottom)
        out.append((math.isclose(turn, TURN_STEP, abs_tol=TURN_TOL), "GUST: block at %g turns %.3f on the one below (law %g)"
                    % (above.z0, turn, TURN_STEP)))
    j0, j1 = SPEC.junction
    out.append((j0 < SPEC.junction_floor < j1, "GUST: the junction %g to %g holds its floor %g" % (j0, j1,
                                                                                                SPEC.junction_floor)))
    top = f.blocks[-1]
    half = KV.SEAL_SIZE / 2
    out.append((top.z0 <= SPEC.seal_z - half and SPEC.seal_z + half <= top.z1 - KV.BAND_H,
                "GUST: the seal %g to %g on block 4's skin %g to %g"
                % (SPEC.seal_z - half, SPEC.seal_z + half, top.z0, top.z1 - KV.BAND_H)))
    return out


def checks(ctx: Any) -> list[tuple[bool, str]]:
    f = form(ctx)
    return KF.checks(f) + spec_checks(f)
