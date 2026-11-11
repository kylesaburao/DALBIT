"""Seoul 2100 (brief 42), s5's Below section: show control, the north-east service stair and the dock (seoul_below.py is
the entry; seoul_below_layout runs these steps after the raft slots).

Each is found by a search on gallery A's frame (s along its axis, t to its side), so it follows the towers' footprints
(ctx.footprints(), through seoul_below_base's adapter) and keeps clear of everything already placed
(seoul_below_clear.blocks, plus the L1<->L2 stairs' envelopes, which are placed later):
- show control (answer 23, under NEEDLE's lobby side): on A's left just outside NEEDLE's footprint, beside A's raft
  slot, its door on a short wall;
- the north-east service stair: a back-of-house switchback whose head is on the plaza (s1's), outside the drum, the
  district's SETBACK off every tower's footprint and a kerb off any tower gallery's, its head with s1's pavilion round
  it (SITE_HEAD_MARGIN) clear of every public exit's paved band (exit_bands), reached from A at L1 by a passage
  (straight out from A's wall, or where blocks stand in its way three legs round them: out from A just past the
  blocks' end along A, along A just past their far side, then on to the well; _ne_passage), never across the
  perimeter footing under a perimeter column (_column_lines); its head's door on the
  edge its top flight arrives at, across that flight;
- the dock (answer 47, 78): a hall whose truck ramp runs on along A's right normal (+u, plan south) up to the yard,
  the hall, the ramp and the goods lift the SETBACK off every tower's footprint (the ramp, yard and road move, never
  NEEDLE), the ramp and the goods lift's plaza head on the plaza. The hall abuts A when it can; else a WIDE passage
  joins it, straight from A's wall, or in two mitred legs out of another gallery along its normal and then square
  into the hall (the towers stand against the drum, so a passage may have to leave the drum between them). The goods
  lift stands past the hall's far end along A, its door wall in the hall's end wall (a DOOR_LIFT door), its door
  toward the pit onto the platform. None of them crosses the perimeter footing under a perimeter column
  (_column_lines).
A search that finds nothing leaves its element out and says so in the layout's notes (a FAIL line), naming it.
"""
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))   # the sibling seoul_below_* modules
from seoul_below_base import (  # noqa: E402
    AISLE, APRON, BAYS, BAY_W, BOH, CHORD_DEG, DOCK_D, DOCK_H, DOCK_LEN, DOCK_SIDE, DOOR_H, DOOR_LIFT, ENTRANCE_COLUMN,
    FINISH_T, GALLERY_GAP, LIFT_DOOR, LIFT_IDS, LOBBY, M_PER_STUD, NE_SERVICE, RAMP_DRAIN_W, RAMP_HEAD, RAMP_SLOPE,
    RAMP_W, SETBACK, SHOW_CONTROL, SITE_HEAD_MARGIN, SLAB_T, STAIR_TREAD, STEP, SUMP, SVC_SHAFT, TURN_MAX, WIDE,
    angle_gap, at, box_poly, corridor, dirv, door_to_corridor, grow, heading, open_corridor, patch, project, rect_poly,
    room, seg_poly,
)
from seoul_below_clear import (  # noqa: E402
    Block, blocks, clear, exit_bands, exits_under, frame_rect, gallery_gap, l12_reserve, l2_reserve, on_plaza,
    towers_clear,
)
from seoul_below_routes import switchback, switchback_runs  # noqa: E402
from seoul_below_yard import HEAD_DOOR, HEAD_DOOR_LINE, door_face  # noqa: E402
from seoul_below_slots import CROWN, N_LOW, well_crown  # noqa: E402

