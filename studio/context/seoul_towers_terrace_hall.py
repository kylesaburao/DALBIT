#!/usr/bin/env python3
"""The terrace's hall, its plan (brief 60's later answers: the terrace's lift stop moved up to the ledge; answers 97
and 104 kept): pure Python on the ledge (seoul_towers_terrace_ledge.Ledge), the lift layout and the site, with no rows.
seoul_towers_terrace builds from it and seoul_towers_terrace_checks checks against it.

The hall is the tower's storey at the ledge's z inside the skin's glass: the lift bank's terrace landing, the glass
doors onto the ledge and the head of the lobby's open stair (answer 97). Its floor stops HALL_IN inside the shaft's
face: the skin's glass (the kit's GLASS_SET back, GLASS_T thick) and the house's SET inside its inner face, so no slab
meets the glass coplanar.

The open stair (answer 97; the director's answer (a)) is the kit's (seoul_towerkit_stair): two equal flights about a
spine from the lobby's floor to the hall, a CLEAR_PRIMARY walk. stair_place finds its spot as the lobby's fit-out
leaves room (stair_spot: the first spot, side away from s5's zone first, outermost then frontmost, whose footprint and
a CLEAR_PRIMARY approach at its foot stand CLEAR_AISLE inside the hall's outline and CLEAR_PRIMARY off the core, the
columns, the jambs, the zone, the fit-out and each terrace door's approach in the hall: door_approach), its first flight climbing back along the lobby's axis toward the drum
and its second returning outward of it. Only its foot and landing are this module's; a lobby redesign re-places them.
The lobby's ceiling opens over the stair's whole footprint (lobby_well); the hall's floor opens over the second
flight and the spine from the arrival back to a tread before the first tread whose climber's head, or whose guard,
would reach the hall's slab (hall_well), with the house guard round it but at the arrival (well_guard).

API
    hall_poly(led) -> polygon: the hall's floor outline (the face moved HALL_IN in)
    hall_rings(led, lay, site, well=None) -> [polygon]: the hall's floor read even-odd: its outline (notched round a
        megacolumn's envelope across it), the shafts, the stair's well and the envelopes inside it, each COLUMN_GAP
        grown
    notch(outline, hole) -> polygon: a simple polygon less a convex hole across its boundary
    stair_place(plan, lay, zone, site, spots, led, doors=()) -> StairSpot: plan the lobby's design plan, zone s5's
        arrival zone, spots the lobby's fit-out (seoul_towers_lobby_design_plan.fitout_spots), doors the terrace
        doors' spots (seoul_towers_terrace_plan.door_spot)
    door_start(spot) -> plan point: a terrace door's route point in the hall, HALL_IN + APPROACH in from its middle
    door_approach(spot) -> polygon: the door's width from the face in to door_start's depth (the stair keeps off it)
    StairSpot(foot, heading, landing, layout, lobby_well, hall_well, well_guard, foot_at, head): the kit's arguments
        (foot (x, y, z), heading degrees, landing (x, y, z)), its layout (seoul_towerkit_stair.layout), the two wells
        (plan quads), the guard's centre line round the hall's well (plan points, open at the arrival), and the plan
        points APPROACH out from the foot and the arrival
    HALL_SLAB_T: the hall's slab, the lobby's slab edge (LOBBY_TOP less TOP_GLASS)

The suite: python3 studio/context/tests/seoul_towers_terrace_test.py
"""
import math
import sys
from dataclasses import dataclass
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(HERE.parent / "gates"))
import seoul_towerkit_stair as KS  # noqa: E402
import seoul_towerkit_values as KV  # noqa: E402
import seoul_towers_drum_line as DL  # noqa: E402
import seoul_towers_lobby_design_plan as DP  # noqa: E402
import seoul_towers_lobby as L  # noqa: E402
from seoul_towers_layout import (  # noqa: E402
    AVATAR_H, CLEAR_AISLE, CLEAR_PRIMARY, LOBBY_TOP, SET, TOP_GLASS, ccw, contains, inside, vlen, vsub)
from seoul_towers_lift import local_rect  # noqa: E402

