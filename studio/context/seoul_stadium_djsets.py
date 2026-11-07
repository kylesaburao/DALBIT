"""Brief 53's two DJ sets on the stadium's podium (s2): where the DJs stand and how they walk to their stands, plan
studs from the archive's frame through ctx. Pure: ctx in, records out; no rows written.

What it owns
- The DJs' stand ring (dj_walk_r): the archive counters' ring (seoul_stadium_djgear.dj_stand_r) moved by
  dims.PODIUM_SHIFT, as the counters move with the parapet onto dims.PODIUM_R. The walk band is this ring +/- Plan.luau's
  CLEAR_AISLE / 2 (seoul_stadium.interfaces' djWalkR0 and djWalkR1).
- The sets (dims.DJ_SETS, the main set first): each spans 2 * dims.DJ_SET_HALF_DEG round its bearing and holds
  dims.DJ_SET_DJS stands on the stand ring, each on its media player's bearing (seoul_stadium_djgear.player_degs), facing
  it, listed left to right as the DJs face (outward, so left is counter-clockwise).
- The approach to each stand (item 13): from the spiral stair's step-off out along its open side's outward yaw by the
  floor's walking lane (seoul_stadium_floor.LANE_W, the step-off lane), straight out to the stand ring, then along the
  ring to the stand, round the dims.DJ_WALK_VIA_DEG side: the arc never crosses the bearing opposite it. Arcs are
  sampled at every facet vertex of the stage's dims.STAGE_FACETS-gon they pass.

API
- dj_walk_r(ctx) -> float: the stand ring's radius.
- stand_degs(ctx, deg) -> list[float]: a set's stand bearings (archive degrees), its players', left to right as its DJs
  face.
- dj_sets(ctx) -> list[dict]: per set {DJ_SET_ID, DJ_SET_N (1, 2), DJ_SET_DEG (archive degrees), DJ_SET_YAW (the plan
  yaw its DJs face, outward), DJ_SET_HALF_DEG, DJ_SET_X and DJ_SET_Y (its centre on the stand ring), DJ_SET_DJS,
  DJ_SET_STANDS [(x, y, z)] on the deck's top}.
- approach(ctx, step, out_yaw) -> list[dict]: per set, per stand {WALK_SET, WALK_STAND (1-based, left to right),
  WALK_POINTS [(x, y, z)] on the deck's top}; step is the step-off (plan studs), out_yaw its open side's outward plan
  yaw.
- between(ctx) -> list[(x, y, z)]: the walk from the main set's centre to the second set's along the ring.
- checks(ctx, stair, step, out_yaw, guard) -> list[(bool, str)]: the walk band (the stand ring +/- Plan.luau's
  CLEAR_AISLE / 2) clear of the stair's guard (each stair piece grown by `guard`, studs) along each set's approaches,
  from where they reach the ring, and along the walk between the sets: the least gap from the path on the ring to the
  guard is at least CLEAR_AISLE / 2. The step-off lane and the walkway round the stair's head are seoul_stadium_walk's
  checks; the messages say the least gap from the step-off lane's end as information.
"""
from __future__ import annotations

import math
from typing import Any, Sequence

import seoul_stadium_dims as dims
import seoul_stadium_geom as geom

Point = geom.Point
Point3 = tuple[float, float, float]
Check = tuple[bool, str]

# dj_sets' record fields (seoul_stadium.interfaces' djSets)
DJ_SET_ID, DJ_SET_N, DJ_SET_DEG, DJ_SET_YAW, DJ_SET_HALF_DEG = "id", "set", "deg", "yaw", "halfDeg"
DJ_SET_X, DJ_SET_Y, DJ_SET_DJS, DJ_SET_STANDS = "x", "y", "djs", "stands"
# approach's record fields (seoul_stadium.interfaces' djApproach)
WALK_SET, WALK_STAND, WALK_POINTS = "set", "stand", "points"
FIRST_SET = 1             # sets and stands are numbered from 1
LANE_END = 1              # an approach's point at the step-off lane's end
RING_START = 2            # its first point on the stand ring: the walk band's checks run from it
ANGLE_EPS = 1e-9          # degrees: a facet vertex this close to an arc's end is the end itself


