"""Seoul 2100 (brief 42), s5's Below section: show control, the north-east service stair and the dock (seoul_below.py is
the entry; seoul_below_layout runs these steps after the raft slots).

Each is found by a search on gallery A's frame (s along its axis, t to its side), so it follows the towers' footprints
(ctx.footprints(), through seoul_below_base's adapter) and keeps clear of everything already placed
(seoul_below_clear.blocks, plus the L1<->L2 stairs' envelopes, which are placed later):
- show control (answer 23, under NEEDLE's lobby side): on A's left just outside NEEDLE's footprint, beside A's raft
  slot, its door on a short wall;
- the north-east service stair: a back-of-house switchback whose head is on the plaza (s1's), outside the drum, the
  district's SETBACK off every tower's footprint and a kerb off any tower gallery's, reached from A at L1 by a passage;
- the dock (answer 47, 78): a hall on A's right whose truck ramp runs on along its normal (+u, plan south) up to the
  yard, the hall, the ramp and the goods lift the SETBACK off every tower's footprint (the ramp, yard and road move,
  never NEEDLE), the ramp and the goods lift's plaza landing on the plaza; the hall abuts A when it can, else a
  passage joins them. The goods lift stands on the dock at the hall's far end along A, its door toward the pit.
A search that finds nothing leaves its element out and says so in the layout's notes (a FAIL line), naming it.
"""
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))   # the sibling seoul_below_* modules
from seoul_below_base import (  # noqa: E402
    AISLE, APRON, BAYS, BAY_W, BOH, COL, DOCK_D, DOCK_H, DOCK_LEN, DOCK_SIDE, FINISH_T, GALLERY_GAP, LIFT_DOOR,
    NE_SERVICE, RAMP_DRAIN_W, RAMP_HEAD, RAMP_SLOPE, RAMP_W, SETBACK, SHOW_CONTROL, SLAB_T,
    STAIR_TREAD, STEP, SUMP, SVC_SHAFT, WIDE, at, box_poly, corridor, door_to_corridor, grow, heading,
    open_corridor, patch, rect_poly, room, seg_poly,
)
from seoul_below_clear import (  # noqa: E402
    blocks, clear, frame_rect, gallery_gap, l12_reserve, on_plaza, towers_clear,
)
from seoul_below_routes import switchback  # noqa: E402
from seoul_below_slots import N_LOW  # noqa: E402

T_MAX = 400     # why: the farthest a passage runs out from gallery A (past a doubled tower's half width and setback)


def _a_limit(L):
    """How far along gallery A a side element may reach: the start of A's raft slot (else A's end)."""
    g = L.gallery["A"]
    slot = getattr(L, "slots", {}).get("A")
    return slot["face"] if slot is not None else math.dist(g["o"], g["b"])


# ---- show control ---------------------------------------------------------------------------------------------------
def show_control(L):
    """Show control on A's left, as near A's raft slot as it stands clear of NEEDLE's footprint and every block: its
    short wall (u-) on the gallery with the door, the long walls free for the screen wall."""
    g = L.gallery["A"]
    side = SHOW_CONTROL["side"]
    length, depth = SHOW_CONTROL["length"], SHOW_CONTROL["depth"]
    t0 = g["width"] / 2 + L.WT
    blk = blocks(L, "L1", skip=(g["name"],)) + l12_reserve(L)
    top = _a_limit(L)
    for k in range(int(top / STEP)):
        s1 = top - L.RWT - k * STEP
        c = at(g["o"], g["yaw"], s1 - length / 2, side * (t0 + depth / 2))
        env = grow(rect_poly(c, g["yaw"] + 90 * side, depth, length), L.RWT)
        if towers_clear(L, env, 0.0) and not clear(env, blk):
            sc = room(L, "Show control", "show_control", "L1", c, g["yaw"] + 90 * side, depth, length, omit=("u-",))
            sc["on"] = g["name"]
            door_to_corridor(L, sc, "u-", 0.0, BOH, g)
            L.notes.append(f"show control centred at r {s1 - length / 2:.1f} studs on A's left, beside A's raft slot "
                           f"(its face r {top:.1f})")
            return
    L.notes.append("show control: no place on A's left clear of NEEDLE's footprint; left out")


