#!/usr/bin/env python3
"""GUST's entries for the shared lobby, lift, terrace and sky-floor modules (brief 60 items 13, 15 and 16 and the later
answers: the terrace rebuilt on the collar's top at the drum's top, its lift stop moved up to it; the sky floor an empty
shell until item 17), as one data provider, plus the fit check of the rig's megacolumns and of the roof's and the tie's
shoes on GUST's new block 1. Pure Python on ctx: GUST's form and pilasters (seoul_tower_gust.form, SPEC, pilasters)
and the kit's names (seoul_towerkit_form, seoul_towerkit_values, seoul_towerkit_skin) are read, never restated. The
terrace ledge's outline, its rail and its ends are b2's terrace module's (the ledge ends where the roof's headroom over
it reaches TERRACE_HEADROOM): this hands over only GUST's own terrace data. The seoul_towers_*
modules read these records through the hooks b2 adds; nothing here writes rows.
Plan studs, z above the street.

API
    interior(ctx) -> Interior: GUST's records:
        key, centre      the tower key and its plan centre (block 1's, the axis every block turns about)
        block1, collar   block 1's outline and the collar's outer edge (block 1 offset COLLAR_PROUD), CCW
        lift   Lift(centre, core, stops): the core's plan rectangle (seoul_towers_lift.lift_layout about the centre, the
               bank's whole core with its hall: one x, y on every floor, so the landings stack) and its stops
               LiftStop(floor, z, storey): Lobby at block 1's foot, Terrace at the collar's top, SkyFloor at the floor
               line nearest GUST's DESIGN_LEVEL_M (seoul_towers_sky_floor.level); none in the junction storey; storey
               Kit's for KIT_STOREY_FLOORS (kit_storey: the terrace's 5층; while Kit names none, the stand-in
               seoul_towers_terrace_names.TERRACE_STOREY, with a NOTE), else answer 67's rule (seoul_towers_lift.storey)
        lobby  Lobby(z, inner, half_deg, edges, width, entrance): block 1's inner outline (inner_outline), the joint
               opening's fixed rays (seoul_towers_joint O_HALF, O_EDGES, O_WIDTH: they hang on GalleryC's axis and the
               exits, not on the footprint) and Entrance(face, point, normal): the face of block 1 the axis from the
               drum's centre through the tower's centre leaves by, on the side away from the drum, and that point
        terrace  Terrace(z, side, door): GUST's data for b2's terrace module at the collar's top: side, the lift stop's
               side (seoul_towers_lift.lift_layout's s: +1 when the lift hall opens toward plan +x, -1 toward -x); door,
               an Entrance(face, point, normal), the door from the lift hall onto the ledge: on the main face of block 1
               whose outward normal faces side most (the hall's axis along plan x meets block 1 on a chamfer, since the
               core stays plan-square while block 1 turns), at the foot of the square from the hall's mouth onto it
        sky    SkyFloor(z, z_ceiling, inner, floor, ceiling): the empty shell from the stop to z + BAND_H in block 4:
               inner its outline's inner_outline at z, floor and ceiling that SET further in (the house's FLOOR_IN
               rule: the slabs stop the coplanar set inside the glass's inner face)
    inner_outline(outline) -> Outline: the skin glass's inner face: the outline inset GLASS_SET + the skin's GLASS_T
    kit_storey(floor) -> int | None: Kit.Lifts.TowerFloors.<floor>.storey, None when Kit names none
    storey(floor, z) -> int: a stop's storey (Lift's rule above)
    core_margins(form, core, zs) -> [(z, margin)]: per height the least depth of the core's corners inside the form's
        inner outline there (negative: a corner past the glass)
    check_heights(it, form) -> [z]: the stops' heights, then each block's foot and middle (the junction's included)
    column_fits(ctx, it) -> [ColumnFit]: per megacolumn standing in GUST (the rig's portal columns with no Exposed
        tower, seoul_production_rigtable.EXPOSED: answer 90's columns inside the tower), from rig_envelopes, never
        typed, each housed first in the collar, then in its pilaster (seoul_tower_gust.pilasters; ValueError for a
        column with no pilaster):
        face_clear   the least distance of its shaft's and foot's corners outside block 1 (negative: into the stone)
        collar_in    below the collar's top, the least depth of those corners inside the collar's outer edge
        pilaster_in  from the collar's top up, the least depth of the shaft's corners inside the built stone: the
                     pilaster in front of block 1's face, the stone the skin leaves RECESS deep behind its cut
                     (seoul_towerkit_skin.RECESS)
        top          the shaft's top
        cover_top    how far the pilaster's top stands over the shaft's
    roof_shoes(ctx, it) -> [ShoeRect]: the roof springs' shoes on GUST (seoul_towers_roof_seat.shoes' boxes) moved
        square onto block 1's face at their heights (the nearest point of the outline: the edge springs run nearly along
        the face, so a move along their direction would slide them sideways), moved the distance moved
    tie_shoes(ctx, it) -> [ShoeRect]: the bronze tie's shoes on GUST, refitted by the tie's own face_shoe on block 1's
        outline from each end run's line (seoul_stadium_wall_forks.layout), moved the change in the run's length
    shoe_rects(ctx) -> {towerKey: [WorldRect]}: GUST's shoe rects, the roof's then the tie's (seoul_stadium_wall_forks.
        face_cuts' form): (a, b, z0, z1), a and b on the face's plane, a before b along the face, z0 and z1 its bottom
        and top; a shoe reaching below the collar's top is left out with a NOTE line (it meets the collar there,
        not block 1's skin)
    face_cuts(faces, rects) -> [(Face, s0, s1, z0, z1)]: each rect on the face of faces (the kit's Form.faces) it lies
        on, its span by the kit's face_span: the skin's cuts
The suite: python3 studio/context/tests/seoul_tower_gust_interior_test.py
"""
from __future__ import annotations