HALL_IN = KV.GLASS_SET + KV.GLASS_T + SET   # the hall's floor inside the shaft's face: the skin's glass, SET more
HALL_SLAB_T = LOBBY_TOP - TOP_GLASS         # the hall's slab: the lobby's slab edge
STAIR_W = CLEAR_PRIMARY                     # the stair's walk (README: every main stair)
STAIR_STEP = KS.STAIR_TREAD                 # the stair's placement search step
APPROACH = CLEAR_PRIMARY / 2 + DP.DESIGN_ROUTE_CELL   # the foot's and the head's route points out from the stair: a
                                                      # route cell past a CLEAR_PRIMARY route's middle
WELL_GUARD_W = KS.GUARD_W                   # the hall's well guard: the Sky Garden's, a shoe wide


def hall_poly(led):
    return ccw(DL.offset(ccw(list(led.face)), -HALL_IN))


def door_start(spot):
    inward = HALL_IN + APPROACH
    return (spot["at"][0] - spot["n"][0] * inward, spot["at"][1] - spot["n"][1] * inward)


def door_approach(spot):
    at, t, n = spot["at"], spot["t"], spot["n"]
    half, inward = spot["width"] / 2, HALL_IN + APPROACH
    return ccw([(at[0] + t[0] * s * half - n[0] * d, at[1] + t[1] * s * half - n[1] * d)
                for s, d in ((-1, 0.0), (1, 0.0), (1, inward), (-1, inward))])


def hall_rings(led, lay, site, well=None):
    """The hall's floor as rings read even-odd: its outline (hall_poly, notched round each megacolumn's envelope that
    crosses it), the shafts, the stair's well and the envelopes inside it."""
    outline = hall_poly(led)
    holes = [DP.rect_poly(local_rect(lay, lay["ub"], lay["uf"], lay["vb0"], lay["vb1"]))]
    if well is not None:
        holes.append(ccw(list(well)))
    for c in site[DP.COLUMNS]:
        if c["z1"] <= led.z or c["z0"] >= led.z:
            continue
        env = ccw(DL.offset(c["env"], DP.COLUMN_GAP))
        n_in = sum(1 for q in env if contains([outline], q))
        if n_in == len(env):
            holes.append(env)
        elif n_in > 0:
            outline = notch(outline, env)
    return [outline] + holes


def notch(outline, hole):
    """A simple polygon less a convex CCW hole across one of its edges (no vertex of it in the hole): that edge runs to
    where it enters the hole, round the hole's boundary inside the polygon, and on from where it leaves."""
    n = len(outline)
    if any(inside(hole, q) for q in outline):
        raise ValueError("seoul_towers_terrace_hall: a megacolumn's envelope holds a corner of the hall's outline")
    k0 = next(k for k in range(len(hole)) if not contains([outline], hole[k]))
    inner = [q for q in hole[k0:] + hole[:k0] if contains([outline], q)]
    out = []
    for k in range(n):
        a, b = outline[k], outline[(k + 1) % n]
        out.append(a)
        span = DL.segment_inside(a, b, hole)
        if span is None:
            continue
        p0 = (a[0] + (b[0] - a[0]) * span[0], a[1] + (b[1] - a[1]) * span[0])
        p1 = (a[0] + (b[0] - a[0]) * span[1], a[1] + (b[1] - a[1]) * span[1])
        path = inner if vlen(vsub(inner[0], p0)) <= vlen(vsub(inner[-1], p0)) else inner[::-1]
        out += [p0] + path + [p1]
    return out


# ---------------------------------------------------------------------------------------------------- the stair
@dataclass(frozen=True)
class StairSpot:
    foot: tuple
    heading: float
    landing: tuple
    layout: KS.StairPlan
    lobby_well: list
    hall_well: list
    well_guard: list
    foot_at: tuple
    head: tuple


def _furniture(plan, spots):
    """The lobby's fit-out as plan squares: the desk, the seating groups, the planters and the pylon."""
    f = plan["frame"]
    half = max(L.DESK_L, L.DESK_D) / 2
    out = [_square(f, along, across, half) for along, across in (spots["desk"], spots["pylon"])]
    out += [_square(f, a, c, DP.GROUP_HALF) for a, c in spots["groups"]]
    out += [_square(f, a, c, DP.PLANTER / 2) for a, c in spots["planters"]]
    return out


def _square(f, along, across, half):
    return ccw([f.plan(along + a, across + c) for a, c in ((-half, -half), (half, -half), (half, half),
                                                           (-half, half))])