APPROACH = 0.0       # a dock passage's last leg heads archive +u (plan south), square into the hall's near wall
BEND_STEP = 2        # why: a two-leg passage's start along its gallery is tried every 2 studs (a search grid)
GOODS_DOOR = -90.0   # the goods lift's door faces back along A toward the pit (plan -x), into the hall's end
T_MAX = 400     # why: the farthest a passage runs out from gallery A (past a doubled tower's half width and setback)
# the north-east stair's preferred place (brief 60, the director's decision): its head opening's plan (x0, y0)
# corner, 59 clear of NEEDLE's collar-at-drum footprint and inside T_MAX; ne_service searches out from A only where
# it doesn't fit
NE_SERVICE_AT = (1840.0, 150.0)
NE_PASSAGE = "North-east service passage"   # its corridor's name; " leg 1" to " leg 3" when it bends (_ne_passage)
TOWER_HIT = "a tower's footprint"   # _ne_meets' name for a tower footprint a passage leg crosses (not a block)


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
    """The north-east service stair (the module docstring): at NE_SERVICE_AT when it fits there (_ne_fits: its head on
    the plaza, SETBACK off the towers and GALLERY_GAP off their galleries, its head and s1's pavilion round it clear of
    the exits' bands, its passage from A clear (_ne_passage) and its inner wall within T_MAX of A, measured square out
    from A's axis whatever the passage's route); else the nearest place out from A (then along it) that fits. Raises
    when neither does."""
    k = _ne_frame(L)
    at_s, at_t = _ne_preferred(L, k)
    why = _ne_fits(L, k, at_s, at_t)
    if why is None:
        legs = _ne_passage(L, k, at_s, at_t)[0]
        L.notes.append(f"north-east service stair at its preferred head corner {NE_SERVICE_AT} (s {at_s:.1f}, t "
                       f"{at_t:.1f} on A's frame), its passage in {len(legs)} leg(s)")
        _build_ne(L, k["g"], k["side"], at_s, at_t, at_t + 2 * BOH + L.RWT, k["run"], legs)
        return
    print(f"WARN seoul_below_service: the north-east service stair doesn't fit at its preferred head corner "
          f"{NE_SERVICE_AT} ({why}): searching out from A")
    for i in range(int((T_MAX - k["wall_t"]) / STEP)):
        t_in = k["wall_t"] + L.RWT + i * STEP
        for j in range(int(k["top"] / STEP)):
            s_near = BOH + j * STEP
            if s_near + BOH > k["top"]:
                break
            if _ne_fits(L, k, s_near, t_in) is None:
                legs = _ne_passage(L, k, s_near, t_in)[0]
                _build_ne(L, k["g"], k["side"], s_near, t_in, t_in + 2 * BOH + L.RWT, k["run"], legs)
                return
    raise ValueError(f"seoul_below_service: the north-east service stair fits neither at its preferred head corner "
                     f"{NE_SERVICE_AT} ({why}) nor anywhere out from A within T_MAX {T_MAX}: on the plaza, SETBACK "
                     f"{SETBACK} off the towers, SITE_HEAD_MARGIN {SITE_HEAD_MARGIN} off the exits' bands, with "
                     "a clear passage from A")


def _ne_frame(L):
    """What every north-east stair placement reads: gallery A, its side, the gallery wall's offset, the stair's run and
    top flight's run, how far along A it may reach, the blocks it keeps off (and their extents on A's frame,
    _frame_extent) and the exits' bands."""
    g = L.gallery["A"]
    blk = blocks(L, "L1", skip=(g["name"],)) + l12_reserve(L) + _column_lines(L)
    return dict(g=g, side=NE_SERVICE["side"], wall_t=g["width"] / 2 + L.WT, run=2 * BOH + (N_LOW - 1) * STAIR_TREAD,
                run2=switchback_runs(L.H["L1"], L.O["plaza_floor"], N_LOW)[4],   # the top flight's (_build_ne's)
                top=_a_limit(L) - BOH, blk=blk, ext=[_frame_extent(g, NE_SERVICE["side"], n, q) for n, q in blk],
                bands=exit_bands(L))


def _column_lines(L):
    """Each perimeter column's line across the perimeter footing's annulus (perimeter_footing's: from its chords' inner
    reach to its outer radius, on the column's bearing from the drum's centre, the column's width wide), as blocks: a
    passage crossing one would break the footing under the column (the layout's check_footing)."""
    f = L.O["perim"]
    r_in = f["r0"] * math.cos(math.radians(CHORD_DEG / 2))
    out = []
    for c in L.O["columns"]:
        if c["id"] != ENTRANCE_COLUMN:
            d = dirv(heading((0.0, 0.0), c["c"]))
            out.append((c["id"], Block(seg_poly((d[0] * r_in, d[1] * r_in), (d[0] * f["r1"], d[1] * f["r1"]), c["w"]))))
    return out