import math
import re
import sys
from pathlib import Path
from typing import Any, NamedTuple, Sequence

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(HERE.parent / "gates"))
import seoul_production as SPD  # noqa: E402
import seoul_production_rig as PR  # noqa: E402
import seoul_production_rigtable as RT  # noqa: E402
import seoul_roof_geom as RG  # noqa: E402
import seoul_stadium_wall_forks_tie as TIE  # noqa: E402
import seoul_tower_gust as GUST  # noqa: E402
import seoul_towerkit_form as KF  # noqa: E402
import seoul_towerkit_skin as KSK  # noqa: E402
import seoul_towerkit_values as KV  # noqa: E402
import seoul_towers_drum_line as DL  # noqa: E402
import seoul_towers_fill_cuts as FC  # noqa: E402
import seoul_towers_joint as TJ  # noqa: E402
import seoul_towers_layout as LY  # noqa: E402
import seoul_towers_lift as LF  # noqa: E402
import seoul_towers_roof_seat as RS  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402
import seoul_towers_sky_floor as SF  # noqa: E402
import seoul_towers_sky_values as SV  # noqa: E402
import seoul_towers_terrace_names as TN  # noqa: E402
import seoul_towers_values as TV  # noqa: E402
from kit_source import kit_text  # noqa: E402

Point2 = KF.Point2
Outline = KF.Outline
WorldRect = tuple[Point2, Point2, float, float]   # (a, b, z0, z1): a shoe's rect on its face (a before b along it)
FaceCut = tuple[KF.Face, float, float, float, float]   # (face, s0, s1, z0, z1): a WorldRect on the kit's face

ON_FACE = TV.SET                       # a rect's ends lie on a face's line within the house's coplanar step
_COLUMN_ID = RT.RIG_ID % (RT.Role.MEGACOLUMN, 0)
COLUMN_PREFIX = _COLUMN_ID[:_COLUMN_ID.rindex(".") + 1]   # a portal column's id less its number
COLUMN_ROLES = (PR.ENVELOPE_COLUMN, PR.ENVELOPE_COLUMN_FOOT)
# The floors whose storey Kit names (Kit.Lifts.TowerFloors.<floor>.storey): the terrace's, the user's 5층 TERRACE on all
# three towers; the rest keep answer 67's rule (seoul_towers_lift.storey)
KIT_STOREY_FLOORS = (TN.FLOOR_TERRACE,)
KIT_FLOORS = re.compile(r"^Kit\.Lifts\.TowerFloors = \{$(.*?)^\}", re.M | re.S)
KIT_STOREY = re.compile(r"\bstorey = (\d+)")


