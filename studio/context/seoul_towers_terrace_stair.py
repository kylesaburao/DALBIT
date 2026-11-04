#!/usr/bin/env python3
"""The terrace's hall and the lobby's open stair, their plan (brief 42, s4; answers 97 and 104): pure Python on the
tower record, the lobby's plan (seoul_towers_lobby_design_plan.design_plan), the lift layout and the site, with the
terrace's values from seoul_towers_terrace_plan and no rows. seoul_towers_terrace builds from it and
seoul_towers_terrace_checks checks against it.

The terrace hall is the tower's storey at TERRACE_Z inside the facade's glass (the sky floor's FLOOR_IN in from the
envelope there): the lift bank's third landing (answer 104), the stair's head and the glass door onto the terrace
(answer 97). The lobby's open stair (answer 97) climbs from the lobby floor to the hall in two flights of the Sky
Garden's risers and treads side by side about a spine wall, with a landing between, through a well in the lobby's
ceiling and the hall's floor.

API (plan studs; frames are the lobby's TowerFrame: u along the axis away from the drum, v across)
    hall_poly(tower) -> polygon: the hall's floor outline (the envelope at TERRACE_Z, FLOOR_IN in)
    hall_rings(tower, plan, lay, site, well) -> [polygon]: the hall's floor read even-odd: its outline (notched round a
        megacolumn's envelope across it), the shafts, the well and the envelopes inside it, each COLUMN_GAP grown
    notch(outline, hole) -> polygon: a simple polygon less a convex hole across its boundary
    stair(plan, lay, zone, site, spots, hall) -> dict: the stair placed by a search like arrival_zone's (keys below)
    STAIR_KEYS: frame u0..uF along, its v span, flights' treads, landing, spine, guards' chains, the well and its guard


The suite: python3 studio/context/tests/seoul_towers_terrace_test.py
"""
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(HERE.parent / "gates"))
import seoul_towers as ST  # noqa: E402
import seoul_towers_drum_line as DL  # noqa: E402
import seoul_towers_lobby as L  # noqa: E402
import seoul_towers_lobby_design_plan as DP  # noqa: E402
from seoul_towers_layout import (  # noqa: E402
    AVATAR_H, CLEAR_AISLE, CLEAR_PRIMARY, EPS, SET, TOP_GLASS, ZC, ccw, contains, inside, offset_chain, vlen, vsub)
from seoul_towers_lift import local_rect  # noqa: E402
from seoul_towers_terrace_plan import (  # noqa: E402
    FLOOR_IN, GUARD_H, GUARD_T, GUARD_W, LANDING, RISER, SPINE_W, STAIR_STEP, STAIR_W, TERRACE_Z, TREAD, TREAD_T)

# The foot and head points out from the stair: a route cell past a CLEAR_PRIMARY route's middle, so the route grid's
# cell there is clear (the stair's CLEAR_PRIMARY approach holds it).
APPROACH = CLEAR_PRIMARY / 2 + DP.DESIGN_ROUTE_CELL


# ---------------------------------------------------------------------------------------------------- the hall
def hall_poly(tower):
    return ccw(DL.offset(ccw(ST.envelope(tower, TERRACE_Z)), -FLOOR_IN))


def hall_rings(tower, plan, lay, site, well):
    """The hall's floor as rings read even-odd: its outline (hall_poly, notched round each megacolumn's envelope that
    crosses it), the shafts, the well and the envelopes inside it."""
    outline = hall_poly(tower)
    core = DP.rect_poly(local_rect(lay, lay["ub"], lay["uf"], lay["vb0"], lay["vb1"]))
    holes = [core, well]
    for c in site[DP.COLUMNS]:
        if c["z1"] <= TOP_GLASS or c["z0"] >= TERRACE_Z:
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
        raise ValueError("seoul_towers_terrace_plan: a megacolumn's envelope holds a corner of the hall's outline")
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
def _flight_risers(plan):
    rise = TERRACE_Z - plan["z"]["floor_top"]
    risers = round(rise / RISER)
    if abs(risers * RISER - rise) > EPS or risers % 2 != 0:
        raise ValueError(f"seoul_towers_terrace_plan: {rise} studs isn't two flights of {RISER}-stud risers")
    return risers // 2


def stair_size(plan):
    """(length along u, width across v) of the stair's footprint, guards included."""
    per = _flight_risers(plan)
    return (per - 1) * TREAD + LANDING, 2 * GUARD_T + 2 * STAIR_W + SPINE_W


def _furniture(plan, spots):
    """The lobby's fit-out as plan squares: the desk, the seating groups, the planters and the pylon."""
    f = plan["frame"]
    out = []
    half = max(L.DESK_L, L.DESK_D) / 2
    for along, across in [spots["desk"]] + [spots["pylon"]]:
        out.append(_square(f, along, across, half))
    out += [_square(f, a, c, DP.GROUP_HALF) for a, c in spots["groups"]]
    out += [_square(f, a, c, DP.PLANTER / 2) for a, c in spots["planters"]]
    return out


def _square(f, along, across, half):
    return ccw([f.plan(along + a, across + c) for a, c in ((-half, -half), (half, -half), (half, half),
                                                           (-half, half))])


def _frame_rect(f, u0, u1, v0, v1):
    return ccw([f.plan(u0, v0), f.plan(u1, v0), f.plan(u1, v1), f.plan(u0, v1)])


