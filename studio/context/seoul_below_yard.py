#!/usr/bin/env python3
"""Seoul 2100 (brief 42 answer 134), s5's Below section: the yard service stair (seoul_below.py is the entry;
seoul_below_layout runs yard_stair(L) right after the dock). Python 3, stdlib only.

The stair down from s1's service yard to the dock, a full BOH wide in the strip beside the truck ramp on the yard's side
(the ramp's right seen from its head): the ramp's retaining wall is its one side (the stair well's `beside`, the
passage room's omitted side) and one new wall stands on the other. From the ramp's head line it falls STAIR_RISER risers
from the street to the dock's apron in two flights in line with a landing between them and a landing at the foot (the
concourse stairs' form), then a passage room at the apron's level runs on beside the ramp to the dock hall's portal,
where a house door in the portal wall opens onto the apron. Its head (the plate opening s1's service head stands over)
is named YARD_STAIR: the treads whose headroom under the district plate is under DOOR_H, with the new wall and the
well's end wall in it (walls_in); its door faces the way the stair arrives, toward the yard.

When the strip between the ramp and the hall's clear end is narrower than the passage and its door's casing, nothing is
placed and the layout's notes say so; yard_checks(L) reports it as a FAIL.

API
    yard_stair(L) -> None        the stair, its passage room (L.dock["passage"]), the joins and the head, into L
    yard_checks(L) -> [(passed, message)]
    plan(ramp, hall_clear_v, apron_z, street_z, rwt) -> dict or None   the stair's figures in the ramp's frame (pure)
    door_face(yaw) -> str        the plan face letter (E, N, W, S) whose outward heading is nearest a plan yaw
    YARD_SIDE, PASSAGE, PASSAGE_KIND, HEAD_DOOR, HEAD_DOOR_FROM, HEAD_DOOR_TO, HEAD_DOOR_LINE, NO_DOOR (a head's door
    fields); the passage is L.dock[DOCK_PASSAGE] (the kit's key)

The suite: python3 studio/context/tests/seoul_below_yard_test.py
"""
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))   # the sibling seoul_below_* modules
from seoul_below_base import (  # noqa: E402
    BOH, DOCK_PASSAGE, DOOR_H, FINISH_T, GUARD_T, HOUSE, PLATE_UNDER, SLAB_T, STAIR_RISER, STAIR_TREAD, YARD_STAIR,
    at, heading, patch, project, rect_poly, room,
)

YARD_SIDE = -1             # the ramp's right seen from its head (its frame's -v): the yard's side, where the stair runs
PASSAGE = "Yard stair passage"
PASSAGE_KIND = "passage"
HEAD_DOOR = "door"         # a head's door face (E, N, W or S), plate_openings' field s1's site reads
HEAD_DOOR_FROM, HEAD_DOOR_TO = "door_from", "door_to"   # the door's span along that face's edge, absolute plan studs
                           # (plan y on a W or E edge, x on an N or S edge), door_from < door_to: plate_openings' and
                           # the Heads records' fields s1's site centres its door on
HEAD_DOOR_LINE = "door_line"   # a layout head's door span (two local points on its door edge), exported as the above
NO_DOOR = ""               # the door face of a head with none (its span 0 to 0): one record shape in the Luau
HEAD_OWNER, HEAD_LIMIT = "s1", "plaza"
CASING_W = HOUSE["CASING_W"]
CORE_WALL = HOUSE["CORE_WALL"]   # the stair well's wall (the stair module's)
FACES = (("E", 0.0), ("N", 90.0), ("W", 180.0), ("S", 270.0))   # a plan face letter by its outward heading


