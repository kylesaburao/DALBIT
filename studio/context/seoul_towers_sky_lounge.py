#!/usr/bin/env python3
"""The towers' sky floors' lounge and benches (brief 42, s4; answer 79), as seoul_towers_sky.py's header describes.

    Layout(fl, scopes): the plan footprints placed so far and the tests a new piece passes
    place(layout, fl, faces, foot_fn, variants, gaps): the first spot where a footprint fits
    lounge (lounge_foot), sofa_group (sofa_frame, sofa_foot), bench (bench_frame, bench_foot): the pieces
    chairs(...), sofas(...): an archive floor's lounge group, a design floor's sofa groups; their anchor
The suite: python3 studio/context/tests/seoul_towers_sky_test.py
"""
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_rows as SR  # noqa: E402
from seoul_towers_sky_values import (  # noqa: E402
    AGENT_R, BACK_T, BACK_TOP_LOUNGE, BENCH, CHAIR_DEPTH, CHAIR_GAP, CHAIR_W, CLEAR_AISLE, CLEAR_PRIMARY, EPS,
    FIN_BLACKSTONE, FIN_INVISIBLE, FIN_LINEN, FIN_OAK, FIN_STONE, FIN_WALNUT, M_LOUNGE, N, PLACE_STEP, PLATE_PANEL,
    PLATE_SET, SCOPE, SCOPE_SPOT, SEAT, SEAT_PITCH, SEAT_T, SEAT_Z, SOFA_D, SOFA_GAP, SOFA_GROUPS, SOFA_LEN, SOFA_SEATS,
    SOFA_TABLE, TABLE_H, TABLE_HALF)
from seoul_towers_sky_geom import (  # noqa: E402
    _add, box_at, ccw, facing, inset, inside, _poly_gap_at_least, _rect_poly, _strip_poly, _yaw_facing)


# ---------------------------------------------------------------------------------------------------- furniture plan
class Layout:
    """Plan footprints placed so far (keep-outs), and the tests a new piece passes."""

    def __init__(self, fl, scopes):
        self.fl = fl
        self.keep = []                     # (poly, gap to keep from it)
        self.route = fl.route if fl.gate else _hall_route(fl)   # the way in: out of the hall's mouth, or the pod's door
        for s in scopes:
            reach = _add(s["at"], s["inward"], SCOPE_SPOT)
            far = PLATE_SET + PLATE_PANEL["w"] / 2
            foot = [_add(s["at"], s["tangent"], -SCOPE["base"]), _add(s["at"], s["tangent"], far),
                    _add(reach, s["tangent"], far), _add(reach, s["tangent"], -SCOPE["base"])]
            self.keep.append((ccw(foot), AGENT_R))

    def fits(self, poly, wall_gap, glass_gap):
        fl = self.fl
        core = ccw(_rect_poly(fl.core_rect()))
        room = ccw(inset(fl.deck, glass_gap))
        if not all(inside(room, p) for p in poly):
            return False
        if not _poly_gap_at_least(poly, core, wall_gap - EPS) or not _poly_gap_at_least(poly, self.route, EPS):
            return False
        return all(_poly_gap_at_least(poly, k, g - EPS) for k, g in self.keep)

    def add(self, poly, gap):
        self.keep.append((ccw(poly), gap))


def _hall_route(fl):
    """The primary route out of the lift hall's mouth across the floor to the deck's edge."""
    L = fl.lay
    hall_v = CLEAR_PRIMARY / 2
    u_end = L["um"] + fl.depth("hall")
    return ccw(_rect_poly(fl.rect(L["uf"], u_end, (L["v0"] + L["v1"]) / 2 - hall_v, (L["v0"] + L["v1"]) / 2 + hall_v)))


# ---------------------------------------------------------------------------------------------------- lounge, benches
def lounge_foot(fl, face, along, d, _variant=None):
    """The lounge group's footprint: chair, gap, table, gap, chair along the face; the table's depth across."""
    half = TABLE_HALF + CHAIR_GAP + CHAIR_DEPTH
    across = max(2 * TABLE_HALF, CHAIR_W)
    return _strip_poly(fl, face, along, -half, half, d, d + across)


