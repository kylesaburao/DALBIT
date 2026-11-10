"""The Seoul 2100 stadium's inner piers (brief 56, items 7, 38, 44 and 58; w1's contract,
docs/detail-notes/56-stadium-walls/contract.md): one oak pier on the inner glass wall opposite each outer pier, its
recipe, which bearings can stand, and the checks on what seoul_stadium_innerwall built. Geometry only: the inner wall
lays the parts through the entrances' writer and passes this module the plan polygons it measures against.

A pier (item 7, survey section 3): PIER_W across its bearing by PIER_D along it, its inner face on the roof's inner
fascia (dims.INNER_FASCIA_R, s3's wash plane), so it straddles the inner glass and stands into the concourse, the
crowd floor clear; from the slab to the concourse's clear height (dims.CONCOURSE_CLEAR), under s3's washes. Bottom
to top:
- a bronze shoe (the roof's BRONZE) the pier's section grown by the outer pier's shoe margin (wall_dims'
  PIER_SHOE_MARGIN) on its sides and outer face, flush on the fascia plane, as tall as the inner wall's kick, with
  brass bolt caps (the roof's BOLT_CAP_D by BOLT_CAP_H) on its lips: CAP_DEPTHS along each side, two across the outer
  lip, all beyond the glass's band;
- PIER_LIFTS oak lifts (the roof's OAK), each meeting the next over a bronze reveal: the core showing REVEAL_H tall,
  REVEAL_INSET in from the oak's faces;
- a bronze head plate (the roof's node plate thickness, NODE_T) on the pier's section, up to the soffit;
- on its crowd face, a white show line (item 58, line_parts): a Tower white strip on each oak lift.

Which bearings stand (item 38): the inner wall's lane rules decide, read from their owners (BLOCK_* reasons):
- BLOCK_WELL_LANE: the shoe within the entrances' ROUTE_MIN_STUDS of a well's head (the inner wall's own rule round
  the concourse wells, the arrival's lanes);
- BLOCK_JOINT_LANE: the shoe in a joint's lane (seoul_stadium_joints' LANE_W lane on its bearing and on each exit
  inside it);
- BLOCK_JOINT_CLEAR: the shoe in a joint's clear wedge (seoul_stadium_joints.clear_region: its arc is clear from the
  concourse to the seam up to the house door height);
- BLOCK_CUT: the shoe in one of the inner wall's cuts (an entrance's path or a well's opening);
- BLOCK_LOBBY: the shoe in the arrival's lobby (the portal's clear width about its axis, from inside the wall's cut
  to the glazing), where the entrances' lobby panel and seoul_stadium_lobby's ceiling hang.

API
- PIER_W, PIER_D (plan studs), PIER_LIFTS, REVEAL_H and REVEAL_INSET (studs), CAP_DEPTHS, CAP_ACROSS; INNER_PIER_ID.
- Box: one part in a pier's frame (t across its bearing, r out along it, z up, archive metres; finish, flags).
- Site: the plan polygons (studs) a pier is measured against: heads, lanes, clears, cuts, lobbies.
- body_half(per_m), shoe_half(per_m) -> metres: half the pier's and its shoe's width across the bearing; radii(per_m)
  -> (r0, r1) the pier's faces along it; shoe_r1(per_m) the shoe's outer face. per_m is plan studs a metre
  (ctx.studs(1.0)).
- parts(per_m) -> list[Box]: one pier's parts, bottom to top (part_count(per_m) their number); lifts(per_m) -> the oak
  lifts' (z0, z1), bottom to top.
- line_parts(per_m) -> list[Box]: the pier's white show line (item 58): one strip on each lift's crowd face, bottom to
  top (seoul_stadium_wall_lines' INNER_PIER strip). The inner wall writes them into the line models, not with parts().
- reasons(foot, site) -> list of BLOCK_*: why a pier with this plan footprint can't stand ([] when it can).
- Pier(bearing, number, reasons); plan(bearings, feet, site) -> list[Pier]: every bearing with its number (1 up, the
  bearings' order) and its reasons, feet[i] bearing i's shoe footprint.
- checks(notes, site, built, per_m, door_z) -> list[(bool, str)]: on the built pier parts (the inner wall's Notes
  whose source is INNER_PIER_ID's) starting below door_z (plan studs): none where reasons() would block; and
  the piers built (`built`, those plan() gave no reasons) and their parts.

Units: archive metres and degrees for geometry; the brief's sections (PIER_W, PIER_D) and the roof's and wall dims'
members in plan studs, turned to metres through per_m; plan polygons in studs.
"""
from __future__ import annotations

import os
import sys
from typing import NamedTuple, Sequence

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)

import seoul_roof_dims as rdims  # noqa: E402
import seoul_stadium_checks as sc  # noqa: E402
import seoul_stadium_dims as dims  # noqa: E402
import seoul_stadium_entrances as ent  # noqa: E402
import seoul_stadium_geom as geom  # noqa: E402
import seoul_stadium_wall_dims as wd  # noqa: E402
import seoul_stadium_wall_lines as lines  # noqa: E402

