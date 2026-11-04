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
- `stair_fit`: the lobby stair under the cut, TWO_FLIGHTS or THREE_FLIGHTS. The cut is the clear opening and the
  well's wall (RWT) round it on the drum end and both long sides, none on its arrival end; so the well's clear rect
  starts a wall in from the cut's drum end, two flight strips fill the cut's width less its walls, the mid landing at
  the drum end, and the top flight (the strip away from the axis) lands on the cut's arrival line, where the lobby
  floor meets its last nosing. Two flights: a switchback whose lower flight (N_LOW risers) runs on under the lobby
  floor to the foot at the far end. Three flights (the lower flight's risers folded, so the well stops a landing past
  the arrival line): the middle flight (as many risers as the top one) under the cut from a far landing on the arrival
  line back to the mid landing, and the lowest flight in a third strip toward the axis, beyond a spine wall standing
  under the cut's inner ring (the stair module's `spine`), from its foot up to the far landing, which spans the well.
  A BOH passage runs from the gallery's wall straight across to the well's wall at the foot (the well's `openings`).
- `lift_fit`: the service lift's shaft (the house's SVC_LIFT with RWT walls) on the interiors' shaft, its door toward
  their door side (plan +x or -x). Its L1 lobby stands in front of the door under their landing, LOBBY deep, and deepens
  a STEP at a time (up to SEARCH_RUN) until a straight BOH passage, square out of one of its walls but the shaft's,
  reaches the gallery's wall within SEARCH_RUN, clear of the stair's well and passage, the shaft and every block; where
  none does (a door facing away from the gallery), a passage along one of its sides from its far end back past the
  shaft, the lobby omitting that side (one wall between, the passage's, with the door).
- The pair: the two-flight stair where the lift fits beside it, else the three-flight one.
- The slot, two gallery-frame rects: the gallery's band from where it first enters the footprint (`_band_entry`) to
  its end, and the rect round the stair's well and passage, the lift's lobby, passage and shaft and the interiors'
  three rects grown by RWT (so it keeps off s3's rig footings beside the gallery's way in); z0 my L1 slab's
  underside, z1 the lobby floor's top (floor_top).
Heights: the stair rises from L1 to floor_top; its well's walls stop at the lobby floor's underside (floor_bottom),
and fill the cut's ring from there to floor_top on its three walled sides (the well's `crown`, `well_crown`; a
three-flight stair's spine rises to floor_top in the ring's inner side). The
shaft's walls rise to floor_top, its LOBBY stop at floor_top (the lifts module's ENCLOSED stop: the interiors build
the enclosure and the landing door above it). Heads (owner s4): the stair's opening, the landing and the shaft.

