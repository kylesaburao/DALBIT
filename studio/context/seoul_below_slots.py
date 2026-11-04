"""Seoul 2100 (brief 42), s5's Below section: the raft slots (answer 100; seoul_below.py is the entry).

Each tower gallery (A, B, C) runs on along its axis through its tower's drum-side face into a corridor-sized slot in the
tower's raft (s4 cuts the raft; my parts fill the slot), and ends there under the tower's lobby at its lobby stair (a
switchback of 20 risers from L1 to the lobby floor at the street) and its service lift (b3's rule: an axis-aligned
shaft, its door facing archive +v or -v, plan +x or -x). Both arrive in the lobby: a Head each with owner s4, so s4
opens its floor over the stair and the shaft and keeps the landing clear.

`tower_slots(L)` places them; L.slots[key] = {tower, poly (the slot rect in the local frame), z0, z1}. The slot runs
from where the tower's axis enters its footprint (ctx.footprints(), through seoul_below_base's adapter) to past the
stair and the lift, as wide as the gallery, the stair and the lift with their walls, and keeps clear of s3's
megacolumn foot zones and rig footings and s2's free perimeter columns. A slot whose pieces find no place says so in
the layout's notes (a FAIL line), naming the tower.

Arrangement (gallery frame: s along the axis from the stadium's centre, t to its left): the stair on
LOBBY_STAIR_SIDE[key] beside the gallery (one wall between them, the gallery's: beside_corridors), its mid landing
toward the face and its foot and top at the far end; the service lift on the other side. On A (whose axis is archive
+v) the lift's lobby abuts the gallery's wall. On B and C (whose axes cross archive v obliquely) a passage runs from
the lobby's far side along archive v to the gallery's wall; where that is too wide for the slot (it would meet a
megacolumn's foot), the gallery bends at the stair's far end onto archive u (a mitred leg as wide as itself) into a
lobby square to archive u with the shaft on its v side. The search starts at the face (or at `s_min`, an arrival
zone's start once s4 sends it) and steps along the axis.
"""
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))   # the sibling seoul_below_* modules
from seoul_below_base import (  # noqa: E402
    AISLE, BOH, GRID, HEADS_ERROR, LIFT_DOOR, LOBBY, LOBBY_STAIR_SIDE, SERVICE_SHAFT, STAIR_RISER, STAIR_TREAD,
    SVC_SHAFT, add, at, box_poly, corridor, dirv, grow, heading, open_corridor, patch, project, rect_poly, room, side_point, side_yaw,
)
from seoul_below_clear import axis_entry, blocks, clear, frame_rect, inside  # noqa: E402
from seoul_below_routes import add_lift, beside_corridors, switchback  # noqa: E402

N_LOW = 12          # why: the lobby stair's lower flight (of its 20 risers), so its mid landing has DOOR_H under the
                    # lobby floor and the upper flight's head stays short
SLOT_KEYS = ("A", "B", "C")
SEARCH_RUN = 120    # why: how far past its start the search walks along the axis before it gives up (a raft's depth
                    # is about twice this)


def _stair_fit(L, g, side, s_far, rise):
    """The lobby stair's switchback figures from its mid-landing end s_far (pure): t_in, t_out, s_near, top_s."""
    wall_t = g["width"] / 2 + L.WT
    n = math.ceil(rise / STAIR_RISER - 1e-9)
    t_in = wall_t               # on the gallery's wall: one wall between them, the gallery's (beside_corridors)
    t_out = t_in + 2 * BOH + L.RWT
    s_near = s_far + BOH + (N_LOW - 1) * STAIR_TREAD + BOH
    top_s = s_far + BOH + (n - N_LOW - 1) * STAIR_TREAD
    return dict(t_in=t_in, t_out=t_out, s_near=s_near, top_s=top_s, wall_t=wall_t)


