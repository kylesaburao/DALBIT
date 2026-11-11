#!/usr/bin/env python3
"""바람 GUST, the pinwheel (brief 60 items 6, 10, 12 to 15 and the later answers): GUST's spec as frozen data and its
add(), which composes the shared tower kit's calls in kit.md's order ("Composition, for a tower module",
docs/detail-notes/60-towers/kit.md). How a piece looks is the kit's; this module holds GUST's numbers and the order of
its calls only. Pure Python 3 stdlib plus the kit and the plan sources it reads. Plan studs; z above the street.

The form (item 6): four chamfered blocks, each turned TURN_STEP anticlockwise seen from above on the one below, and
between blocks 3 and 4 the junction storey, a block of its own: block 3's outline inset by JUNCTION_INSET and turned
with block 3. Block 1 stands on the pad's bearing with its long side tangential, so its long faces face the drum. The
junction is MOONLIGHT's full storey (the user: "Full 92"), from MOONLIGHT's deck bottom to its deck top, its floor on
MOONLIGHT's lower floor, all read from Plan through context_plan. The blocks touch with no gap.

API
    SPEC: GustSpec, frozen: the blocks (BlockSpec w, d, z0, z1, turn, inset; the junction storey is the one with an
        inset), the chamfer, the junction (z0, z1, floor), the collar's top, the seal's centre height and the pattern
    MEETS: what meets the drum (the collar, the director's call), seoul_towerkit_form.place's `meets`
    shape_of(block, centre, bearing, grow=0) -> Shape: a BlockSpec's chamfered outline about centre, grown outward by
        grow less its inset (each edge moved by the same distance, so a chamfer's leg shrinks by CUT_SHARE of it)
    form_at(centre, bearing) -> Form; form(ctx) -> Form: placed against the drum by seoul_towerkit_form.place (a form
        about the origin on the pad's unslid bearing, seoul_towers_loft.archive_pad; place recomputes the bearing, and
        the form is rebuilt on the bearing of the centre it returns)
    spec(ctx) -> seoul_towerkit_spec.TowerSpec: the form, the band tops, the pattern, the collar and the proud solids
        (each band BAND_PROUD out, the collar COLLAR_PROUD out) for the face query
    seal_face(ctx, form) -> Face: block 4's main face whose outward normal is nearest the arrival direction
        (seoul_towers_loft.axis_side ALONG_AXIS); a chamfer face is narrower than the seal, so it never takes it
    seal_cut(face) -> (s0, s1, z0, z1): the seal's rectangle on its face, cut from the skin so the seal sits on stone
    skin_range(form, i) -> (z0, z1): block i's skin, from the street (block 1) or the top of the cap stone below it
        (KC.CAP_T above the block's foot) to the bottom of its band, so no skin end shares a cap face's plane
    add(ctx, sink) -> GustOut(eave_lines, chamfer_lines): GUST through the kit: per block the skin of every face
        (cut at the collar, the tie's and roof seat's shoes and behind the seal), its brackets (none under the seal's
        width: the seal hangs as a plaque under block 4's band) and its band; the junction storey's shell, which builds
        block 3's top band and the caps at the storey itself; a cap on each other block's top, a soffit under each
        overhang and the roof cap; the collar; the seal. Returns the show lines as Node lists (the bands' eave lines,
        the junction's band's included, and the collar's; a line up each chamfer face)
    show(sink, runs, out): out's lines as show runs (seoul_towerkit_show.show_line; runs a seoul_towers_lines Runs)
    scratch(ctx, writer) -> GustOut: add() into writer through a Sink on a new Persistent model named for GUST, its
        prefix the tower key (the scratch harness's entry point, seoul_tower_gust:scratch); it draws no show lines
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
from typing import Any, Optional

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_rows as SR  # noqa: E402
import seoul_stadium_dims as dims  # noqa: E402
import seoul_stadium_wall_forks as FORKS  # noqa: E402
import seoul_towerkit_band as KB  # noqa: E402
import seoul_towerkit_bracket as KBR  # noqa: E402
import seoul_towerkit_cap as KC  # noqa: E402
import seoul_towerkit_collar as KCO  # noqa: E402
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_junction as KJ  # noqa: E402
import seoul_towerkit_seal as KSE  # noqa: E402
import seoul_towerkit_show as KSH  # noqa: E402
import seoul_towerkit_sink as KSI  # noqa: E402
import seoul_towerkit_skin as KSK  # noqa: E402
import seoul_towerkit_spec as KSP  # noqa: E402
import seoul_towerkit_values as V  # noqa: E402
import seoul_towers_drum_line as DL  # noqa: E402
import seoul_towers_loft as TL  # noqa: E402
import seoul_towers_roof_seat as SEAT  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402
import seoul_towers_values as TV  # noqa: E402

Cut = tuple[float, float, float, float]          # (s0, s1, z0, z1) on a face
Shoe = tuple[F.Point2, F.Point2, float, float]   # (a, b, z0, z1) on a face's plane
Node = KSH.Node
Line = list[Node]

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
MEETS = V.EDGE_COLLAR                            # the director's call: the collar meets the drum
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
def shape_of(b: BlockSpec, centre: F.Point2, bearing_deg: float, grow: float = 0.0) -> F.Shape:
    t = b.inset - grow
    leg = SPEC.chamfer * min(b.w, b.d) - t * CUT_SHARE
    w, d = b.w - 2 * t, b.d - 2 * t
    return F.chamfered(centre, w, d, leg / min(w, d), bearing_deg + TANGENT + b.turn)


def form_at(centre: F.Point2, bearing_deg: float) -> F.Form:
    blocks = []
    for b in SPEC.blocks:
        s = shape_of(b, centre, bearing_deg)
        blocks.append(F.Block(s, s, b.z0, b.z1))
    return F.Form(tuple(blocks))


def placement(ctx: Any) -> tuple[F.Point2, float]:
    """(centre, bearing): place on the pad's unslid bearing, then the bearing of the centre place returns."""
    unslid = DL.angle_of(ctx, TL.archive_pad(ctx, SPEC.key))
    centre = F.place(ctx, form_at(ORIGIN, unslid), unslid, MEETS)
    return centre, DL.angle_of(ctx, centre)