def _frame_extent(g, side, name, poly):
    """A block's extent on gallery g's frame: (name, least s, most s along it, most t out from it on side)."""
    pts = [project(q, g["o"], g["yaw"]) for q in poly]
    return name, min(p[0] for p in pts), max(p[0] for p in pts), max(side * p[1] for p in pts)


def _ne_head_at(L, k, s_near, t_in):
    """The head's outline (_ne_head) for a stair whose near end is s_near along A and inner wall t_in out from it."""
    s_far = s_near + k["run"]
    return _ne_head(L, k["g"], k["side"], s_far, s_far - BOH - k["run2"], t_in, t_in + 2 * BOH + L.RWT)


def _ne_corner(L, k, s_near, t_in):
    """The plan (x0, y0) corner of the head's opening (its outline's plan bounding box, as plate_openings gives it)."""
    pts = [L.ctx.xy(q[0] * M_PER_STUD, q[1] * M_PER_STUD) for q in _ne_head_at(L, k, s_near, t_in)]
    return min(p[0] for p in pts), min(p[1] for p in pts)


def _ne_preferred(L, k):
    """(s_near, t_in) on A's frame that put the head's plan corner at NE_SERVICE_AT: the corner moves with s_near and
    t_in as a translation along A's axis and normal, so two unit steps give the map and one solve inverts it."""
    c0 = _ne_corner(L, k, 0.0, 0.0)
    cs, ct = _ne_corner(L, k, 1.0, 0.0), _ne_corner(L, k, 0.0, 1.0)
    a, b = (cs[0] - c0[0], ct[0] - c0[0]), (cs[1] - c0[1], ct[1] - c0[1])
    rx, ry = NE_SERVICE_AT[0] - c0[0], NE_SERVICE_AT[1] - c0[1]
    det = a[0] * b[1] - a[1] * b[0]
    return (rx * b[1] - a[1] * ry) / det, (a[0] * ry - rx * b[0]) / det


def _ne_fits(L, k, s_near, t_in):
    """None when the north-east stair fits with its near end s_near along A and its inner wall t_in out from it (the
    rules ne_service lists); else why not."""
    g, side, RWT = k["g"], k["side"], L.RWT
    t_out = t_in + 2 * BOH + RWT
    s_p = s_near + BOH / 2
    if t_in - RWT >= T_MAX or s_near < BOH or s_p + BOH / 2 > k["top"]:
        return f"outside A's reach (t {t_in:.1f} of T_MAX {T_MAX}, s {s_near:.1f} of {k['top']:.1f})"
    if math.hypot(*at(g["o"], g["yaw"], s_near - RWT, side * (t_in - RWT))) < L.O["plaza_r"]:
        return "its corner nearest the stadium's centre is off the plaza"
    env = frame_rect(g, s_near - RWT, s_near + k["run"] + RWT, side * (t_in - RWT), side * (t_out + RWT))
    if not on_plaza(L, env):
        return "off the plaza"
    if not towers_clear(L, env, SETBACK):
        return f"within SETBACK {SETBACK} of a tower's footprint"
    if gallery_gap(L, env) < GALLERY_GAP:
        return f"within GALLERY_GAP {GALLERY_GAP} of a tower's gallery"
    if exits_under(k["bands"], _ne_head_at(L, k, s_near, t_in), SITE_HEAD_MARGIN - 1e-6):
        return f"its head within SITE_HEAD_MARGIN {SITE_HEAD_MARGIN} of an exit's band"
    hit = clear(env, k["blk"])
    if hit:
        return f"it meets {hit[:3]}"
    return _ne_passage(L, k, s_near, t_in)[1]