API
    N_LOW, SLOT_KEYS, SEARCH_RUN, TWO_FLIGHTS, THREE_FLIGHTS, PAS_BESIDE
    stair_fit(g, cut, arrival, wall_t, wt, rwt, rise, flights=TWO_FLIGHTS) -> dict or str (why it can't fit)
    lift_fit(g, shaft, door_x, landing, wt, rwt, keep) -> dict or str
    well_crown(well, toward, s_arrival, wall_t, z, sides=("v-", "v+"), far_span=None) -> [crown entry]: a stair's
        well walls raised from its z1 to z inside a head's ring: the far end (whole, or over far_span) and the long
        sides in `sides` from the far corner to the arrival line
    three_flight(L, name, g, fit, rise_from, rise_to) -> (Stair record, {P}): the three-flight lobby stair
    tower_slots(L): every tower gallery's stair, lift and slot (L.slots[key] = {tower, polys (its rects), z0, z1, face})
"""
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))   # the sibling seoul_below_* modules
from seoul_below_base import (  # noqa: E402
    AISLE, BOH, DOOR_H, ENCLOSED, HEADS_ERROR, LANDING, LIFT_DOOR, LOBBY, SERVICE_SHAFT, STAIR_RISER, STAIR_TREAD, STEP,
    SVC_SHAFT, add, at, box_poly, corridor, dirv, door_to_corridor, grow, heading, open_corridor, patch, project,
    rect_poly, room, side_point, side_yaw, tower_heads_path,
)
from seoul_below_clear import axis_entry, blocks, clear, frame_rect  # noqa: E402
from seoul_below_routes import add_lift, switchback  # noqa: E402
from seoul_below_stair import (  # noqa: E402 (the well's raised walls and spine, the stair module's fields)
    CROWN, KIND_SWITCHBACK, SP_S0, SP_S1, SP_V, SP_Z, SPINE,
)

N_LOW = 12          # why: the lobby stair's lower flight (of its 20 risers), so its mid landing has DOOR_H under the
                    # lobby floor and the upper flight's head stays short
SLOT_KEYS = ("A", "B", "C")
STOP_SERVICE, STOP_LOBBY = "SERVICE", "LOBBY"   # the service lift's stops (seoul_below_base.STOP_NAMES' keys)
PAS_BESIDE = "beside"   # a lift passage's flag: it runs along the lobby's side (_passage_beside)
TWO_FLIGHTS, THREE_FLIGHTS = 2, 3   # a lobby stair's flights (stair_fit): a switchback, or one with a spine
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


def stair_fit(g, cut, arrival, wall_t, wt, rwt, rise, flights=TWO_FLIGHTS):
    """The lobby stair under the interiors' cut (module docstring), TWO_FLIGHTS or THREE_FLIGHTS, or why it can't fit.
    g: the gallery {o, yaw, width}; cut and arrival in the local frame; wall_t the cut's wall; wt the gallery's wall;
    rwt mine; rise the height from L1 to the lobby floor's top."""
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
    fit = dict(side=side, s_far=s_far, t_in=t_in, t_out=t_out, top_s=top_s, u1=u1, wall_g=wall_g, n=n,
               flights=flights)
    if flights == TWO_FLIGHTS:
        fit["s_near"] = s_far + BOH + (N_LOW - 1) * STAIR_TREAD + BOH
        fit["s_d"], fit["t_low"], t_well = fit["s_near"] - BOH / 2, t_in, t_lo
    else:
        m1 = N_LOW - (n - N_LOW)                     # the middle flight lands its foot on the arrival line
        if m1 < 2:
            return f"{n} risers leave the lowest flight {m1} past two of {n - N_LOW}"
        t_well = t_lo - BOH - rwt                    # the lowest flight's strip beyond the spine (the cut's ring)
        if t_well - wall_g < 2 * FIT_TOL:
            return f"its lowest flight's strip (t {t_well:.1f}) reaches the gallery's wall (t {wall_g:.1f})"
        foot = top_s - (m1 - 1) * STAIR_TREAD          # the lowest flight's first riser
        if foot - BOH < s_far - FIT_TOL:
            return f"its lowest flight's foot landing runs past the cut's drum end by {s_far - foot + BOH:.2f}"
        fit.update(s_near=top_s + BOH, s_d=foot - BOH / 2, m1=m1, foot=foot, t_spine=t_lo, t_low=t_well + rwt)
    s_d = fit["s_d"]
    fit["well"] = frame_rect(g, u0, fit["s_near"] + rwt, side * t_well, side * t_hi)
    fit["passage"] = frame_rect(g, s_d - BOH / 2 - wt, s_d + BOH / 2 + wt, side * wall_g, side * t_well)
    return fit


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


def _passage_beside(g, lob, side, far, wall_g, wt, keep):
    """A straight BOH passage along lobby room lob's side `side` from its far end back past the shaft to g's wall's
    outer face, or None: the lobby omits that side, whose clear face is the passage's wall's outer face (one wall
    between, as a room on a corridor), the door in that wall at the side's middle. As _passage_from's, with beside."""
    hd = lob["d"] / 2 if far == "v+" else -lob["d"] / 2
    start = at(side_point(lob, side, hd), side_yaw(lob, side), wt + BOH / 2, 0)
    yaw = side_yaw(lob, far) + 180.0
    n = dirv(yaw)
    t_c = project(lob["c"], g["o"], g["yaw"])[1]
    toward = dirv(g["yaw"] - 90 if t_c > 0 else g["yaw"] + 90)
    rate = n[0] * toward[0] + n[1] * toward[1]
    if rate < MIN_RATE - 1e-9:
        return None
    length = (abs(project(start, g["o"], g["yaw"])[1]) - wall_g) / rate
    if length <= lob["d"] or length > SEARCH_RUN:
        return None
    end = add(start, n, length)
    poly = grow(rect_poly(((start[0] + end[0]) / 2, (start[1] + end[1]) / 2), yaw, length, BOH), wt)
    if clear(poly, keep):
        return None
    return {"side": side, "s": 0.0, "start": start, "end": end, "rate": rate, "length": length, "poly": poly,
            PAS_BESIDE: True}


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
        if not found:        # a door facing away from the gallery: the way back along a side, past the shaft
            found = [p for p in (_passage_beside(g, lob, sd, far, wall_g, wt, keep_pas) for sd in ("u-", "u+"))
                     if p is not None]
        if found:
            pas = min(found, key=lambda p: p["length"])
            return dict(c=c, door_yaw=door_yaw, oa=oa, od=od, near=near, lobby=lob, passage=pas,
                        shaft=rect_poly(c, 0, oa, od), landing=want)
    return why


def well_crown(well, toward, s_arrival, wall_t, z, sides=("v-", "v+"), far_span=None):
    """A stair's well walls raised from its z1 to z inside a head's ring (the stair module's `crown`): its far end
    (the mid landing's, against toward) over far_span (v0, v1 across the well; default whole), and the long sides in
    `sides` from the far end's outer corner to the arrival line s_arrival (along the well's axis from its centre).
    Entries {side, s0, s1, z}: s along the side from its middle, +u on a v side, +v on a u side (as the well's
    openings). A switchback's ring is its far end and both long sides; a three-flight stair's spine stands in the
    ring's inner side, so its crown is the far end beyond the spine and the outer side."""
    hw, hd = well["w"] / 2, well["d"] / 2
    far, run = ("u-", (-hw - wall_t, s_arrival)) if toward > 0 else ("u+", (s_arrival, hw + wall_t))
    v0, v1 = (-hd, hd) if far_span is None else far_span
    return [dict(side=far, s0=v0, s1=v1, z=z)] + [dict(side=sd, s0=run[0], s1=run[1], z=z) for sd in sides]


def _frame_corners(g, s0, s1, t0, t1):
    """The rect s0..s1 by t0..t1 in g's frame (frame_rect's) from its corners, counter-clockwise: two rects sharing a
    corner share it to the last bit, so the raft's cut by their bounding boxes leaves no sliver between them."""
    return [at(g["o"], g["yaw"], s, t) for s, t in ((s0, t0), (s1, t0), (s1, t1), (s0, t1))]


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
    blk = blocks(L, "L1", skip=(g["name"],))
    st, lf = _fit_pair(L, key, g, lobby, z, blk)
    if st is None:
        return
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
    polys = [_frame_corners(g, _band_entry(g, tw["poly"], s_face, -wall_g, wall_g), s1, -wall_g, wall_g),
             _frame_corners(g, s0, s1, t0, t1)]
    L.slots[key] = dict(tower=tw["name"], polys=polys, z0=L.H["L1Slab"], z1=z["floor_top"], face=s_face)


def _fit_pair(L, key, g, lobby, z, blk):
    """The lobby stair and the service lift that fit together: the two-flight stair where its lift fits beside it,
    else the three-flight one (its well shorter, off the shaft's lobby). (stair, lift or why the lift can't fit), or
    (None, None) with a note when no stair fits."""
    tw = L.O["towers"][key]
    out, why = None, None
    for flights in (TWO_FLIGHTS, THREE_FLIGHTS):
        st = stair_fit(g, lobby["stair"]["poly"], lobby["stair"]["arrival"], lobby["stair"]["wallT"], L.WT, L.RWT,
                       z["floor_top"] - L.H["L1"], flights)
        if isinstance(st, str):
            why = why or st
            continue
        hit = clear(st["well"], blk) + clear(st["passage"], blk)
        if hit:
            why = why or f"its well and passage meet {sorted(set(hit))}"
            continue
        keep = blk + [(f"Lobby stair {key}", st["well"]), (f"Lobby stair passage {key}", st["passage"])]
        lf = lift_fit(g, lobby["shaft"]["poly"], lobby["shaft"]["doorX"], lobby["landing"]["poly"], L.WT, L.RWT,
                      keep)
        if out is None or not isinstance(lf, str):
            out = (st, lf)
        if not isinstance(lf, str):
            break
    if out is None:
        L.notes.append(f"raft slot {key} ({tw['name']}): no place for its lobby stair under its cut: {why}")
        return None, None
    return out


def three_flight(L, name, g, st, rise_from, rise_to):
    """The three-flight lobby stair of fit st (module docstring) beside gallery g, rising toward the drum end: the
    lowest flight (its strip beyond the spine) from its foot to the far landing past the arrival line, the middle one
    back under the cut to the mid landing at the drum end, the top one out to the arrival line. Returns the stair
    record (local) and {P} as switchback's."""
    side, n, m1 = st["side"], st["n"], st["m1"]
    riser = (rise_to - rise_from) / n
    m2 = n - N_LOW
    ax, yaw = g["o"], g["yaw"]

    def P(s, t):
        return at(ax, yaw, s, side * t)

    s_mid = st["s_far"] + BOH                   # the mid landing's edge, where the middle flight arrives
    t1, t2, t3 = st["t_low"] + BOH / 2, st["t_in"] + BOH / 2, st["t_out"] - BOH / 2
    z1, z2 = rise_from + m1 * riser, rise_from + (m1 + m2) * riser
    flights = [dict(a=P(st["foot"], t1), b=P(st["top_s"], t1), width=BOH, z0=rise_from, z1=z1, risers=m1),
               dict(a=P(st["top_s"], t2), b=P(s_mid, t2), width=BOH, z0=z1, z1=z2, risers=m2),
               dict(a=P(s_mid, t3), b=P(st["top_s"], t3), width=BOH, z0=z2, z1=rise_to, risers=n - m1 - m2)]
    t_c = (st["t_low"] + st["t_out"]) / 2
    landings = [dict(c=P(st["s_far"] + BOH / 2, (st["t_in"] + st["t_out"]) / 2), yaw=yaw, w=BOH,
                     d=st["t_out"] - st["t_in"], z=z2),
                dict(c=P(st["top_s"] + BOH / 2, t_c), yaw=yaw, w=BOH, d=st["t_out"] - st["t_low"], z=z1),
                dict(c=P(st["s_d"], t1), yaw=yaw, w=BOH, d=BOH, z=rise_from)]
    well = dict(c=P((st["s_far"] + st["s_near"]) / 2, t_c), yaw=yaw, w=st["s_near"] - st["s_far"],
                d=st["t_out"] - st["t_low"], z0=rise_from, z1=rise_to)
    rec = dict(name=name, kind=KIND_SWITCHBACK, level=g["level"], flights=flights, landings=landings, well=well,
               core=None, width=BOH, cls="aisle")
    L.stairs.append(rec)
    return rec, dict(P=P)


def _build_stair(L, key, g, st, z, s_end):
    """The gallery on to s_end, the lobby stair under the cut, its passage from the gallery, its head (s4's)."""
    H = L.H
    side = st["side"]
    g["b"] = at(g["o"], g["yaw"], s_end, 0)
    L.targets.append((f"Gallery {key} end", at(g["b"], g["yaw"], -AISLE, 0), "L1", "primary"))
    if st["flights"] == TWO_FLIGHTS:
        rec, k = switchback(L, f"Lobby stair {key}", g, side, st["s_far"], 1, st["t_in"], st["t_out"], H["L1"],
                            z["floor_top"], BOH, n_low=N_LOW)
    else:
        rec, k = three_flight(L, f"Lobby stair {key}", g, st, H["L1"], z["floor_top"])
    well = rec["well"]
    well["z1"] = z["floor_bottom"]          # the lobby floor's underside; the crown fills the cut's ring above it
    s_c = project(well["c"], g["o"], g["yaw"])[0]
    if st["flights"] == TWO_FLIGHTS:
        well[CROWN] = well_crown(well, 1, st["u1"] - s_c, L.RWT, z["floor_top"])
    else:
        t_c = side * project(well["c"], g["o"], g["yaw"])[1]       # outward on side, as the strips' t
        span = sorted((side * (st["t_spine"] - t_c), side * (st["t_out"] - t_c)))
        well[CROWN] = well_crown(well, 1, st["u1"] - s_c, L.RWT, z["floor_top"], sides=("v+" if side > 0 else "v-",),
                                 far_span=tuple(span))
        well[SPINE] = [{SP_V: side * (st["t_spine"] + L.RWT / 2 - t_c), SP_S0: st["s_far"] - s_c,
                        SP_S1: st["top_s"] - s_c, SP_Z: z["floor_top"]}]
    head = rect_poly(k["P"]((st["s_far"] + st["top_s"]) / 2, (st["t_in"] + st["t_out"]) / 2), g["yaw"],
                     st["top_s"] - st["s_far"], st["t_out"] - st["t_in"])
    L.heads.append(dict(name=rec["name"], owner="s4", poly=head, z=z["floor_top"], limit=f"lobby {key}"))
    L.solids.append((rec["name"], grow(box_poly(well), L.RWT), H["L1Slab"], z["floor_top"], "stair"))
    a = k["P"](st["s_d"], st["wall_g"])
    b = k["P"](st["s_d"], st["t_low"] - L.RWT)    # on the well wall's outer face: the well's opening carries it in
    pas = corridor(L, f"Lobby stair passage {key}", a, b, BOH, "L1", "aisle")
    open_corridor(g, a, BOH, pas["name"])
    open_corridor(pas, a, BOH, g["name"])
    patch(L, a, pas["yaw"], BOH, 2 * L.WT, "L1", g["name"], pas["name"])
    open_corridor(pas, b, BOH, rec["name"])
    patch(L, b, pas["yaw"], BOH, 2 * L.RWT, "L1", pas["name"], rec["name"])
    well["openings"] = [dict(side="v-" if side > 0 else "v+", s=project(b, well["c"], well["yaw"])[0], width=BOH,
                             z=H["L1"], height=DOOR_H)]
    foot = k["P"](st["s_d"], st["t_low"] + BOH / 2)
    L.floors.append((f"{rec['name']} foot", rect_poly(foot, g["yaw"], BOH, BOH), "L1", "aisle"))
    L.arrivals.append((f"{rec['name']} foot", foot, "L1", "aisle"))


def _build_lift(L, key, g, lf, z):
    """The service lift's records: its L1 lobby and passage to the gallery, the lift with stops SERVICE (L1) and
    LOBBY (the lobby floor's top, ENCLOSED: the interiors build above it), the heads s4 opens or keeps clear."""
    H = L.H
    c, door_yaw, od, pas = lf["c"], lf["door_yaw"], lf["od"], lf["passage"]
    tw = L.O["towers"][key]
    sign = (tw["ko"], tw["name"]) if tw.get("ko") else None    # the way up to the tower's lobby names the tower
    beside = pas.get(PAS_BESIDE, False)
    lob = room(L, f"Service lift lobby {key}", "lobby", "L1", lf["lobby"]["c"], 0.0, lf["oa"], lf["lobby"]["d"],
               omit=[lf["near"]] + ([pas["side"]] if beside else []))
    start, end, rate = pas["start"], pas["end"], pas["rate"]
    slant = 1 / rate
    cor = corridor(L, f"Service lift passage {key}", start, end, BOH, "L1", "aisle")
    n_yaw = heading(start, end)
    if beside:       # one wall between, the passage's, carrying the lobby's door (a room on a corridor)
        door_to_corridor(L, lob, pas["side"], pas["s"], BOH, cor)
    else:
        lob["doors"].append(dict(side=pas["side"], s=pas["s"], width=BOH, to=cor["name"]))
        open_corridor(cor, start, BOH, lob["name"])
        patch(L, at(start, n_yaw, -L.RWT / 2, 0), n_yaw, BOH, L.RWT, "L1", lob["name"], cor["name"])
    open_corridor(g, end, BOH * slant, cor["name"], sign=sign)
    open_corridor(cor, end, BOH, g["name"])
    patch(L, end, n_yaw, BOH, 2 * L.WT * slant + BOH, "L1", cor["name"], g["name"])
    across, deep = SVC_SHAFT
    add_lift(L, key, c, across, deep, door_yaw, [(STOP_SERVICE, H["L1"], lob["name"], False, None),
                                                (STOP_LOBBY, z["floor_top"], None, False, None)])
    L.lifts[-1][ENCLOSED] = (STOP_LOBBY,)
    L.lifts[-1][LANDING] = {STOP_LOBBY: tower_heads_path(tw["name"])}   # the interiors' landing (Lobby.Heads)
    L.targets.append((f"service lift {key} door", at(c, door_yaw, od / 2 + LIFT_DOOR, 0), "L1", "aisle"))
    L.heads.append(dict(name=f"Service lift {key} landing", owner="s4", poly=lf["landing"], z=z["floor_top"],
                        limit=f"lobby {key}"))
    L.heads.append(dict(name=SERVICE_SHAFT % key, owner="s4", poly=lf["shaft"], z=z["floor_top"],
                        limit=f"lobby {key}"))
    L.solids.append((SERVICE_SHAFT % key, lf["shaft"], H["L1Slab"], z["floor_top"], "shaft"))
    L.obstacles.append((f"service lift {key} shaft", lf["shaft"], "L1"))