def form(ctx: Any) -> F.Form:
    return form_at(*placement(ctx))


def band_tops() -> tuple[float, ...]:
    return tuple(b.z1 for i, b in enumerate(SPEC.blocks) if i != JUNCTION)


def spec(ctx: Any) -> KSP.TowerSpec:
    centre, bearing_deg = placement(ctx)
    bands = [KSP.Proud(V.EDGE_BAND, b.z1 - V.BAND_H, b.z1, (shape_of(b, centre, bearing_deg, V.BAND_PROUD).points,))
             for i, b in enumerate(SPEC.blocks) if i != JUNCTION]
    base = SPEC.blocks[0]
    collar = KSP.Proud(V.EDGE_COLLAR, STREET, SPEC.collar_top,
                       (shape_of(base, centre, bearing_deg, V.COLLAR_PROUD).points,))
    return KSP.TowerSpec(SPEC.key, form_at(centre, bearing_deg), band_tops(), SPEC.pattern,
                         (STREET, SPEC.collar_top), tuple(bands) + (collar,))


# ---------------------------------------------------------------------------------------------------- the seal
def seal_face(ctx: Any, f: F.Form) -> F.Face:
    arrival = TL.axis_side(ctx, SPEC.key, TL.ALONG_AXIS)
    mains = [face for face in f.faces(TOP) if face.kind == F.FACE_MAIN]
    return max(mains, key=lambda face: face.normal[0] * arrival[0] + face.normal[1] * arrival[1])


def seal_centre(face: F.Face) -> F.Point3:
    return ((face.a0[0] + face.b0[0]) / 2, (face.a0[1] + face.b0[1]) / 2, SPEC.seal_z)


