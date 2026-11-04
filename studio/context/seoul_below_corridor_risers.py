#!/usr/bin/env python3
"""The riser wells and their vestibules (brief 42 answers 23, 43 to 48; s5's fit-out contract): the half of the
corridor module that builds every Riser record. seoul_below_corridor.py is the module the fit-out calls; its build runs
build_riser for each record and it re-exports this module's API. Pure Python 3, stdlib only; not run by Rojo (.py).
It imports seoul_below_corridor_base and s3's ladder_rows (seoul_production_compounds).

What it builds (each Riser record): the vestibule Room (kit.room_shell) with a cable cabinet, a junction box and a sign
naming the compound on its freest wall; the well's concrete walls round its clear w x d from z0 to z1, open at its foot
toward the vestibule, its floor and interior zone, and the ladder in the slot on the far wall: s3's ladder_rows from
ladder_points.

API
    build_riser(ctx, w, kit, d, ids, riser) -> None   one Riser record's rows (d: the corridor module's Dims; ids:
                                                      its Ids)
    riser_envelope(riser, d) -> (u0, u1, v0, v1, z0, z1)   in the well's frame (cx, cy, yaw; z absolute)
    ladder_slot(riser, d) -> dict           the far wall's inner face at its middle: {x, y, yaw (plan, the face's normal
                                            into the well), width, depth, z0, z1}
    ladder_points(ctx, riser, d) -> dict    s3's ladder_rows arguments: {stile_a, stile_b (each (a, b, w, h), a and b
                                            plan points (x, y, z)), rungs [(a, b)]}

The suite: python3 studio/context/tests/seoul_below_corridor_test.py
"""
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)
from seoul_below_corridor_base import (  # noqa: E402
    CAB_DOOR_T, COMPOUND_EN, COMPOUND_KO, FLAG_DECOR, FLAG_STRUCT, HANDLE, HANDLE_L, MODEL_SEP, OPENING_MARGIN,
    ROLE_SHAFT, ROOM_SIDES, SIGN_OVER, _add, _len, _nearest_free, _rot, _sub, _warn,
)
from seoul_production_compounds import ladder_rows  # noqa: E402 (s3's ladder: stiles and rungs as rows)

# riser well and vestibule
LADDER_SLOT_D_M = 0.75          # metres: the ladder slot's depth off the far wall (a ladder's stand-off and a climber)
LADDER_W_M = 0.45               # metres: the ladder's width between its stiles' centres (a fixed steel ladder)
LADDER_OFF_M = 0.2              # metres: its rungs' axis off the wall face (a toe's room behind each rung)
LADDER_STILE_W_M = 0.06         # metres: a stile's flat bar, across the ladder
LADDER_STILE_H_M = 0.06         # metres: and out from the wall
LADDER_PITCH_M = 0.4            # metres: the archive's rung pitch (s3's ladder_rows)
CC_W, CC_D, CC_H = 3.0, 1.6, 7.0        # the cable cabinet (0.9 x 0.48 x 2.1 m), on a plinth
CC_PLINTH = 0.3                 # its plinth's height
CC_KICK = 0.15                  # the plinth's set-back under the body
CC_LEAF_GAP = 0.05              # the joint between its two door leaves
CC_VENT_H = 0.8                 # the vent grille's height at the top of each leaf
JB_W, JB_H, JB_D = 1.6, 2.0, 0.6        # the junction box (0.48 x 0.6 x 0.18 m)
JB_Z = 4.0                      # its bottom over the floor
JB_GAP = 1.0                    # between the cabinet and the junction box
CONDUIT_D = 0.3                 # the conduits from the junction box up to the ceiling


# ---------------------------------------------------------------------------------------------------- risers
def _facing(dx, dy, w, d):
    """The side ("u+", "u-", "v+", "v-") of a w x d rect facing the direction (dx, dy) in its frame."""
    if abs(dx) / w >= abs(dy) / d:
        return "u+" if dx > 0 else "u-"
    return "v+" if dy > 0 else "v-"


def _well_open_side(riser):
    wl, room = riser["well"], riser["vestibule"]
    p = _rot(_sub((room["cx"], room["cy"]), (wl["cx"], wl["cy"])), -wl["yaw"])
    return _facing(p[0], p[1], wl["w"], wl["d"])


def riser_envelope(riser, d):
    """(u0, u1, v0, v1, z0, z1) of the well's parts in its frame: its walls, its slab."""
    wl = riser["well"]
    hu, hv = wl["w"] / 2 + d.t, wl["d"] / 2 + d.t
    return (-hu, hu, -hv, hv, wl["z0"] - d.finish_t - d.slab_t, wl["z1"])


