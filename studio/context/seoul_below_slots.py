"""Seoul 2100 (brief 42), s5's Below section: the raft slots, lobby stairs and service lifts (answers 100 and 112;
seoul_below.py is the entry).

Each tower gallery (A, B, C) runs on along its axis through its tower's drum-side face into a slot in the tower's raft
(the towers' owner cuts the raft from seoul_below.raft_slots; my parts fill the slot) and ends there under the tower's
lobby at its lobby stair and its service lift. Both stand under the heads the tower interiors publish
(seoul_towers_lobby_design_plan.below_heads, read through seoul_below_base.lobby_heads in the local frame): the stair's
floor cut, the shaft with its door side and the landing in front of it. This module fits them there; it searches
only for the way from the lift's L1 lobby to the gallery. What can't fit says so in the layout's notes (a FAIL line),
naming the tower and the reason.

The fit (gallery frame: s along the axis from the stadium's centre, t to its left; pure functions, values passed in):
- `stair_fit`: the lobby switchback (N_LOW risers in its lower flight) under the cut. The cut is the clear opening
  and the well's wall (RWT) round it on the drum end and both long sides, none on its arrival end; so the well's clear
  rect starts a wall in from the cut's drum end, its two flights fill the cut's width less its walls, the mid landing
  at the drum end, and the top flight (the strip away from the axis) lands on the cut's arrival line, where the lobby
  floor meets its last nosing. The lower flight runs on under the lobby floor to the foot at the far end. A BOH passage
  runs from the gallery's wall straight across to the well's wall at the foot (the well's `openings`).
- `lift_fit`: the service lift's shaft (the house's SVC_LIFT with RWT walls) on the interiors' shaft, its door toward
  their door side (plan +x or -x). Its L1 lobby stands in front of the door under their landing, LOBBY deep, and deepens
  a STEP at a time (up to SEARCH_RUN) until a straight BOH passage, square out of one of its walls but the shaft's,
  reaches the gallery's wall within SEARCH_RUN, clear of the stair's well and passage, the shaft and every block.
- The slot, two gallery-frame rects: the gallery's band from where it first enters the footprint (`_band_entry`) to
  its end, and the rect round the stair's well and passage, the lift's lobby, passage and shaft and the interiors'
  three rects grown by RWT (so it keeps off s3's rig footings beside the gallery's way in); z0 my L1 slab's
  underside, z1 the lobby floor's top (floor_top).
Heights: the stair rises from L1 to floor_top; its well's walls stop at the lobby floor's underside (floor_bottom),
and fill the cut's ring from there to floor_top on its three walled sides (the well's `crown`, `well_crown`). The
shaft's walls rise to floor_top, its LOBBY stop at floor_top (the lifts module's ENCLOSED stop: the interiors build
the enclosure and the landing door above it). Heads (owner s4): the stair's opening, the landing and the shaft.

API
    N_LOW, SLOT_KEYS, SEARCH_RUN
    stair_fit(g, cut, arrival, wall_t, wt, rwt, rise) -> dict or str (why it can't fit)
    lift_fit(g, shaft, door_x, landing, wt, rwt, keep) -> dict or str
    well_crown(well, toward, s_arrival, wall_t, z) -> [crown entry]: a switchback's well walls raised from its z1 to z
        inside a head's ring: the far end whole and both long sides from the far corner to the arrival line
    tower_slots(L): every tower gallery's stair, lift and slot (L.slots[key] = {tower, polys (its rects), z0, z1, face})
"""
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))   # the sibling seoul_below_* modules
from seoul_below_base import (  # noqa: E402
    AISLE, BOH, DOOR_H, ENCLOSED, HEADS_ERROR, LIFT_DOOR, LOBBY, SERVICE_SHAFT, STAIR_RISER, STAIR_TREAD, STEP,
    SVC_SHAFT, add, at, box_poly, corridor, dirv, grow, open_corridor, patch, project, rect_poly, room, side_point,
    side_yaw,
)
from seoul_below_clear import axis_entry, blocks, clear, frame_rect  # noqa: E402
from seoul_below_routes import add_lift, switchback  # noqa: E402
from seoul_below_stair import CROWN  # noqa: E402 (the well's raised wall stretches, the stair module's field)

N_LOW = 12          # why: the lobby stair's lower flight (of its 20 risers), so its mid landing has DOOR_H under the
                    # lobby floor and the upper flight's head stays short
SLOT_KEYS = ("A", "B", "C")
SEARCH_RUN = 120    # why: the most a lift lobby deepens, and the longest passage it takes to its gallery (a raft's
                    # depth is about twice this)
