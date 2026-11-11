"""The stadium wall's forks, the tower faces the tie lands on (brief 60): the one seam through which the tie's end
shoes (seoul_stadium_wall_forks_tie.face_shoe) and their checks (seoul_stadium_wall_forks_tie_checks) read the towers,
and the ring beam's cap (seoul_stadium_wall_beams.tower_stones) reads the stone it stops round (outlines_at only).
Plan studs, z above the street.
The suites: python3 studio/context/tests/seoul_stadium_wall_forks_test.py (the real plan through this seam) and
seoul_stadium_wall_forks_tie_test.py (made-up faces).

A TowerFace, per tower:
- outlines_at(z): the outermost stone at height z as plan polygons (each a point list; any may be non-convex, and there
  may be more than one), which the shoe's plate keeps COPLANAR_SET off;
- trim_at(z0, z1): the proud trim rows (corner lists) on the facade between those heights, which the plate keeps
  COPLANAR_SET off as well (the shoe keeps only the rows under its footprint);
- distance(p): the signed distance from a 3D point to the tower's stone as built (negative inside), for the checks:
  a member apart from outlines_at, which places the shoe on the designed stone (today both are the one outline).

Today's faces (today): the roof's tower outline (seoul_roof.inputs(ctx).towers' outline_at) as a one-polygon list, the
facade recess fill rows (seoul_towers_facade_recess.add, which stand proud of that outline at their edges) as the
trim, read once on first use, and distance the outline's own (seoul_stadium_wall_forks_tie.outlines_distance).

API
    TowerFace(key, outlines_at, trim_at, distance).
    towers(ctx) -> [TowerFace]: the faces the forks and the tie's checks read, in the shell's seat order (mouth k runs
        from tower k to tower k + 1).
    today(ctx) -> [TowerFace]: the faces from what is built now (above), in that order.
    facade_trim(ctx) -> {tower key: [corner list]}: each tower's facade recess fill rows.
"""
from __future__ import annotations

import functools
from typing import Any, Callable, NamedTuple, Sequence

import seoul_roof as roof
import seoul_rows as rows
import seoul_stadium_wall_forks_tie as tie

Vec = tie.Vec
TrimRows = dict[str, list[list[Vec]]]


class TowerFace(NamedTuple):
    key: str                                    # the tower's key (s4's)
    outlines_at: tie.OutlinesAt                 # z -> its outermost stone's plan polygons at z
    trim_at: tie.TrimAt                         # (z0, z1) -> the proud trim rows between those heights
    distance: Callable[[Vec], float]            # p -> signed distance to its stone (negative inside)


def towers(ctx: Any) -> list[TowerFace]:
    """The tower faces the forks' tie lands on and its checks probe: the one place that chooses their source."""
    return today(ctx)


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


# --- from_kit: brief 60's tower kit (b2's seoul_towerkit_face, kit.md piece 10) ---------------------------------------
# When the kit lands, its faces are built here as from_kit(ctx) -> [TowerFace] in the same seat order. Placement reads
# the designed stone: outlines_at from face_at(ctx, key, z, cuts=False).outlines, trim_at from that section's edges of
# negative depth (proud trim). The checks read the stone as built, with its slots under the shoes: distance from
# solid_distance(ctx, key, p, cuts=True). towers(ctx) then returns from_kit(ctx).
