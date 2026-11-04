"""The Seoul 2100 stadium's inner glazed wall (seoul_stadium_entrances, brief 42, s2; answers 56 and 80): the
concourse's inner wall, as part rows through the entrances' writer. seoul_stadium_entrances._build calls build after
the openings; it loads this module there, as this module imports it.

What it owns (models at the section's top, parent 0):
- InnerWall01 to InnerWall06 (answer 56): the wall just outside dims.INNER_FASCIA_R, slab to soffit, on the 3-degree
  bay grid (120-gon chords): a mullion on each vertex, a dark kick, a brass sill line and glass per bay; cut on each
  entrance's radial path and wherever a stair well crosses the wall line, each cut framed by posts (its jambs,
  END_POST_W, Fin, slab to the concourse's clear height) that stop outside it. A well's head is the well grown by the
  floor's head_reach (its nosing and guard) plus the entrances' WELL_HEAD_GAP (seoul_stadium_entrances.well_heads).
  The arrival's path is the entrances' (widened to its well's head plus a ROUTE_MIN_STUDS lane each side); at each
  concourse well (answer 80) the wall opens over the head's arc plus a ROUTE_MIN_STUDS lane at each end, from the head
  to the wall's band, between two radial lines (an end its post would bring onto a bay vertex moves on past that
  vertex). The wells and their heads stay across the wall's line, the audience floor open on one side and the
  concourse on the other. Six sectors of 60 degrees from archive 30 degrees, CCW (the ring sectors' edges).

API
- build(o, spec_list, openings): writes the wall through the entrances' Out `o`, cut on every Spec's path and at
  every well; `openings` maps "wells" and "arrival" to lists of convex plan-stud polygons (the stair wells).
- wall_radius() -> metres: the wall's vertex radius (its centre line); WALL_D its depth, SILL_PROUD the sill's
  standing proud, CUT_REACH a path cut's reach either side of the wall line (the floor, the lobby, the joints and the
  entrances' checks read them).
- well_cuts(ctx, openings) -> list of plan polygons: the wall's opening at each concourse well (convex quads).
- MODEL_INNER_WALL, the sector models' name pattern; END_POST_W and JOINT_GAP, a cut's post and a vertex joint.

Units: archive metres and degrees in the constants (seoul_stadium_dims and the entrances' for shared values); plan
studs only through ctx.xy, ctx.z, ctx.studs and ctx.yaw.
"""
from __future__ import annotations

import math
import os
import sys
from typing import Any

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)

import seoul_stadium_checks as sc  # noqa: E402
import seoul_stadium_dims as dims  # noqa: E402
import seoul_stadium_entrances as ent  # noqa: E402
import seoul_stadium_geom as geom  # noqa: E402

Polygon = ent.Polygon

# --- names --------------------------------------------------------------------------------------------------------
INNER_WALL_ID = "house.stadium.inner_glazing.%03d"
MODEL_INNER_WALL = "InnerWall%02d"

# --- the wall (archive metres) ----------------------------------------------------------------------------------------
WALL_SETBACK = 0.05       # the wall's inner face this far outside the roof's inner fascia face
WALL_D = 0.12             # mullions, posts and kick
SILL_H = 0.05             # the brass sill line on the kick (ent.KICK_H)
SILL_PROUD = 0.02         # the sill stands proud of the kick each side
END_POST_W = 0.12         # a cut's framing post
JOINT_GAP = 0.005         # bay infill stops short of a vertex mullion turned half a bay off its chord
CUT_REACH = 1.0           # a path's cut polygon reaches this far either side of the wall line
CUT_HALVINGS = 40         # halvings finding a concourse well's opening end: far finer than a part's precision
INNER_WALL_SECTORS = 6
SECTOR_START = 30.0       # sector edges on d2's ring sectors (the truss lines 90, 210, 330 and their mid-lines)


def wall_radius() -> float:
    """The inner wall's vertex radius (metres): its centre line on the 120-gon's vertices."""
    return dims.INNER_FASCIA_R + WALL_SETBACK + WALL_D / 2


# --- the openings round the concourse wells (answer 80) ---------------------------------------------------------------
def _band_clear(ctx: Any, head: Polygon, deg: float) -> float:
    """Studs from the inner wall's band (its sill's depth either side of the chords) on the radial line at archive
    angle deg to a well's head."""
    d, apothem = WALL_D / 2 + SILL_PROUD, wall_radius() * math.cos(ent.HALF_FACET)
    return sc.polygon_distance([ctx.xy(*ent._archive(deg, 0.0, r)) for r in (apothem - d, apothem + d)], head)