def _lift_along(L, g, side, s0):
    """A's lift (the gallery runs along archive v): the shaft against the gallery's wall from s0, its door toward +v,
    the lobby beyond it along the wall. Returns its pieces (pure)."""
    across, deep = SVC_SHAFT
    oa, od = across + 2 * L.RWT, deep + 2 * L.RWT
    wall_t = g["width"] / 2 + L.WT
    d = dirv(g["yaw"])
    door_yaw = 90.0 if d[1] > 0 else -90.0
    c = at(g["o"], g["yaw"], s0 + od / 2, side * (wall_t + oa / 2))
    lobby_c = at(c, door_yaw, od / 2 + LOBBY / 2, 0)
    return dict(kind="along", c=c, lobby_c=lobby_c, door_yaw=door_yaw, ld=LOBBY, oa=oa, od=od, side=side,
                polys=[rect_poly(c, 0, oa, od), grow(rect_poly(lobby_c, 0, oa, LOBBY), L.RWT)])


def _lift_passage(L, g, side, s0, s_last):
    """B's and C's lift: the shaft on the gallery's `side` beyond its wall, its door facing the gallery (archive +v or
    -v), a BOH-deep lobby in front and a passage on along archive v to the gallery's wall, which it meets before
    s_last. The first place from s0 along the axis, as near the gallery as its pieces clear the wall; None when none
    fits (pure)."""
    across, deep = SVC_SHAFT
    oa, od = across + 2 * L.RWT, deep + 2 * L.RWT
    wall_t = g["width"] / 2 + L.WT
    toward = dirv(g["yaw"] - 90 * side)          # from the lift's side back to the gallery
    door_yaw = 90.0 if toward[1] > 0 else -90.0  # the door faces the gallery
    ld = BOH
    pd = dirv(door_yaw)
    rate = pd[0] * dirv(g["yaw"] + 90)[0] + pd[1] * dirv(g["yaw"] + 90)[1]
    for i in range(int(max(0.0, s_last - s0) / GRID) + 1):
        s_c = s0 + i * GRID
        c0 = at(g["o"], g["yaw"], s_c, 0)
        lobby0 = at(c0, door_yaw, od / 2 + ld / 2, 0)
        pieces0 = rect_poly(c0, 0, oa, od) + grow(rect_poly(lobby0, 0, oa, ld), L.RWT)
        if min(project(p, g["o"], g["yaw"])[0] for p in pieces0) < s0 - 1e-6:
            continue
        # the pieces move out with t_c one for one: the least t_c that keeps them a grid step off the wall
        t_min0 = min(side * project(p, g["o"], g["yaw"])[1] for p in pieces0)
        t_c = max(wall_t, math.ceil((wall_t + GRID - t_min0) / GRID) * GRID)
        c = at(g["o"], g["yaw"], s_c, side * t_c)
        lobby_c = at(c, door_yaw, od / 2 + ld / 2, 0)
        start = at(lobby_c, door_yaw, ld / 2 + L.RWT, 0)
        s_st, t_st = project(start, g["o"], g["yaw"])
        end = add(start, pd, (side * wall_t - t_st) / rate)
        s_end = project(end, g["o"], g["yaw"])[0]
        if not (s0 + BOH <= s_end <= s_last):
            continue
        pas = grow(rect_poly(((start[0] + end[0]) / 2, (start[1] + end[1]) / 2), door_yaw, math.dist(start, end), BOH),
                   L.WT)
        return dict(kind="passage", c=c, lobby_c=lobby_c, door_yaw=door_yaw, ld=ld, oa=oa, od=od, side=side,
                    start=start, end=end, rate=rate, polys=[rect_poly(c, 0, oa, od),
                                                             grow(rect_poly(lobby_c, 0, oa, ld), L.RWT), pas])
    return None


