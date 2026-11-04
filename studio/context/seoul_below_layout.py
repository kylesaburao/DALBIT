"""Seoul 2100 (brief 42), s5's Below section: the service layout steps, the whole layout and its plan records.

The podium stairs and service lifts, show control, the north-east service entrance, the dock with its ramp and the goods
lift, level 2, the structure (perimeter footing, columns) and drainage; `layout(ctx)` runs every step (these and
seoul_below_routes') in order and caches the Layout on ctx; the Exporter and the record functions turn the local frame
into the plan records of the Below table (the contract's Room, Corridor, Stair, Lift, Pit shapes); `spaces(L)` lists
every space with its walls for the footing and the checks. seoul_below.py is the entry.
"""
import math
import sys
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))   # the sibling seoul_below_* modules
from seoul_below_base import (  # noqa: E402
    DOOR_H, DOOR_LIFT, GOODS_PLAZA, LIFT_IDS, AISLE, APRON, BAYS, BAY_W, BOH, CEILING_GAP, CHOICES, CHORD_DEG, COL,
    DOCK_D, DOCK_H, DRAIN_FALL, DRAIN_W, EST, FINISH_T, GALLERY_GAP, GRID, IMPLEMENTED, L12_STAIRS, LIFT_DOOR, LOBBY,
    M_PER_STUD, NE_SERVICE, PIT_SIDES, PLANT_L2, PODIUM_SIDE, PRIMARY, RAMP_DRAIN_W, RAMP_HEAD, RAMP_SLOPE, RAMP_W,
    SERVICE_SHAFT, SHOW_CONTROL, SLAB_SPAN, SLAB_T, STAIR_RISER, STAIR_TREAD, STOP_NAMES, SUMP, SVC_SHAFT,
    TELEPORT_STOPS, WIDE, Layout, add, angle_gap, at, box_poly, corridor, cpoly, dirv, door_to_corridor, grow, heading,
    inside_convex, level_table, level_z, open_corridor, ring_reach, patch, project, rect_poly, room, room_on, rpoly,
    seg_poly, side_point, side_yaw, _others,
)
from seoul_below_routes import (  # noqa: E402
    add_lift, beside_corridors, concourse_stairs, galleries, gallery_rooms, l12_stairs, ring_opening, risers, stage,
    switchback,
)
from seoul_below_stair import KEY_HEAD  # noqa: E402


# ---- the podium stairs, service lifts, show control and the north-east service entrance ----------------------------
def podium_box(L, key):
    g = L.gallery[key]
    return min(L.O["podium"], key=lambda p: abs(angle_gap(heading((0, 0), p["c"]), g["axis"])))


def podium(L, key):
    """At r 100 to 110 m (s4): a back-of-house switchback on PODIUM_SIDE whose head lies inside the podium gallery
    against its side wall (its foot's run reaching on past r 110 m below), and on the other side the service lift."""
    O, H = L.O, L.H
    g = L.gallery[key]
    pod = podium_box(L, key)
    r0 = O["podium_r"][0]
    side = PODIUM_SIDE[key]
    t_out = min(pod["w"], pod["d"]) / 2 - L.RWT        # inside s4's side wall (a wall of my thickness assumed)
    t_in = g["width"] / 2 + L.WT                        # on the gallery's wall: one wall between them, the gallery's
    width = (t_out - t_in - L.RWT) / 2                  # the flights take the rest (each at least BOH)
    if width < BOH:
        raise ValueError(f"seoul_below: podium stair {key}'s flights {width:.2f} wide, under BOH")
    st, k = switchback(L, f"Podium stair {key}", g, side, r0, 1, t_in, t_out, H["L1"], 0.0, width, n_low=12)
    st["well"]["z1"] = 0.0
    beside_corridors(L, st, side, (g,))
    head = rect_poly(k["P"]((r0 + k["top_s"]) / 2, (t_in + t_out) / 2), g["yaw"], k["top_s"] - r0, t_out - t_in)
    L.heads.append(dict(name=f"Podium stair {key}", owner="s4", poly=head, z=0.0, limit=f"podium {key}"))
    L.solids.append((st["name"], grow(box_poly(st["well"]), L.RWT), H["L1Slab"], 0.0, "stair"))
    s_d = k["s_near"] - width / 2
    wall = k["P"](s_d, g["width"] / 2 + L.WT)
    open_corridor(g, wall, width, st["name"])
    patch(L, k["P"](s_d, g["width"] / 2 + L.WT / 2), g["yaw"] + 90 * side, width, 2 * L.WT, "L1", st["name"],
          g["name"])
    foot = k["P"](s_d, t_in + width / 2)
    L.floors.append((f"{st['name']} foot", rect_poly(foot, g["yaw"], width, width), "L1", "aisle"))
    L.arrivals.append((f"{st['name']} foot", foot, "L1", "aisle"))
    service_lift(L, key, g, -side, pod)