def _cut_end(ctx: Any, head: Polygon, extreme: float, side: float) -> float:
    """The archive angle past the head's extreme angle (side +1 counter-clockwise, -1 clockwise) where the inner
    wall's band stands ROUTE_MIN_STUDS clear of the head: found by halving from the angle where the band's inner
    edge alone stands that far off the head's angular sweep."""
    lane = ent.ROUTE_MIN_STUDS / ctx.studs(1.0)
    inner = wall_radius() * math.cos(ent.HALF_FACET) - WALL_D / 2 - SILL_PROUD
    lo, hi = 0.0, math.degrees(math.asin(lane / inner))
    for _ in range(CUT_HALVINGS):
        mid = (lo + hi) / 2
        if _band_clear(ctx, head, extreme + side * mid) >= ent.ROUTE_MIN_STUDS:
            hi = mid
        else:
            lo = mid
    return extreme + side * hi


def _off_vertex(end: float, side: float) -> float:
    """A cut end moved out past the bay vertex its framing post (or the post's joint) would reach: the cut then runs
    through that vertex and stops a joint's width onto the next chord, so the post never meets a neighbour's infill
    across a vertex without its mullion."""
    zone = math.degrees((ent.MULLION_W / 2 + JOINT_GAP) / wall_radius())
    post = math.degrees(END_POST_W / wall_radius())
    k = (end - dims.RING_PHASE) / dims.BAY_DEG
    vertex = dims.RING_PHASE + dims.BAY_DEG * (math.floor(k) + 1 if side > 0 else math.ceil(k) - 1)
    return vertex + side * zone if (vertex - end) * side <= post + zone else end


def _sector(ctx: Any, a0: float, a1: float) -> Polygon:
    """The convex plan quad between the radial lines at archive angles a0 and a1 (a0 < a1) holding the inner wall's
    band: its inner corners CUT_REACH inside the wall's line, its outer chord CUT_REACH outside it."""
    r_in = wall_radius() - CUT_REACH
    r_out = (wall_radius() + CUT_REACH) / math.cos(math.radians((a1 - a0) / 2))
    return [ctx.xy(*ent._archive(a, 0.0, r)) for a, r in ((a0, r_in), (a0, r_out), (a1, r_out), (a1, r_in))]


def well_cuts(ctx: Any, openings: dict[str, list[Polygon]]) -> list[Polygon]:
    """The inner wall's opening at each concourse well (answer 80): over the arc of the well's head (the well grown
    by the floor's head reach and WELL_HEAD_GAP) plus a lane of ROUTE_MIN_STUDS at each end, from the head to the
    wall's band, as a quad between two radial lines."""
    out = []
    for head in ent._grown(ctx, openings[ent.OPEN_WELLS]):
        t, r = ent.local(ctx, 0.0, (sum(p[0] for p in head) / len(head), sum(p[1] for p in head) / len(head)))
        centre = math.degrees(math.atan2(t, r))
        rel = [(math.degrees(math.atan2(*ent.local(ctx, 0.0, p))) - centre + ent.HALF_TURN) % ent.FULL_TURN
               - ent.HALF_TURN for p in head]
        out.append(_sector(ctx, _off_vertex(_cut_end(ctx, head, centre + min(rel), -1.0), -1.0),
                           _off_vertex(_cut_end(ctx, head, centre + max(rel), 1.0), 1.0)))
    return out


# --- the wall ---------------------------------------------------------------------------------------------------------
def _cut_polys(ctx: Any, spec_list: list[ent.Spec], openings: dict[str, list[Polygon]]) -> list[Polygon]:
    out = [ent._frame_poly(ctx, s.theta, s.t_lo, s.t_hi, wall_radius() - CUT_REACH, wall_radius() + CUT_REACH)
           for s in spec_list]
    return out + ent.well_heads(ctx, openings) + well_cuts(ctx, openings)


def _chord_cuts(ctx: Any, mid: float, half: float, apothem: float, cuts: list[Polygon]) -> list[tuple[float, float]]:
    """The merged cut intervals (metres along the chord, -half..half) of the cut polygons over the chord's band."""
    d = WALL_D / 2 + SILL_PROUD
    band = ent._frame_poly(ctx, mid, -half, half, apothem - d, apothem + d)
    spans = []
    for poly in cuts:
        clip = geom.clip_convex(band, poly)
        if len(clip) >= geom.MIN_POLYGON_SIDES and geom.polygon_area(clip) > ent.LENGTH_EPS:
            ts = [ent.local(ctx, mid, p)[0] / ctx.studs(1.0) for p in clip]
            spans.append((max(-half, min(ts)), min(half, max(ts))))
    merged: list[tuple[float, float]] = []
    for a, b in sorted(spans):
        if len(merged) > 0 and a <= merged[-1][1]:
            merged[-1] = (merged[-1][0], max(merged[-1][1], b))
        else:
            merged.append((a, b))
    return merged


