#!/usr/bin/env python3
"""The towers' sky floors' bar (brief 42, s4; answers 27, 31 and 79), as seoul_towers_sky.py's header describes.

    counter_back(staff), bar_need(staff), bar_half(stools), bar_fit(fl, face, staff, stools): the bar's sizes
    choose_bar(fl, scopes, stools, faces) -> (face, staff, stools): the face the bar takes (faces: the candidates,
        Floor.plan_faces' first)
    bar(rows, fl, face, staff, stools, kw_bar, kw_stool) -> (anchor, footprint); stool(rows, fl, p, sitter, kw)
The suite: python3 studio/context/tests/seoul_towers_sky_test.py
"""
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from seoul_towers_sky_values import (  # noqa: E402
    BACK_D, BACK_TOP, BAR_DEPTH, BAR_END, BAR_OVERHANG, BAR_SEAT_Z, BAR_STOOL_SET, BAR_STOOLS, BRASS_LINE, BRASS_LINE_D,
    CLEAR_AISLE, COUNTER_Z, CUSHION_H, D, DIFFUSER_T, DN, FACE_BOTTOM, FIN_BLACKSTONE, FIN_BRASS, FIN_GLOW, FIN_LEATHER,
    FIN_OAK, FIN_STAINLESS, FIN_STONE, FIN_WALNUT, FOOTREST_Z, FOOTRING_IN, FOOTRING_R, GLOW_W, KICK_D, KICK_H,
    LIGHT_BACK_BAR, LIGHT_LED, MIN_STOOLS, N, N_COUNTER_TOP, POST_FOOT_R, RECESS, ROD, S, SEAT, SET, SHELF_D,
    SHELF_STEP, SHELF_T, SHELVES, STAFF_W, STOOL_HALF, STOOL_PITCH, SWIVEL_R, SWIVEL_T, TABLET_INSET)
from seoul_towers_sky_geom import (  # noqa: E402
    _add, _angle_gap, _bearing, box_at, _cyl, facing, _strip_poly, _sub, _yaw_facing)


# ---------------------------------------------------------------------------------------------------- bar plan
def counter_back(staff):
    """The counter's back face out from the wall: past the back bar's cabinet and the staff lane, or (a wall bar)
    against the back bar's panel."""
    return SET + (BACK_D + STAFF_W if staff else RECESS + SET)


def bar_need(staff):
    """The bar's depth out from its wall: to the counter, the counter, the stools to their backs."""
    return counter_back(staff) + BAR_DEPTH + BAR_STOOL_SET + STOOL_HALF


def bar_half(stools):
    """Half the counter's length over its overhang: the stools at their pitch, BAR_END past the outer ones."""
    return ((stools - 1) * STOOL_PITCH + 2 * BAR_END) / 2 + BAR_OVERHANG


def bar_fit(fl, face, staff, stools=(MIN_STOOLS, BAR_STOOLS)):
    """The most stools (stools: fewest, most) for which the face is deep enough, over the whole counter, for the bar
    and an aisle behind its stools; 0 when not even the fewest fit."""
    for n in range(stools[1], stools[0] - 1, -1):
        h = bar_half(n)
        if min(fl.depth(face, a) for a in (-h, 0.0, h)) >= bar_need(staff) + CLEAR_AISLE:
            return n
    return 0


def choose_bar(fl, scopes, stools, faces):
    """The bar's face: of faces (the floor's bar faces: the core's but the hall's, or a design pod's wall across from
    its door), the one looking furthest (in bearing) from the telescopes with room for the bar (bar_fit, stools:
    fewest, most); the staff lane where that face has room for it too; (face, staff, stools)."""
    best = None
    for face in faces:
        if bar_fit(fl, face, False, stools) == 0:
            continue
        b = _bearing(fl.faces()[face][0])
        gap = min((_angle_gap(b, s["bearing"]) for s in scopes), default=180.0)
        key = (round(gap, 6), fl.depth(face))
        if best is None or key > best[0]:
            best = (key, face)
    if best is None:
        raise ValueError("seoul_towers_sky: %s has no face deep enough for its bar" % fl.key)
    face = best[1]
    staff = bar_fit(fl, face, True, stools) == bar_fit(fl, face, False, stools)
    return face, staff, bar_fit(fl, face, staff, stools)


