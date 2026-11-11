#!/usr/bin/env python3
"""A kit tower's ground hall, its plan (brief 60: the stone collar meets the drum; answer 89's shared lobby kept): the
part of seoul_towers_lobby_design_plan.design_plan that differs for a tower its kit module builds (seoul_towers_kit).
Pure Python on ctx, the tower record (its kit TowerSpec) and the plan's shared keys, with no rows.

The hall is the shaft's ground storey: inside the shaft's outline at grade (seoul_towers_kit.grade_outline), which is
the collar's inner face (the collar's stone runs from the shaft's face out COLLAR_PROUD, the street to the drum's top;
the tower's skin starts at the collar's top). The collar closes the hall but for two ways through:
- the joint's passage: the collar's opening over the drum span (seoul_stadium_joint_block.opening: a Quad from the
  collar's drum face to the shaft's, along the joint's end rays, under the joint block's lintel), which the neck
  continues to s2's seam; its glass end walls run along the end rays from the seam to the collar's face, where the
  collar's own stone takes over as the passage's jambs;
- the street door: where the tower module puts it (DOOR_FN: the module's site(ctx) carries it as DOOR_FIELD, a
  seoul_towerkit_spec.Cut on the shaft's face). A module without one gets no street door (the lobby's build prints
  NOTE_NO_DOOR once per tower): the
  plan's street_door is False and its entrance keys stand where the axis meets the far wall, a reference for the
  fit-out and the routes only (no leaves, canopy or entrance opening are built or published there).
No foot ring, ring glass, ring roof, end runs or clerestory: the joint block closes the drum side above the neck's roof,
and the terrace is the ledge on the collar's top (seoul_towers_terrace).

API (plan studs; polygons counter-clockwise)
    hall_plan(ctx, tower, shared) -> dict: shared (design_plan's keys for every design tower: key, centre, root,
        bearing, half, frame, axis, joint, seam_line, exits, opening, z) with the hall's:
        base        the shaft's outline at grade (its face; the terrace's ledge reads it)
        hall, room  the hall's walls: base (the ceiling's outline, the cove's line; room: the line the fit-out and the
                    heads keep CLEAR_AISLE inside)
        lobby       the floor's outline: base, and between the end rays the passage and the neck out to the seam
        neck        the roofed passage: the seam's chain over the opening and the shaft's face between the end rays
        quad        the collar's opening (seoul_stadium_joint_block.Quad); collar the collar's outline at grade
        seam, edges the seam's chain over the opening and its two edge points, end ray lo then hi
        drum_chain  the shaft's face between the end rays, lo to hi (the neck's hall side)
        neck_walls  the neck's glass end walls [(seam edge, the collar's corner)] along the end rays
        street_door whether the tower module gives a street door (above)
        wall        the hall's walls as a seoul_towers_layout.Ring starting at the street door's edge; entrance the
                    door's arc (s0, s1) on it; entrance_at the door's middle on it, entrance_normal its outward normal
        inner, inner_in   the line the fit-out measures from (the walls, closed) and how far in from it the walls stand
                          (0)
        corners     the cove's and the neck walls' turns (the self-overlap sweep's intended corner joints)
        canopy      the street canopy's (u0, u1, half) in the entrance's frame: from SET off the collar's face out
                    CANOPY_D, CANOPY_W wide
    door_cut(ctx, tower) -> seoul_towerkit_spec.Cut or None: the street door from the tower module (DOOR_FN,
        DOOR_FIELD), None when it gives none
    no_door_note(key) -> str: NOTE_NO_DOOR for the tower key, which the lobby's build prints once per tower
    far_chain(poly, root, lo, hi) -> [points]: poly's boundary from the ray lo's first crossing round the side away
        from root to the ray hi's (rays from root at plan degrees, lo < hi, counter-clockwise)
    near_chain(poly, root, lo, hi) -> [points]: the rest: from the ray lo's first crossing to the ray hi's, facing root
    LEAF_SET_IN: the street door's parked leaves' middle in from the hall's walls

The suite: python3 studio/context/tests/seoul_towers_lobby_hall_test.py
"""
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(HERE.parent / "gates"))
import seoul_stadium_joint_block as JB  # noqa: E402
import seoul_towerkit_values as KV  # noqa: E402
import seoul_towers as ST  # noqa: E402
import seoul_towers_drum_line as DL  # noqa: E402
import seoul_towers_kit as KT  # noqa: E402
from seoul_towers_layout import (  # noqa: E402
    CANOPY_D, CANOPY_W, ENTRANCE_W, EPS, GLASS_T, SET, Ring, ccw, dedupe, seg_dist, vdot, vsub)

DOOR_FN, DOOR_FIELD = "site", "door"   # a kit tower module's site(ctx) and its street door (a Cut on the shaft's face)
NOTE_NO_DOOR = ("NOTE seoul_towers_lobby_hall: %s's kit module gives no street door (%s(ctx).%s): its lobby has no "
                "street door, leaves or canopy; the fit-out and the routes start where its axis meets the far wall")
LEAF_SET_IN = GLASS_T / 2 + 2 * SET    # the leaves' head (GLASS_T + 2 SET thick) SET off the walls
ENTRANCE_HALF = ENTRANCE_W / 2         # the door's half width (the module's door is ENTRANCE_W wide)
ENTRANCE_ROOM = ENTRANCE_W             # its middle this far from its wall's ends: half the door and a parked leaf