def _solid(half: float, cuts: list[tuple[float, float]], start_mullion: bool, end_mullion: bool
           ) -> tuple[list[tuple[float, float]], list[tuple[float, float]]]:
    """The chord's infill intervals and its cut posts' intervals."""
    posts = []
    for a, b in cuts:
        if a > -half + ent.LENGTH_EPS:
            posts.append((max(-half, a - END_POST_W), a))
        if b < half - ent.LENGTH_EPS:
            posts.append((b, min(half, b + END_POST_W)))
    lo = -half + (ent.MULLION_W / 2 + JOINT_GAP if start_mullion else 0.0)
    hi = half - (ent.MULLION_W / 2 + JOINT_GAP if end_mullion else 0.0)
    blocked = sorted(posts + cuts)
    infill, cursor = [], lo
    for a, b in blocked:
        if a - cursor > ent.MULLION_W:
            infill.append((cursor, min(a, hi)))
        cursor = max(cursor, b)
    if hi - cursor > ent.MULLION_W:
        infill.append((cursor, hi))
    return [(a, b) for a, b in infill if b - a > ent.MULLION_W], posts


def _clear_of(cuts: list[tuple[float, float]], a: float, b: float) -> bool:
    return all(cb + END_POST_W <= a or ca - END_POST_W >= b for ca, cb in cuts)


def _use_sector(o: ent.Out, angle: float) -> None:
    """The inner wall's sector model for a member at this archive angle: 1 from SECTOR_START, CCW."""
    k = int(((angle - SECTOR_START) % ent.FULL_TURN) // (ent.FULL_TURN / INNER_WALL_SECTORS)) + 1
    o.use(MODEL_INNER_WALL % k, INNER_WALL_ID % k)


def _bay(o: ent.Out, mid: float, apothem: float, infill: list[tuple[float, float]],
         posts: list[tuple[float, float]]) -> None:
    r0, r1 = apothem - WALL_D / 2, apothem + WALL_D / 2
    sill0 = ent.KICK_H + SILL_H
    for a, b in infill:
        o.box(mid, a, b, r0, r1, dims.SLAB_TOP, ent.KICK_H, ent.DARK_STONE, ent.SOLID)
        o.box(mid, a, b, r0 - SILL_PROUD, r1 + SILL_PROUD, ent.KICK_H, sill0, ent.BRASS, ent.SOLID)
        o.box(mid, a, b, apothem - ent.PANE_T / 2, apothem + ent.PANE_T / 2, sill0, dims.CONCOURSE_CLEAR, ent.GLASS,
              ent.GLAZED)
    for a, b in posts:
        o.box(mid, a, b, r0, r1, dims.SLAB_TOP, dims.CONCOURSE_CLEAR, ent.FIN, ent.SOLID)


def build(o: ent.Out, spec_list: list[ent.Spec], openings: dict[str, list[Polygon]]) -> None:
    n, step, rw = dims.RING_FACETS, dims.BAY_DEG, wall_radius()
    half, apothem = rw * math.sin(math.radians(step / 2)), rw * math.cos(math.radians(step / 2))
    polys = _cut_polys(o.ctx, spec_list, openings)
    mids = [dims.RING_PHASE + (i + 0.5) * step for i in range(n)]
    cuts = [_chord_cuts(o.ctx, m, half, apothem, polys) for m in mids]
    zone = ent.MULLION_W / 2 + JOINT_GAP
    mullion = [_clear_of(cuts[i - 1], half - zone, half) and _clear_of(cuts[i], -half, -half + zone)
               for i in range(n)]   # vertex i, between chord i - 1 and chord i
    for i, mid in enumerate(mids):
        _use_sector(o, mid)
        infill, posts = _solid(half, cuts[i], mullion[i], mullion[(i + 1) % n])
        _bay(o, mid, apothem, infill, posts)
    for i in range(n):
        if mullion[i]:
            angle = dims.RING_PHASE + i * step
            _use_sector(o, angle)
            o.box(angle, -ent.MULLION_W / 2, ent.MULLION_W / 2, rw - WALL_D / 2, rw + WALL_D / 2, dims.SLAB_TOP,
                  dims.CONCOURSE_CLEAR, ent.FIN, ent.SOLID)
