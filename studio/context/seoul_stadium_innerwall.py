"""The Seoul 2100 stadium's inner glazed wall (seoul_stadium_entrances, brief 42, s2; answers 56 and 80; brief 56 items
7, 38 and 44): the concourse's inner wall and its oak piers, as part rows through the entrances' writer.
seoul_stadium_entrances._build calls build after the openings; it loads this module there, as this module imports it.

What it owns (models at the section's top, parent 0):
- InnerWall01 to InnerWall06 (answer 56): the wall just outside dims.INNER_FASCIA_R, slab to soffit, on the 3-degree
  bay grid (120-gon chords). Each bay between its vertices (brief 56 item 7: oak-framed panels): a dark kick, a brass
  sill line, glass to the transom, an oak transom (RAIL_H) at the exits' door head (dims.EXIT_HEAD), glass above and
  an oak head rail under the soffit; an oak mullion (END_POST_W) on each vertex no pier stands on. Cut on each
  entrance's radial path and wherever a stair well crosses the wall line, each cut framed in oak: posts (its jambs,
  END_POST_W, slab to the concourse's clear height) that stop outside it and an oak head across it under the soffit
  (with an oak block at a vertex inside the cut). A well's head is the well grown by the floor's head_reach (its
  nosing and guard) plus the entrances' WELL_HEAD_GAP (seoul_stadium_entrances.well_heads). The arrival's path is the
  entrances' (widened to its well's head plus a ROUTE_MIN_STUDS lane each side); at each concourse well (answer 80)
  the wall opens over the head's arc plus a ROUTE_MIN_STUDS lane at each end, from the head to the wall's band,
  between two radial lines (an end its post would bring onto a bay vertex moves on past that vertex). The wells and
  their heads stay across the wall's line, the audience floor open on one side and the concourse on the other. Six
  sectors of 60 degrees from archive 30 degrees, CCW (the ring sectors' edges).
- The inner piers (brief 56 items 7 and 38; seoul_stadium_innerwall_piers, its recipe and rules), in the same sector
  models, source ids seoul_stadium_innerwall_piers.INNER_PIER_ID: one on each of seoul_stadium_wall_dims'
  pier_bearings() (a bay vertex) that the lane rules let stand. A standing pier takes its vertex's mullion: the bays
  each side stop on its faces (the kick on its shoe's), and a cut ending under MIN_PANEL short of it runs on to it, the
  pier its jamb. The rest stay out, their lanes clear.

API
- build(o, spec_list, openings): writes the wall through the entrances' Out `o`, cut on every Spec's path and at
  every well; `openings` maps "wells" and "arrival" to lists of convex plan-stud polygons (the stair wells).
- piers(ctx, spec_list, openings) -> (list of seoul_stadium_innerwall_piers.Pier, Site): every pier bearing with its
  reasons not to stand ([] when it stands), and the polygons it was measured against.
- checks(ctx, o, spec_list, openings) -> list[(bool, str)]: on what build wrote into `o`: no pier part in a lane, a
  joint's clear arc, a cut or the arrival's lobby; the piers built and their parts; every pier part outside the inner
  fascia's plane and under the concourse's clear height (s3's washes); every inner wall model under seoul_plan.CHUNK
  parts. seoul_stadium_entrances_checks runs them with the entrances' checks.
- wall_radius() -> metres: the wall's vertex radius (its centre line); WALL_D its depth, SILL_PROUD the sill's
  standing proud, CUT_REACH a path cut's reach either side of the wall line (the floor, the lobby, the joints and the
  entrances' checks read them).
- well_cuts(ctx, openings) -> list of plan polygons: the wall's opening at each concourse well (convex quads).
- MODEL_INNER_WALL, the sector models' name pattern; END_POST_W and JOINT_GAP, a cut's post and a vertex joint;
  RAIL_H, the transom and head rail.

Units: archive metres and degrees in the constants (seoul_stadium_dims and the entrances' for shared values); plan
studs only through ctx.xy, ctx.z, ctx.studs and ctx.yaw.
"""
from __future__ import annotations