Point = geom.Point
Polygon = list[Point]
Check = tuple[bool, str]

# --- names --------------------------------------------------------------------------------------------------------
INNER_PIER_ID = "house.stadium.inner_pier.%03d"
BLOCK_WELL_LANE = "in a well head's lane"
BLOCK_JOINT_LANE = "in a joint's lane"
BLOCK_JOINT_CLEAR = "in a joint's clear arc"
BLOCK_CUT = "in an inner wall cut"
BLOCK_LOBBY = "in the arrival's lobby"
OAK = ent.P + rdims.OAK
BRONZE = ent.P + rdims.BRONZE
BRASS = ent.P + rdims.BRASS

# --- the pier (item 7: 3 wide by 6 deep; item 44: the roof's detail), plan studs -----------------------------------
PIER_W = 3.0              # across its bearing
PIER_D = 6.0              # along it, out from the inner fascia
PIER_LIFTS = 3            # the oak in three lifts (survey 5's detail), a bronze reveal between each two
REVEAL_H = 0.3            # the bronze core's reveal between two lifts
REVEAL_INSET = 0.2        # the reveal stands this far in from the oak's faces
CAP_DEPTHS = (0.5, 0.85)  # the side lips' bolt caps at these shares of the pier's depth out from its inner face
CAP_ACROSS = 0.25         # the outer lip's two bolt caps at this share of the pier's width either side of its bearing

AREA_EPS = 1e-6           # square studs: a smaller clip is a shared edge
CLEAR_EPS = 1e-6          # studs: a lane check's tolerance


class Box(NamedTuple):
    """One part in a pier's frame: t0..t1 across its bearing, r0..r1 out along it, z0..z1 up (archive metres)."""
    t0: float
    t1: float
    r0: float
    r1: float
    z0: float
    z1: float
    finish: str
    flags: str


class Site(NamedTuple):
    """What a pier is measured against (plan studs, convex polygons)."""
    heads: list[Polygon]      # every well's head (seoul_stadium_entrances.well_heads)
    lanes: list[Polygon]      # each joint's lanes on its bearing and its exits' axes
    clears: list[Polygon]     # each joint's clear wedge
    cuts: list[Polygon]       # the inner wall's cuts
    lobbies: list[Polygon]    # the arrival's lobby: its clear width from inside the wall's cut to the glazing


class Pier(NamedTuple):
    bearing: float            # archive degrees
    number: int               # from 1, in the bearings' order
    reasons: list[str]        # BLOCK_* ([] when it stands)


# --- the recipe ------------------------------------------------------------------------------------------------------
def body_half(per_m: float) -> float:
    return PIER_W / 2 / per_m


def shoe_half(per_m: float) -> float:
    return (PIER_W / 2 + wd.PIER_SHOE_MARGIN) / per_m


def radii(per_m: float) -> tuple[float, float]:
    return dims.INNER_FASCIA_R, dims.INNER_FASCIA_R + PIER_D / per_m


def shoe_r1(per_m: float) -> float:
    return radii(per_m)[1] + wd.PIER_SHOE_MARGIN / per_m


def _shoe(per_m: float) -> list[Box]:
    r0, r1 = radii(per_m)
    lip, half, out = wd.PIER_SHOE_MARGIN / per_m, shoe_half(per_m), shoe_r1(per_m)
    z0, z1 = dims.SLAB_TOP, dims.SLAB_TOP + ent.KICK_H
    caps = [(side * (body_half(per_m) + lip / 2), r0 + share * (r1 - r0)) for side in (-1.0, 1.0)
            for share in CAP_DEPTHS]
    caps += [(side * CAP_ACROSS * PIER_W / per_m, r1 + lip / 2) for side in (-1.0, 1.0)]
    d, h = rdims.BOLT_CAP_D / 2 / per_m, rdims.BOLT_CAP_H / per_m
    return [Box(-half, half, r0, out, z0, z1, BRONZE, ent.SOLID)] + [
        Box(t - d, t + d, r - d, r + d, z1, z1 + h, BRASS, ent.DECOR) for t, r in caps]


def _head_z(per_m: float) -> float:
    """The bronze head plate's underside (metres): the top of the oak."""
    return dims.CONCOURSE_CLEAR - rdims.NODE_T / per_m


def lifts(per_m: float) -> list[tuple[float, float]]:
    """The oak lifts' (z0, z1), bottom to top (metres): from the shoe's top to the head plate, a reveal between each
    two."""
    reveal = REVEAL_H / per_m
    bottom, top = dims.SLAB_TOP + ent.KICK_H, _head_z(per_m)
    lift = (top - bottom - (PIER_LIFTS - 1) * reveal) / PIER_LIFTS
    return [(bottom + k * (lift + reveal), bottom + k * (lift + reveal) + lift) for k in range(PIER_LIFTS)]