# ---- the north-east service stair -----------------------------------------------------------------------------------
def ne_service(L):
    """The north-east service stair (the module docstring): the nearest place out from A (then along it) where its
    head is on the plaza, SETBACK off the towers and GALLERY_GAP off their galleries, and its passage from A is clear."""
    g = L.gallery["A"]
    side = NE_SERVICE["side"]
    wall_t = g["width"] / 2 + L.WT
    run = 2 * BOH + (N_LOW - 1) * STAIR_TREAD
    top = _a_limit(L) - BOH
    blk = blocks(L, "L1", skip=(g["name"],)) + l12_reserve(L)
    for i in range(int((T_MAX - wall_t) / STEP)):
        t_in = wall_t + L.RWT + i * STEP
        t_out = t_in + 2 * BOH + L.RWT
        for j in range(int(top / STEP)):
            s_near = BOH + j * STEP
            s_p = s_near + BOH / 2
            if s_p + BOH / 2 > top:
                break
            if math.hypot(*at(g["o"], g["yaw"], s_near - L.RWT, side * (t_in - L.RWT))) < L.O["plaza_r"]:
                continue        # its corner nearest the stadium's centre is off the plaza
            env = frame_rect(g, s_near - L.RWT, s_near + run + L.RWT, side * (t_in - L.RWT), side * (t_out + L.RWT))
            if not on_plaza(L, env) or not towers_clear(L, env, SETBACK) or gallery_gap(L, env) < GALLERY_GAP:
                continue
            pas = frame_rect(g, s_p - BOH / 2 - L.WT, s_p + BOH / 2 + L.WT, side * wall_t, side * (t_in - L.RWT))
            if not towers_clear(L, pas, 0.0) or clear(env, blk) or clear(pas, blk):
                continue
            _build_ne(L, g, side, s_near, t_in, t_out, run)
            return
    L.notes.append("north-east service stair: no place on the plaza the SETBACK off the towers with a clear passage "
                   "from A; left out")


def _build_ne(L, g, side, s_near, t_in, t_out, run):
    O, H = L.O, L.H
    s_far = s_near + run
    st, k = switchback(L, "North-east service stair", g, side, s_far, -1, t_in, t_out, H["L1"], O["plaza_floor"], BOH,
                       n_low=N_LOW)
    st["well"]["z1"] = O["plaza_floor"]
    head = rect_poly(k["P"]((s_far + k["top_s"]) / 2, (t_in + t_out) / 2), g["yaw"], abs(s_far - k["top_s"]),
                     t_out - t_in)
    L.heads.append(dict(name="North-east service stair", owner="s1", poly=head, z=O["plaza_floor"], limit="plaza"))
    L.solids.append((st["name"], grow(box_poly(st["well"]), L.RWT), H["L1Slab"], O["plaza_floor"], "stair"))
    s_p = k["s_near"] + BOH / 2
    a = k["P"](s_p, g["width"] / 2 + L.WT)
    b = k["P"](s_p, t_in)
    pas = corridor(L, "North-east service passage", a, b, BOH, "L1", "aisle")
    open_corridor(g, a, BOH, pas["name"])
    open_corridor(pas, a, BOH, g["name"])
    patch(L, a, pas["yaw"], BOH, 2 * L.WT, "L1", g["name"], pas["name"])
    open_corridor(pas, b, BOH, st["name"])
    patch(L, b, pas["yaw"], BOH, 2 * L.WT, "L1", pas["name"], st["name"])
    L.floors.append((f"{st['name']} foot", rect_poly(k["P"](s_p, t_in + BOH / 2), g["yaw"], BOH, BOH), "L1", "aisle"))
    L.arrivals.append((f"{st['name']} foot", k["P"](s_p, t_in + BOH / 2), "L1", "aisle"))


# ---- the dock, its ramp and the goods lift --------------------------------------------------------------------------
def _goods_place(L, P, s_hi, t0):
    """The goods lift's centre on the dock at the hall's far end along A (s_hi, its clear end), its door toward the
    pit: the first t out from the hall's near wall where its shaft and plaza landing stand on the plaza, SETBACK off
    the towers and GALLERY_GAP off their galleries, on the platform; None if none."""
    across, deep = SVC_SHAFT
    s_c = s_hi - L.RWT - deep / 2
    for i in range(int(DOCK_D / STEP)):
        t_c = t0 + L.RWT + across / 2 + i * STEP
        if t_c + across / 2 + L.RWT > t0 + DOCK_D:
            return None
        c = P(s_c, t_c)
        shaft = grow(rect_poly(c, 0, across, deep), L.RWT)
        land = rect_poly(at(c, -90.0, deep / 2 + L.RWT + LIFT_DOOR, 0), 0, across, 2 * LIFT_DOOR)
        pieces = shaft + land
        if on_plaza(L, pieces) and towers_clear(L, shaft, SETBACK) and towers_clear(L, land, SETBACK) and \
                gallery_gap(L, shaft) >= GALLERY_GAP and gallery_gap(L, land) >= GALLERY_GAP:
            return c
    return None