def service_lift(L, key, g, side, pod):
    """The service lift on the gallery's other side: an axis-aligned shaft (b3: its door faces plan +x or -x, archive
    +v or -v) inside the podium's footprint, its lobby in front of the door with the podium landing over it at r 100
    to 110 m. Beside A (on the archive's axes) the lobby abuts the gallery; beside B and C a passage runs on along -v
    from the lobby's far side to the gallery's wall."""
    O, H = L.O, L.H
    across, deep = SVC_SHAFT
    oa, od = across + 2 * L.RWT, deep + 2 * L.RWT              # the shaft's outer envelope
    inside = grow(box_poly(pod), -L.RWT)
    toward = dirv(g["yaw"] - 90 * side)
    along = abs(toward[1]) < 0.5                               # the gallery runs along v (A)
    door_yaw = 90.0 if along or toward[1] > 0 else -90.0
    wall_t = g["width"] / 2 + L.WT
    ld = LOBBY if along else BOH          # beside B and C a back-of-house door's depth, so it fits the podium's band
    best = None
    # plain floats (numpy's would reach the plan's records)
    for s_c in (float(v) for v in np.arange(O["podium_r"][0], O["podium_r"][1], GRID)):
        if along:
            t_list = [wall_t + oa / 2]
        else:
            # nearest the gallery first
            t_list = [float(v) for v in np.arange(wall_t, min(pod["w"], pod["d"]) / 2 + od + ld, GRID)]
        for t_c in t_list:
            c = at(g["o"], g["yaw"], s_c, side * t_c)
            lobby_c = at(c, door_yaw, od / 2 + ld / 2, 0)
            lobby = rect_poly(lobby_c, 0, oa, ld)
            pieces = rect_poly(c, 0, oa, od) + grow(lobby, L.RWT)
            r_s = [project(p, g["o"], g["yaw"])[0] for p in lobby]
            t_min = min(side * project(p, g["o"], g["yaw"])[1] for p in pieces)
            need = (rect_poly(c, 0, oa, od) if along else []) + lobby
            if (all(inside_convex(p, inside) for p in need) and min(r_s) >= O["podium_r"][0]
                    and max(r_s) <= O["podium_r"][1] and (along or t_min >= wall_t + GRID)):
                best = (c, lobby_c)
                break
        if best is not None:
            break
    if best is None:
        L.notes.append(f"service lift {key}: no axis-aligned place inside the podium with its landing at r 100-110 m")
        return
    c, lobby_c = best
    omit = ["v-" if door_yaw > 0 else "v+"]
    if along:
        omit.append("u+" if toward[0] > 0 else "u-")         # the gallery's wall is its side there
    lob = room(L, f"Service lift lobby {key}", "lobby", "L1", lobby_c, 0.0, oa, ld, omit=omit)
    if along:
        sname = omit[1]
        p = side_point(lob, sname, 0.0)
        lob["doors"].append(dict(side=sname, s=0.0, width=BOH, to=g["name"]))
        open_corridor(g, p, BOH, lob["name"])
        patch(L, at(p, side_yaw(lob, sname), L.WT / 2, 0), side_yaw(lob, sname), BOH, L.WT, "L1", lob["name"], g["name"])
        lob["on"] = g["name"]
    else:
        start = at(lobby_c, -90.0 if door_yaw > 0 else 90.0, -ld / 2 - L.RWT, 0)
        pd_yaw = heading(lobby_c, start)
        s_st, t_st = project(start, g["o"], g["yaw"])
        rate = dirv(pd_yaw)[0] * dirv(g["yaw"] + 90)[0] + dirv(pd_yaw)[1] * dirv(g["yaw"] + 90)[1]
        end = add(start, dirv(pd_yaw), (side * wall_t - t_st) / rate)
        slant = 1 / abs(rate)
        pas = corridor(L, f"Service lift passage {key}", start, end, BOH, "L1", "aisle")
        sname = "v-" if door_yaw > 0 else "v+"
        lob["doors"].append(dict(side=sname, s=0.0, width=BOH, to=pas["name"]))
        open_corridor(pas, start, BOH, lob["name"])
        patch(L, at(start, pd_yaw, -L.RWT / 2, 0), pd_yaw, BOH, L.RWT, "L1", lob["name"], pas["name"])
        open_corridor(g, end, BOH * slant, pas["name"])
        open_corridor(pas, end, BOH, g["name"])
        patch(L, end, pd_yaw, BOH, 2 * L.WT * slant + BOH, "L1", pas["name"], g["name"])
    front = at(c, door_yaw, od / 2 + LIFT_DOOR, 0)
    add_lift(L, key, c, across, deep, door_yaw, [("SERVICE", H["L1"], lob["name"], False, None),
                                                ("PODIUM", L.O["street"], None, True, None)])
    L.lifts[-1]["top_z"] = O["podium_ceiling"][pod["id"]] - CEILING_GAP   # s4: the shaft closes the gallery's envelope
    L.targets.append((f"service lift {key} door", front, "L1", "aisle"))
    landing = rect_poly(lobby_c, 0, oa, ld)
    shaft = rect_poly(c, 0, oa, od)
    L.heads.append(dict(name=f"Service lift {key} landing", owner="s4", poly=landing, z=L.O["street"],
                        limit=f"podium {key}"))
    in_pod = all(inside_convex(p, inside) for p in shaft)
    L.heads.append(dict(name=SERVICE_SHAFT % key, owner="s4" if in_pod else "s1", poly=shaft, z=L.O["street"],
                        limit=f"podium footprint {key}" if in_pod else "plaza"))
    L.solids.append((SERVICE_SHAFT % key, shaft, H["L1Slab"], L.O["street"], "shaft"))
    L.obstacles.append((f"service lift {key} shaft", shaft, "L1"))
    L.lobby_end[key] = max(project(p, g["o"], g["yaw"])[0] for p in grow(landing, L.RWT) + shaft)