FIT_TOL = 1e-3      # why: the interiors' rects meet my figures to well under a joint (rows round to 3 decimals)
MIN_RATE = 0.5      # why: a passage meets the gallery's wall at most 60 degrees off square (the corridor module's
                    # sharpest mitre), its opening at most twice its width


def _extent(g, poly):
    """(s0, s1, t0, t1) of poly's corners in g's frame."""
    pts = [project(q, g["o"], g["yaw"]) for q in poly]
    return (min(p[0] for p in pts), max(p[0] for p in pts), min(p[1] for p in pts), max(p[1] for p in pts))


def _square_to(g, poly):
    """Whether poly is a rect square to g's axis: each corner on its extent's s and t lines."""
    s0, s1, t0, t1 = _extent(g, poly)
    return all(min(abs(s - s0), abs(s - s1)) <= FIT_TOL and min(abs(t - t0), abs(t - t1)) <= FIT_TOL
               for s, t in (project(q, g["o"], g["yaw"]) for q in poly))


def stair_fit(g, cut, arrival, wall_t, wt, rwt, rise):
    """The lobby switchback under the interiors' cut (module docstring), or why it can't fit. g: the gallery {o, yaw,
    width}; cut and arrival in the local frame; wall_t the cut's wall; wt the gallery's wall; rwt mine; rise the
    height from L1 to the lobby floor's top."""
    if abs(wall_t - rwt) > FIT_TOL:
        return f"its cut's wall {wall_t:g} isn't the well's {rwt:g}"
    if not _square_to(g, cut):
        return "its cut isn't square to the gallery's axis"
    u0, u1, ta, tb = _extent(g, cut)
    side = 1 if ta + tb > 0 else -1
    t_lo, t_hi = sorted((side * ta, side * tb))
    wall_g = g["width"] / 2 + wt
    if t_lo < wall_g - FIT_TOL:
        return f"its cut (t {t_lo:.1f}) reaches over the gallery's wall (t {wall_g:.1f})"
    if t_lo - wall_g < 2 * FIT_TOL:
        return "its cut stands on the gallery's wall, with no room for a passage"
    n = math.ceil(rise / STAIR_RISER - 1e-9)
    if n <= N_LOW + 1:
        return f"{n} risers leave no upper flight past the lower {N_LOW}"
    s_far, t_in, t_out = u0 + rwt, t_lo + rwt, t_hi - rwt
    if abs(t_out - t_in - (2 * BOH + rwt)) > FIT_TOL:
        return f"its opening {t_out - t_in:.2f} wide isn't two flights and a wall ({2 * BOH + rwt:g})"
    top_s = s_far + BOH + (n - N_LOW - 1) * STAIR_TREAD
    if abs(top_s - u1) > FIT_TOL:
        return f"the top flight lands at s {top_s:.2f}, not on the cut's arrival line s {u1:.2f}"
    arr = sorted(side * project(q, g["o"], g["yaw"])[1] for q in arrival)
    if any(abs(project(q, g["o"], g["yaw"])[0] - u1) > FIT_TOL for q in arrival) or \
            abs(arr[0] - (t_out - BOH)) > FIT_TOL or abs(arr[1] - t_out) > FIT_TOL:
        return "its arrival edge isn't the top flight's strip on the cut's arrival line"
    s_near = s_far + BOH + (N_LOW - 1) * STAIR_TREAD + BOH
    s_d = s_near - BOH / 2
    return dict(side=side, s_far=s_far, s_near=s_near, t_in=t_in, t_out=t_out, top_s=top_s, u1=u1, s_d=s_d,
                wall_g=wall_g, well=frame_rect(g, u0, s_near + rwt, side * t_lo, side * t_hi),
                passage=frame_rect(g, s_d - BOH / 2 - wt, s_d + BOH / 2 + wt, side * wall_g, side * t_lo))


def _shaft_size(rwt):
    """The shaft's outer size (across its door face, deep along its door) with my walls."""
    across, deep = SVC_SHAFT
    return across + 2 * rwt, deep + 2 * rwt