def _length(face: F.Face) -> float:
    return math.hypot(face.b0[0] - face.a0[0], face.b0[1] - face.a0[1])


def seal_cut(face: F.Face) -> Cut:
    cx, cy, cz = seal_centre(face)
    length, half = _length(face), V.SEAL_SIZE / 2
    tx, ty = (face.b0[0] - face.a0[0]) / length, (face.b0[1] - face.a0[1]) / length
    s0, s1 = F.face_span(face, (cx - tx * half, cy - ty * half), (cx + tx * half, cy + ty * half))
    return (s0, s1, cz - half, cz + half)


def pier_span(face: F.Face, pier: KSK.Pier) -> tuple[float, float]:
    """A pier's span along the face (its centre's s, half its width either side)."""
    p = (pier.centre[0], pier.centre[1])
    s = F.face_span(face, p, p)[0]
    return (s - pier.width / 2, s + pier.width / 2)


def clear_of_seal(face: F.Face, piers: list[KSK.Pier]) -> list[KSK.Pier]:
    """The piers whose span stays off the seal's width (the director: no brackets over the seal)."""
    s0, s1 = seal_cut(face)[:2]
    return [p for p in piers if pier_span(face, p)[1] <= s0 or pier_span(face, p)[0] >= s1]


# ---------------------------------------------------------------------------------------------------- cuts
def _off_plane(face: F.Face, p: F.Point2) -> float:
    return abs((p[0] - face.a0[0]) * face.normal[0] + (p[1] - face.a0[1]) * face.normal[1])


def shoe_rects(ctx: Any) -> list[Shoe]:
    """The tie's and the roof seat's shoes on GUST's faces, (a, b, z0, z1) on a face's plane."""
    return list(FORKS.face_cuts(ctx).get(SPEC.key, [])) + list(SEAT.face_cuts(ctx).get(SPEC.key, []))


def shoe_cut(face: F.Face, z0: float, z1: float, shoe: Shoe) -> Optional[Cut]:
    """A shoe's cut on the face over its skin z0 to z1, or None: its ends on the face's plane (within TV.SET, the
    coplanar set) and its span meeting the face."""
    a, b, sz0, sz1 = shoe
    length = _length(face)
    s0, s1 = F.face_span(face, a, b)
    on = _off_plane(face, a) <= TV.SET and _off_plane(face, b) <= TV.SET
    if not (on and s0 < length and s1 > 0.0 and sz0 < z1 and sz1 > z0):
        return None
    return (max(s0, 0.0), min(s1, length), max(z0, sz0), min(z1, sz1))


def face_cuts(face: F.Face, z0: float, z1: float, shoes: list[Shoe]) -> tuple[Cut, ...]:
    """The face's cuts over its skin z0 to z1: the collar zone across the face, then its shoes."""
    cuts = [(0.0, _length(face), z0, min(z1, SPEC.collar_top))] if z0 < SPEC.collar_top else []
    on_face = (shoe_cut(face, z0, z1, shoe) for shoe in shoes)
    return tuple(cuts + [c for c in on_face if c is not None])


def _skin_blocks() -> list[int]:
    return [i for i in range(len(SPEC.blocks)) if i != JUNCTION]


def _check_shoes(shoes: list[Shoe], f: F.Form) -> None:
    """Raises on a shoe that lands on no face's skin: it would get no stone surround."""
    for shoe in shoes:
        hits = (shoe_cut(face, *skin_range(f, i), shoe)
                for i in _skin_blocks() for face in f.faces(i))
        if all(h is None for h in hits):
            raise ValueError("seoul_tower_gust: the shoe %r lands on none of GUST's faces" % (shoe,))