def _ne_leg_rect(k, s0, s1, t0, t1):
    """A passage leg's outline with its walls on A's frame: s0..s1 along A by t0..t1 out from it (on k's side)."""
    return frame_rect(k["g"], min(s0, s1), max(s0, s1), k["side"] * t0, k["side"] * t1)


def _ne_meets(L, k, poly):
    """The blocks a passage leg meets, with TOWER_HIT when it crosses a tower's footprint (empty when it's clear)."""
    return clear(poly, k["blk"]) + ([] if towers_clear(L, poly, 0.0) else [TOWER_HIT])


def _ne_reach(k, names):
    """How far out from A (t on k's side) the named blocks reach."""
    return max(far for n, _, _, far in k["ext"] if n in names)


def _ne_along(s1, s_p, h):
    """The leg along A's record ends: from h behind the leg out from A (at s1) to h past the last leg (at s_p)."""
    d = 1.0 if s_p > s1 else -1.0
    return s1 - d * h, s_p + d * h


def _ne_passage(L, k, s_near, t_in):
    """(legs, None) for the north-east stair's passage from A's wall to its well wall's outer face on the near
    flight's axis s_p, as plan point pairs [(a, b)]; (None, why) when no route is clear of the blocks and outside the
    towers' footprints. Straight out from A where that is clear; else three BOH legs round the blocks it meets: out
    from A at s1, along A at tk (its middle line), then on to the well at s_p. The legs out from A and on to the well
    end open on the leg along A's wall faces. s1 stands h (a leg's half width with its walls) past the end along A of
    some block, nearest s_p first, where the leg out from A is clear; tk is h past the far side of the blocks the
    straight passage meets, raised past each block the leg along A then meets (_ne_knee)."""
    g, side, h = k["g"], k["side"], BOH / 2 + L.WT
    s_p, t_end = s_near + BOH / 2, t_in - L.RWT

    def P(s, t):
        return at(g["o"], g["yaw"], s, side * t)

    hit = _ne_meets(L, k, _ne_leg_rect(k, s_p - h, s_p + h, k["wall_t"], t_end))
    if not hit:
        return [(P(s_p, k["wall_t"]), P(s_p, t_end))], None
    if TOWER_HIT in hit:
        return None, f"its passage from A meets {hit[:3]}"
    tk0 = _ne_reach(k, hit) + h
    starts = sorted({e + d for _, s0, s1, _ in k["ext"] for e in (s0, s1) for d in (-h, h)
                     if BOH <= e + d <= k["top"] and abs(e + d - s_p) >= 2 * h}, key=lambda s: abs(s - s_p))
    for s1 in starts:
        tk = _ne_knee(L, k, s1, s_p, tk0, t_end)
        if tk is None or _ne_meets(L, k, _ne_leg_rect(k, s1 - h, s1 + h, k["wall_t"], tk - h)) or \
                _ne_meets(L, k, _ne_leg_rect(k, s_p - h, s_p + h, tk + h, t_end)):
            continue
        a2, b2 = _ne_along(s1, s_p, h)
        return [(P(s1, k["wall_t"]), P(s1, tk - h)), (P(a2, tk), P(b2, tk)), (P(s_p, tk + h), P(s_p, t_end))], None
    return None, f"its passage from A meets {hit[:3]}, and no three-leg route round them is clear"


def _ne_knee(L, k, s1, s_p, tk, t_end):
    """The leg along A's middle line out from A (tk) for legs at s1 and s_p: from tk, raised past the far side of each
    block it meets by its half width with its walls until it is clear; None when it meets a tower's footprint or leaves
    no room for the last leg."""
    h = BOH / 2 + L.WT
    a, b = _ne_along(s1, s_p, h)
    while tk + h < t_end:
        hit = _ne_meets(L, k, _ne_leg_rect(k, a, b, tk - h, tk + h))
        if not hit:
            return tk
        if TOWER_HIT in hit:
            return None
        tk = _ne_reach(k, hit) + h
    return None


def _ne_head(L, g, side, s_far, top_s, t_in, t_out):
    """The north-east stair's head: the well's walls round it but on its arrival edge (top_s, the top riser line),
    where the plaza meets the stair's top tread (walls_in: plate_openings grows it no further)."""
    return frame_rect(g, top_s, s_far + L.RWT, side * (t_in - L.RWT), side * (t_out + L.RWT))