import math
import os
import sys
from typing import Any, NamedTuple

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)

import seoul_stadium_checks as sc  # noqa: E402
import seoul_stadium_dims as dims  # noqa: E402
import seoul_stadium_entrances as ent  # noqa: E402
import seoul_stadium_geom as geom  # noqa: E402
import seoul_stadium_innerwall_piers as ip  # noqa: E402
import seoul_stadium_joints as jn  # noqa: E402
import seoul_stadium_wall_dims as wd  # noqa: E402

Polygon = ent.Polygon
Check = tuple[bool, str]

# --- names --------------------------------------------------------------------------------------------------------
INNER_WALL_ID = "house.stadium.inner_glazing.%03d"
MODEL_INNER_WALL = "InnerWall%02d"
V_OPEN, V_MULLION, V_PIER = "open", "mullion", "pier"   # what stands on a bay vertex
OAK = ip.OAK

# --- the wall (archive metres) ----------------------------------------------------------------------------------------
WALL_SETBACK = 0.05       # the wall's inner face this far outside the roof's inner fascia face
WALL_D = 0.12             # mullions, posts and kick
SILL_H = 0.05             # the brass sill line on the kick (ent.KICK_H)
SILL_PROUD = 0.02         # the sill stands proud of the kick each side
END_POST_W = 0.12         # a cut's oak post and a vertex's oak mullion
JOINT_GAP = 0.005         # bay infill stops short of a vertex mullion or pier turned half a bay off its chord
RAIL_H = ent.TRANSOM_H    # the oak transom and head rail (the exits' transom bar)
MIN_PANEL = 1.0           # a bay's glass between a pier and a cut narrower than this goes: the cut runs to the pier
CUT_REACH = 1.0           # a path's cut polygon reaches this far either side of the wall line
CUT_HALVINGS = 40         # halvings finding a concourse well's opening end: far finer than a part's precision
INNER_WALL_SECTORS = 6
SECTOR_START = 30.0       # sector edges on d2's ring sectors (the truss lines 90, 210, 330 and their mid-lines)


def wall_radius() -> float:
    """The inner wall's vertex radius (metres): its centre line on the 120-gon's vertices."""
    return dims.INNER_FASCIA_R + WALL_SETBACK + WALL_D / 2


def _zone() -> float:
    """Metres along a chord that its bays stop short of a vertex's mullion (or a cut head's vertex block)."""
    return END_POST_W / 2 + JOINT_GAP


def _stop(face_half: float) -> float:
    """Metres along a chord that its bays stop short of a pier's vertex, for pier faces face_half either side of the
    vertex's radial: the band's inner corner, turned half a bay, then stands JOINT_GAP off the face."""
    d = WALL_D / 2 + SILL_PROUD
    return (face_half + JOINT_GAP + d * math.sin(ent.HALF_FACET)) / math.cos(ent.HALF_FACET)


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
    zone = math.degrees(_zone() / wall_radius())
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




# --- the piers (brief 56 items 7 and 38) ------------------------------------------------------------------------------
def _clear_wedge(ctx: Any, deg: float) -> Polygon:
    """A joint's clear wedge (seoul_stadium_joints.clear_region) inside the site, as a plan polygon."""
    big = dims.SLAB_R * 2
    square = [(-big, -big), (big, -big), (big, big), (-big, big)]
    return [ctx.xy(*p) for p in jn.clip(square, jn.clear_region(deg))]