def _lift_end(L, g, s_g, shaft_side):
    """B's and C's other lift: the gallery bends at its end (s_g) onto archive u (the turn a mitre, under MITRE_MAX)
    and runs a leg as wide as itself into a lobby square to archive u, the shaft on the lobby's archive v side
    shaft_side (-1 or +1), its door facing the lobby. The shortest leg whose lobby and shaft stand past the gallery's
    end; returns the pieces (pure)."""
    across, deep = SVC_SHAFT
    oa, od = across + 2 * L.RWT, deep + 2 * L.RWT
    h = 0.0 if dirv(g["yaw"])[0] > 0 else 180.0
    k = at(g["o"], g["yaw"], s_g, 0)
    w, d = oa, g["width"] + 2 * L.RWT       # the lobby: the shaft's face across u, the leg's door and its casings along v
    door_yaw = -90.0 * shaft_side
    for i in range(int(SEARCH_RUN / GRID)):
        p = BOH + i * GRID
        e = at(k, h, p, 0)
        lobby_c = at(e, h, L.RWT + w / 2, 0)
        c = at(lobby_c, 90.0 * shaft_side, d / 2 + od / 2, 0)
        pieces = rect_poly(c, 0, oa, od) + grow(rect_poly(lobby_c, 0, w, d), L.RWT)
        if min(project(q, g["o"], g["yaw"])[0] for q in pieces) < s_g + L.WT:
            continue
        leg = grow(rect_poly(at(k, h, p / 2, 0), h, p, g["width"]), L.WT)
        return dict(kind="end", c=c, lobby_c=lobby_c, door_yaw=door_yaw, ld=d, lw=w, oa=oa, od=od, h=h, k=k, e=e,
                    shaft_side=shaft_side, polys=[rect_poly(c, 0, oa, od), grow(rect_poly(lobby_c, 0, w, d), L.RWT),
                                                  leg])
    return None


def _lift_options(L, g, side, s0, st):
    """The service lift's places to try, in order: A's along its wall; B's and C's by a passage, then at the bend."""
    if abs(dirv(g["yaw"])[0]) < 0.5:
        return [_lift_along(L, g, -side, s0)]
    out = [_lift_passage(L, g, -side, s0, st["s_near"] - BOH)]
    out += [_lift_end(L, g, st["s_near"], k) for k in (-1, 1)]
    return [lf for lf in out if lf is not None]


def _plan(L, key, g, s0, s_face, blk, keep):
    """The slot's pieces with the stair's mid-landing wall at s0 (pure): stair figures, lift, slot rect, or the
    reasons it fails. blk: the L1 blocks the pieces keep off; keep: what the slot itself keeps clear of."""
    O, H = L.O, L.H
    side = LOBBY_STAIR_SIDE[key]
    st = _stair_fit(L, g, side, s0 + L.RWT, O["lobby_floor"] - H["L1"])
    wall_t = st["wall_t"]
    stair_env = frame_rect(g, s0, st["s_near"] + L.RWT, side * wall_t, side * (st["t_out"] + L.RWT))
    gallery_env = frame_rect(g, s_face, st["s_near"] + L.WT, -wall_t, wall_t)
    tw = O["towers"][key]
    why = [f"no place for its service lift from s {s0:.1f}"]
    for lift in _lift_options(L, g, side, s0, st):
        pts = [q for poly in lift["polys"] for q in poly] + stair_env
        fr = [project(q, g["o"], g["yaw"]) for q in pts]
        s_end = max([f[0] for f in fr] + [st["s_near"] + L.WT])
        t0 = min([f[1] for f in fr] + [-wall_t])
        t1 = max([f[1] for f in fr] + [wall_t])
        slot = frame_rect(g, _band_entry(g, tw["poly"], s_face, t0, t1), s_end, t0, t1)
        why = []
        far = [q for q in slot if project(q, g["o"], g["yaw"])[0] > s_face + 1e-6]
        if not inside(far, tw["poly"]):
            why.append(f"its far end leaves {tw['name']}'s footprint")
        hit = clear(slot, keep)
        if hit:
            why.append(f"the {lift['kind']} slot meets {hit}")
        hit = clear(stair_env, blk) + [n for poly in lift["polys"] for n in clear(poly, blk)]
        if lift["kind"] == "end":
            hit += [n for poly in lift["polys"][:2] for n in clear(poly, [("stair", stair_env), ("gallery", gallery_env)])]
        if hit:
            why.append(f"its pieces meet {sorted(set(hit))}")
        if not why:
            return dict(side=side, s0=s0, stair=st, lift=lift, slot=slot, s_end=s_end), why
    return None, why


def _band_entry(g, poly, s_face, t0, t1):
    """Where the slot's band (t0..t1 across g's axis) first meets the tower's footprint: the least entry along the
    band's parallel lines a stud apart (a footprint cut along the drum's round face dips toward the stadium off the
    axis), never past the axis's own entry s_face."""
    ts = [t0 + k * (t1 - t0) / max(1, math.ceil(t1 - t0)) for k in range(max(1, math.ceil(t1 - t0)) + 1)]
    hits = [axis_entry(poly, at(g["o"], g["yaw"], 0, t), g["yaw"]) for t in ts]
    return min([s_face] + [h for h in hits if h is not None])