def dj_walk_r(ctx: Any) -> float:
    """The DJs' stand ring, plan studs (module docstring)."""
    import seoul_stadium_djgear as gear  # here: it imports this module for the stands

    return gear.dj_stand_r(ctx) + ctx.studs(dims.PODIUM_SHIFT)


def stand_degs(ctx: Any, deg: float) -> list[float]:
    """A set's stand bearings, archive degrees: its media players', left (counter-clockwise) to right as its DJs face
    outward."""
    import seoul_stadium_djgear as gear  # here: it imports this module for the stands

    return gear.player_degs(ctx, deg)


def _on_ring(ctx: Any, r: float, plan_deg: float, z: float) -> Point3:
    """The plan point at r studs from the stage's centre on the plan bearing plan_deg."""
    cx, cy = ctx.xy(0.0, 0.0)
    a = math.radians(plan_deg)
    return (cx + r * math.cos(a), cy + r * math.sin(a), z)


def dj_sets(ctx: Any) -> list[dict[str, Any]]:
    """The two sets' records (module docstring)."""
    r, z = dj_walk_r(ctx), ctx.z(dims.STAGE_TOP)
    out: list[dict[str, Any]] = []
    for n, (set_id, deg) in enumerate(dims.DJ_SETS, start=FIRST_SET):
        x, y, _ = _on_ring(ctx, r, ctx.yaw(deg), z)
        out.append({DJ_SET_ID: set_id, DJ_SET_N: n, DJ_SET_DEG: deg, DJ_SET_YAW: ctx.yaw(deg),
                    DJ_SET_HALF_DEG: dims.DJ_SET_HALF_DEG, DJ_SET_X: x, DJ_SET_Y: y, DJ_SET_DJS: dims.DJ_SET_DJS,
                    DJ_SET_STANDS: [_on_ring(ctx, r, ctx.yaw(a), z) for a in stand_degs(ctx, deg)]})
    return out


def _bearing(ctx: Any, p: Sequence[float]) -> float:
    cx, cy = ctx.xy(0.0, 0.0)
    return math.degrees(math.atan2(p[1] - cy, p[0] - cx))


def _sweep(ctx: Any, a0: float, a1: float) -> float:
    """The signed plan degrees from bearing a0 to a1 that never cross the bearing opposite dims.DJ_WALK_VIA_DEG."""
    avoid = (ctx.yaw(dims.DJ_WALK_VIA_DEG + dims.HALF_TURN) - a0) % dims.FULL_TURN
    ccw = (a1 - a0) % dims.FULL_TURN
    return ccw - dims.FULL_TURN if avoid < ccw else ccw


def _arc(ctx: Any, r: float, a0: float, a1: float, z: float) -> list[Point3]:
    """The ring's points from bearing a0 to a1 (_sweep's way): every facet vertex strictly between, then a1's."""
    sweep = _sweep(ctx, a0, a1)
    facet = dims.FULL_TURN / dims.STAGE_FACETS
    phase = ctx.yaw(0.0)
    out: list[Point3] = []
    k = math.floor((a0 - phase) / facet) if sweep > 0 else math.ceil((a0 - phase) / facet)
    step = 1 if sweep > 0 else -1
    while True:
        k += step
        d = (phase + k * facet - a0) * step
        if d >= abs(sweep) - ANGLE_EPS:
            break
        if d > ANGLE_EPS:
            out.append(_on_ring(ctx, r, a0 + step * d, z))
    return out + [_on_ring(ctx, r, a1, z)]


def approach(ctx: Any, step: Point, out_yaw: float) -> list[dict[str, Any]]:
    """Every stand's approach from the step-off (module docstring)."""
    import seoul_stadium_floor as fl  # its walking lane; loaded here so this module's import stays light

    r, z = dj_walk_r(ctx), ctx.z(dims.STAGE_TOP)
    lane, a = ctx.studs(fl.LANE_W), math.radians(out_yaw)
    p0: Point3 = (step[0], step[1], z)
    p1: Point3 = (step[0] + lane * math.cos(a), step[1] + lane * math.sin(a), z)
    b1 = _bearing(ctx, p1)
    head = [p0, p1, _on_ring(ctx, r, b1, z)]
    out: list[dict[str, Any]] = []
    for record in dj_sets(ctx):
        for k, stand in enumerate(record[DJ_SET_STANDS], start=FIRST_SET):
            out.append({WALK_SET: record[DJ_SET_N], WALK_STAND: k,
                        WALK_POINTS: head + _arc(ctx, r, b1, _bearing(ctx, stand), z)})
    return out