def ladder_slot(riser, d):
    """Where the well's ladder stands: the far wall's inner face (opposite the open side), at its middle."""
    wl = riser["well"]
    side = _well_open_side(riser)
    sgn = 1 if side[1] == "+" else -1
    if side[0] == "u":
        face, normal, width = (-sgn * wl["w"] / 2, 0.0), (sgn, 0.0), wl["d"]
    else:
        face, normal, width = (0.0, -sgn * wl["d"] / 2), (0.0, sgn), wl["w"]
    p = _add((wl["cx"], wl["cy"]), _rot(face, wl["yaw"]))
    n = _rot(normal, wl["yaw"])
    return {"x": p[0], "y": p[1], "yaw": math.degrees(math.atan2(n[1], n[0])), "width": width,
            "depth": d.studs(LADDER_SLOT_D_M), "z0": wl["z0"], "z1": wl["z1"]}


def ladder_points(ctx, riser, d):
    """s3's ladder_rows arguments for the riser's ladder: two stiles (a, b, w, h) on the slot's face from the
    well's foot to its top, and a rung every LADDER_PITCH_M between them, LADDER_OFF_M off the wall face."""
    slot = ladder_slot(riser, d)
    n = (math.cos(math.radians(slot["yaw"])), math.sin(math.radians(slot["yaw"])))
    along = (-n[1], n[0])
    off, half = ctx.studs(LADDER_OFF_M), ctx.studs(LADDER_W_M) / 2
    base = _add((slot["x"], slot["y"]), n, off)
    sw, sh = ctx.studs(LADDER_STILE_W_M), ctx.studs(LADDER_STILE_H_M)
    z0, z1 = slot["z0"], slot["z1"]
    stiles = []
    for k in (-1, 1):
        p = _add(base, along, k * half)
        stiles.append(((p[0], p[1], z0), (p[0], p[1], z1), sw, sh))
    pitch = ctx.studs(LADDER_PITCH_M)
    a, b = _add(base, along, -half + sw / 2), _add(base, along, half - sw / 2)
    rungs = []
    z = z0 + pitch
    while z < z1 - pitch / 2:
        rungs.append(((a[0], a[1], z), (b[0], b[1], z)))
        z += pitch
    return {"stile_a": stiles[0], "stile_b": stiles[1], "rungs": rungs}


def _well(ctx, w, kit, d, ids, riser, m):
    """The well: its slab and floor, four board-formed walls round its clear w x d (the v walls past the corners,
    the u walls between them), open at its foot toward the vestibule as high as the vestibule's ceiling; its zone."""
    wl, room = riser["well"], riser["vestibule"]
    f = kit.Frame(wl["cx"], wl["cy"], 0.0, wl["yaw"])
    hu, hv = wl["w"] / 2, wl["d"] / 2
    found = None
    for obj in ctx.role(ROLE_SHAFT):
        (x, y, _), _, _ = ctx.box(obj)
        if _len(_sub((x, y), (wl["cx"], wl["cy"]))) <= min(hu, hv):
            found = obj["id"]
    meta = ids.either(found, "riser_well", "riser_well", riser["vestibule"]["name"])
    zf = wl["z0"] - d.finish_t
    f.box(w, 0.0, 0.0, zf - d.slab_t, 2 * (hu + d.t), 2 * (hv + d.t), d.slab_t, finish=d.fin["slab"], model=m,
          flags=FLAG_STRUCT, meta=meta)
    f.box(w, 0.0, 0.0, zf, 2 * hu, 2 * hv, d.finish_t, finish=d.fin["slab"], model=m, flags=FLAG_STRUCT, meta=meta)
    side = _well_open_side(riser)
    walls = {
        "v+": (-hu - d.t, hv + d.t / 2, hu + d.t, hv + d.t / 2, 2 * hu),
        "v-": (-hu - d.t, -hv - d.t / 2, hu + d.t, -hv - d.t / 2, 2 * hu),
        "u+": (hu + d.t / 2, -hv, hu + d.t / 2, hv, 2 * hv),
        "u-": (-hu - d.t / 2, -hv, -hu - d.t / 2, hv, 2 * hv),
    }
    for s, (u0, v0, u1, v1, clear) in walls.items():
        length = _len((u1 - u0, v1 - v0))
        ops = [(length / 2, clear, room["h"] + d.finish_t)] if s == side else []
        kit.wall(w, f, u0, v0, u1, v1, zf, wl["z1"] - zf, d.t, finish=d.fin["wall"], model=m, openings=ops,
                 meta=meta, bands=True, face=(d.finish_t, wl["z1"] - zf))
    kit.interior_zone(w, f, -hu, -hv, hu, hv, wl["z0"], wl["z1"], model=m, meta=meta)