def _shaft(per_m: float) -> list[Box]:
    r0, r1 = radii(per_m)
    half, inset, reveal = body_half(per_m), REVEAL_INSET / per_m, REVEAL_H / per_m
    out = []
    spans = lifts(per_m)
    for k, (z0, z1) in enumerate(spans):
        out.append(Box(-half, half, r0, r1, z0, z1, OAK, ent.SOLID))
        if k < len(spans) - 1:
            out.append(Box(-half + inset, half - inset, r0 + inset, r1 - inset, z1, z1 + reveal, BRONZE, ent.SOLID))
    return out + [Box(-half, half, r0, r1, _head_z(per_m), dims.CONCOURSE_CLEAR, BRONZE, ent.SOLID)]


def parts(per_m: float) -> list[Box]:
    return _shoe(per_m) + _shaft(per_m)


def part_count(per_m: float) -> int:
    return len(parts(per_m))


def line_parts(per_m: float) -> list[Box]:
    """The pier's white show line (brief 56 item 58; seoul_stadium_wall_lines' INNER_PIER strip): one strip on each
    oak lift, bottom to top, on the crowd face (the inner face, on the fascia's plane), lines.breadth across, centred
    on the bearing, lines.LINE_T proud of the face, the lift's height: so it stands that far inside the fascia's
    plane, under the head plate and the washes' band."""
    r0 = radii(per_m)[0]
    half, proud = lines.breadth(lines.INNER_PIER) / 2 / per_m, lines.LINE_T / per_m
    return [Box(-half, half, r0 - proud, r0, z0, z1, lines.WHITE, lines.LIT) for z0, z1 in lifts(per_m)]


# --- which bearings stand (item 38) -----------------------------------------------------------------------------------
def _overlaps(a: Sequence[Point], b: Sequence[Point]) -> bool:
    clip = geom.clip_convex(list(a), list(b))
    return len(clip) >= geom.MIN_POLYGON_SIDES and geom.polygon_area(clip) > AREA_EPS


def reasons(foot: Sequence[Point], site: Site) -> list[str]:
    out = []
    if any(sc.polygon_distance(foot, h) < ent.ROUTE_MIN_STUDS - CLEAR_EPS for h in site.heads):
        out.append(BLOCK_WELL_LANE)
    if any(_overlaps(foot, lane) for lane in site.lanes):
        out.append(BLOCK_JOINT_LANE)
    if any(_overlaps(foot, c) for c in site.clears):
        out.append(BLOCK_JOINT_CLEAR)
    if any(_overlaps(foot, c) for c in site.cuts):
        out.append(BLOCK_CUT)
    if any(_overlaps(foot, c) for c in site.lobbies):
        out.append(BLOCK_LOBBY)
    return out


def plan(bearings: Sequence[float], feet: Sequence[Sequence[Point]], site: Site) -> list[Pier]:
    return [Pier(deg, n + 1, reasons(foot, site)) for n, (deg, foot) in enumerate(zip(bearings, feet))]


# --- checks on the built parts ----------------------------------------------------------------------------------------
def checks(notes: Sequence[ent.Note], site: Site, built: Sequence[Pier], per_m: float, door_z: float
           ) -> list[Check]:
    """On the inner wall's Notes whose source is a pier's: none of them starting below door_z (the house door head,
    plan studs) in a well head's lane, a joint's lane or clear wedge, or a cut; the piers built and their parts."""
    prefix = INNER_PIER_ID.split("%")[0]
    mine = [n for n in notes if n.source.startswith(prefix)]
    low = [n for n in mine if n.z0 < door_z]
    found = {label: sorted({n.source for n in low if bad(n.foot)}) for label, bad in (
        (BLOCK_WELL_LANE, lambda f: any(sc.polygon_distance(f, h) < ent.ROUTE_MIN_STUDS - CLEAR_EPS
                                        for h in site.heads)),
        (BLOCK_JOINT_LANE, lambda f: any(_overlaps(f, lane) for lane in site.lanes)),
        (BLOCK_JOINT_CLEAR, lambda f: any(_overlaps(f, c) for c in site.clears)),
        (BLOCK_CUT, lambda f: any(_overlaps(f, c) for c in site.cuts)),
        (BLOCK_LOBBY, lambda f: any(_overlaps(f, c) for c in site.lobbies)))}
    hits = [(label, ids) for label, ids in found.items() if len(ids) > 0]
    want = len(built) * part_count(per_m)
    sources = sorted({n.source for n in mine})
    return [(len(hits) == 0, "inner piers: no part below the door head %s, %s, %s, %s or %s (%s)" % (
                BLOCK_WELL_LANE, BLOCK_JOINT_LANE, BLOCK_JOINT_CLEAR, BLOCK_CUT, BLOCK_LOBBY,
                "; ".join("%s: %s" % h for h in hits) if len(hits) > 0 else "none")),
            (len(mine) == want and len(sources) == len(built),
             "inner piers: %d built of %d bearings, %d parts (%d each; %d expected)" % (
                 len(sources), wd.PIER_COUNT, len(mine), part_count(per_m), want))]
