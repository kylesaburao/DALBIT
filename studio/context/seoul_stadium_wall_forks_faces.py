"""The stadium wall's forks, the tower faces the tie lands on (brief 60): the one seam through which the tie's end
shoes (seoul_stadium_wall_forks_tie.face_shoe) and their checks (seoul_stadium_wall_forks_tie_checks) read the towers,
and the ring beam's cap (seoul_stadium_wall_beams.tower_stones) reads the stone it stops round (outlines_at only).
Plan studs, z above the street.
The suites: python3 studio/context/tests/seoul_stadium_wall_forks_test.py (the real plan through this seam),
seoul_stadium_wall_forks_tie_test.py (made-up faces) and seoul_stadium_wall_forks_faces_test.py (kit_face on a
made-up tower spec).

A TowerFace, per tower:
- outlines_at(z): the outermost stone at height z as plan polygons (each a point list; any may be non-convex, and there
  may be more than one), which the shoe's plate keeps COPLANAR_SET off;
- trim_at(z0, z1): the proud trim rows (corner lists) on the facade between those heights, which the plate keeps
  COPLANAR_SET off as well (the shoe keeps only the rows under its footprint);
- distance(p): the signed distance from a 3D point to the tower's stone as built (negative inside), for the checks:
  a member apart from outlines_at, which places the shoe on the designed stone.

Two sources, one chosen by FACES_FROM_KIT (towers(ctx) reads it):
- today(ctx), while FACES_FROM_KIT is False: the roof's tower outline (seoul_roof.inputs(ctx).towers' outline_at) as a
  one-polygon list, the facade recess fill rows (seoul_towers_facade_recess.add, which stand proud of that outline at
  their edges) as the trim, read once on first use, and distance the outline's own
  (seoul_stadium_wall_forks_tie.outlines_distance).
- from_kit(ctx), when FACES_FROM_KIT is True: brief 60's tower kit (seoul_towerkit_face, kit.md "Pieces" 10), each
  tower's spec resolved once (tower_spec) and held by its face (kit_face), each section computed once per height and
  cut mode. Placement reads the designed stone, the cuts it produces ignored: outlines_at is
  face_section(spec, z, cuts=False).outlines (the piers' outer plane; a slot reads as its recess edge, not a notch);
  trim_at is that section's edges of negative depth, read at z0, the middle and z1, each a row spanning z0..z1 from
  the edge on the pier plane to -depth in front (proud_rows). The kit's sections hold no negative depth today (its
  bands, fins and collar are in the outline, depth 0), so trim_at is empty until it does. The checks read the stone
  as built, a slot a cut covers as stone: distance is section_distance(face_section(spec, p's z, cuts=True), p).
  A z outside 0..the form's top raises (face_section's ValueError). The train sets FACES_FROM_KIT once all three
  tower modules (seoul_towerkit_face.TOWER_MODULES) exist; from_kit raises FileNotFoundError while one is missing.

API
    TowerFace(key, outlines_at, trim_at, distance).
    FACES_FROM_KIT: the switch (above).
    towers(ctx) -> [TowerFace]: the faces the forks and the tie's checks read, in the shell's seat order (mouth k runs
        from tower k to tower k + 1): from_kit(ctx) when FACES_FROM_KIT, else today(ctx).
    today(ctx) -> [TowerFace]: the faces from what is built now (above), in that order.
    from_kit(ctx) -> [TowerFace]: the kit's faces (above), in that order (seoul_roof.inputs(ctx).towers' keys).
    kit_face(spec) -> TowerFace: one tower's face from its seoul_towerkit_spec.TowerSpec (pure).
    proud_rows(section, z0, z1) -> [corner list]: a FaceSection's negative-depth edges as trim rows spanning z0..z1.
    facade_trim(ctx) -> {tower key: [corner list]}: each tower's facade recess fill rows.
"""
from __future__ import annotations

import functools
from typing import Any, Callable, NamedTuple, Sequence

import seoul_roof as roof
import seoul_rows as rows
import seoul_stadium_wall_forks_tie as tie
import seoul_towerkit_face as kitface
import seoul_towerkit_spec as kitspec

Vec = tie.Vec
TrimRows = dict[str, list[list[Vec]]]
FACES_FROM_KIT = False   # the train sets it True once every tower module of seoul_towerkit_face.TOWER_MODULES exists
TRIM_READS = (0.0, 0.5, 1.0)   # where between z0 and z1 trim_at reads the kit's section: both ends and the middle