def _build_ne(L, g, side, s_near, t_in, t_out, run, legs):
    """The north-east stair at s_near, t_in on A's frame, its head and its passage along legs (_ne_passage's)."""
    O, H = L.O, L.H
    s_far = s_near + run
    st, k = switchback(L, "North-east service stair", g, side, s_far, -1, t_in, t_out, H["L1"], O["plaza_floor"], BOH,
                       n_low=N_LOW)
    well = st["well"]
    well["z1"] = H["RoofTop"]      # the district plate's underside; the crown fills the head's ring up to the plaza
    s_c = project(well["c"], g["o"], g["yaw"])[0]
    well[CROWN] = well_crown(well, -1, k["top_s"] - s_c, L.RWT, O["plaza_floor"])
    head = _ne_head(L, g, side, s_far, k["top_s"], t_in, t_out)
    # its door on the arrival edge across the top flight (the outer strip, t_out - BOH..t_out), facing back along A
    line = (k["P"](k["top_s"], t_out - BOH), k["P"](k["top_s"], t_out))
    L.heads.append(dict(name="North-east service stair", owner="s1", poly=head, z=O["plaza_floor"], limit="plaza",
                        walls_in=True, **{HEAD_DOOR: door_face(L.ctx.yaw(g["yaw"] + 180.0)), HEAD_DOOR_LINE: line}))
    L.solids.append((st["name"], grow(box_poly(st["well"]), L.RWT), H["L1Slab"], O["plaza_floor"], "stair"))
    s_p = k["s_near"] + BOH / 2
    b = legs[-1][1]                         # on the well wall's outer face: the well's opening carries it in
    cors = [corridor(L, NE_PASSAGE if len(legs) == 1 else f"{NE_PASSAGE} leg {i + 1}", p, q, BOH, "L1", "aisle")
            for i, (p, q) in enumerate(legs)]
    _butt(L, g, cors[0], legs[0][0])
    if len(cors) == 3:                      # the legs out from A and on to the well end open on the middle leg's walls
        _butt(L, cors[1], cors[0], legs[0][1])
        _butt(L, cors[1], cors[2], legs[2][0])
    pas = cors[-1]
    open_corridor(pas, b, BOH, st["name"])
    patch(L, b, pas["yaw"], BOH, 2 * L.RWT, "L1", pas["name"], st["name"])
    well["openings"] = [dict(side="v-" if side > 0 else "v+", s=project(b, well["c"], well["yaw"])[0], width=BOH,
                             z=H["L1"], height=DOOR_H)]
    L.floors.append((f"{st['name']} foot", rect_poly(k["P"](s_p, t_in + BOH / 2), g["yaw"], BOH, BOH), "L1", "aisle"))
    L.arrivals.append((f"{st['name']} foot", k["P"](s_p, t_in + BOH / 2), "L1", "aisle"))


def _butt(L, wall, end, p):
    """Corridor end's open end at p on corridor wall's wall face: an opening in each and the floor through the wall."""
    open_corridor(wall, p, BOH, end["name"])
    open_corridor(end, p, BOH, wall["name"])
    patch(L, p, end["yaw"], BOH, 2 * L.WT, "L1", wall["name"], end["name"])