def _site(ctx: Any, spec_list: list[ent.Spec], openings: dict[str, list[Polygon]]) -> ip.Site:
    """The polygons a pier is measured against: the well heads, each joint's lanes (seoul_stadium_joints': LANE_W
    on its bearing and its exits' axes, from inside the wall's cut out), its clear wedge, the wall's cuts, and the
    arrival's lobby (its clear width from inside the wall's cut to the glazing's inner face)."""
    import seoul_stadium as facade  # its radial_rect; loaded here, as the facade's siblings load this module
    import seoul_stadium_floor as floor  # the lane width; it imports this module

    r_in = wall_radius() - CUT_REACH
    lanes = [facade.radial_rect(ctx, axis, r_in, dims.FIN_R0, floor.LANE_W) for _, deg, _ in dims.GALLERIES
             for axis in [deg] + [e[1] for e in jn.exits_of(deg)]]
    clears = [_clear_wedge(ctx, deg) for _, deg, _ in dims.GALLERIES]
    lobbies = [ent._frame_poly(ctx, s.theta, -s.clear / 2, s.clear / 2, r_in, ent.R_IN) for s in spec_list
               if s.kind == ent.KIND_GRAND]
    return ip.Site(ent.well_heads(ctx, openings), lanes, clears, _cut_polys(ctx, spec_list, openings), lobbies)


def piers(ctx: Any, spec_list: list[ent.Spec], openings: dict[str, list[Polygon]]
          ) -> tuple[list[ip.Pier], ip.Site]:
    per_m = ctx.studs(1.0)
    r0, half, r1 = ip.radii(per_m)[0], ip.shoe_half(per_m), ip.shoe_r1(per_m)
    bearings = wd.pier_bearings()
    site = _site(ctx, spec_list, openings)
    feet = [ent._frame_poly(ctx, deg, -half, half, r0, r1) for deg in bearings]
    return ip.plan(bearings, feet, site), site


def _vertex_of(deg: float) -> int:
    return round((deg - dims.RING_PHASE) / dims.BAY_DEG) % dims.RING_FACETS


def _build_pier(o: ent.Out, p: ip.Pier) -> None:
    _use_sector(o, p.bearing, ip.INNER_PIER_ID % p.number)
    for b in ip.parts(o.ctx.studs(1.0)):
        o.box(p.bearing, b.t0, b.t1, b.r0, b.r1, b.z0, b.z1, b.finish, b.flags)


# --- the wall ---------------------------------------------------------------------------------------------------------
class Vertex(NamedTuple):
    """What stands on a bay vertex, and how far (metres along each chord) the bays stop short of it."""
    kind: str        # V_OPEN, V_MULLION or V_PIER
    glass: float     # the glass, sill and rails
    kick: float      # the kick (a pier's shoe is wider than the pier)
    head: float      # a cut's head


class Chord(NamedTuple):
    """One chord's intervals (metres along it, -half..half)."""
    infill: list[tuple[float, float]]   # glazed bays: sill, glass, transom, head rail
    kick: list[tuple[float, float]]     # each bay's kick, in infill's order
    posts: list[tuple[float, float]]    # a cut's oak posts
    heads: list[tuple[float, float]]    # a cut's oak head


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


def _clear_of(cuts: list[tuple[float, float]], a: float, b: float) -> bool:
    return all(cb + END_POST_W <= a or ca - END_POST_W >= b for ca, cb in cuts)


def _vertices(cuts: list[list[tuple[float, float]]], half: float, standing: set[int], per_m: float) -> list[Vertex]:
    """Vertex i (between chord i - 1 and chord i): a standing pier's, else a mullion where both chords' cuts and
    posts stay clear of its zone, else open."""
    zone = _zone()
    pier = Vertex(V_PIER, _stop(ip.body_half(per_m)), _stop(ip.shoe_half(per_m)), _stop(ip.body_half(per_m)))
    out = []
    for i in range(len(cuts)):
        if i in standing:
            out.append(pier)
        elif _clear_of(cuts[i - 1], half - zone, half) and _clear_of(cuts[i], -half, -half + zone):
            out.append(Vertex(V_MULLION, zone, zone, zone))
        else:
            out.append(Vertex(V_OPEN, 0.0, 0.0, zone))
    return out