def dock(L):
    """The dock hall, its ramp and the goods lift (the module docstring): the nearest place out from A, then the
    farthest along it short of A's raft slot, where they all fit."""
    O, H = L.O, L.H
    g = L.gallery["A"]
    side = DOCK_SIDE
    wall_t = g["width"] / 2 + L.WT
    flat = L.RWT + RAMP_DRAIN_W      # the ramp's level foot: the hall's portal wall and the dock module's drain
    depth = DOCK_D + APRON - flat
    length = (O["street"] - (H["L1"] - DOCK_H)) / RAMP_SLOPE + flat
    top = _a_limit(L)
    blk = blocks(L, "L1", skip=(g["name"],)) + l12_reserve(L)
    reach_at = _passage_reach(L, g, side, top, blk)

    def P(s, t):
        return at(g["o"], g["yaw"], s, side * t)

    for i in range(int((T_MAX - wall_t) / STEP)):
        t_h = wall_t + i * STEP                     # the hall's near outer face: on A's wall when i is 0
        t0 = wall_t if i == 0 else t_h + L.RWT      # the hall's near clear face
        # the hall's middle on whole studs (s1's road runs on the ramp's axis); abutting A it stays short of A's slot,
        # off A it may stand past the slot's face, its passage leaving A short of it
        first = (top - L.RWT - DOCK_LEN / 2) if i == 0 else (top + DOCK_LEN / 2)
        for j in range(int(first / STEP)):
            s_m = math.floor(first) - j * STEP
            if s_m - DOCK_LEN / 2 < 0:
                break
            if math.hypot(*P(s_m, t0 + depth)) < L.O["plaza_r"]:
                continue
            ramp = seg_poly(P(s_m, t0 + depth), P(s_m, t0 + depth + length), RAMP_W)
            if not on_plaza(L, ramp) or not towers_clear(L, ramp, SETBACK) or gallery_gap(L, ramp) < GALLERY_GAP:
                continue
            hall = frame_rect(g, s_m - DOCK_LEN / 2 - L.RWT, s_m + DOCK_LEN / 2 + L.RWT, side * t_h,
                              side * (t0 + depth))
            if not towers_clear(L, hall, SETBACK) or clear(hall, blk):
                continue
            s_p = s_m if i == 0 else _dock_passage(reach_at, s_m, t_h, L.RWT)
            if s_p is None:
                continue
            c = _goods_place(L, P, s_m + DOCK_LEN / 2, t0)
            if c is None:
                continue
            _build_dock(L, g, side, P, s_m, s_p, t_h, t0, depth, length, flat, c)
            return
    L.notes.append("dock: no place for the hall, its ramp and the goods lift the SETBACK off the towers; left out")


def _passage_reach(L, g, side, top, blk):
    """For each whole-stud s along A short of its slot (top), how far out from A's wall a WIDE passage at s runs clear
    of every block and tower ({s: t}). A longer passage holds a shorter one, so each reach is found by bisection."""
    wall_t = g["width"] / 2 + L.WT
    out = {}

    def ok(s, t):
        pas = frame_rect(g, s - WIDE / 2 - L.WT, s + WIDE / 2 + L.WT, side * wall_t, side * t)
        return towers_clear(L, pas, 0.0) and not clear(pas, blk)

    for s in range(math.ceil(WIDE / 2 + L.WT), math.floor(top - WIDE / 2 - L.WT) + 1, STEP):
        lo, hi = wall_t, T_MAX
        if not ok(s, lo + STEP):
            out[s] = lo
            continue
        if ok(s, hi):
            out[s] = hi
            continue
        while hi - lo > STEP:
            mid = (lo + hi) / 2
            lo, hi = (mid, hi) if ok(s, mid) else (lo, mid)
        out[s] = lo
    return out