class LiftStop(NamedTuple):
    floor: str
    z: float
    storey: int


class Lift(NamedTuple):
    centre: Point2
    core: Outline
    stops: tuple[LiftStop, ...]


class Entrance(NamedTuple):
    face: int
    point: Point2
    normal: Point2


class Lobby(NamedTuple):
    z: float
    inner: Outline
    half_deg: float
    edges: tuple[Point2, Point2]
    width: float
    entrance: Entrance


class Terrace(NamedTuple):
    z: float
    side: int
    door: Entrance


class SkyFloor(NamedTuple):
    z: float
    z_ceiling: float
    inner: Outline
    floor: Outline
    ceiling: Outline


class Interior(NamedTuple):
    key: str
    centre: Point2
    block1: Outline
    block1_top: float
    collar: Outline
    lift: Lift
    lobby: Lobby
    terrace: Terrace
    sky: SkyFloor


class ColumnFit(NamedTuple):
    id: str
    face_clear: float
    collar_in: float
    pilaster_in: float
    top: float
    cover_top: float


class ShoeRect(NamedTuple):
    source: str      # the roof spring's role, or the tie's mouth key
    moved: float     # how far the shoe moved to reach block 1's face
    rect: WorldRect


# ---------------------------------------------------------------------------------------------------- geometry
def _one(form: KF.Form, z: float) -> Outline:
    outs = form.outlines_at(z)
    if len(outs) != 1:
        raise ValueError(f"seoul_tower_gust_interior: GUST's form has {len(outs)} outlines at z {z:.2f}, not one")
    return outs[0]


def _offset(outline: Sequence[Point2], d: float) -> Outline:
    """A convex CCW outline's edges moved d outward (negative: inward), mitred (seoul_towers_drum_line.offset)."""
    return tuple(DL.offset(list(outline), d))


def inner_outline(outline: Outline) -> Outline:
    return _offset(outline, -(KV.GLASS_SET + KV.GLASS_T))


def _depth_in(poly: Sequence[Point2], p: Point2) -> float:
    return -RG.polygon_distance(poly, p)


def _at(root: Point2, deg: float, dist: float) -> Point2:
    r = math.radians(deg)
    return (root[0] + dist * math.cos(r), root[1] + dist * math.sin(r))


def _face_hit(poly: Outline, origin: Point2, deg: float) -> Entrance:
    """Where the ray from origin (inside poly) at plan deg leaves poly: the edge, the point and its outward normal."""
    hits = DL.ray_hits(poly, origin, deg)
    if hits is None:
        raise ValueError(f"seoul_tower_gust_interior: the ray at plan {deg:.2f} from {origin} misses block 1")
    point = _at(origin, deg, hits[1])
    k, _ = FC.nearest(poly, point)
    return Entrance(k, point, KF.edge_normal(poly[k], poly[(k + 1) % len(poly)]))


def kit_storey(floor: str) -> int | None:
    """Kit.Lifts.TowerFloors.<floor>.storey, None when Kit doesn't name it."""
    block = KIT_FLOORS.search(kit_text())
    row = None if block is None else re.search(rf"^\t{floor} = \{{(.*)$", block.group(1), re.M)
    found = None if row is None else KIT_STOREY.search(row.group(1))
    return None if found is None else int(found.group(1))


def storey(floor: str, z: float) -> int:
    if floor not in KIT_STOREY_FLOORS:
        return LF.storey(z)
    named = kit_storey(floor)
    if named is not None:
        return named
    print(f"NOTE seoul_tower_gust_interior: Kit.Lifts.TowerFloors.{floor} names no storey: the stand-in "
          f"seoul_towers_terrace_names.TERRACE_STOREY {TN.TERRACE_STOREY} until b2's terrace module names it")
    return TN.TERRACE_STOREY