def tower_slots(L, s_min=None):
    """Every tower gallery's slot, stair and service lift (the module docstring). s_min: {key: s} the search's start
    along each axis, when an arrival zone sets one."""
    L.slots = {}
    for key in SLOT_KEYS:
        tower_slot(L, key, (s_min or {}).get(key))


def tower_slot(L, key, s_min=None):
    g = L.gallery[key]
    tw = L.O["towers"][key]
    s_face = axis_entry(tw["poly"], g["o"], g["yaw"])
    if s_face is None:
        L.notes.append(f"raft slot {key}: {tw['name']}'s footprint doesn't meet the gallery's axis; no place")
        return
    start = s_face if s_min is None else max(s_face, s_min)
    blk = blocks(L, "L1", skip=(g["name"],))
    keep = [(n, p) for n, p in blk if n.startswith(("foot zone", "footing"))]
    keep += [(c["id"], box_poly(c)) for c in L.O["free_columns"]]
    last = []
    for i in range(int(SEARCH_RUN / GRID)):
        found, why = _plan(L, key, g, start + i * GRID, s_face, blk, keep)
        if found is not None and not why:
            _build(L, key, g, found, s_face)
            return
        last = why
    L.notes.append(f"raft slot {key} ({tw['name']}): no place for its stair and service lift within "
                   f"{SEARCH_RUN} of s {start:.1f}; last: {'; '.join(last)}")


def _build(L, key, g, plan, s_face):
    """The slot's records: the gallery on to the stair's far end, the stair, the lift, the heads and the slot."""
    O, H = L.O, L.H
    side, st = plan["side"], plan["stair"]
    s_far = plan["s0"] + L.RWT
    g["b"] = at(g["o"], g["yaw"], st["s_near"], 0)
    L.targets.append((f"Gallery {key} end", at(g["b"], g["yaw"], -AISLE, 0), "L1", "primary"))
    rec, k = switchback(L, f"Lobby stair {key}", g, side, s_far, 1, st["t_in"], st["t_out"], H["L1"], O["lobby_floor"], BOH,
                        n_low=N_LOW)
    rec["well"]["z1"] = O["lobby_floor"]
    beside_corridors(L, rec, side, (g,))
    head = rect_poly(k["P"]((s_far + k["top_s"]) / 2, (st["t_in"] + st["t_out"]) / 2), g["yaw"], k["top_s"] - s_far,
                     st["t_out"] - st["t_in"])
    L.heads.append(dict(name=f"Lobby stair {key}", owner="s4", poly=head, z=O["lobby_floor"], limit=f"lobby {key}"))
    L.solids.append((rec["name"], grow(box_poly(rec["well"]), L.RWT), H["L1Slab"], O["lobby_floor"], "stair"))
    s_d = k["s_near"] - BOH / 2
    open_corridor(g, k["P"](s_d, st["wall_t"]), BOH, rec["name"])
    patch(L, k["P"](s_d, g["width"] / 2 + L.WT / 2), g["yaw"] + 90 * side, BOH, 2 * L.WT, "L1", rec["name"],
          g["name"])
    foot = k["P"](s_d, st["t_in"] + BOH / 2)
    L.floors.append((f"{rec['name']} foot", rect_poly(foot, g["yaw"], BOH, BOH), "L1", "aisle"))
    L.arrivals.append((f"{rec['name']} foot", foot, "L1", "aisle"))
    _build_lift(L, key, g, plan["lift"])
    lobby = O["towers"][key]["lobby"]
    z1 = lobby["z"]["floor_top"] if HEADS_ERROR not in lobby else O["lobby_floor"]
    L.slots[key] = dict(tower=O["towers"][key]["name"], poly=plan["slot"], z0=H["L1Slab"], z1=z1, face=s_face)