def stair_spot(plan, lay, zone, site, spots, hall):
    """(uF, v_in, side): the stair's foot at u = uF, its inner edge |v| = v_in off the axis on side (+1 / -1): the
    first spot, side away from s5's zone first, outermost then frontmost, whose footprint and CLEAR_PRIMARY approach
    stand CLEAR_AISLE inside the hall at TERRACE_Z and CLEAR_PRIMARY off the core, the columns, the jambs, the zone
    and the fit-out."""
    f = plan["frame"]
    length, width = stair_size(plan)
    room = ccw(DL.offset(hall, -CLEAR_AISLE))
    keep = ([DP.core_poly(lay)] + [poly for poly, _, _ in DP.blocks(site)] + [DP.rect_poly(zone)]
            + _furniture(plan, spots))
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
    raise ValueError(f"seoul_towers_terrace_plan: no room for {plan['key']}'s stair")


def stair(plan, lay, zone, site, spots, hall):
    """The stair's geometry in plan: treads [(poly, z0, z1)] (flight 1's, then flight 2's) and the landing (poly, z0,
    z1), both between the guards' strips (the guards stand beside them, their glass over the nosing line),
    spine (poly, z0, z_box, z_top at uF, the wedge's (corner, a, b) on its centre plane), guards {G_IN, G_END, G_OUT}
    (G_IN and G_OUT: (u, z) nosing chains in their vertical planes at v; G_END: the landing end's plan chain), well
    (poly), well_guard (plan points), foot and head (plan points APPROACH out from the foot and the top), and
    the frame values (uF, uL0, side, v_in, risers per flight)."""
    f = plan["frame"]
    u_f, v_in, side = stair_spot(plan, lay, zone, site, spots, hall)
    per = _flight_risers(plan)
    z0 = plan["z"]["floor_top"]
    z_land = z0 + per * RISER
    u_l0 = u_f - (per - 1) * TREAD

    def v(a):
        return side * a

    def rect(ua, ub, va, vb):
        return _frame_rect(f, ua, ub, min(v(va), v(vb)), max(v(va), v(vb)))

    lane1 = (v_in, v_in + GUARD_T + STAIR_W)
    spine = (lane1[1], lane1[1] + SPINE_W)
    lane2 = (spine[1], spine[1] + STAIR_W + GUARD_T)
    walk1, walk2 = (lane1[0] + GUARD_T, lane1[1]), (lane2[0], lane2[1] - GUARD_T)   # the guards stand beside
    treads = [(rect(u_f - i * TREAD, u_f - (i - 1) * TREAD, *walk1), z0 + i * RISER - TREAD_T, z0 + i * RISER)
              for i in range(1, per)]
    treads += [(rect(u_l0 + (j - 1) * TREAD, u_l0 + j * TREAD, *walk2), z_land + j * RISER - TREAD_T,
                z_land + j * RISER) for j in range(1, per)]
    landing = (rect(u_l0 - LANDING + GUARD_T, u_l0, walk1[0], walk2[1]), z_land - TREAD_T, z_land)
    box_top = z_land + RISER + GUARD_H
    spine_poly = rect(u_l0, u_f, *spine)
    sv = v(sum(spine) / 2)
    wedge = (f.plan(u_f, sv) + (box_top,), f.plan(u_l0, sv) + (box_top,), f.plan(u_f, sv) + (TERRACE_Z + GUARD_H,))
    u_g2 = u_l0 - LANDING + GUARD_T / 2
    g_in = [(u_f, z0 + RISER), (u_l0, z_land), (u_g2, z_land)]
    g_out = [(u_g2, z_land), (u_l0 - TREAD, z_land), (u_f, TERRACE_Z)]
    v_g1, v_g3 = v(v_in + GUARD_T / 2), v(lane2[1] - GUARD_T / 2)
    u_ws = _well_start(plan, u_l0, z_land)
    well = rect(u_ws, u_f, lane1[1] - SET, lane2[1] + SET)
    wg_in, wg_out = v(lane1[1] - SET - GUARD_W / 2), v(lane2[1] + SET + GUARD_W / 2)
    u_wg = u_ws - GUARD_W / 2
    well_guard = [f.plan(u_f, wg_in), f.plan(u_wg, wg_in), f.plan(u_wg, wg_out), f.plan(u_f, wg_out)]
    return dict(frame=f, side=side, v_in=v_in, u_f=u_f, u_l0=u_l0, per=per, z0=z0, z_land=z_land, treads=treads,
                landing=landing, spine=(spine_poly, z0, box_top, wedge), g_in=(g_in, v_g1), g_out=(g_out, v_g3),
                g_end=([f.plan(u_g2, v_g1), f.plan(u_g2, v_g3)], z_land), well=well, well_guard=well_guard,
                foot=f.plan(u_f + APPROACH, v(sum(lane1) / 2)),
                head=f.plan(u_f + APPROACH, v(sum(lane2) / 2)),
                footprint=rect(u_l0 - LANDING, u_f, lane1[0], lane2[1]))


def _well_start(plan, u_l0, z_land):
    """Where the well over flight 2 starts: the first of its treads whose climber's head, the spine's top or the guard's
    top would reach the lobby's ceiling (ZC), back a tread for the climber stepping onto it."""
    per = _flight_risers(plan)
    pitch = math.atan2(RISER, TREAD)
    for j in range(1, per):
        z = z_land + j * RISER
        if z + max(AVATAR_H, GUARD_H / math.cos(pitch)) > ZC:
            return u_l0 + (j - 2) * TREAD
    return u_l0 + (per - 2) * TREAD


def guard_line(chain, d):
    """A (u, z) nosing chain moved d up off it, square to each piece (offset_chain to whichever side is up)."""
    out = offset_chain(chain, d)
    return out if out[0][1] > chain[0][1] else offset_chain(chain, -d)