def lounge(rows, fl, face, along, d, kw):
    n, c, t, _ = fl.faces()[face]
    across = max(2 * TABLE_HALF, CHAIR_W)
    mid = _add(_add(c, t, along), n, d + across / 2)
    body = dict(kw, flags="")
    rows.name(box_at(rows, mid, t, TABLE_HALF, TABLE_HALF, fl.z, fl.z + TABLE_H - SEAT_T, finish=FIN_BLACKSTONE,
                     **body), N["table"])
    rows.name(box_at(rows, mid, t, 2 * TABLE_HALF, 2 * TABLE_HALF, fl.z + TABLE_H - SEAT_T, fl.z + TABLE_H,
                     finish=FIN_OAK, **body), N["table"])
    seats = []
    r = TABLE_HALF + CHAIR_GAP + CHAIR_DEPTH / 2
    for sgn in (-1, 1):
        out = (t[0] * sgn, t[1] * sgn)
        toward = (-out[0], -out[1])
        p = _add(mid, out, r)
        rows.name(facing(rows, p, toward, CHAIR_W, CHAIR_DEPTH, fl.z, fl.z + SEAT_Z - SEAT_T, finish=FIN_WALNUT,
                         **body), N["chair"])
        sc = _add(p, toward, BACK_T / 2)
        seat = facing(rows, sc, toward, CHAIR_W, CHAIR_DEPTH - BACK_T, fl.z + SEAT_Z - SEAT_T, fl.z + SEAT_Z,
                      finish=FIN_LINEN, meta=kw["meta"], flags=SEAT, model=kw["model"])
        rows.name(seat, N["seat"])
        seats.append(dict(x=sc[0], y=sc[1], z=fl.z + SEAT_Z, yaw=_yaw_facing(toward), part=seat))
        bc = _add(p, out, (CHAIR_DEPTH - BACK_T) / 2)
        rows.name(facing(rows, bc, toward, CHAIR_W, BACK_T, fl.z + SEAT_Z - SEAT_T, fl.z + BACK_TOP_LOUNGE,
                         finish=FIN_LINEN, **body), N["chair"])
    order = dict(x=mid[0], y=mid[1], z=fl.z + TABLE_H, yaw=seats[0]["yaw"])
    return dict(orderPoint=order, seats=seats)


def sofa_frame(fl, face, along, d, radial):
    """(centre, a, b): a sofa group's centre (d out from the face to its near side), the axis its two sofas face each
    other along (along the face, or (radial) out from it) and their length axis."""
    n, c, t, _ = fl.faces()[face]
    a, b = (n, t) if radial else (t, n)
    span = 2 * (SOFA_D + SOFA_GAP) + SOFA_TABLE
    depth = span if radial else SOFA_LEN
    return _add(_add(c, t, along), n, d + depth / 2), a, b


def sofa_foot(fl, face, along, d, radial):
    o, a, b = sofa_frame(fl, face, along, d, radial)
    ha, hb = SOFA_TABLE / 2 + SOFA_GAP + SOFA_D, SOFA_LEN / 2
    return [_add(_add(o, a, sa * ha), b, sb * hb) for sa, sb in ((-1, -1), (1, -1), (1, 1), (-1, 1))]


def sofa_group(rows, fl, face, along, d, radial, kw):
    """A lounge sofa group (answer 79; Moonlight's lounge group, two-seat): a low oak table on a stone base and a sofa
    each side facing it (a walnut base, a linen Seat per sitter at SEAT_Z, a linen back to BACK_TOP_LOUNGE); returns
    its anchor {orderPoint, seats}."""
    o, a, b = sofa_frame(fl, face, along, d, radial)
    z = fl.z
    body = dict(kw, flags="")
    rows.name(box_at(rows, o, b, SOFA_TABLE / 2, SOFA_TABLE / 2, z, z + TABLE_H - SEAT_T, finish=FIN_BLACKSTONE,
                     **body), N["table"])
    rows.name(box_at(rows, o, b, SOFA_TABLE, SOFA_TABLE, z + TABLE_H - SEAT_T, z + TABLE_H, finish=FIN_OAK, **body),
              N["table"])
    seats = []
    for sgn in (-1, 1):
        out = (a[0] * sgn, a[1] * sgn)
        toward = (-out[0], -out[1])
        p = _add(o, out, SOFA_TABLE / 2 + SOFA_GAP + SOFA_D / 2)
        rows.name(facing(rows, p, toward, SOFA_LEN, SOFA_D, z, z + SEAT_Z - SEAT_T, finish=FIN_WALNUT, **body),
                  N["sofa"])
        for k in range(SOFA_SEATS):
            sc = _add(_add(p, toward, BACK_T / 2), b, -SOFA_LEN / 2 + (k + 0.5) * SEAT_PITCH)
            seat = facing(rows, sc, toward, SEAT_PITCH, SOFA_D - BACK_T, z + SEAT_Z - SEAT_T, z + SEAT_Z,
                          finish=FIN_LINEN, meta=kw["meta"], flags=SEAT, model=kw["model"])
            rows.name(seat, N["seat"])
            seats.append(dict(x=sc[0], y=sc[1], z=z + SEAT_Z, yaw=_yaw_facing(toward), part=seat))
        bc = _add(p, out, (SOFA_D - BACK_T) / 2)
        rows.name(facing(rows, bc, toward, SOFA_LEN, BACK_T, z + SEAT_Z - SEAT_T, z + BACK_TOP_LOUNGE,
                         finish=FIN_LINEN, **body), N["sofa"])
    order = dict(x=o[0], y=o[1], z=z + TABLE_H, yaw=seats[0]["yaw"])
    return dict(orderPoint=order, seats=seats)