def plan(ramp, hall_clear_v, apron_z, street_z, rwt):
    """The stair's figures in the ramp's frame (u from the head toward the hall, v to its left), or None when the
    strip between the ramp's side (v = YARD_SIDE * width / 2) and the hall's clear end on that side (hall_clear_v, a v)
    can't take the passage and its door's casing. Returns v0, v1 (the clear strip), wall (the new wall's v0, v1),
    the flights [(u_a, u_b, z0, z1, risers)], the mid landing (u0, u1, z), the well (u0, u1, z0, z1), the passage
    (u0, u1), the head's u0, u1."""
    length = math.dist(ramp["a"], ramp["b"])
    face = YARD_SIDE * ramp["width"] / 2
    v_edge = face + YARD_SIDE * BOH
    if YARD_SIDE * (hall_clear_v - v_edge) < CASING_W - 1e-6:
        return None
    v0, v1 = sorted((face, v_edge))
    wall = tuple(sorted((v_edge, v_edge + YARD_SIDE * rwt)))
    n = math.ceil((street_z - apron_z) / STAIR_RISER - 1e-9)
    riser = (street_z - apron_z) / n
    n2 = n // 2
    n1 = n - n2
    run1, run2 = (n1 - 1) * STAIR_TREAD, (n2 - 1) * STAIR_TREAD
    top = CORE_WALL                         # the head end wall's inner face: the last riser's line
    f2 = (top + run2, top, apron_z + n1 * riser, street_z, n2)
    mid = (top + run2, top + run2 + BOH, apron_z + n1 * riser)
    f1 = (mid[1] + run1, mid[1], apron_z, apron_z + n1 * riser, n1)
    well = (top, f1[0] + BOH, apron_z, street_z)   # a BOH landing at the foot, before the passage's opening
    passage = (well[1] + CORE_WALL, length)
    if passage[1] - passage[0] < BOH - 1e-6:
        return None
    # riser j of a flight (1 at its foot ua) stands at ua - (j - 1) treads, its tread at z0 + j risers: those with
    # less than DOOR_H under the plate are open to the head (straight_head's rule), a guard's width past the lowest
    low = [ua - (j - 1) * STAIR_TREAD for ua, ub, z0, z1, k in (f1, f2) for j in range(1, k + 1)
           if PLATE_UNDER - (z0 + j * riser) < DOOR_H]
    head = (top - CORE_WALL, max(low) + GUARD_T)
    return dict(v0=v0, v1=v1, wall=wall, flights=[f1, f2], mid=mid, well=well, passage=passage, head=head,
                riser=riser)


def _frame(ramp):
    return ramp["a"], heading(ramp["a"], ramp["b"])


def _hall_clear_v(hall, a, yaw):
    """The hall's clear rect's farthest reach on the yard's side, as a v in the ramp's frame."""
    hw, hd = hall["w"] / 2, hall["d"] / 2
    vs = [project(at(hall["c"], hall["yaw"], u, v), a, yaw)[1] for u in (-hw, hw) for v in (-hd, hd)]
    return min(vs) if YARD_SIDE < 0 else max(vs)


def _rect(a, yaw, u0, u1, v0, v1):
    return rect_poly(at(a, yaw, (u0 + u1) / 2, (v0 + v1) / 2), yaw, u1 - u0, v1 - v0)


def door_face(yaw):
    """The plan face letter (E, N, W, S) whose outward heading is nearest the local yaw (the Exporter turns it)."""
    return min(FACES, key=lambda f: abs((f[1] - yaw + 180.0) % 360.0 - 180.0))[0]