# ---- the dock, its ramp and the goods lift --------------------------------------------------------------------------
def _goods_place(L, P, s_hi, t0, depth, blk, low):
    """The goods lift's centre past the hall's far end along A (s_hi, its clear end), its door wall in the hall's end
    wall and its door toward the pit onto the platform: the first t out from the hall's near wall where the shaft and
    its plaza head (the shaft and the landing in front of its door) stand on the plaza, SETBACK off the towers and
    GALLERY_GAP off their galleries, the shaft clear of every block; None if none."""
    across, deep = SVC_SHAFT
    s_c = s_hi + L.RWT + deep / 2
    reach = deep + L.RWT + LOBBY
    for i in range(int(DOCK_D / STEP)):
        t_c = t0 + L.RWT + across / 2 + i * STEP
        if t_c + across / 2 + L.RWT > min(t0 + DOCK_D, t0 + depth):
            return None
        c = P(s_c, t_c)
        shaft = grow(rect_poly(c, 0, across, deep), L.RWT)
        head = rect_poly(at(c, GOODS_DOOR, reach / 2 - deep / 2, 0), GOODS_DOOR, reach, across)
        # its L2 stop: the lobby in front of the door and a passage square from L2 A's wall (goods_lift's)
        s_l = s_c - deep / 2 - L.RWT - LOBBY / 2
        l2 = frame_rect(L.gallery["A"], s_l - LOBBY / 2 - L.RWT, s_l + LOBBY / 2 + L.RWT, DOCK_SIDE * (L.GW / 2 + L.WT),
                        DOCK_SIDE * (t_c + across / 2 + L.RWT))
        if on_plaza(L, shaft + head) and towers_clear(L, shaft, SETBACK) and towers_clear(L, head, SETBACK) and \
                gallery_gap(L, shaft) >= GALLERY_GAP and gallery_gap(L, head) >= GALLERY_GAP and \
                not clear(shaft, blk) and not clear(l2, low):
            return c
    return None


def dock(L):
    """The dock hall, its ramp and the goods lift (the module docstring): the nearest place out from A, then the
    farthest along it short of A's raft slot, where they all fit."""
    O, H = L.O, L.H
    g = L.gallery["A"]
    side = DOCK_SIDE
    wall_t = g["width"] / 2 + L.WT
    # the ramp's level foot is inside the hall: its portal wall, and the dock module's drain across the opening at the
    # apron's back; the ramp's slope runs from its head to the portal's outer face
    depth = DOCK_D + APRON - L.RWT
    length = (O["street"] - (H["L1"] - DOCK_H)) / RAMP_SLOPE
    top = _a_limit(L)
    blk = blocks(L, "L1", skip=(g["name"],)) + l12_reserve(L) + _column_lines(L)
    reach_at = _passage_reach(L, g, side, top, blk)
    bends = _bend_starts(L, blk)
    low = blocks(L, "L2") + l2_reserve(L) + l12_reserve(L)
    seen = {}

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
            foot = t0 + depth + L.RWT
            if math.hypot(*P(s_m, foot)) < L.O["plaza_r"]:
                continue
            ramp = seg_poly(P(s_m, foot), P(s_m, foot + length), RAMP_W)
            if not on_plaza(L, ramp) or not towers_clear(L, ramp, SETBACK) or gallery_gap(L, ramp) < GALLERY_GAP:
                continue
            hall = frame_rect(g, s_m - DOCK_LEN / 2 - L.RWT, s_m + DOCK_LEN / 2 + L.RWT, side * t_h,
                              side * (t0 + depth))
            if not towers_clear(L, hall, SETBACK) or clear(hall, blk):
                continue
            route = None
            if i == 0:
                route = (s_m, [], g)
            else:
                s_p = _dock_passage(reach_at, s_m, t_h, L.RWT)
                route = (s_p, [(P(s_p, wall_t), P(s_p, t_h))], g) if s_p is not None else \
                    _bend_route(L, P, bends, s_m, t_h, blk, seen)
            if route is None:
                continue
            c = _goods_place(L, P, s_m + DOCK_LEN / 2, t0, depth, blk, low)
            if c is None:
                continue
            _build_dock(L, g, side, P, s_m, route, t_h, t0, depth, length, c)
            return
    L.notes.append("dock: no place for the hall, its ramp and the goods lift the SETBACK off the towers; left out")