def _passage_from(g, lob, side, s, wall_g, wt, rwt, keep):
    """A straight BOH passage square out of lobby room lob's wall `side` at s (from the wall's middle) to g's wall's
    outer face, or None: {side, s, start (on the lobby wall's outer face), end, rate (its cos to the gallery's
    normal), length, poly (with its walls)}."""
    start = at(side_point(lob, side, s), side_yaw(lob, side), rwt, 0)
    n = dirv(side_yaw(lob, side))
    t_c = project(lob["c"], g["o"], g["yaw"])[1]
    toward = dirv(g["yaw"] - 90 if t_c > 0 else g["yaw"] + 90)     # across the gallery's axis toward it
    rate = n[0] * toward[0] + n[1] * toward[1]
    if rate < MIN_RATE - 1e-9:
        return None
    length = (abs(project(start, g["o"], g["yaw"])[1]) - wall_g) / rate
    if length <= FIT_TOL or length > SEARCH_RUN:
        return None
    end = add(start, n, length)
    poly = grow(rect_poly(((start[0] + end[0]) / 2, (start[1] + end[1]) / 2), side_yaw(lob, side), length, BOH), wt)
    if clear(poly, keep):
        return None
    return dict(side=side, s=s, start=start, end=end, rate=rate, length=length, poly=poly)


def lift_fit(g, shaft, door_x, landing, wt, rwt, keep):
    """The service lift under the interiors' shaft and landing and its way to the gallery (module docstring), or why
    it can't fit. shaft and landing in the local frame; door_x +1 or -1 (plan +x is local +v); keep: (name, poly) the
    lobby and passage keep clear of (the stair's well and passage, every block), the shaft too for the passage."""
    oa, od = _shaft_size(rwt)
    c = ((shaft[0][0] + shaft[2][0]) / 2, (shaft[0][1] + shaft[2][1]) / 2)
    door_yaw = 90.0 * door_x
    if any(min(math.dist(q, p) for p in shaft) > FIT_TOL for q in rect_poly(c, 0, oa, od)):
        return f"its shaft isn't the house's service lift ({oa:g} by {od:g} with its walls)"
    want = rect_poly(at(c, door_yaw, od / 2 + LOBBY / 2, 0), 0, oa, LOBBY)
    if any(min(math.dist(q, p) for p in landing) > FIT_TOL for q in want):
        return f"its landing isn't the {LOBBY:g} in front of the shaft's door"
    wall_g = g["width"] / 2 + wt
    near = "v-" if door_yaw > 0 else "v+"            # the lobby's side on the shaft (the shaft's landing wall)
    far = "v+" if door_yaw > 0 else "v-"
    sign = 1 if door_yaw > 0 else -1                  # the lobby's +v runs out from the door when the door faces +v
    keep_pas = keep + [("its shaft", grow(rect_poly(c, 0, oa, od), -FIT_TOL))]
    why = "no passage from its lobby reaches the gallery"
    for i in range(int(SEARCH_RUN / STEP) + 1):
        d = LOBBY + i * STEP
        lob = dict(c=at(c, door_yaw, od / 2 + d / 2, 0), yaw=0.0, w=oa, d=d)
        hit = clear(grow(rect_poly(lob["c"], 0, oa, d), rwt), keep)
        if hit:
            why = f"its lobby {d:g} deep meets {sorted(set(hit))}"
            continue
        door_s = sign * (d / 2 - BOH / 2 - rwt)       # a lobby side's door at its far end, a wall's width off the corner
        found = [p for p in (_passage_from(g, lob, far, 0.0, wall_g, wt, rwt, keep_pas),
                             _passage_from(g, lob, "u-", door_s, wall_g, wt, rwt, keep_pas),
                             _passage_from(g, lob, "u+", door_s, wall_g, wt, rwt, keep_pas)) if p is not None]
        if found:
            pas = min(found, key=lambda p: p["length"])
            return dict(c=c, door_yaw=door_yaw, oa=oa, od=od, near=near, lobby=lob, passage=pas,
                        shaft=rect_poly(c, 0, oa, od), landing=want)
    return why


def well_crown(well, toward, s_arrival, wall_t, z):
    """A switchback's well walls raised from its z1 to z inside a head's ring (the stair module's `crown`): its far
    end (the mid landing's, against toward) whole, and both long sides from the far end's outer corner to the arrival
    line s_arrival (along the well's axis from its centre). Entries {side, s0, s1, z}: s along the side from its
    middle, +u on a v side, +v on a u side (as the well's openings)."""
    hw, hd = well["w"] / 2, well["d"] / 2
    far, run = ("u-", (-hw - wall_t, s_arrival)) if toward > 0 else ("u+", (s_arrival, hw + wall_t))
    return [dict(side=far, s0=-hd, s1=hd, z=z)] + [dict(side=sd, s0=run[0], s1=run[1], z=z) for sd in ("v-", "v+")]