def _vestibule(w, kit, d, ids, riser, m):
    """The vestibule's shell (kit.room_shell) and its fit on the freest wall away from the well."""
    room = riser["vestibule"]
    shell = kit.room_shell(w, room, model=m, meta=ids.house("vestibule", "room", room["name"]))
    wl = riser["well"]
    p = _rot(_sub((wl["cx"], wl["cy"]), (room["cx"], room["cy"])), -room["yaw"])
    well_side = _facing(p[0], p[1], room["w"], room["d"])
    need = CC_W + JB_GAP + JB_W
    for side in ROOM_SIDES:
        if side == well_side or side in room.get("omit", ()):
            continue
        face = shell["faces"][side]
        lo, hi = sorted((face["a"][0], face["b"][0]) if side[0] == "v" else (face["a"][1], face["b"][1]))
        blocked = [(s0 - OPENING_MARGIN, s1 + OPENING_MARGIN) for s0, s1 in face["doors"]]
        x = _nearest_free((lo + hi) / 2, blocked, lo + OPENING_MARGIN, hi - OPENING_MARGIN, need / 2)
        if x is not None:
            _vestibule_fit(w, kit, d, ids, riser, shell, side, x)
            return
    _warn("vestibule %s: no free wall for its cable cabinet; none built" % room["name"])


def _vestibule_fit(w, kit, d, ids, riser, shell, side, x):
    """A floor-standing cable cabinet (plinth, body, two leaves with vents and handles), a junction box beside it with
    two conduits to the ceiling, the compound's sign over the cabinet; all `off` out from the face."""
    room, f, fin = riser["vestibule"], shell["frame"], d.fin
    face = shell["faces"][side]
    meta = ids.house("riser_fit", "cable_cabinet", room["name"])
    m = w.model("%s%sfit" % (room["name"], MODEL_SEP))
    line = (face["a"][1] if side[0] == "v" else face["a"][0])  # the face's v (v walls) or u (u walls)
    into = math.copysign(1.0, -line)                              # toward the room's middle
    base = line + into * face["off"]

    def box(s, depth0, depth, z0, along, sz, finish, flags=""):
        c = base + into * (depth0 + depth / 2)
        u, v = (s, c) if side[0] == "v" else (c, s)
        su, sv = (along, depth) if side[0] == "v" else (depth, along)
        f.box(w, u, v, z0, su, sv, sz, finish=finish, model=m, flags=flags, meta=meta)

    cc = x - (JB_GAP + JB_W) / 2
    box(cc, CC_KICK, CC_D - 2 * CC_KICK - CAB_DOOR_T, 0.0, CC_W - 2 * CC_KICK, CC_PLINTH, fin["black"])
    box(cc, 0.0, CC_D - CAB_DOOR_T, CC_PLINTH, CC_W, CC_H - CC_PLINTH, fin["hood"])
    leaf = (CC_W - CC_LEAF_GAP) / 2
    for k in (-1, 1):
        s = cc + k * (leaf + CC_LEAF_GAP) / 2
        box(s, CC_D - CAB_DOOR_T, CAB_DOOR_T, CC_PLINTH, leaf, CC_H - CC_PLINTH - CC_VENT_H, fin["hood"], FLAG_DECOR)
        box(s, CC_D - CAB_DOOR_T, CAB_DOOR_T, CC_H - CC_VENT_H, leaf, CC_VENT_H, fin["grate"], FLAG_DECOR)
        box(cc + k * (CC_LEAF_GAP / 2 + HANDLE), CC_D, HANDLE, (CC_H - HANDLE_L) / 2, HANDLE, HANDLE_L, fin["steel"],
            FLAG_DECOR)
    jb = x + (CC_W + JB_GAP) / 2
    box(jb, 0.0, JB_D, JB_Z, JB_W, JB_H, fin["steel"])
    c = base + into * JB_D / 2
    for k in (-1, 1):
        u, v = (jb + k * JB_W / 4, c) if side[0] == "v" else (c, jb + k * JB_W / 4)
        f.vcyl(w, u, v, JB_Z + JB_H, room["h"], CONDUIT_D, finish=fin["steel"], model=m, flags=FLAG_DECOR, meta=meta)
    ref = base - into * face["off"]
    u, v = (x, ref) if side[0] == "v" else (ref, x)
    cpd = riser["compound"]
    kit.sign(w, f, u, v, CC_H + SIGN_OVER + d.sign_ph, face["inward"], COMPOUND_KO % cpd, COMPOUND_EN % cpd,
             model=m, off=d.fit_off, meta=meta)


def build_riser(ctx, w, kit, d, ids, riser):
    """The riser's well (its own model, with s3's ladder in its slot) and its vestibule (the room's model, its fit in a
    third)."""
    m_well = w.model("%s%swell" % (riser["vestibule"]["name"], MODEL_SEP))
    _well(ctx, w, kit, d, ids, riser, m_well)
    pts = ladder_points(ctx, riser, d)   # s3's ladder (seoul_production_compounds) in the slot on the far wall
    ladder_rows(w, pts["stile_a"], pts["stile_b"], pts["rungs"], finish=d.fin["steel"], model=m_well,
                meta=ids.house("riser_ladder", "ladder", riser["vestibule"]["name"]))
    m_room = w.model(riser["vestibule"]["name"])
    _vestibule(w, kit, d, ids, riser, m_room)