def _bend_starts(L, blk):
    """Where a two-leg dock passage may leave another gallery: for each gallery (but A) and side whose outward normal
    turns at most TURN_MAX from the hall's approach (archive +u, plan south), every whole-stud s along it short of its
    slot with the first leg's clear reach along that normal: [(gallery, side, s, start point, normal yaw, reach)]."""
    out = []
    for key, g in L.gallery.items():
        if key == "A" or g["kind"] != "gallery" or key not in getattr(L, "slots", {}):
            continue
        for side in (1, -1):
            normal = g["yaw"] + 90 * side
            turn = angle_gap(normal, APPROACH)
            if abs(turn) > TURN_MAX + 1e-3:
                continue
            # the archive routes sit a few 1e-5 degrees off their nominal bearings: held to the corridor module's
            # sharpest mitre (TURN_MAX), the leg leaves the gallery square to within that
            normal = APPROACH + max(-TURN_MAX, min(TURN_MAX, turn))
            wall_t = g["width"] / 2 + L.WT
            top = L.slots[key]["face"] - WIDE
            for s0 in range(math.ceil(WIDE), math.floor(top), BEND_STEP):
                a = at(g["o"], g["yaw"], s0, side * wall_t)

                def ok(t, a=a, normal=normal):
                    leg = grow(rect_poly(at(a, normal, t / 2, 0), normal, t, WIDE), L.WT)
                    return towers_clear(L, leg, 0.0) and not clear(leg, [b for b in blk if b[0] != g["name"]])

                lo, hi = 0.0, T_MAX
                if not ok(BOH):
                    continue
                while hi - lo > STEP:
                    mid = (lo + hi) / 2
                    lo, hi = (mid, hi) if ok(mid) else (lo, mid)
                out.append((g, side, s0, a, normal, lo))
    return out


def _bend_route(L, P, bends, s_m, t_h, blk, seen):
    """A two-leg passage to the hall's near wall at t_h: out of another gallery along its normal, then a mitred turn
    onto the approach to a door within the hall's wall; (door s along A, [(a, b) per leg], its gallery) or None.
    seen caches each door point's answer (neighbouring halls share door points)."""
    span = DOCK_LEN / 2 - WIDE / 2 - L.RWT
    for k in range(int(2 * span / STEP) + 1):
        off = (k + 1) // 2 * STEP * (1 if k % 2 else -1)
        if abs(off) > span:
            break
        key = (t_h, s_m + off)
        if key not in seen:
            seen[key] = _bend_to(L, bends, P(s_m + off, t_h), blk)
        if seen[key] is not None:
            return (s_m + off,) + seen[key]
    return None


def _bend_to(L, bends, door, blk):
    """The two legs to one door point (the hall wall's outer face): ([(a, b) per leg], gallery) or None."""
    d = dirv(APPROACH)
    for g, side, s0, a, normal, reach in bends:
        n = dirv(normal)
        # the knee on the start's normal line where a leg along the approach reaches the door
        den = n[0] * d[1] - n[1] * d[0]
        if abs(den) < 1e-9:
            continue
        w = (door[0] - a[0], door[1] - a[1])
        l1 = (w[0] * d[1] - w[1] * d[0]) / den
        l2 = (n[0] * w[1] - n[1] * w[0]) / den
        if not (BOH <= l1 <= reach and l2 >= BOH):
            continue
        knee = at(a, normal, l1, 0)
        leg2 = grow(rect_poly(at(knee, APPROACH, l2 / 2, 0), APPROACH, l2, WIDE), L.WT)
        if towers_clear(L, leg2, 0.0) and not clear(leg2, blk):
            return ([(a, knee), (knee, door)], g)
    return None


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