def bench_frame(fl, face, along, d, radial):
    """A bench's centre, its length axis and the way its sitters face: along the face facing out (the view), or
    (radial) out from the face, facing away from the face's middle."""
    n, c, t, _ = fl.faces()[face]
    if not radial:
        return _add(_add(c, t, along), n, d + BENCH["d"] / 2), t, n
    side = 1.0 if along >= 0 else -1.0
    return _add(_add(c, t, along), n, d + BENCH["len"] / 2), n, (t[0] * side, t[1] * side)


def bench_foot(fl, face, along, d, radial):
    o, a, f = bench_frame(fl, face, along, d, radial)
    hl, hd = BENCH["len"] / 2, BENCH["d"] / 2
    return [_add(_add(o, a, sa * hl), f, sf * hd) for sa, sf in ((-1, -1), (1, -1), (1, 1), (-1, 1))]


def bench(rows, fl, face, along, d, radial, kw):
    """The garden's bench (granite legs, oak slats, Seats at SEAT_Z), as bench_frame places it."""
    o, a, f = bench_frame(fl, face, along, d, radial)
    zs = fl.z + SEAT_Z
    body = dict(kw, flags="")
    L, legw = BENCH["len"], BENCH["leg"]
    for x in (-L / 2 + legw, L / 2 - legw):
        rows.name(box_at(rows, _add(o, a, x), a, legw, BENCH["d"], fl.z, zs - SEAT_T, finish=FIN_STONE, **body),
                  N["bench_leg"])
    w = (BENCH["d"] - (BENCH["slats"] - 1) * BENCH["slat_gap"]) / BENCH["slats"]
    for k in range(BENCH["slats"]):
        dd = -BENCH["d"] / 2 + w / 2 + k * (w + BENCH["slat_gap"])
        rows.name(box_at(rows, _add(o, f, dd), a, L, w, zs - SEAT_T, zs, finish=FIN_OAK, **body), N["bench_slat"])
    m = int(L // SEAT_PITCH)
    step = L / m
    seats = []
    for k in range(m):
        p = _add(o, a, -L / 2 + (k + 0.5) * step)
        seat = facing(rows, p, f, step, BENCH["d"], zs - SEAT_T, zs, finish=FIN_INVISIBLE,
                      flags=SEAT + SR.FLAG_NO_SHADOW, **kw)
        rows.name(seat, N["seat"])
        seats.append(seat)
    return seats


def place(layout, fl, faces, foot_fn, variants, gaps):
    """The first spot (face, along, d, variant) on the faces in order where foot_fn's footprint fits (gaps: from the
    core, from the guards, kept from it after), the nearest the face's middle, its wall gap out from the core; None
    when none fits."""
    wall_gap, glass_gap, gap = gaps
    for face in faces:
        _, _, _, h = fl.faces()[face]
        depth = fl.depth(face)
        k_max = int((h + depth) / PLACE_STEP)
        for d in (wall_gap + i * PLACE_STEP for i in range(int(max(0.0, depth - wall_gap) / PLACE_STEP) + 1)):
            for k in range(k_max + 1):
                for along in ((0.0,) if k == 0 else (k * PLACE_STEP, -k * PLACE_STEP)):
                    for variant in variants:
                        foot = foot_fn(fl, face, along, d, variant)
                        if layout.fits(foot, wall_gap, glass_gap):
                            layout.add(foot, gap)
                            return face, along, d, variant
    return None


def chairs(rows, fl, layout, order_faces, gaps, meta):
    """An archive floor's lounge: one group of two lounge chairs (lounge()); its anchor."""
    spot = place(layout, fl, order_faces, lounge_foot, (None,), gaps)
    if spot is None:
        raise ValueError("seoul_towers_sky: %s has no room for its lounge group" % fl.key)
    return lounge(rows, fl, *spot[:3], meta("lounge", M_LOUNGE))


def sofas(rows, fl, layout, order_faces, meta):
    """A design floor's lounge (answer 79): up to SOFA_GROUPS' most sofa groups, an aisle (CLEAR_AISLE) off the core,
    the guards and each other, so each floats with room to pass behind; at least SOFA_GROUPS' fewest, else it raises.
    One anchor for the lounge: every group's seats, its order point on the first group's table."""
    groups = []
    for _ in range(SOFA_GROUPS[1]):
        spot = place(layout, fl, order_faces, sofa_foot, (False, True), (CLEAR_AISLE, CLEAR_AISLE, CLEAR_AISLE))
        if spot is None:
            break
        groups.append(sofa_group(rows, fl, *spot, meta("lounge", M_LOUNGE)))
    if len(groups) < SOFA_GROUPS[0]:
        raise ValueError("seoul_towers_sky: %s has room for %d sofa groups, short of %d" % (fl.key, len(groups),
                                                                                           SOFA_GROUPS[0]))
    if len(groups) < SOFA_GROUPS[1]:
        print("NOTE seoul_towers_sky: %s has room for %d of %d sofa groups" % (fl.key, len(groups), SOFA_GROUPS[1]))
    return dict(orderPoint=groups[0]["orderPoint"], seats=[s for g in groups for s in g["seats"]])
