"""The stadium wall's forks: where a branch gives way to a tower's own member (brief 60; the director's ruling on fork
053 and SKY GATE's knee brace: the fork's side gives way, stopping COPLANAR_SET short of the member). Plan studs, z
above the street.
The suite: python3 studio/context/tests/seoul_stadium_wall_forks_give_test.py

- The members: the roof's tip bearer under its return (seoul_towers_roof_brace: the beam, the knee brace, their
  plates, wedges and caps) on the tower the return lands on, as its rows are built. They are read inside a placement
  (seoul_face_cuts.placing), so the tower's spec read for them carries no cuts: the bearer stands on the designed
  stone, as every placement reads it.
- A branch piece (its width across, depth deep along its up: the branch with both faces' show strips) that a member
  passes through stops COPLANAR_SET short of it on both sides: the piece is cut over the stretch of its axis where it
  would come nearer, its two ends square to its axis, so the branch keeps its foot, its crossing and its landing and
  the member runs on through the gap. A stretch reaching a piece's end would cut the branch off from its foot, its
  crossing or its landing: that raises (the branch would have to go, and the top shoe it lands on would lose one of
  its arriving branches).

API
    member_solids(ctx) -> [seoul_roof_checks.Solid]: the members (above); [] without the roof's bearer, or when the
        return's tower builds a loft other than the design one (seoul_towers_roof_seat builds no bearer there).
    gaps(pieces, up, depth, members) -> [(a, b)]: per piece (p0, p1) of a branch the member stretches cut from it, as
        points on its axis (a nearer p0), in order; [] when every piece stays COPLANAR_SET or more off every member.
    split(pieces, cuts) -> the pieces with each cut (a, b) taken out of the piece holding it.
"""
from __future__ import annotations

from typing import Any, Sequence

import seoul_face_cuts
import seoul_stadium_wall_dims as wd
import seoul_stadium_wall_forks_geom as geom
import seoul_stadium_wall_forks_knuckle as knuckle
import seoul_towers_rows as tr

Vec = geom.Vec
Piece = tuple[Vec, Vec]
SET = wd.COPLANAR_SET                 # Kit.Detail.COPLANAR_SET
PROBE_MODEL = "Probe"                 # the scratch writer's model the members are written into
HALVINGS = 60                         # bisection steps for a cut's ends: past a float's precision on any piece


def member_solids(ctx: Any) -> list[Any]:
    """The module docstring's member_solids."""
    import seoul_roof as roof   # loaded here: the roof's modules read the forks
    import seoul_roof_checks as rc
    import seoul_rows as rows
    import seoul_towers as towers
    import seoul_towers_loft as loft
    import seoul_towers_roof_brace as brace

    with seoul_face_cuts.placing(ctx):
        key = roof.roof_return(ctx)[brace.RET_TOWER]
        tower = next(t for t in towers.tower_records(ctx) if t["key"] == key)
        if tower["source"] != loft.DESIGN:   # as seoul_towers_roof_seat.seat_plans: no bearer on another loft
            return []
        bearer, _ = brace.bearer_of(ctx, roof, tower, tr.HouseIds())
    if bearer is None:
        return []
    w = rows.RowWriter()
    model = w.model(PROBE_MODEL)
    brace.build(w, bearer, lambda _role: 0, model)
    return [rc.solid_of(row, key, i) for i, row in enumerate(w.decoded()[rows.KEY_PARTS], start=1)]


def _gap(p0: Vec, p1: Vec, up: Vec, depth: float, members: Sequence[Any]) -> float:
    """The least distance from the bar p0 to p1 to any member (SET when none is within SET)."""
    import seoul_roof_checks as rc   # loaded here, as seoul_stadium_wall_forks_knuckle.solids

    bar = knuckle.solids([geom.Bar(p0, p1, geom.W, depth, up)])[0]
    return min((rc.convex_distance(bar, m) for m in members if rc.box_gap(bar.box, m.box) < SET), default=SET)


def _at(p0: Vec, p1: Vec, t: float) -> Vec:
    return tr.add(p0, tr.scale(tr.sub(p1, p0), t))


def _reach(p0: Vec, p1: Vec, up: Vec, depth: float, members: Sequence[Any]) -> float:
    """How far (a share of p0 to p1) the bar from p0 runs before it comes within SET of a member."""
    lo, hi = 0.0, 1.0
    for _ in range(HALVINGS):
        mid = (lo + hi) / 2
        if _gap(p0, _at(p0, p1, mid), up, depth, members) >= SET:
            lo = mid
        else:
            hi = mid
    return lo


def gaps(pieces: Sequence[Piece], up: Vec, depth: float, members: Sequence[Any]) -> list[Piece]:
    """The module docstring's gaps."""
    out: list[Piece] = []
    for p0, p1 in pieces:
        if len(members) == 0 or _gap(p0, p1, up, depth, members) >= SET:
            continue
        t0 = _reach(p0, p1, up, depth, members)
        t1 = 1.0 - _reach(p1, p0, up, depth, members)
        if t0 <= 0.0 or t1 >= 1.0:
            raise ValueError("seoul_stadium_wall_forks_give: a member reaches the end of the branch piece %r to %r: "
                             "stopping it short would cut the branch off" % (p0, p1))
        out.append((_at(p0, p1, t0), _at(p0, p1, t1)))
    return out


def split(pieces: Sequence[Piece], cuts: Sequence[Piece]) -> list[Piece]:
    """The module docstring's split."""
    out: list[Piece] = []
    for p0, p1 in pieces:
        d = tr.sub(p1, p0)
        length = tr.dot(d, d)
        inside = sorted((c for c in cuts if 0.0 < tr.dot(tr.sub(c[0], p0), d) < length), key=lambda c:
                        tr.dot(tr.sub(c[0], p0), d))
        start = p0
        for a, b in inside:
            out.append((start, a))
            start = b
        out.append((start, p1))
    return out