# ---------------------------------------------------------------------------------------------------- the records
def _lift(ctx: Any, form: KF.Form, key: str, centre: Point2) -> Lift:
    lay = LF.lift_layout(ctx, None, centre=centre)   # lift_layout reads the tower only when no centre is given
    x0, y0, x1, y1 = LF.local_rect(lay, lay["ub"], lay["um"], lay["vb0"], lay["vb1"])
    heights = ((LY.FLOOR_LOBBY, form.blocks[0].z0), (TN.FLOOR_TERRACE, GUST.SPEC.collar_top),
               (LY.FLOOR_SKY, SF.level(ctx, key, SV.DESIGN_LEVEL_M)[0]))
    stops = tuple(LiftStop(floor, z, storey(floor, z)) for floor, z in heights)
    j0, j1 = GUST.SPEC.junction
    inside = [s.floor for s in stops if j0 <= s.z <= j1]
    if inside:
        raise ValueError(f"seoul_tower_gust_interior: stops {inside} fall in the junction storey {j0} to {j1}")
    return Lift(centre, ((x0, y0), (x1, y0), (x1, y1), (x0, y1)), stops)


def _lobby(ctx: Any, key: str, z: float, block1: Outline, centre: Point2) -> Lobby:
    opening = TJ.joint(ctx, RS.NAME_EN[key])[TJ.J_OPENING]
    edges = opening[TJ.O_EDGES]
    entrance = _face_hit(block1, centre, DL.angle_of(ctx, centre))   # the axis away from the drum, through the centre
    return Lobby(z, inner_outline(block1), opening[TJ.O_HALF], (edges[0], edges[1]),
                 opening[TJ.O_WIDTH], entrance)


def _terrace(ctx: Any, z: float, form: KF.Form, centre: Point2) -> Terrace:
    lay = LF.lift_layout(ctx, None, centre=centre)
    mouth = (lay["x"](lay["um"]), lay["cy"] + (lay["v0"] + lay["v1"]) / 2)   # the hall's mouth, mid bank
    side = int(lay["s"])
    faces = form.faces(0)
    k = max((j for j, f in enumerate(faces) if f.kind == KF.FACE_MAIN), key=lambda j: faces[j].normal[0] * side)
    a, b = faces[k].a0, faces[k].b0
    ln = math.dist(a, b)
    s = ((mouth[0] - a[0]) * (b[0] - a[0]) + (mouth[1] - a[1]) * (b[1] - a[1])) / ln
    if not 0 <= s <= ln:
        raise ValueError(f"seoul_tower_gust_interior: the lift hall's mouth {mouth} squares onto block 1's face {k} "
                         f"at {s:.2f}, off its {ln:.2f}")
    foot = (a[0] + (b[0] - a[0]) * s / ln, a[1] + (b[1] - a[1]) * s / ln)
    return Terrace(z, side, Entrance(k, foot, faces[k].normal))


def _sky(form: KF.Form, z: float) -> SkyFloor:
    z1 = z + SV.BAND_H
    inner, top = inner_outline(_one(form, z)), inner_outline(_one(form, z1))
    return SkyFloor(z, z1, inner, _offset(inner, -TV.SET), _offset(top, -TV.SET))


def interior(ctx: Any) -> Interior:
    form = GUST.form(ctx)
    key = KV.TOWER_GUST
    block1 = _one(form, form.blocks[0].z0)
    centre = (sum(p[0] for p in block1) / len(block1), sum(p[1] for p in block1) / len(block1))
    collar = _offset(block1, KV.COLLAR_PROUD)
    lift = _lift(ctx, form, key, centre)
    lobby = _lobby(ctx, key, lift.stops[0].z, block1, centre)
    terrace = _terrace(ctx, lift.stops[1].z, form, centre)
    sky = _sky(form, lift.stops[2].z)
    return Interior(key, centre, block1, form.blocks[0].z1, collar, lift, lobby, terrace, sky)


def check_heights(it: Interior, form: KF.Form) -> list[float]:
    zs = [s.z for s in it.lift.stops] + [z for blk in form.blocks for z in (blk.z0, (blk.z0 + blk.z1) / 2)]
    return sorted(set(zs))


def core_margins(form: KF.Form, core: Outline, zs: Sequence[float]) -> list[tuple[float, float]]:
    return [(z, min(_depth_in(inner_outline(_one(form, z)), c) for c in core)) for z in zs]