# ---------------------------------------------------------------------------------------------------- the bar
def bar(rows, fl, face, staff, stools, kw_bar, kw_stool):
    """The bar on the face (the core's, or a design pod's wall; module docstring); returns its anchor {orderPoint,
    seats} and its footprint."""
    n, c, t, _ = fl.faces()[face]
    z = fl.z
    half = bar_half(stools) - BAR_OVERHANG

    def piece(a0, a1, d0, d1, z0, z1, finish, name, flags=S, kw=kw_bar):
        q = _strip_poly(fl, face, 0.0, a0, a1, d0, d1)
        mid = _add(q[0], _sub(q[2], q[0]), 0.5)
        part = box_at(rows, mid, t, a1 - a0, d1 - d0, z0, z1, finish=finish, flags=flags, **kw)
        rows.name(part, name)
        return part

    d = SET                                                    # the back bar stands the coplanar set off the wall
    if staff:
        piece(-half, half, d, d + BACK_D, z, z + COUNTER_Z, FIN_WALNUT, N["back_bar"])
        piece(-half, half, d, d + BACK_D, z + COUNTER_Z, z + COUNTER_Z + SHELF_T, FIN_STONE, N["back_bar"])
        piece(-half, half, d, d + RECESS, z + COUNTER_Z + SHELF_T, z + BACK_TOP, FIN_WALNUT, N["back_bar"])
    else:
        piece(-half, half, d, d + RECESS, z, z + BACK_TOP, FIN_WALNUT, N["back_bar"])
    for k in range(1, SHELVES + 1):
        zs = z + COUNTER_Z + k * SHELF_STEP
        piece(-half + RECESS, half - RECESS, d + RECESS, d + RECESS + SHELF_D, zs, zs + SHELF_T, FIN_OAK, N["shelf"])
    canopy = piece(-half, half, d + RECESS, d + BACK_D, z + BACK_TOP - SHELF_T, z + BACK_TOP, FIN_WALNUT, N["canopy"])
    glow = piece(-half + RECESS, half - RECESS, d + BACK_D - GLOW_W - RECESS, d + BACK_D - RECESS,
                 z + BACK_TOP - SHELF_T - DIFFUSER_T, z + BACK_TOP - SHELF_T, FIN_GLOW, N["canopy"], DN)
    rows.light(glow, LIGHT_BACK_BAR, FACE_BOTTOM, 0, 0, 0, "", shadows=False)
    rows.name(canopy, N["canopy"])
    c0 = counter_back(staff)                                   # the counter's back face
    c1 = c0 + BAR_DEPTH                                        # its front face
    piece(-half, half, c0, c1 - KICK_D, z, z + KICK_H, FIN_BLACKSTONE, N["kick"])
    piece(-half, half, c0, c1, z + KICK_H, z + COUNTER_Z - SHELF_T, FIN_BLACKSTONE, N["front"])
    top = piece(-half - BAR_OVERHANG, half + BAR_OVERHANG, c0, c1 + BAR_OVERHANG, z + COUNTER_Z - SHELF_T,
                z + COUNTER_Z, FIN_STONE, N_COUNTER_TOP)
    zl = z + COUNTER_Z - SHELF_T - BRASS_LINE
    piece(-half - BAR_OVERHANG + SET, half + BAR_OVERHANG - SET, c1 + BAR_OVERHANG - BRASS_LINE_D - SET,
          c1 + BAR_OVERHANG - SET, zl, z + COUNTER_Z - SHELF_T, FIN_BRASS, N["edge"], D)
    under = piece(-half, half, c1, c1 + BAR_OVERHANG - BRASS_LINE_D - 2 * SET, zl, zl + DIFFUSER_T, FIN_GLOW,
                  N["under"], DN)
    rows.light(under, LIGHT_LED, FACE_BOTTOM, 0, 0, 0, "", shadows=False)
    rd = c1 + BAR_OVERHANG + ROD / 2 + SET                     # the foot rail under the top's front edge
    piece(-half, half, rd - ROD / 2, rd + ROD / 2, z + FOOTREST_Z - ROD / 2, z + FOOTREST_Z + ROD / 2, FIN_BRASS,
          N["rail_bar"], "")
    for a in (-half + ROD, 0.0, half - ROD):
        piece(a - ROD / 2, a + ROD / 2, c1, rd - ROD / 2, z + FOOTREST_Z - ROD / 2, z + FOOTREST_Z + ROD / 2,
              FIN_BRASS, N["rail_post"], "")
    sitter = (-n[0], -n[1])
    seats = []
    for i in range(stools):
        a = -half + BAR_END + i * STOOL_PITCH
        p = _add(_add(c, t, a), n, c1 + BAR_STOOL_SET)
        seats.append(stool(rows, fl, p, sitter, kw_stool))
    mid = _add(c, n, c1 - TABLET_INSET)
    order = dict(x=mid[0], y=mid[1], z=z + COUNTER_Z, yaw=_yaw_facing(sitter))
    foot = _strip_poly(fl, face, 0.0, -half - BAR_OVERHANG, half + BAR_OVERHANG, 0.0, c1 + BAR_STOOL_SET + STOOL_HALF)
    return dict(orderPoint=order, seats=seats, top=top), foot


def stool(rows, fl, p, sitter, kw):
    """A bar stool (Furniture.stool's "bar" kind, simplified): disc base, post, footring, swivel, Seat cushion."""
    z = fl.z
    zs = z + BAR_SEAT_Z
    body = dict(kw, flags="")
    rows.name(_cyl(rows, (p[0], p[1], z), (p[0], p[1], z + SWIVEL_T), STOOL_HALF - FOOTRING_IN, dict(body,
              finish=FIN_STAINLESS)), N["stool"])
    rows.name(_cyl(rows, (p[0], p[1], z + SWIVEL_T), (p[0], p[1], zs - CUSHION_H - SWIVEL_T), POST_FOOT_R,
                   dict(body, finish=FIN_STAINLESS)), N["stool"])
    rows.name(_cyl(rows, (p[0], p[1], z + FOOTREST_Z - FOOTRING_R), (p[0], p[1], z + FOOTREST_Z + FOOTRING_R),
                   STOOL_HALF - FOOTRING_IN, dict(body, finish=FIN_BRASS)), N["stool"])
    rows.name(_cyl(rows, (p[0], p[1], zs - CUSHION_H - SWIVEL_T), (p[0], p[1], zs - CUSHION_H), SWIVEL_R,
                   dict(body, finish=FIN_STAINLESS)), N["stool"])
    seat = facing(rows, p, sitter, 2 * STOOL_HALF, 2 * STOOL_HALF, zs - CUSHION_H, zs, finish=FIN_LEATHER,
                  flags=SEAT, **kw)
    rows.name(seat, N["seat"])
    return dict(x=p[0], y=p[1], z=zs, yaw=_yaw_facing(sitter), part=seat)