def _build_lift(L, key, g, lf):
    """The service lift's records: its lobby (and passage), the lift with stops SERVICE (L1) and LOBBY (the tower's
    lobby at the street, its head s4's), the heads s4 opens or keeps clear."""
    O, H = L.O, L.H
    c, lobby_c, door_yaw, ld, oa, od = lf["c"], lf["lobby_c"], lf["door_yaw"], lf["ld"], lf["oa"], lf["od"]
    tw = O["towers"][key]
    sign = (tw["ko"], tw["name"]) if tw.get("ko") else None    # the way up to the tower's lobby names the tower
    omit = ["v-" if door_yaw > 0 else "v+"]
    if lf["kind"] == "along":
        toward = dirv(g["yaw"] - 90 * lf["side"])          # from the lift's side back to the gallery
        omit.append("u+" if toward[0] > 0 else "u-")         # the gallery's wall is its side there
    lob = room(L, f"Service lift lobby {key}", "lobby", "L1", lobby_c, 0.0, lf.get("lw", oa), ld, omit=omit)
    if lf["kind"] == "end":
        k, e, h = lf["k"], lf["e"], lf["h"]
        leg = corridor(L, f"{g['name']} lobby leg", k, e, g["width"], "L1", g["cls"])
        patch(L, k, g["yaw"], g["width"], g["width"], "L1", g["name"], leg["name"], g["cls"])
        patch(L, k, h, g["width"], g["width"], "L1", g["name"], leg["name"], g["cls"])
        sname = "u-" if h == 0.0 else "u+"
        lob["doors"].append(dict(side=sname, s=0.0, width=g["width"], to=leg["name"]))
        open_corridor(leg, e, g["width"], lob["name"], sign=sign)
        patch(L, at(e, h, L.RWT / 2, 0), h, g["width"], L.RWT, "L1", leg["name"], lob["name"], g["cls"])
    elif lf["kind"] == "along":
        sname = omit[1]
        p = side_point(lob, sname, 0.0)
        lob["doors"].append(dict(side=sname, s=0.0, width=BOH, to=g["name"]))
        open_corridor(g, p, BOH, lob["name"], sign=sign)
        patch(L, at(p, side_yaw(lob, sname), L.WT / 2, 0), side_yaw(lob, sname), BOH, L.WT, "L1", lob["name"], g["name"])
        lob["on"] = g["name"]
    else:
        start, end, rate = lf["start"], lf["end"], lf["rate"]
        pd_yaw = heading(lobby_c, start)
        slant = 1 / abs(rate)
        pas = corridor(L, f"Service lift passage {key}", start, end, BOH, "L1", "aisle")
        sname = "v+" if door_yaw > 0 else "v-"
        lob["doors"].append(dict(side=sname, s=0.0, width=BOH, to=pas["name"]))
        open_corridor(pas, start, BOH, lob["name"])
        patch(L, at(start, pd_yaw, -L.RWT / 2, 0), pd_yaw, BOH, L.RWT, "L1", lob["name"], pas["name"])
        open_corridor(g, end, BOH * slant, pas["name"], sign=sign)
        open_corridor(pas, end, BOH, g["name"])
        patch(L, end, pd_yaw, BOH, 2 * L.WT * slant + BOH, "L1", pas["name"], g["name"])
    across, deep = SVC_SHAFT
    front = at(c, door_yaw, od / 2 + LIFT_DOOR, 0)
    add_lift(L, key, c, across, deep, door_yaw, [("SERVICE", H["L1"], lob["name"], False, None),
                                                ("LOBBY", O["lobby_floor"], None, True, None)])
    L.targets.append((f"service lift {key} door", front, "L1", "aisle"))
    shaft = rect_poly(c, 0, oa, od)
    L.heads.append(dict(name=f"Service lift {key} landing", owner="s4", poly=rect_poly(lobby_c, 0, oa, ld),
                        z=O["lobby_floor"], limit=f"lobby {key}"))
    L.heads.append(dict(name=SERVICE_SHAFT % key, owner="s4", poly=shaft, z=O["lobby_floor"], limit=f"lobby {key}"))
    L.solids.append((SERVICE_SHAFT % key, shaft, H["L1Slab"], O["lobby_floor"], "shaft"))
    L.obstacles.append((f"service lift {key} shaft", shaft, "L1"))