class TowerFace(NamedTuple):
    key: str                                    # the tower's key (s4's)
    outlines_at: tie.OutlinesAt                 # z -> its outermost stone's plan polygons at z
    trim_at: tie.TrimAt                         # (z0, z1) -> the proud trim rows between those heights
    distance: Callable[[Vec], float]            # p -> signed distance to its stone (negative inside)


def towers(ctx: Any) -> list[TowerFace]:
    """The tower faces the forks' tie lands on and its checks probe: the one place that chooses their source."""
    return from_kit(ctx) if FACES_FROM_KIT else today(ctx)


def today(ctx: Any) -> list[TowerFace]:
    """The faces from the roof's tower outlines and the facade recess fill, in the shell's seat order."""
    trims: Callable[[], TrimRows] = functools.cache(lambda: facade_trim(ctx))
    return [_today_face(t.key, t.outline_at, trims) for t in roof.inputs(ctx).towers]


def _today_face(key: str, outline_at: Callable[[float], Sequence[tie.Vec2]], trims: Callable[[], TrimRows]
                ) -> TowerFace:
    def outlines_at(z: float) -> list[Sequence[tie.Vec2]]:
        return [outline_at(z)]

    def trim_at(z0: float, z1: float) -> list[list[Vec]]:
        return trims().get(key, [])          # every row: face_shoe keeps the ones under the plate's footprint

    def distance(p: Vec) -> float:
        return tie.outlines_distance(outlines_at(p[2]), (p[0], p[1]))

    return TowerFace(key, outlines_at, trim_at, distance)


def from_kit(ctx: Any) -> list[TowerFace]:
    """The faces from the tower kit (module docstring), in the shell's seat order, each tower's spec resolved once."""
    return [kit_face(kitface.tower_spec(ctx, t.key)) for t in roof.inputs(ctx).towers]


def kit_face(spec: kitspec.TowerSpec) -> TowerFace:
    """One tower's face from its kit spec (module docstring): outlines and trim from the designed section, distance
    from the built one."""
    @functools.lru_cache(maxsize=None)
    def section(z: float, cuts: bool) -> kitface.FaceSection:
        return kitface.face_section(spec, z, cuts=cuts)

    def outlines_at(z: float) -> list[Sequence[tie.Vec2]]:
        return list(section(z, False).outlines)

    def trim_at(z0: float, z1: float) -> list[list[Vec]]:
        return [row for t in TRIM_READS for row in proud_rows(section(z0 + (z1 - z0) * t, False), z0, z1)]

    def distance(p: Vec) -> float:
        return kitface.section_distance(section(p[2], True), (p[0], p[1]))

    return TowerFace(spec.key, outlines_at, trim_at, distance)


def proud_rows(section: kitface.FaceSection, z0: float, z1: float) -> list[list[Vec]]:
    """section's proud trim (its edges of negative depth) as rows spanning z0..z1: each edge's two points on the pier
    plane and the same two -depth in front along its normal, at both heights."""
    out: list[list[Vec]] = []
    for e in section.edges:
        if e.depth >= 0:
            continue
        lift = (-e.depth * e.normal[0], -e.depth * e.normal[1])
        plan = [e.a, e.b, (e.b[0] + lift[0], e.b[1] + lift[1]), (e.a[0] + lift[0], e.a[1] + lift[1])]
        out.append([(x, y, z) for z in (z0, z1) for x, y in plan])
    return out


def facade_trim(ctx: Any) -> TrimRows:
    """Each tower's facade trim rows, as corner lists by tower key: its recess fill (seoul_towers_facade_recess.add's
    rows, written on a scratch writer, read-only), which stands proud of the roof's outline at its edges."""
    import seoul_towers as towers_mod   # loaded here: the towers' modules read the roof, which reads the forks
    import seoul_towers_facade_recess as recess

    w = ctx.rows()
    recess.add(ctx, w, towers_mod.tower_records(ctx))
    dec = w.decoded()
    names = [m[rows.FIELDS[rows.KEY_MODELS].index("name")] for m in dec[rows.KEY_MODELS]]
    out: TrimRows = {}
    model = rows.FIELDS[rows.KEY_PARTS].index("model")
    for row in dec[rows.KEY_PARTS]:
        name = names[row[model] - 1] if row[model] else ""
        if recess.RECESS_MARK in name:
            out.setdefault(name.split(recess.RECESS_MARK)[0], []).append(rows.corners(row))
    return out