def _at(root, deg, dist):
    a = math.radians(deg)
    return (root[0] + dist * math.cos(a), root[1] + dist * math.sin(a))


def _cross(poly, root, deg):
    """The ray from root at deg's first crossing of poly: (point, the crossed edge's index)."""
    dist, k = JB.collar_hit(poly, root, deg)
    return _at(root, deg, dist), k


def far_chain(poly, root, lo, hi):
    p_lo, k_lo = _cross(poly, root, lo)
    p_hi, k_hi = _cross(poly, root, hi)
    n = len(poly)
    count = (k_hi - k_lo) % n or n
    return dedupe([p_lo] + [poly[(k_lo + 1 + i) % n] for i in range(count)] + [p_hi])


def near_chain(poly, root, lo, hi):
    p_lo, k_lo = _cross(poly, root, lo)
    p_hi, k_hi = _cross(poly, root, hi)
    n = len(poly)
    count = (k_lo - k_hi) % n
    return dedupe([p_hi] + [poly[(k_hi + 1 + i) % n] for i in range(count)] + [p_lo])[::-1]


def no_door_note(key):
    return NOTE_NO_DOOR % (key, DOOR_FN, DOOR_FIELD)


def door_cut(ctx, tower):
    mod = KT.module(tower["key"])
    site = getattr(mod, DOOR_FN, None) if mod is not None else None
    return getattr(site(ctx), DOOR_FIELD, None) if site is not None else None


def _axis_point(hall, centre, d):
    """Where the ray from the centre along d leaves the hall (a stand-in door's middle)."""
    dist = DL.ray_hits(hall, centre, math.degrees(math.atan2(d[1], d[0])))[1]
    return (centre[0] + d[0] * dist, centre[1] + d[1] * dist)


def _walls(hall, mid, centre, leaves):
    """The hall's walls as a Ring starting at the edge the door's middle mid lies on; the door's arc on it, its middle
    there and its outward normal; leaves: the door parks its leaves beside it (it needs ENTRANCE_ROOM to its wall's
    ends)."""
    n = len(hall)
    k = min(range(n), key=lambda i: seg_dist(mid, hall[i], hall[(i + 1) % n]))
    ring = Ring(hall[k:] + hall[:k])
    a, b, t = ring.edge(0)
    nrm = (t[1], -t[0])
    if vdot(nrm, vsub(a, centre)) < 0:
        raise ValueError("seoul_towers_lobby_hall: the hall's walls aren't counter-clockwise")
    s = vdot(vsub(mid, a), t)
    if leaves and not ENTRANCE_ROOM <= s <= ring.cum[1] - ENTRANCE_ROOM:
        raise ValueError(f"seoul_towers_lobby_hall: the street door's middle stands {s:.2f} along its wall of "
                         f"{ring.cum[1]:.2f}, too near a corner for its leaves")
    at = (a[0] + t[0] * s, a[1] + t[1] * s)
    return ring, (s - ENTRANCE_HALF, s + ENTRANCE_HALF), at, nrm


def hall_plan(ctx, tower, shared):
    ts = tower[ST.KIT]
    root, centre, bearing = shared["root"], shared["centre"], shared["bearing"]
    if abs(shared["half"] - JB.HALF_DEG) > EPS:
        raise ValueError(f"seoul_towers_lobby_hall: {tower['key']}'s joint opens {shared['half']:.6f} degrees each "
                         f"side, the joint block's end rays {JB.HALF_DEG:.6f}")
    base = ccw(list(KT.grade_outline(ts)))
    collar = ccw(list(KT.collar_outline(ts)))
    quad = JB.opening(ctx, JB.Joint(collar, base, centre, bearing))
    lo, hi = JB.end_rays(JB.Joint(collar, base, centre, bearing))
    seam = shared["seam_line"]
    e_lo, e_hi = (_at(root, deg, DL.ray_hits(seam, root, deg)[1]) for deg in (lo, hi))
    seam_chain = dedupe([e_lo] + DL.between(ctx, seam, e_lo, e_hi) + [e_hi])
    drum_chain = near_chain(base, root, lo, hi)
    hall = base
    door = door_cut(ctx, tower)
    mid = _axis_point(hall, centre, shared["axis"]) if door is None else ((door.a[0] + door.b[0]) / 2,
                                                                         (door.a[1] + door.b[1]) / 2)
    wall, entrance, at, nrm = _walls(hall, mid, centre, door is not None)
    neck_walls = [(e_lo, quad.face_a), (e_hi, quad.face_b)]
    face_out = KV.COLLAR_PROUD   # the collar's outer face, out from the walls
    return dict(shared, base=base, hall=hall, room=hall, collar=collar, quad=quad, street_door=door is not None,
                lobby=ccw(dedupe(far_chain(base, root, lo, hi) + seam_chain[::-1])),
                neck=ccw(dedupe(seam_chain + drum_chain[::-1])), seam=seam_chain, edges=[e_lo, e_hi],
                drum_chain=drum_chain, neck_walls=neck_walls, wall=wall, entrance=entrance, entrance_at=at,
                entrance_normal=nrm, inner=hall + hall[:1], inner_in=0.0,
                corners=list(hall) + [p for pair in neck_walls for p in pair],
                canopy=(face_out + SET, face_out + CANOPY_D, CANOPY_W / 2))