def _to_piers(cuts: list[tuple[float, float]], lo: float, hi: float, a: Vertex, b: Vertex
              ) -> list[tuple[float, float]]:
    """The cuts with an end under MIN_PANEL of glass (and its post) short of a pier run on to the pier's face."""
    reach = MIN_PANEL + END_POST_W
    out = []
    for x, y in cuts:
        if a.kind == V_PIER and x - lo < reach:
            x = lo
        if b.kind == V_PIER and hi - y < reach:
            y = hi
        out.append((x, y))
    return out


def _chord(half: float, cuts: list[tuple[float, float]], a: Vertex, b: Vertex) -> Chord:
    lo, hi = -half + a.glass, half - b.glass
    cuts = _to_piers(cuts, lo, hi, a, b)
    posts = []
    for x, y in cuts:
        if x > lo + ent.LENGTH_EPS:
            posts.append((max(lo, x - END_POST_W), x))
        if y < hi - ent.LENGTH_EPS:
            posts.append((y, min(hi, y + END_POST_W)))
    infill, cursor = [], lo
    for x, y in sorted(posts + cuts):
        if x - cursor > ent.MULLION_W:
            infill.append((cursor, min(x, hi)))
        cursor = max(cursor, y)
    if hi - cursor > ent.MULLION_W:
        infill.append((cursor, hi))
    infill = [(x, y) for x, y in infill if y - x > ent.MULLION_W]
    kick = [(-half + a.kick if a.kind == V_PIER and x <= lo + ent.LENGTH_EPS else x,
             half - b.kick if b.kind == V_PIER and y >= hi - ent.LENGTH_EPS else y) for x, y in infill]
    heads = [(max(x, -half + a.head), min(y, half - b.head)) for x, y in cuts]
    return Chord(infill, kick, posts, [(x, y) for x, y in heads if y - x > ent.MULLION_W])