def _band_entry(g, poly, s_face, t0, t1):
    """Where the slot's band (t0..t1 across g's axis) first meets the tower's footprint: the least entry along the
    band's parallel lines a stud apart (a footprint cut along the drum's round face dips toward the stadium off the
    axis), never past the axis's own entry s_face."""
    ts = [t0 + k * (t1 - t0) / max(1, math.ceil(t1 - t0)) for k in range(max(1, math.ceil(t1 - t0)) + 1)]
    hits = [axis_entry(poly, at(g["o"], g["yaw"], 0, t), g["yaw"]) for t in ts]
    return min([s_face] + [h for h in hits if h is not None])


def tower_slots(L):
    """Every tower gallery's stair, service lift and slot (the module docstring)."""
    L.slots = {}
    for key in SLOT_KEYS:
        tower_slot(L, key)


def tower_slot(L, key):
    """One tower gallery's stair and lift under its interiors' heads, and its slot; a note for what can't fit."""
    g = L.gallery[key]
    tw = L.O["towers"][key]
    lobby = tw["lobby"]
    s_face = axis_entry(tw["poly"], g["o"], g["yaw"])
    if s_face is None:
        L.notes.append(f"raft slot {key}: {tw['name']}'s footprint doesn't meet the gallery's axis; no place")
        return
    if HEADS_ERROR in lobby:
        L.notes.append(f"raft slot {key} ({tw['name']}): the tower interiors give no heads, so no place: "
                       f"{lobby[HEADS_ERROR]}")
        return
    z = lobby["z"]
    st = stair_fit(g, lobby["stair"]["poly"], lobby["stair"]["arrival"], lobby["stair"]["wallT"], L.WT, L.RWT,
                   z["floor_top"] - L.H["L1"])
    if isinstance(st, str):
        L.notes.append(f"raft slot {key} ({tw['name']}): no place for its lobby stair under its cut: {st}")
        return
    blk = blocks(L, "L1", skip=(g["name"],))
    hit = clear(st["well"], blk) + clear(st["passage"], blk)
    if hit:
        L.notes.append(f"raft slot {key} ({tw['name']}): no place for its lobby stair under its cut: its well and "
                       f"passage meet {sorted(set(hit))}")
        return
    keep = blk + [(f"Lobby stair {key}", st["well"]), (f"Lobby stair passage {key}", st["passage"])]
    lf = lift_fit(g, lobby["shaft"]["poly"], lobby["shaft"]["doorX"], lobby["landing"]["poly"], L.WT, L.RWT, keep)
    pieces = [st["well"], st["passage"]] + [grow(lobby[k]["poly"], L.RWT) for k in ("stair", "shaft", "landing")]
    s_end = st["s_d"] + BOH / 2 + L.WT
    if isinstance(lf, str):
        L.notes.append(f"raft slot {key} ({tw['name']}): no place for its service lift's L1 lobby and passage: {lf}")
    else:
        pas = lf["passage"]
        s_end = max(s_end, project(pas["end"], g["o"], g["yaw"])[0] + BOH / pas["rate"] / 2 + L.WT)
        pieces += [lf["shaft"], grow(rect_poly(lf["lobby"]["c"], 0, lf["oa"], lf["lobby"]["d"]), L.RWT), pas["poly"]]
    ext = [_extent(g, p) for p in pieces]
    t0 = min([e[2] for e in ext] + [-st["wall_g"]])
    t1 = max([e[3] for e in ext] + [st["wall_g"]])
    s1 = max([e[1] for e in ext] + [s_end + L.WT])
    _build_stair(L, key, g, st, z, s_end)
    if not isinstance(lf, str):
        _build_lift(L, key, g, lf, z)
    s0 = min(e[0] for e in ext)
    wall_g = st["wall_g"]      # the gallery's band from where it enters the footprint, then the pieces' rect
    polys = [frame_rect(g, _band_entry(g, tw["poly"], s_face, -wall_g, wall_g), s1, -wall_g, wall_g),
             frame_rect(g, s0, s1, t0, t1)]
    L.slots[key] = dict(tower=tw["name"], polys=polys, z0=L.H["L1Slab"], z1=z["floor_top"], face=s_face)