def _frame_rect(f, u0, u1, v0, v1):
    return ccw([f.plan(u0, v0), f.plan(u1, v0), f.plan(u1, v1), f.plan(u0, v1)])


def stair_spot(plan, lay, zone, site, spots, led, doors=()):
    """(uF, v_in, side): the stair's foot at u = uF, its outer stringer's face |v| = v_in off the axis on side (+1 / -1)
    (module docstring); doors the terrace doors' spots."""
    f = plan["frame"]
    length, width = KS.plan_size(led.z - plan["z"]["floor_top"], STAIR_W)
    room = ccw(DL.offset(hall_poly(led), -CLEAR_AISLE))
    keep = ([DP.core_poly(lay)] + [poly for poly, _, _ in DP.blocks(site)] + [DP.rect_poly(zone)]
            + _furniture(plan, spots) + [door_approach(d) for d in doors])
    us = [f.uv(p)[0] for p in room]
    vs = [abs(f.uv(p)[1]) for p in room]
    zone_side = 1 if f.uv(((zone[0] + zone[2]) / 2, (zone[1] + zone[3]) / 2))[1] > 0 else -1
    for side in (-zone_side, zone_side):
        v_in = max(vs) - width
        while v_in >= CLEAR_PRIMARY:
            u_f = max(us) - CLEAR_PRIMARY
            while u_f - length >= min(us):
                lo, hi = side * v_in, side * (v_in + width)
                rect = _frame_rect(f, u_f - length, u_f + CLEAR_PRIMARY, min(lo, hi), max(lo, hi))
                if all(inside(room, p) for p in rect) and all(DL.clearance(rect, k) >= CLEAR_PRIMARY for k in keep):
                    return u_f, v_in, side
                u_f -= STAIR_STEP
            v_in -= STAIR_STEP
    raise ValueError(f"seoul_towers_terrace_hall: no room for {plan['key']}'s stair")


def _well_start(sp, z_slab):
    """Along the stair from the arrival: a tread before the first of flight 2's treads (climbing) whose climber's head,
    or whose guard plumb over its nosing, would reach the hall's slab at z_slab; the landing's edge when none does."""
    pitch = math.atan2(sp.riser, KS.STAIR_TREAD)
    for j, (_, top) in enumerate(sp.flight2, start=1):
        if top + max(AVATAR_H, KS.GUARD_H / math.cos(pitch)) > z_slab:
            return min(sp.end, sp.end - (j - 2) * KS.STAIR_TREAD)
    return sp.end


def stair_place(plan, lay, zone, site, spots, led, doors=()):
    """The open stair's spot, its layout, wells and route points (module docstring)."""
    f = plan["frame"]
    u_f, v_in, side = stair_spot(plan, lay, zone, site, spots, led, doors)
    z0 = plan["z"]["floor_top"]
    n = KS.risers_for(led.z - z0)
    end = (n - 1) * KS.STAIR_TREAD
    c_foot = v_in + KS.STRINGER_W + STAIR_W / 2                 # flight 1's middle, |v|
    c_land = v_in + KS.STRINGER_W + STAIR_W + KS.SPINE_W / 2    # the landing's middle across both flights, |v|
    foot = f.plan(u_f, side * c_foot) + (z0,)
    landing = f.plan(u_f - end - STAIR_W / 2, side * c_land) + (z0 + n * (led.z - z0) / (KS.FLIGHTS * n),)
    heading = math.degrees(math.atan2(-f.d[1], -f.d[0]))
    sp = KS.layout(foot, heading, led.z, width=STAIR_W, landing=landing)
    a_ws = _well_start(sp, led.z - HALL_SLAB_T)
    c_in, c_out = sp.spine[0] - SET, sp.outer[1] + SET
    g_in, g_out, g_end = c_in - WELL_GUARD_W / 2, c_out + WELL_GUARD_W / 2, a_ws + WELL_GUARD_W / 2
    guard = [sp.point(a, c, led.z)[:2] for a, c in ((0.0, g_in), (g_end, g_in), (g_end, g_out), (0.0, g_out))]
    lane2 = sum(sp.lane2) / 2
    return StairSpot(foot, heading, landing, sp, list(sp.footprint), list(sp.quad(0.0, a_ws, c_in, c_out)), guard,
                     sp.point(-APPROACH, 0.0, z0)[:2], sp.point(-APPROACH, lane2, led.z)[:2])