def _use_sector(o: ent.Out, angle: float, source: str = "") -> None:
    """The inner wall's sector model for a member at this archive angle: 1 from SECTOR_START, CCW; its source id the
    sector's wall id unless one is given."""
    k = int(((angle - SECTOR_START) % ent.FULL_TURN) // (ent.FULL_TURN / INNER_WALL_SECTORS)) + 1
    o.use(MODEL_INNER_WALL % k, source if source != "" else INNER_WALL_ID % k)


def _bay(o: ent.Out, mid: float, apothem: float, ch: Chord) -> None:
    r0, r1 = apothem - WALL_D / 2, apothem + WALL_D / 2
    sill0 = ent.KICK_H + SILL_H
    transom, head = dims.EXIT_HEAD, dims.CONCOURSE_CLEAR - RAIL_H
    for (a, b), (ka, kb) in zip(ch.infill, ch.kick):
        o.box(mid, ka, kb, r0, r1, dims.SLAB_TOP, ent.KICK_H, ent.DARK_STONE, ent.SOLID)
        o.box(mid, a, b, r0 - SILL_PROUD, r1 + SILL_PROUD, ent.KICK_H, sill0, ent.BRASS, ent.SOLID)
        for z0, z1 in ((sill0, transom), (transom + RAIL_H, head)):
            o.box(mid, a, b, apothem - ent.PANE_T / 2, apothem + ent.PANE_T / 2, z0, z1, ent.GLASS, ent.GLAZED)
        for z0, z1 in ((transom, transom + RAIL_H), (head, dims.CONCOURSE_CLEAR)):
            o.box(mid, a, b, r0, r1, z0, z1, OAK, ent.SOLID)
    for a, b in ch.posts:
        o.box(mid, a, b, r0, r1, dims.SLAB_TOP, dims.CONCOURSE_CLEAR, OAK, ent.SOLID)
    for a, b in ch.heads:
        o.box(mid, a, b, r0, r1, head, dims.CONCOURSE_CLEAR, OAK, ent.SOLID)


def _vertex_member(o: ent.Out, i: int, v: Vertex, cuts: list[list[tuple[float, float]]], half: float) -> None:
    """A mullion's full height, or at an open vertex inside a cut on both chords its head's oak block."""
    angle = dims.RING_PHASE + i * dims.BAY_DEG
    rw, w = wall_radius(), END_POST_W / 2
    z0 = dims.SLAB_TOP
    if v.kind == V_OPEN:
        before = any(y >= half - ent.LENGTH_EPS for _, y in cuts[i - 1])
        after = any(x <= -half + ent.LENGTH_EPS for x, _ in cuts[i])
        if not (before and after):
            return
        z0 = dims.CONCOURSE_CLEAR - RAIL_H
    elif v.kind != V_MULLION:
        return
    _use_sector(o, angle)
    o.box(angle, -w, w, rw - WALL_D / 2, rw + WALL_D / 2, z0, dims.CONCOURSE_CLEAR, OAK, ent.SOLID)


def build(o: ent.Out, spec_list: list[ent.Spec], openings: dict[str, list[Polygon]]) -> None:
    ctx = o.ctx
    n, step, rw = dims.RING_FACETS, dims.BAY_DEG, wall_radius()
    half, apothem = rw * math.sin(math.radians(step / 2)), rw * math.cos(math.radians(step / 2))
    polys = _cut_polys(ctx, spec_list, openings)
    mids = [dims.RING_PHASE + (i + 0.5) * step for i in range(n)]
    cuts = [_chord_cuts(ctx, m, half, apothem, polys) for m in mids]
    standing = [p for p in piers(ctx, spec_list, openings)[0] if len(p.reasons) == 0]
    verts = _vertices(cuts, half, {_vertex_of(p.bearing) for p in standing}, ctx.studs(1.0))
    for i, mid in enumerate(mids):
        _use_sector(o, mid)
        _bay(o, mid, apothem, _chord(half, cuts[i], verts[i], verts[(i + 1) % n]))
    for i, v in enumerate(verts):
        _vertex_member(o, i, v, cuts, half)
    for p in standing:
        _build_pier(o, p)


# --- checks -----------------------------------------------------------------------------------------------------------
def checks(ctx: Any, o: ent.Out, spec_list: list[ent.Spec], openings: dict[str, list[Polygon]]) -> list[Check]:
    """On what build wrote into o (its Notes): the piers' lane rules and count (seoul_stadium_innerwall_piers.checks),
    every pier part outside the inner fascia's plane and under the concourse's clear height (s3's washes), and each
    inner wall model under seoul_plan.CHUNK parts."""
    import seoul_plan  # CHUNK, the models' part cap

    plist, site = piers(ctx, spec_list, openings)
    built = [p for p in plist if len(p.reasons) == 0]
    per_m = ctx.studs(1.0)
    out = ip.checks(o.notes, site, built, per_m, ctx.z(ent.DOOR_HEAD_HOUSE))
    fascia, top = ctx.studs(dims.INNER_FASCIA_R), ctx.z(dims.CONCOURSE_CLEAR)
    inward, over = [], []
    for p in built:
        for nt in (nt for nt in o.notes if nt.source == ip.INNER_PIER_ID % p.number):
            if min(ent.local(ctx, p.bearing, q)[1] for q in nt.foot) < fascia - ip.CLEAR_EPS:
                inward.append(nt.index)
            if nt.z1 > top + ip.CLEAR_EPS:
                over.append(nt.index)
    out.append((len(inward) == 0 and len(over) == 0, "inner piers: every part outside the inner fascia's plane (r %.2f "
                "studs; %d inside) and under the concourse's clear height (%.2f studs; %d over), s3's washes clear" % (
                    fascia, len(inward), top, len(over))))
    counts: dict[str, int] = {}
    for nt in o.notes:
        if nt.model.startswith(MODEL_INNER_WALL.split("%")[0]):
            counts[nt.model] = counts.get(nt.model, 0) + 1
    big = sorted(k for k, c in counts.items() if c > seoul_plan.CHUNK)
    out.append((len(big) == 0, "inner wall: %d parts in %d models (%s), each at most %d (over: %s)" % (
        sum(counts.values()), len(counts), ", ".join("%s %d" % kc for kc in sorted(counts.items())),
        seoul_plan.CHUNK, big)))
    return out