def _dock_passage(reach_at, s_m, t_h, rwt):
    """Where along A the hall's passage leaves (nearest the hall's middle first), its door within the hall's wall and
    the passage clear out to t_h (reach_at, _passage_reach's); None if nowhere."""
    span = DOCK_LEN / 2 - WIDE / 2 - rwt       # the door's centre stays a wall's width in from the hall's corners
    for k in range(int(2 * span / STEP) + 1):
        off = (k + 1) // 2 * STEP * (1 if k % 2 else -1)
        if abs(off) > span:
            break
        if reach_at.get(s_m + off, -math.inf) >= t_h:
            return s_m + off
    return None


def _build_dock(L, g, side, P, s_m, s_p, t_h, t0, depth, length, flat, c):
    O, H = L.O, L.H
    wall_t = g["width"] / 2 + L.WT
    hc = P(s_m, t0 + depth / 2)
    yaw = g["yaw"] if side > 0 else g["yaw"] + 180
    if t0 == wall_t:              # the hall abuts A: A's wall is its side
        hall = room(L, "Dock hall", "dock", "L1", hc, yaw, DOCK_LEN, depth, omit=("v-",))
        hall["on"] = g["name"]
        door_to_corridor(L, hall, "v-", 0.0, WIDE, g)
    else:                         # a passage from A's wall to the hall's own wall
        hall = room(L, "Dock hall", "dock", "L1", hc, yaw, DOCK_LEN, depth)
        a, b = P(s_p, wall_t), P(s_p, t_h)
        pas = corridor(L, "Dock passage", a, b, WIDE, "L1", "primary")
        open_corridor(g, a, WIDE, pas["name"])
        open_corridor(pas, a, WIDE, g["name"])
        patch(L, a, pas["yaw"], WIDE, 2 * L.WT, "L1", g["name"], pas["name"], "primary")
        hall["doors"].append(dict(side="v-", s=(s_p - s_m) * (1 if side > 0 else -1), width=WIDE, to=pas["name"]))
        open_corridor(pas, b, WIDE, hall["name"])
        patch(L, at(b, pas["yaw"], L.RWT / 2, 0), pas["yaw"], WIDE, L.RWT, "L1", pas["name"], hall["name"], "primary")
        L.targets.append(("Dock hall door", at(b, pas["yaw"], -AISLE / 2 - 0.5, 0), "L1", "aisle"))
    hall["floor"] = H["L1"] - DOCK_H
    L.walk_skip.add(hall["name"])
    platform = dict(c=P(s_m, t0 + DOCK_D / 2), yaw=g["yaw"], w=DOCK_LEN, d=DOCK_D, z0=H["L1"] - DOCK_H, z1=H["L1"])
    L.floors.append(("dock platform", box_poly(platform), "L1", "aisle"))
    edge = t0 + DOCK_D
    bays = [dict(c=P(s_m + (k - (BAYS - 1) / 2) * BAY_W, edge), yaw=g["yaw"] - 90 * side, width=BAY_W)
            for k in range(BAYS)]
    for k in range(1, BAYS):
        L.columns.append(dict(name=f"Dock column {k}", c=P(s_m + (k - BAYS / 2) * BAY_W, edge), w=COL,
                              z0=H["L1"] - DOCK_H, z1=H["RoofUnder"]))
    across, deep = SVC_SHAFT
    door_yaw = -90.0     # toward the pit along A (plan -x)
    front = at(c, door_yaw, deep / 2 + L.RWT + LIFT_DOOR, 0)
    L.solids.append(("Goods lift shaft", grow(rect_poly(c, 0, across, deep), L.RWT), H["L2Slab"], O["plaza_floor"],
                     "shaft"))
    L.obstacles.append(("goods lift shaft", grow(rect_poly(c, 0, across, deep), L.RWT), "L1"))
    L.goods = dict(c=c, door_yaw=door_yaw, across=across, deep=deep)
    foot, head = P(s_m, t0 + depth), P(s_m, t0 + depth + length)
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
    L.sumps.append(dict(name="Dock sump", c=P(s_m, t0 + depth - SUMP["w"]), level="L1", w=SUMP["w"],
                        z0=H["L1"] - DOCK_H - FINISH_T - SLAB_T - SUMP["depth"], z1=H["L1"] - DOCK_H))
    L.arrivals.append(("dock", P(s_m, t0 + AISLE), "L1", "aisle"))
    L.targets.append(("goods lift door", front, "L1", "aisle"))
    L.spots.append(("L1 dock", P(s_m - DOCK_LEN / 2 + AISLE + BAY_W / 2, t0 + DOCK_D / 2), H["L1"],
                    g["yaw"] - 90 * side))