def show_control(L):
    """Show control on A's left from past the service lift's lobby to the gallery's end, under NEEDLE's podium: turned
    so a short wall (its u- side) is on the gallery, the door there, the long walls free for the screen wall."""
    g = L.gallery["A"]
    side = SHOW_CONTROL["side"]
    s0 = L.lobby_end.get("A", L.O["podium_r"][0]) + L.RWT
    length, depth = SHOW_CONTROL["length"], SHOW_CONTROL["depth"]
    t0 = g["width"] / 2 + L.WT
    c = at(g["o"], g["yaw"], s0 + length / 2, side * (t0 + depth / 2))
    sc = room(L, "Show control", "show_control", "L1", c, g["yaw"] + 90 * side, depth, length, omit=("u-",))
    sc["on"] = g["name"]
    door_to_corridor(L, sc, "u-", 0.0, BOH, g)
    end = s0 + length + L.RWT
    face = math.dist(g["o"], g["b"]) + L.WT
    if end > face + 1e-6:
        L.notes.append(f"show control: its end wall reaches r {end:.1f}, past the foundation's face {face:.1f}")
    L.notes.append(f"show control centred at r {s0 + length / 2:.1f} studs (the archive point "
                   f"{L.ctx.studs(L.ctx.objects['operations.show_control_center.001']['geometry']['position_m'][1]):.1f})")


def ne_service(L):
    """The north-east service entrance: a back-of-house switchback beyond A's podium side wall (its head on the plaza,
    s1's), its foot reached from A by a passage at L1."""
    O, H = L.O, L.H
    g = L.gallery["A"]
    pod = podium_box(L, "A")
    side = NE_SERVICE["side"]
    t_in = min(pod["w"], pod["d"]) / 2 + GALLERY_GAP + L.RWT     # its wall a kerb's width clear of the gallery
    t_out = t_in + 2 * BOH + L.RWT
    n = math.ceil((0.0 - H["L1"]) / STAIR_RISER - 1e-9)
    land, run1 = BOH, (12 - 1) * STAIR_TREAD
    near = [grow(box_poly(f), L.RWT) for f in O["footings"]
            if abs(angle_gap(heading((0, 0), f["c"]), g["axis"])) < 30 and project(f["c"], g["o"], g["yaw"])[1] * side > 0]
    s0 = max([NE_SERVICE["s0"]] + [max(project(q, g["o"], g["yaw"])[0] for q in poly) + L.RWT for poly in near])
    s_far = s0 + 2 * land + run1
    st, k = switchback(L, "North-east service stair", g, side, s_far, -1, t_in, t_out, H["L1"], 0.0, BOH, n_low=12)
    st["well"]["z1"] = 0.0
    head = rect_poly(k["P"]((s_far + k["top_s"]) / 2, (t_in + t_out) / 2), g["yaw"], abs(s_far - k["top_s"]),
                     t_out - t_in)
    L.heads.append(dict(name="North-east service stair", owner="s1", poly=head, z=0.0, limit="plaza"))
    L.solids.append((st["name"], grow(box_poly(st["well"]), L.RWT), H["L1Slab"], 0.0, "stair"))
    s_p = k["s_near"] + BOH / 2
    a = k["P"](s_p, g["width"] / 2 + L.WT)
    b = k["P"](s_p, t_in - L.RWT)          # on the well wall's outer face: the well's opening carries it in
    pas = corridor(L, "North-east service passage", a, b, BOH, "L1", "aisle")
    open_corridor(g, a, BOH, pas["name"])
    open_corridor(pas, a, BOH, g["name"])
    patch(L, a, pas["yaw"], BOH, 2 * L.WT, "L1", g["name"], pas["name"])
    open_corridor(pas, b, BOH, st["name"])
    patch(L, b, pas["yaw"], BOH, 2 * L.RWT, "L1", pas["name"], st["name"])
    well = st["well"]
    st["well"]["openings"] = [dict(side="v-" if side > 0 else "v+", s=project(b, well["c"], well["yaw"])[0],
                                   width=BOH, z=H["L1"], height=DOOR_H)]
    L.floors.append((f"{st['name']} foot", rect_poly(k["P"](s_p, t_in + BOH / 2), g["yaw"], BOH, BOH), "L1",
                     "aisle"))
    L.arrivals.append((f"{st['name']} foot", k["P"](s_p, t_in + BOH / 2), "L1", "aisle"))