def yard_stair(L):
    """The yard service stair (the module docstring) beside L.dock's ramp; a note when the strip can't take it."""
    if L.dock is None:
        return
    ramp, hall = L.dock["ramp"], L.dock["hall"]
    a, yaw = _frame(ramp)
    hv = _hall_clear_v(hall, a, yaw)
    p = plan(ramp, hv, hall["floor"], ramp["z_top"], L.RWT)
    if p is None:
        strip = YARD_SIDE * (hv - YARD_SIDE * ramp["width"] / 2)
        L.notes.append(f"{YARD_STAIR}: the strip beside the ramp is {strip:.2f}, under its passage {BOH:g} and the "
                       f"door's casing {CASING_W:g}; left out")
        return
    vc, width = (p["v0"] + p["v1"]) / 2, p["v1"] - p["v0"]
    flights = [dict(a=at(a, yaw, ua, vc), b=at(a, yaw, ub, vc), width=width, z0=z0, z1=z1, risers=k)
               for ua, ub, z0, z1, k in p["flights"]]
    mid = p["mid"]
    w0, w1, z0, z1 = p["well"]
    st = dict(name=YARD_STAIR, kind="straight", level="L1", width=width, cls="aisle", flights=flights,
              landings=[dict(c=at(a, yaw, (mid[0] + mid[1]) / 2, vc), yaw=yaw, w=mid[1] - mid[0], d=width, z=mid[2])],
              well=dict(c=at(a, yaw, (w0 + w1) / 2, vc), yaw=yaw, w=w1 - w0, d=width, z0=z0, z1=z1), core=None)
    ramp_side = "v+" if YARD_SIDE < 0 else "v-"     # the well's side on the ramp: the ramp's wall is its wall there
    st["well"]["beside"] = [dict(side=ramp_side, z0=z0 - FINISH_T - SLAB_T, z1=z1, t=L.RWT)]
    st["well"]["openings"] = [dict(side="u+", s=0.0, width=width, z=z0, height=DOOR_H)]
    L.stairs.append(st)
    L.solids.append((st["name"], _rect(a, yaw, w0 - CORE_WALL, w1 + CORE_WALL, *_walled(p, L.RWT)), z0 - FINISH_T -
                     SLAB_T, z1, "stair"))
    _passage(L, a, yaw, p, vc, width, hall)
    h0, h1 = p["head"]
    wv0, wv1 = _walled(p, L.RWT)
    # its door on the head's edge the stair arrives at (the last riser's line), across the stair's width
    line = (at(a, yaw, h0, p["v0"]), at(a, yaw, h0, p["v1"]))
    L.heads.append(dict(name=YARD_STAIR, owner=HEAD_OWNER, poly=_rect(a, yaw, h0, h1, wv0, wv1), z=z1,
                        limit=HEAD_LIMIT, walls_in=True,
                        **{HEAD_DOOR: door_face(L.ctx.yaw(yaw + 180.0)), HEAD_DOOR_LINE: line}))


def _walled(p, rwt):
    """The strip's v range with the new wall (the ramp's wall is the ramp's)."""
    return min(p["v0"], p["wall"][0]), max(p["v1"], p["wall"][1])


def _passage(L, a, yaw, p, vc, width, hall):
    """The passage room at the apron's level from the well's foot wall to the portal's outer face: the ramp's wall its
    one side, the well's foot wall and the hall's portal its ends (all omitted), a house door in the portal."""
    u0, u1 = p["passage"]
    ramp_side = "v+" if YARD_SIDE < 0 else "v-"
    r = room(L, PASSAGE, PASSAGE_KIND, "L1", at(a, yaw, (u0 + u1) / 2, vc), yaw, u1 - u0, width,
             omit=("u-", "u+", ramp_side))
    r["floor"] = hall["floor"]
    portal = at(a, yaw, u1, vc)
    r["doors"].append(dict(side="u+", s=0.0, width=width, to=hall["name"]))
    hu, hv = project(portal, hall["c"], hall["yaw"])
    hall["doors"].append(dict(side="v+" if hv > 0 else "v-", s=hu, width=width, to=PASSAGE))
    patch(L, at(portal, yaw, L.RWT / 2, 0), yaw, width, L.RWT, "L1", PASSAGE, hall["name"])   # in the portal wall
    patch(L, at(a, yaw, u0 - CORE_WALL / 2, vc), yaw, width, CORE_WALL, "L1", YARD_STAIR, PASSAGE)
    L.walk_skip.add(PASSAGE)
    L.dock[DOCK_PASSAGE] = r


def yard_checks(L):
    """The stair placed beside the ramp, a full BOH wide, its head named YARD_STAIR."""
    st = next((s for s in L.stairs if s["name"] == YARD_STAIR), None)
    if st is None:
        why = [n for n in L.notes if n.startswith(YARD_STAIR)]
        return [(False, f"{YARD_STAIR}: not placed" + (f" ({why[0]})" if why else ""))]
    head = next(h for h in L.heads if h["name"] == YARD_STAIR)
    n = sum(f["risers"] for f in st["flights"])
    return [(st["width"] >= BOH - 1e-6, f"{YARD_STAIR}: {st['width']:g} wide beside the truck ramp, {n} risers from "
             f"z {st['flights'][-1]['z1']:g} to {st['flights'][0]['z0']:g}, a passage "
             f"{L.dock[DOCK_PASSAGE]['w']:.1f} long to the dock hall; its head's door faces {head[HEAD_DOOR]}")]