def _build_stair(L, key, g, st, z, s_end):
    """The gallery on to s_end, the lobby stair under the cut, its passage from the gallery, its head (s4's)."""
    H = L.H
    side = st["side"]
    g["b"] = at(g["o"], g["yaw"], s_end, 0)
    L.targets.append((f"Gallery {key} end", at(g["b"], g["yaw"], -AISLE, 0), "L1", "primary"))
    rec, k = switchback(L, f"Lobby stair {key}", g, side, st["s_far"], 1, st["t_in"], st["t_out"], H["L1"],
                        z["floor_top"], BOH, n_low=N_LOW)
    well = rec["well"]
    well["z1"] = z["floor_bottom"]          # the lobby floor's underside; the crown fills the cut's ring above it
    s_c = project(well["c"], g["o"], g["yaw"])[0]
    well[CROWN] = well_crown(well, 1, st["u1"] - s_c, L.RWT, z["floor_top"])
    head = rect_poly(k["P"]((st["s_far"] + st["top_s"]) / 2, (st["t_in"] + st["t_out"]) / 2), g["yaw"],
                     st["top_s"] - st["s_far"], st["t_out"] - st["t_in"])
    L.heads.append(dict(name=rec["name"], owner="s4", poly=head, z=z["floor_top"], limit=f"lobby {key}"))
    L.solids.append((rec["name"], grow(box_poly(well), L.RWT), H["L1Slab"], z["floor_top"], "stair"))
    a = k["P"](st["s_d"], st["wall_g"])
    b = k["P"](st["s_d"], st["t_in"] - L.RWT)          # on the well wall's outer face: the well's opening carries it in
    pas = corridor(L, f"Lobby stair passage {key}", a, b, BOH, "L1", "aisle")
    open_corridor(g, a, BOH, pas["name"])
    open_corridor(pas, a, BOH, g["name"])
    patch(L, a, pas["yaw"], BOH, 2 * L.WT, "L1", g["name"], pas["name"])
    open_corridor(pas, b, BOH, rec["name"])
    patch(L, b, pas["yaw"], BOH, 2 * L.RWT, "L1", pas["name"], rec["name"])
    well["openings"] = [dict(side="v-" if side > 0 else "v+", s=project(b, well["c"], well["yaw"])[0], width=BOH,
                             z=H["L1"], height=DOOR_H)]
    foot = k["P"](st["s_d"], st["t_in"] + BOH / 2)
    L.floors.append((f"{rec['name']} foot", rect_poly(foot, g["yaw"], BOH, BOH), "L1", "aisle"))
    L.arrivals.append((f"{rec['name']} foot", foot, "L1", "aisle"))


def _build_lift(L, key, g, lf, z):
    """The service lift's records: its L1 lobby and passage to the gallery, the lift with stops SERVICE (L1) and
    LOBBY (the lobby floor's top, ENCLOSED: the interiors build above it), the heads s4 opens or keeps clear."""
    H = L.H
    c, door_yaw, od, pas = lf["c"], lf["door_yaw"], lf["od"], lf["passage"]
    tw = L.O["towers"][key]
    sign = (tw["ko"], tw["name"]) if tw.get("ko") else None    # the way up to the tower's lobby names the tower
    lob = room(L, f"Service lift lobby {key}", "lobby", "L1", lf["lobby"]["c"], 0.0, lf["oa"], lf["lobby"]["d"],
               omit=[lf["near"]])
    start, end, rate = pas["start"], pas["end"], pas["rate"]
    n_yaw = side_yaw(lob, pas["side"])
    slant = 1 / rate
    cor = corridor(L, f"Service lift passage {key}", start, end, BOH, "L1", "aisle")
    lob["doors"].append(dict(side=pas["side"], s=pas["s"], width=BOH, to=cor["name"]))
    open_corridor(cor, start, BOH, lob["name"])
    patch(L, at(start, n_yaw, -L.RWT / 2, 0), n_yaw, BOH, L.RWT, "L1", lob["name"], cor["name"])
    open_corridor(g, end, BOH * slant, cor["name"], sign=sign)
    open_corridor(cor, end, BOH, g["name"])
    patch(L, end, n_yaw, BOH, 2 * L.WT * slant + BOH, "L1", cor["name"], g["name"])
    across, deep = SVC_SHAFT
    add_lift(L, key, c, across, deep, door_yaw, [("SERVICE", H["L1"], lob["name"], False, None),
                                                ("LOBBY", z["floor_top"], None, False, None)])
    L.lifts[-1][ENCLOSED] = ("LOBBY",)
    L.targets.append((f"service lift {key} door", at(c, door_yaw, od / 2 + LIFT_DOOR, 0), "L1", "aisle"))
    L.heads.append(dict(name=f"Service lift {key} landing", owner="s4", poly=lf["landing"], z=z["floor_top"],
                        limit=f"lobby {key}"))
    L.heads.append(dict(name=SERVICE_SHAFT % key, owner="s4", poly=lf["shaft"], z=z["floor_top"],
                        limit=f"lobby {key}"))
    L.solids.append((SERVICE_SHAFT % key, lf["shaft"], H["L1Slab"], z["floor_top"], "shaft"))
    L.obstacles.append((f"service lift {key} shaft", lf["shaft"], "L1"))