# ---- the dock, its ramp and the goods lift --------------------------------------------------------------------------
def dock(L):
    """The dock hall on A's right between the +u megacolumn footing and the podium stair: a raised dock along the
    gallery (its top at L1) with BAYS bays on its edge, the apron a dock's height down, the goods lift past the hall's
    end opening onto the platform, outside the podium's footprint, and the truck ramp from the hall's portal up to the
    yard, running +u."""
    O, H = L.O, L.H
    g = L.gallery["A"]
    side = PODIUM_SIDE["A"]
    t0 = g["width"] / 2 + L.WT
    # the ramp's level foot is inside the hall: its portal wall, and the dock module's drain across the opening at the
    # apron's back; the ramp's slope runs from its head to the portal's outer face
    depth = DOCK_D + APRON - L.RWT
    near = [grow(box_poly(f), L.WT) for f in O["footings"]
            if abs(angle_gap(heading((0, 0), f["c"]), g["axis"])) < 30 and project(f["c"], g["o"], g["yaw"])[1] * side > 0]
    s_lo = max(max(project(p, g["o"], g["yaw"])[0] for p in poly) for poly in near) + L.WT
    s_hi = O["podium_r"][0] - 2 * L.RWT
    hall = room_on(L, g, side, s_lo, s_hi - s_lo, depth, "Dock hall", "dock", door_w=0)
    door_to_corridor(L, hall, "v-", 0.0, WIDE, g)
    hall["floor"] = H["L1"] - DOCK_H
    L.walk_skip.add(hall["name"])

    def P(s, t):
        return at(g["o"], g["yaw"], s, side * t)

    s_m = (s_lo + s_hi) / 2
    platform = dict(c=P(s_m, t0 + DOCK_D / 2), yaw=g["yaw"], w=s_hi - s_lo, d=DOCK_D, z0=H["L1"] - DOCK_H,
                    z1=H["L1"])
    L.floors.append(("dock platform", box_poly(platform), "L1", "aisle"))
    edge = t0 + DOCK_D
    bays = [dict(c=P(s_m + (k - (BAYS - 1) / 2) * BAY_W, edge), yaw=g["yaw"] - 90 * side, width=BAY_W)
            for k in range(BAYS)]
    # the goods lift on the dock, outside the podium's footprint, its door toward plan +x
    across, deep = SVC_SHAFT
    pod_half = min(podium_box(L, "A")["w"], podium_box(L, "A")["d"]) / 2
    # past the hall's podium-stair end, outside the podium's footprint: its door wall stands in the hall's end wall (a
    # lift landing there, DOOR_LIFT), its door toward plan -x onto the platform's end
    c = P(s_hi + L.RWT + deep / 2, pod_half + 2 * L.RWT + across / 2)
    door_yaw = -90.0
    front = at(c, door_yaw, deep / 2 + L.RWT + LIFT_DOOR, 0)
    hall_end = "u-" if project(c, hall["c"], hall["yaw"])[0] < 0 else "u+"
    hall["doors"].append(dict(side=hall_end, s=project(c, hall["c"], hall["yaw"])[1], width=across + 2 * L.RWT,
                              to=LIFT_IDS["goods"], kind=DOOR_LIFT))
    L.solids.append(("Goods lift shaft", grow(rect_poly(c, 0, across, deep), L.RWT), H["L2Slab"], O["street"],
                     "shaft"))
    L.obstacles.append(("goods lift shaft", grow(rect_poly(c, 0, across, deep), L.RWT), "L1"))
    L.goods = dict(c=c, door_yaw=door_yaw, across=across, deep=deep,
                   lobby_c=at(c, door_yaw, deep / 2 + L.RWT + LOBBY / 2, 0))
    # the ramp
    rise = O["street"] - (H["L1"] - DOCK_H)
    length = rise / RAMP_SLOPE
    s_r = float(round(s_m))          # the hall's middle on a whole stud (s1's road runs on its axis)
    foot = P(s_r, t0 + depth + L.RWT)
    head = P(s_r, t0 + depth + L.RWT + length)
    hall["omit"].append("v+")        # the ramp meets the hall square on that side: its portal
    ramp = dict(a=head, b=foot, width=RAMP_W, z_top=O["street"], z_bottom=H["L1"] - DOCK_H, drain_w=RAMP_DRAIN_W)
    ramp_poly = seg_poly(foot, head, RAMP_W)
    for sgn in (-1, 1):      # the ramp's width takes in its retaining walls
        L.retaining.append(dict(name=f"Ramp wall {'LR'[(sgn + 1) // 2]}",
                                a=at(foot, heading(foot, head), 0, sgn * (RAMP_W - L.RWT) / 2),
                                b=at(head, heading(foot, head), 0, sgn * (RAMP_W - L.RWT) / 2),
                                t=L.RWT, z0=H["L1"] - DOCK_H - SLAB_T, z1=O["street"]))
    L.solids.append(("Truck ramp", ramp_poly, H["L1"] - DOCK_H - SLAB_T, O["street"], "ramp"))
    L.heads.append(dict(name=RAMP_HEAD, owner="s1", poly=ramp_poly, z=O["street"], limit="plaza", walls_in=True))
    L.dock = dict(hall=hall, platform=platform, bays=bays, ramp=ramp)
    sump_c = P(s_r, t0 + depth - RAMP_DRAIN_W - SUMP["w"])     # in the apron, clear of the drain at its back
    L.sumps.append(dict(name="Dock sump", c=sump_c, level="L1", w=SUMP["w"],
                        z0=H["L1"] - DOCK_H - FINISH_T - SLAB_T - SUMP["depth"], z1=H["L1"] - DOCK_H))
    L.arrivals.append(("dock", P(s_m, t0 + AISLE), "L1", "aisle"))
    L.targets.append(("goods lift door", front, "L1", "aisle"))
    L.spots.append(("L1 dock", P(s_hi - AISLE - BAY_W / 2, t0 + DOCK_D / 2), H["L1"], g["yaw"] - 90 * side))