# ---------------------------------------------------------------------------------------------------- show nodes
def ring_nodes(points: list[F.Point3]) -> Line:
    """A closed polyline (first point repeated last, CCW) as Nodes, each point's normal the mean of its two segments'
    outward plan normals."""
    ring = points[:-1]
    n = len(ring)
    out: Line = []
    for k in range(n):
        p, a, b = ring[k], ring[k - 1], ring[(k + 1) % n]
        na = F.edge_normal((a[0], a[1]), (p[0], p[1]))
        nb = F.edge_normal((p[0], p[1]), (b[0], b[1]))
        mx, my = na[0] + nb[0], na[1] + nb[1]
        m = math.hypot(mx, my)
        out.append((p, (mx / m, my / m, 0.0)))
    return out + out[:1]


def chamfer_nodes(face: F.Face, z0: float, z1: float) -> Line:
    """The line up a chamfer face's middle, z0 to z1, bottom up."""
    mx, my = (face.a0[0] + face.b0[0]) / 2, (face.a0[1] + face.b0[1]) / 2
    normal = (face.normal[0], face.normal[1], 0.0)
    return [((mx, my, z0), normal), ((mx, my, z1), normal)]


# ---------------------------------------------------------------------------------------------------- add
def skin_range(f: F.Form, i: int) -> tuple[float, float]:
    """Block i's skin heights: from the street on block 1, else from the top of the cap stone below it (the soffit's,
    KC.CAP_T inside the block), so no skin end shares a cap face's plane; to the bottom of its band."""
    b = f.blocks[i]
    return (b.z0 if i == 0 else b.z0 + KC.CAP_T, b.z1 - V.BAND_H)


def _block(sink: Any, f: F.Form, i: int, shoes: list[Shoe], seal_at: F.Face) -> tuple[Optional[Line], list[Line]]:
    """One block's skin and brackets, and its band unless the junction builds it (block 3's); its eave line (None
    for block 3's) and chamfer lines."""
    b = f.blocks[i]
    skin_z0, skin_top = skin_range(f, i)
    piers: list[KSK.Pier] = []
    chamfers: list[Line] = []
    for face in f.faces(i):
        cuts = face_cuts(face, skin_z0, skin_top, shoes) + ((seal_cut(face),) if face == seal_at else ())
        out = KSK.skin(sink, face, skin_z0, skin_top, pattern=SPEC.pattern, cuts=cuts)
        piers.extend(clear_of_seal(face, out.piers) if face == seal_at else out.piers)
        if face.kind == F.FACE_CHAMFER:
            chamfers.append(chamfer_nodes(face, max(skin_z0, SPEC.collar_top), skin_top))
    KBR.brackets(sink, piers, skin_top)
    if i == JUNCTION - 1:
        return None, chamfers
    return ring_nodes(KB.band(sink, b.top.points, b.z1).eave_line), chamfers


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
    f = form(ctx)
    shoes = shoe_rects(ctx)
    _check_shoes(shoes, f)
    seal_at = seal_face(ctx, f)
    eaves: list[Line] = []
    chamfers: list[Line] = []
    for i in _skin_blocks():
        eave, lines = _block(sink, f, i, shoes, seal_at)
        if eave is not None:
            eaves.append(eave)
        chamfers.extend(lines)
    j = f.blocks[JUNCTION]
    shell = KJ.junction(sink, f.blocks[JUNCTION - 1].top.points, f.blocks[JUNCTION + 1].bottom.points, j.z0, j.z1)
    eaves.append(ring_nodes(shell.band.eave_line))           # block 3's top band, the junction's
    _caps(sink, f)
    eaves.append(ring_nodes(KCO.collar(sink, f.blocks[0].bottom.points, STREET, SPEC.collar_top).eave_line))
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
    top, half = f.blocks[TOP], V.SEAL_SIZE / 2
    out.append((top.z0 <= SPEC.seal_z - half and SPEC.seal_z + half <= top.z1 - V.BAND_H,
                "GUST: the seal %g to %g on block 4's skin %g to %g"
                % (SPEC.seal_z - half, SPEC.seal_z + half, top.z0, top.z1 - V.BAND_H)))
    return out


def checks(ctx: Any) -> list[tuple[bool, str]]:
    f = form(ctx)
    return F.checks(f) + spec_checks(f)