# ---------------------------------------------------------------------------------------------------- the columns
def gust_columns(envelopes: Sequence[dict]) -> dict[str, list[dict]]:
    """GUST's megacolumns' envelopes (shaft and foot) by id: the rig's portal columns with no Exposed tower."""
    out: dict[str, list[dict]] = {}
    for env in envelopes:
        if env[RS.ENV_ROLE] in COLUMN_ROLES and env[RS.ENV_ID].startswith(COLUMN_PREFIX) and RT.EXPOSED_KEY not in env:
            out.setdefault(env[RS.ENV_ID], []).append(env)
    return out


def pilaster_depth(face: KF.Face, pilaster: Outline, corners: Sequence[Point2]) -> float:
    """The least depth of corners inside the stone a pilaster on face makes: along the face, inside the pilaster's
    extent; out of the face, from RECESS behind its line (the skin's stone behind the cut) to the pilaster's front."""
    a, b = face.a0, face.b0
    ln = math.dist(a, b)
    u, n = ((b[0] - a[0]) / ln, (b[1] - a[1]) / ln), KF.edge_normal(a, b)

    def local(p: Point2) -> tuple[float, float]:
        d = (p[0] - a[0], p[1] - a[1])
        return d[0] * u[0] + d[1] * u[1], d[0] * n[0] + d[1] * n[1]

    along = [local(q)[0] for q in pilaster]
    front = max(local(q)[1] for q in pilaster)
    s0, s1 = min(along), max(along)
    return min(min(s - s0, s1 - s, front - d, d + KSK.RECESS) for s, d in map(local, corners))


def column_fits(ctx: Any, it: Interior) -> list[ColumnFit]:
    form = GUST.form(ctx)
    pilasters = {p.column.id: p for p in GUST.pilasters(ctx, form)}
    out = []
    for cid, envs in sorted(gust_columns(SPD.rig_envelopes(ctx)).items()):
        shafts = [e for e in envs if e[RS.ENV_ROLE] == PR.ENVELOPE_COLUMN]
        if len(shafts) != 1:
            raise ValueError(f"seoul_tower_gust_interior: {cid} has {len(shafts)} shaft envelopes, not one")
        if cid not in pilasters:
            raise ValueError(f"seoul_tower_gust_interior: {cid} stands in GUST with no pilaster above the collar")
        p = pilasters[cid]
        low = [c for e in envs if RS.box_z(e)[0] < it.terrace.z for c in RS.box_rect(e)]
        shaft, top = RS.box_rect(shafts[0]), RS.box_z(shafts[0])[1]
        housed = pilaster_depth(form.faces(0)[p.face], p.plan.outline, shaft)
        out.append(ColumnFit(cid, min(RG.polygon_distance(it.block1, c) for c in low),
                             min(_depth_in(it.collar, c) for c in low), housed, top, p.plan.top - top))
    return out


# ---------------------------------------------------------------------------------------------------- the shoes
def _on_edge(a: Point2, b: Point2, corners: Sequence[Point2], z0: float, z1: float) -> WorldRect:
    """A shoe's plan corners projected onto the face a -> b: its rect there (a before b along it)."""
    ln = math.dist(a, b)
    t = ((b[0] - a[0]) / ln, (b[1] - a[1]) / ln)
    s = [(c[0] - a[0]) * t[0] + (c[1] - a[1]) * t[1] for c in corners]
    s0, s1 = min(s), max(s)
    if s0 < -ON_FACE or s1 > ln + ON_FACE:
        raise ValueError(f"seoul_tower_gust_interior: a shoe spans {s0:.2f} to {s1:.2f} on a face {ln:.2f} long: it "
                         f"crosses a corner of block 1")
    return ((a[0] + t[0] * s0, a[1] + t[1] * s0), (a[0] + t[0] * s1, a[1] + t[1] * s1), z0, z1)