def _build_dock(L, g, side, P, s_m, route, t_h, t0, depth, length, c):
    O, H = L.O, L.H
    wall_t = g["width"] / 2 + L.WT
    hc = P(s_m, t0 + depth / 2)
    yaw = g["yaw"] if side > 0 else g["yaw"] + 180
    if t0 == wall_t:              # the hall abuts A: A's wall is its side
        hall = room(L, "Dock hall", "dock", "L1", hc, yaw, DOCK_LEN, depth, omit=("v-",))
        hall["on"] = g["name"]
        door_to_corridor(L, hall, "v-", 0.0, WIDE, g)
    else:                         # a passage (one leg from A, or two from another gallery) to the hall's own wall
        hall = room(L, "Dock hall", "dock", "L1", hc, yaw, DOCK_LEN, depth)
        s_p, legs, g_from = route
        name = "Dock passage" if len(legs) == 1 else "Dock passage leg %d"
        cors = [corridor(L, name if len(legs) == 1 else name % (k + 1), a, b, WIDE, "L1", "primary",
                         kind="corridor" if len(legs) == 1 else "branch") for k, (a, b) in enumerate(legs)]
        a, b = legs[0][0], legs[-1][1]
        first, last = cors[0], cors[-1]
        open_corridor(g_from, a, WIDE, first["name"])
        open_corridor(first, a, WIDE, g_from["name"])
        patch(L, a, first["yaw"], WIDE, 2 * L.WT, "L1", g_from["name"], first["name"], "primary")
        for c1, c2 in zip(cors, cors[1:]):     # the mitred knee
            patch(L, c1["b"], c1["yaw"], WIDE, WIDE, "L1", c1["name"], c2["name"], "primary")
            patch(L, c1["b"], c2["yaw"], WIDE, WIDE, "L1", c1["name"], c2["name"], "primary")
        hall["doors"].append(dict(side="v-", s=(s_p - s_m) * (1 if side > 0 else -1), width=WIDE, to=last["name"]))
        open_corridor(last, b, WIDE, hall["name"])
        patch(L, at(b, last["yaw"], L.RWT / 2, 0), last["yaw"], WIDE, L.RWT, "L1", last["name"], hall["name"],
              "primary")
        L.targets.append(("Dock hall door", at(b, last["yaw"], -AISLE / 2 - 0.5, 0), "L1", "aisle"))
    hall["floor"] = H["L1"] - DOCK_H
    L.walk_skip.add(hall["name"])
    platform = dict(c=P(s_m, t0 + DOCK_D / 2), yaw=g["yaw"], w=DOCK_LEN, d=DOCK_D, z0=H["L1"] - DOCK_H, z1=H["L1"])
    L.floors.append(("dock platform", box_poly(platform), "L1", "aisle"))
    edge = t0 + DOCK_D
    bays = [dict(c=P(s_m + (k - (BAYS - 1) / 2) * BAY_W, edge), yaw=g["yaw"] - 90 * side, width=BAY_W)
            for k in range(BAYS)]
    across, deep = SVC_SHAFT
    door_yaw = GOODS_DOOR
    front = at(c, door_yaw, deep / 2 + L.RWT + LIFT_DOOR, 0)
    # past the hall's far end: its door wall stands in the hall's end wall (a lift landing there, DOOR_LIFT)
    hall_end = "u-" if project(c, hall["c"], hall["yaw"])[0] < 0 else "u+"
    hall["doors"].append(dict(side=hall_end, s=project(c, hall["c"], hall["yaw"])[1], width=across + 2 * L.RWT,
                              to=LIFT_IDS["goods"], kind=DOOR_LIFT))
    L.solids.append(("Goods lift shaft", grow(rect_poly(c, 0, across, deep), L.RWT), H["L2Slab"], O["plaza_floor"],
                     "shaft"))
    L.obstacles.append(("goods lift shaft", grow(rect_poly(c, 0, across, deep), L.RWT), "L1"))
    L.goods = dict(c=c, door_yaw=door_yaw, across=across, deep=deep,
                   lobby_c=at(c, door_yaw, deep / 2 + L.RWT + LOBBY / 2, 0))
    foot, head = P(s_m, t0 + depth + L.RWT), P(s_m, t0 + depth + L.RWT + length)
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
    L.sumps.append(dict(name="Dock sump", c=P(s_m, t0 + depth - RAMP_DRAIN_W - SUMP["w"]), level="L1", w=SUMP["w"],
                        z0=H["L1"] - DOCK_H - FINISH_T - SLAB_T - SUMP["depth"], z1=H["L1"] - DOCK_H))
    L.arrivals.append(("dock", P(s_m, t0 + AISLE), "L1", "aisle"))
    L.targets.append(("goods lift door", front, "L1", "aisle"))
    L.spots.append(("L1 dock", P(s_m - DOCK_LEN / 2 + AISLE + BAY_W / 2, t0 + DOCK_D / 2), H["L1"],
                    g["yaw"] - 90 * side))