def goods_lift(L):
    """The goods lift's stops: the plaza beside the dock hall at the street (a head for s1), the dock at L1, and L2 (a
    lobby off A's L2 corridor by a passage)."""
    H = L.H
    gl, g2 = L.goods, L.l2["A"]
    c, door_yaw, across, deep = gl["c"], gl["door_yaw"], gl["across"], gl["deep"]
    front = at(c, door_yaw, deep / 2 + L.RWT + LIFT_DOOR, 0)
    lobby_c = gl["lobby_c"]
    lob = room(L, "Goods lift lobby L2", "lobby", "L2", lobby_c, 0.0, across, LOBBY,
               omit=("v-" if door_yaw > 0 else "v+",))      # the shaft's landing wall is that side
    under_dock = L.dock["hall"]["floor"] - FINISH_T - SLAB_T     # the apron's slab underside over it
    lob["top"] = under_dock
    side = 1 if project(lobby_c, g2["a"], g2["yaw"])[1] > 0 else -1
    s_l = project(lobby_c, g2["a"], g2["yaw"])[0]
    a = at(g2["a"], g2["yaw"], s_l, side * (g2["width"] / 2 + L.WT))
    b = at(lobby_c, g2["yaw"] + 90 * side, -(across / 2 + L.RWT), 0)    # the lobby wall's outer face
    b = at(g2["a"], g2["yaw"], s_l, project(b, g2["a"], g2["yaw"])[1])
    pas = corridor(L, "Goods lift passage L2", a, b, BOH, "L2", "aisle")
    pas["top"] = under_dock
    open_corridor(g2, a, BOH, pas["name"])
    open_corridor(pas, a, BOH, g2["name"])
    patch(L, a, pas["yaw"], BOH, 2 * L.WT, "L2", g2["name"], pas["name"])
    lob["doors"].append(dict(side="u+" if project(a, lobby_c, 0)[0] > 0 else "u-", s=0.0, width=BOH, to=pas["name"]))
    open_corridor(pas, b, BOH, lob["name"])
    patch(L, b, pas["yaw"], BOH, 2 * L.WT, "L2", pas["name"], lob["name"])
    add_lift(L, "goods", c, across, deep, door_yaw, [
        ("PLANT", H["L2"], lob["name"], False, at(c, door_yaw, deep / 2 + L.RWT + LIFT_DOOR, 0)),
        ("DOCK", H["L1"], None, False, front), ("PLAZA", L.O["street"], None, True, None)])
    L.arrivals.append(("goods lift L2", at(lobby_c, door_yaw, 0, 0), "L2", "aisle"))
    # one head over the shaft and its plaza landing in front of the door (s1's pavilion over them)
    reach = deep + L.RWT + LOBBY
    L.heads.append(dict(name=GOODS_PLAZA, owner="s1", poly=rect_poly(at(c, door_yaw, reach / 2 - deep / 2, 0),
                                                                      door_yaw, reach, across),
                        z=L.O["street"], limit="plaza"))
    L.solids.append(("Goods lift lobby L2", grow(rect_poly(lobby_c, 0, across, LOBBY), L.RWT), H["L2Slab"],
                     H["L2RoofTop"], "room"))