def roof_shoes(ctx: Any, it: Interior) -> list[ShoeRect]:
    roof = RS.load_roof()
    if roof is None:
        raise ValueError(f"seoul_tower_gust_interior: no roof module ({RS.ROOF_MODULE}) to read the springs from")
    out = []
    n = len(it.block1)
    for spring in roof.roof_springs(ctx):
        if spring[RS.SP_TOWER] != it.key:
            continue
        px, py, pz = spring[RS.SP_POINT]
        k, u = FC.nearest(list(it.block1), (px, py))
        a, b = it.block1[k], it.block1[(k + 1) % n]
        foot = (a[0] + (b[0] - a[0]) * u, a[1] + (b[1] - a[1]) * u)
        box = RS.shoe_box({**spring, RS.SP_POINT: (foot[0], foot[1], pz)})
        out.append(ShoeRect(spring[RS.SP_ROLE], RG.polygon_distance(it.block1, (px, py)),
                            _on_edge(a, b, RS.box_rect(box), *RS.box_z(box))))
    return out


def _plate_rect(shoe: TIE.FaceShoe) -> WorldRect:
    """A tie shoe's plate back face moved along the facet's normal onto its plane (seoul_stadium_wall_forks.face_cuts'
    form)."""
    f, hit = shoe.face.out, shoe.face.hit
    on = [TR.sub(p, TR.scale(f, TR.dot(TR.sub(p, hit), f))) for p in TIE.back_corners(shoe.plate)]
    side = [i for i, _ in TIE.EDGE_SIGNS]
    lo, hi = on[side.index(-1.0)], on[side.index(1.0)]
    a, b = (lo[0], lo[1]), (hi[0], hi[1])
    fa, fb = shoe.face.facet
    if (b[0] - a[0]) * (fb[0] - fa[0]) + (b[1] - a[1]) * (fb[1] - fa[1]) < 0:
        a, b = b, a
    zs = [p[2] for p in on]
    return a, b, min(zs), max(zs)


def tie_shoes(ctx: Any, it: Interior) -> list[ShoeRect]:
    import seoul_stadium_wall_forks as FORKS   # lazily: its layout runs the roof's

    def outline_at(z: float) -> list[Point2]:
        if not 0 <= z < it.block1_top:
            raise ValueError(f"seoul_tower_gust_interior: the tie reaches GUST at z {z:.2f}, off block 1")
        return list(it.block1)

    out = []
    for t in FORKS.layout(ctx).ties:
        for end, (key, old) in enumerate(t.shoes):
            if key != it.key:
                continue
            line = t.pieces[0].lines[1] if end == 0 else t.pieces[-1].lines[0]
            new = TIE.face_shoe(outline_at, line.at, line.out, line.up)
            if new is None:
                raise ValueError(f"seoul_tower_gust_interior: {t.key}'s tie end run meets no face of block 1")
            out.append(ShoeRect(t.key, new.s - old.s, _plate_rect(new)))
    return out


def shoe_rects(ctx: Any) -> dict[str, list[WorldRect]]:
    it = interior(ctx)
    out = []
    for s in roof_shoes(ctx, it) + tie_shoes(ctx, it):
        if s.rect[2] < it.terrace.z:
            print(f"NOTE seoul_tower_gust_interior: {s.source}'s shoe reaches z {s.rect[2]:.2f}, below the collar's "
                  f"top {it.terrace.z:.2f}: left out of block 1's cuts (it meets the collar, not block 1's skin)")
            continue
        out.append(s.rect)
    return {it.key: out}


def _off_line(face: KF.Face, p: Point2) -> float:
    n = KF.edge_normal(face.a0, face.b0)
    return abs((p[0] - face.a0[0]) * n[0] + (p[1] - face.a0[1]) * n[1])


def face_cuts(faces: Sequence[KF.Face], rects: Sequence[WorldRect]) -> list[FaceCut]:
    out = []
    for a, b, z0, z1 in rects:
        fits = [(f, *KF.face_span(f, a, b)) for f in faces if _off_line(f, a) <= ON_FACE and _off_line(f, b) <= ON_FACE]
        fits = [(f, s0, s1) for f, s0, s1 in fits if s0 >= -ON_FACE and s1 <= math.dist(f.a0, f.b0) + ON_FACE]
        if len(fits) != 1:
            raise ValueError(f"seoul_tower_gust_interior: the rect {a} to {b} lies on {len(fits)} faces, not one")
        f, s0, s1 = fits[0]
        out.append((f, s0, s1, z0, z1))
    return out