def between(ctx: Any) -> list[Point3]:
    """The walk from the main set's centre to the second set's, along the stand ring."""
    sets = dj_sets(ctx)
    r, z = dj_walk_r(ctx), ctx.z(dims.STAGE_TOP)
    a0, a1 = sets[0][DJ_SET_YAW], sets[-1][DJ_SET_YAW]
    return [_on_ring(ctx, r, a0, z)] + _arc(ctx, r, a0, a1, z)


# ---------------------------------------------------------------------------------------------------- lane checks
def _crosses(a: Point, b: Point, p: Point, q: Point) -> bool:
    def side(o: Point, u: Point, v: Point) -> float:
        return (u[0] - o[0]) * (v[1] - o[1]) - (u[1] - o[1]) * (v[0] - o[0])

    return side(a, b, p) * side(a, b, q) < 0 and side(p, q, a) * side(p, q, b) < 0


def _point_segment(p: Point, a: Point, b: Point) -> float:
    d = (b[0] - a[0], b[1] - a[1])
    n = d[0] * d[0] + d[1] * d[1]
    t = 0.0 if n == 0.0 else min(1.0, max(0.0, ((p[0] - a[0]) * d[0] + (p[1] - a[1]) * d[1]) / n))
    return math.dist(p, (a[0] + t * d[0], a[1] + t * d[1]))


def _segment_gap(a: Point, b: Point, poly: Sequence[Point]) -> float:
    """The least distance from the segment a to b to the convex polygon (0 when they meet)."""
    if geom.inside_convex(poly, a, 0.0) or geom.inside_convex(poly, b, 0.0):
        return 0.0
    edges = [(poly[i], poly[(i + 1) % len(poly)]) for i in range(len(poly))]
    if any(_crosses(a, b, p, q) for p, q in edges):
        return 0.0
    return min(min(_point_segment(a, p, q), _point_segment(b, p, q), _point_segment(p, a, b)) for p, q in edges)


def path_gap(points: Sequence[Sequence[float]], polys: Sequence[Sequence[Point]]) -> float:
    """The least plan distance from the path (its points in order) to any of the convex polygons."""
    legs = [((p[0], p[1]), (q[0], q[1])) for p, q in zip(points, points[1:])]
    return min(_segment_gap(a, b, poly) for a, b in legs for poly in polys)


def _grown(stair: Sequence[Sequence[Point]], guard: float) -> list[list[Point]]:
    import seoul_stadium_entrances as ent  # its polygon growth (the walk module's); loaded here as the walk does

    return [ent.grow(list(p), guard) for p in stair]


def checks(ctx: Any, stair: Sequence[Sequence[Point]], step: Point, out_yaw: float, guard: float) -> list[Check]:
    """The DJs' lanes against the stair's guard (module docstring)."""
    import seoul_stadium as facade  # Plan.luau's aisle minimum

    half = facade.clear_aisle() / 2
    outline = _grown(stair, guard)
    out: list[Check] = []
    walks = approach(ctx, step, out_yaw)
    for record in dj_sets(ctx):
        mine = [w[WALK_POINTS] for w in walks if w[WALK_SET] == record[DJ_SET_N]]
        gap = min(path_gap(p[RING_START:], outline) for p in mine)
        lane_end = min(path_gap(p[LANE_END:], outline) for p in mine)
        out.append((gap >= half, "dj walk: set %d's %d approaches along the %.1f-stud walk band clear of the stair's "
                    "guard (least gap %.2f, half the band %.2f; from the step-off lane's end, %.2f, the step-off lane "
                    "and the head's walkway being seoul_stadium_walk's)"
                    % (record[DJ_SET_N], len(mine), 2 * half, gap, half, lane_end)))
    gap = path_gap(between(ctx), outline)
    out.append((gap >= half, "dj walk: the walk between the sets along the %.1f-stud walk band clear of the stair's "
                "guard (least gap %.2f, half the band %.2f)" % (2 * half, gap, half)))
    return out