# ---- level 2 --------------------------------------------------------------------------------------------------------
def level2(L):
    """The compact level 2: corridors under A, B and C from the hub to their plant rooms (A's on to the goods lift)."""
    H = L.H
    hub = L.hub
    n = math.ceil((H["L1"] - H["L2"]) / STAIR_RISER - 1e-9)
    l12_len = 2 * PRIMARY + (n - n // 2 - 1) * STAIR_TREAD
    for key in ("A", "B", "C"):
        g = L.gallery[key]
        s0 = ring_reach(hub, g["axis"], 0.0, L.GW / 2 + L.WT)    # on the hub wall's outer face
        reach = [s + ln for name, kind, k, side, s, ln, dp in PLANT_L2 if k == key]
        if key in L12_STAIRS:
            reach.append(L12_STAIRS[key][1] + l12_len)
        if key == "A":
            reach.append(project(L.goods["lobby_c"], g["o"], g["yaw"])[0] + LOBBY / 2 + L.RWT)
        s1 = max(reach) + AISLE
        c2 = corridor(L, f"Level 2 {key}", at(hub["c"], g["axis"], s0, 0), at(hub["c"], g["axis"], s1, 0), L.GW, "L2",
                      "primary")
        c2["o"], c2["axis"] = hub["c"], g["axis"]
        if key == "A" and L.dock is not None:      # it runs under the dock hall's apron slab
            c2["top"] = L.dock["hall"]["floor"] - FINISH_T - SLAB_T
        L.l2[key] = c2
        ring_opening(L, hub, c2, "hub")
        L.targets.append((f"Level 2 {key} end", at(c2["b"], c2["yaw"], -AISLE, 0), "L2", "primary"))
    for name, kind, key, side, s0, length, depth in PLANT_L2:
        room_on(L, L.l2[key], side, s0, length, depth, name, kind, door_w=WIDE)


# ---- structure, drainage, zones -------------------------------------------------------------------------------------
def annulus_angles(poly, r0, r1):
    """The angles of a convex polygon's points inside the annulus r0..r1: its vertices there and its edges' crossings
    of both circles (exact)."""
    out = []
    n = len(poly)
    for i in range(n):
        a, b = poly[i], poly[(i + 1) % n]
        if r0 - 1e-6 <= math.hypot(*a) <= r1 + 1e-6:
            out.append(heading((0, 0), a))
        d = (b[0] - a[0], b[1] - a[1])
        A = d[0] ** 2 + d[1] ** 2
        B = 2 * (a[0] * d[0] + a[1] * d[1])
        for R in (r0, r1):
            C = a[0] ** 2 + a[1] ** 2 - R * R
            disc = B * B - 4 * A * C
            if disc < 0:
                continue
            for t in ((-B - math.sqrt(disc)) / (2 * A), (-B + math.sqrt(disc)) / (2 * A)):
                if 0 <= t <= 1:
                    out.append(heading((0, 0), add(a, d, t)))
    return out


def perimeter_footing(L):
    """site.perimeter_footing.001 (mine): ring segments (chords) breaking wherever one of my elements crosses its
    annulus; over each break a lintel from the element's top to the footing's top, under it a beam from the
    footing's bottom to the element's bottom, where there's room."""
    O = L.O
    f = O["perim"]
    breaks = []
    for name, poly, z0, z1, kind in L.solids + [(c["name"], grow(cpoly(c), L.WT), *level_z(L, c["level"])[:2], "c")
                                                for c in L.corridors] + [(n, grow(pl, t), z0, z1, "space") for
                                                                         n, pl, t, z0, z1, lv in spaces(L)]:
        if z1 <= f["z0"] or z0 >= f["z1"]:
            continue
        angs = annulus_angles(poly, f["r0"] * math.cos(math.radians(CHORD_DEG / 2)), f["r1"])
        if not angs:
            continue
        mid = angs[0]
        rel = [angle_gap(a, mid) for a in angs]
        breaks.append((mid + min(rel), mid + max(rel), name, z0, z1))
    breaks.sort()
    merged = []
    for b in breaks:
        if merged and angle_gap(b[0], merged[-1][1]) <= 0:
            m = merged[-1]
            merged[-1] = (m[0], max(m[1], b[1], key=lambda x: angle_gap(x, m[0])), m[2], min(m[3], b[3]),
                          max(m[4], b[4]))
        else:
            merged.append(b)
    breaks = merged
    for a0, a1, name, z0, z1 in breaks:
        r_mid = (f["r0"] + f["r1"]) / 2
        c = add((0, 0), dirv((a0 + a1) / 2), r_mid)
        span = 2 * math.radians((a1 - a0) / 2) * f["r1"]
        if z1 < f["z1"]:
            L.lintels.append(dict(name=f"Footing lintel over {name}", c=c, yaw=(a0 + a1) / 2 + 90, w=span,
                                  d=f["r1"] - f["r0"], z0=z1, z1=f["z1"]))
        if z0 > f["z0"]:
            L.lintels.append(dict(name=f"Footing beam under {name}", c=c, yaw=(a0 + a1) / 2 + 90, w=span,
                                  d=f["r1"] - f["r0"], z0=f["z0"], z1=z0))
    L.footing_breaks = breaks
    edges = [(b[1], b[0]) for b in breaks]          # (start of a solid run, end of it) round the ring
    runs = []
    for i, (start, _) in enumerate(edges):
        end = edges[(i + 1) % len(edges)][1] + (360 if i == len(edges) - 1 else 0)
        runs.append((start, end))
    for start, end in runs:
        n = max(1, math.ceil((end - start) / CHORD_DEG))
        for k in range(n):
            b0, b1 = start + (end - start) * k / n, start + (end - start) * (k + 1) / n
            p0, p1 = add((0, 0), dirv(b0), f["r0"]), add((0, 0), dirv(b1), f["r0"])
            q0, q1 = add((0, 0), dirv(b0), f["r1"]), add((0, 0), dirv(b1), f["r1"])
            L.footing.append(dict(a0=b0, a1=b1, poly=[p0, p1, q1, q0], z0=f["z0"], z1=f["z1"]))


def drainage(L):
    """A grated trench along each gallery's right wall falling to the pit (A, B, C, D), the pit's drain down to the
    hub sump, and each L2 corridor's trench falling to the hub; the dock's sump in the apron."""
    H = L.H
    for g in list(L.gallery.values()) + list(L.l2.values()):
        z = H["L1"] if g["level"] == "L1" else H["L2"]
        a = at(g["b"], g["yaw"], 0, -(g["width"] / 2 - DRAIN_W / 2))
        b = at(g["a"], g["yaw"], 0, -(g["width"] / 2 - DRAIN_W / 2))
        length = math.dist(a, b)
        L.drains.append(dict(name=f"Drain {g['name']}", a=a, b=b, width=DRAIN_W, z_high=z - FINISH_T - DRAIN_W,
                             z_low=z - FINISH_T - DRAIN_W - length * DRAIN_FALL, to="Hub sump"))


def columns(L):
    """A column grid in any room both of whose sides pass SLAB_SPAN (a room under it spans one way, wall to wall)."""
    for r in L.rooms:
        if min(r["w"], r["d"]) <= SLAB_SPAN:
            continue
        nu, nv = math.ceil(r["w"] / SLAB_SPAN), math.ceil(r["d"] / SLAB_SPAN)
        for i in range(1, nu):
            for j in range(1, nv):
                c = at(r["c"], r["yaw"], -r["w"] / 2 + r["w"] * i / nu, -r["d"] / 2 + r["d"] * j / nv)
                _, _, zf, h = level_z(L, r["level"])
                L.columns.append(dict(name=f"{r['name']} column {i}.{j}", c=c, w=COL, z0=r.get("floor", zf),
                                      z1=zf + h))
    for col in L.columns:
        L.obstacles.append((col["name"], rect_poly(col["c"], 0, col["w"], col["w"]), "L1"))


# ---- the layout ----------------------------------------------------------------------------------------------------
def layout(ctx):
    """The whole layout in the local frame, cached on ctx for the Production table it was made with (plate_openings
    runs before the sections, on the archive's shapes; section() after s3's)."""
    key = id(ctx.tables.get("Production"))
    cache = getattr(ctx, "_below_layout", None)
    if cache is not None and cache[0] == key:
        return cache[1]
    for k, v in CHOICES.items():
        if v not in IMPLEMENTED[k]:
            raise ValueError(f"seoul_below: CHOICES[{k!r}] = {v!r} isn't built (built: {IMPLEMENTED[k]})")
    O = _others(ctx)
    L = Layout(ctx, O, level_table(ctx, O))
    stage(L)
    galleries(L)
    risers(L)
    gallery_rooms(L)
    concourse_stairs(L)
    for key in ("A", "B", "C"):
        podium(L, key)
    show_control(L)
    ne_service(L)
    dock(L)
    level2(L)
    l12_stairs(L)
    goods_lift(L)
    perimeter_footing(L)
    drainage(L)
    columns(L)
    ctx._below_layout = (key, L)
    return L


# ---------------------------------------------------------------------------------------------------- export
class Exporter:
    """Local frame -> plan: points through ctx.xy, angles through ctx.yaw, sizes and heights unchanged."""

    def __init__(self, ctx):
        self.ctx = ctx

    def p(self, q):
        x, y = self.ctx.xy(q[0] * M_PER_STUD, q[1] * M_PER_STUD)
        return [x, y]

    def y(self, a):
        return self.ctx.yaw(a)

    def box(self, c, yaw, w, d, **extra):
        x, y = self.p(c)
        return dict(cx=x, cy=y, yaw=self.y(yaw), w=w, d=d, **extra)

    def poly(self, poly):
        return [self.p(q) for q in poly]

    def aabb(self, poly, name):
        pts = self.poly(poly)
        xs, ys = [q[0] for q in pts], [q[1] for q in pts]
        return dict(x0=min(xs), y0=min(ys), x1=max(xs), y1=max(ys), name=name)


def room_record(E, L, r):
    z = r.get("floor", level_z(L, r["level"])[2])
    top = r.get("top", L.H["RoofTop"] if r["level"] == "L1" else L.H["L2RoofTop"])
    return E.box(r["c"], r["yaw"], r["w"], r["d"], name=r["name"], kind=r["kind"], level=r["level"], z=z,
                 h=top - SLAB_T - FINISH_T - z, doors=[dict(d) for d in r["doors"]], omit=list(r["omit"]))


def corridor_record(E, L, c):
    z, h = level_z(L, c["level"])[2:]
    if "top" in c:
        h = c["top"] - L.H["CorridorSlab"] - FINISH_T - z
    return dict(name=c["name"], kind=c["kind"], level=c["level"], a=E.p(c["a"]), b=E.p(c["b"]),
                width=c["width"], z=z, h=h, openings=[dict(o) for o in c["openings"]], **{"class": c["cls"]})


def stair_record(E, st):
    rec = dict(name=st["name"], kind=st["kind"], level=st["level"], width=st["width"],
               flights=[dict(a=E.p(f["a"]), b=E.p(f["b"]), width=f["width"], z0=f["z0"], z1=f["z1"],
                             risers=f["risers"]) for f in st["flights"]],
               landings=[dict(E.box(ld["c"], ld["yaw"], ld["w"], ld["d"]), z=ld["z"]) for ld in st["landings"]],
               **{"class": st["cls"]})
    if st.get("well") is not None:
        w = st["well"]
        rec["well"] = E.box(w["c"], w["yaw"], w["w"], w["d"], z0=w["z0"], z1=w["z1"])
        for key in ("beside", "openings"):     # in the well's own frame: unchanged by the export's turn
            if w.get(key):
                rec["well"][key] = [dict(x) for x in w[key]]
    if st.get("core") is not None:
        c = st["core"]
        rec["core"] = E.box(c["c"], c["yaw"], c["w"], c["d"])
    if st.get(KEY_HEAD) is not None:
        rec[KEY_HEAD] = st[KEY_HEAD]
    if "arc" in st:
        rec["arc"] = list(st["arc"])
    return rec


def lift_record(E, L, lf, rooms):
    """A Lift record (the lifts module's): the shaft's outer envelope turned to its door, the car, the stops."""
    door = E.y(lf["door_yaw"])
    x, y = E.p(lf["c"])
    stops = []
    for key, z, lobby, head, staff in lf["stops"]:
        ko, en, label = STOP_NAMES[key]
        stop = dict(key=key, ko=ko, en=en, label=label, z=z, head=head)
        if lobby:                      # SeoulPlan holds no None: an absent lobby (or well, core) is None
            stop["lobby"] = rooms[lobby]
        if key in TELEPORT_STOPS and staff is not None:
            stop["staff"] = E.p(staff) + [z]
        stops.append(stop)
    rec = dict(id=lf["id"], shaft=dict(cx=x, cy=y, yaw=door, w=lf["deep"], d=lf["face"]),
               car=dict(w=lf["car"][0], d=lf["car"][1], h=lf["car"][2]), door_yaw=door,
               players_only=lf["players_only"], stops=stops)
    if "top_z" in lf:
        rec["top_z"] = lf["top_z"]
    return rec


def ring_record(E, ring, sides=PIT_SIDES):
    x, y = E.p(ring["c"])
    return dict(cx=x, cy=y, r=ring["r"], t=ring["t"], z0=ring["z0"], z1=ring["z1"], sides=sides,
                vertex_yaw=E.y(0.0), openings=[dict(yaw=E.y(o["yaw"]), width=o["width"], height=o["height"],
                                                   to=o["to"], offset=o["offset"], portal=dict(o["portal"]))
                                              for o in ring["openings"]])


def part_estimate(L):
    """A rough part count per kind from each element's size (EST's densities)."""
    est = dict(rooms=0, corridors=0, stairs=0, lifts=0, structure=0, drainage=0, zones=0, ramp=0)
    for r in L.rooms:
        est["rooms"] += EST["room_base"] + EST["room_per100"] * r["w"] * r["d"] / 100
    for c in L.corridors:
        est["corridors"] += EST["corridor_base"] + EST["corridor_per8"] * math.dist(c["a"], c["b"]) / 8
    for st in L.stairs:
        est["stairs"] += EST["stair_base"] + sum(EST["riser"] * f["risers"] for f in st["flights"]) + \
            EST["landing"] * len(st["landings"])
    for lf in L.lifts:
        est["lifts"] += EST["lift_base"] + EST["lift_stop"] * len(lf["stops"])
    est["structure"] = EST["footing"] * (len(L.footing) + len(L.lintels)) + EST["column"] * len(L.columns) + \
        EST["sump"] * len(L.sumps)
    est["drainage"] = sum(EST["drain_per8"] * math.dist(d["a"], d["b"]) / 8 for d in L.drains)
    est["zones"] = EST["zone"] * (len(L.rooms) + len(L.corridors) + len(L.stairs) + 2)
    if L.dock is not None:
        rp = L.dock["ramp"]
        est["ramp"] = EST["ramp_per8"] * math.dist(rp["a"], rp["b"]) / 8
    est = {k: int(round(v)) for k, v in est.items()}
    est["total"] = sum(est.values())
    return est


def lowest(L):
    zs = [z0 for _, _, z0, _, _ in L.solids] + [s["z0"] for s in L.sumps] + [L.H["L2Slab"]]
    return min(zs)

def zones(E, L):
    """One interior zone a space (answer 48's LiftHall entry): a room's or corridor's clear box, a stair well's, the
    pit's and the hub's bounding squares."""
    out = []
    for r in L.rooms:
        zf = r.get("floor", level_z(L, r["level"])[2])
        out.append(dict(E.box(r["c"], r["yaw"], r["w"], r["d"]), name=r["name"], z0=zf,
                        z1=level_z(L, r["level"])[2] + level_z(L, r["level"])[3], entry=CHOICES["interiors"]))
    for c in L.corridors:
        z, h = level_z(L, c["level"])[2:]
        mid = ((c["a"][0] + c["b"][0]) / 2, (c["a"][1] + c["b"][1]) / 2)
        out.append(dict(E.box(mid, c["yaw"], math.dist(c["a"], c["b"]), c["width"]), name=c["name"], z0=z, z1=z + h,
                        entry=CHOICES["interiors"]))
    for st in L.stairs:
        if st.get("well") is not None:
            w = st["well"]
            out.append(dict(E.box(w["c"], w["yaw"], w["w"], w["d"]), name=st["name"], z0=w["z0"], z1=w["z1"],
                            entry=CHOICES["interiors"]))
    for ring, nm in ((L.pit, "Stage pit"), (L.hub, "Hub")):
        r_in = min(math.dist(ring["c"], q) for q in ring["inner"])
        out.append(dict(E.box(ring["c"], 0.0, 2 * r_in, 2 * r_in), name=nm, z0=ring["z0"], z1=ring["z1"],
                        entry=CHOICES["interiors"]))
    return out


def spaces(L):
    """Every space as (name, clear poly, its wall's thickness, z0 slab bottom, z1 roof top, level)."""
    H = L.H
    out = []
    for r in L.rooms:
        zb, zt = level_z(L, r["level"])[:2]
        zt = r.get("top", zt)
        if r.get("floor") is not None:
            zb = r["floor"] - FINISH_T - SLAB_T
        out.append((r["name"], rpoly(r), L.RWT, zb, zt, r["level"]))
    for c in L.corridors:
        zb, zt = level_z(L, c["level"])[:2]
        out.append((c["name"], cpoly(c), L.WT, zb, c.get("top", zt), c["level"]))
    for st in L.stairs:
        if st.get("well") is not None:
            w = st["well"]
            out.append((st["name"], box_poly(w), L.RWT, w["z0"] - FINISH_T - SLAB_T, w["z1"], st["level"]))
    for lf in L.lifts:
        zs = [s[1] for s in lf["stops"]]
        w, d = (lf["face"], lf["deep"]) if abs(lf["door_yaw"]) == 90 else (lf["deep"], lf["face"])
        out.append((lf["id"], rect_poly(lf["c"], 0, w - 2 * L.RWT, d - 2 * L.RWT), L.RWT, min(zs) - FINISH_T - SLAB_T,
                    max(zs) + lf["car"][2], "lift"))
    for rz in L.risers:
        w = rz["well"]
        out.append((f"Riser well T0{rz['compound']}", box_poly(w), L.WT, w["z0"] - FINISH_T - SLAB_T, w["z1"], "L1"))
    out.append(("pit", L.pit["inner"], L.pit["t"], H["L1Slab"], L.O["slab_under"], "L1"))
    out.append(("hub", L.hub["inner"], L.hub["t"], H["L2Slab"], H["L2RoofTop"], "L2"))
    return out
