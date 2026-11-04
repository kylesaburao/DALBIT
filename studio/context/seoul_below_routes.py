"""Seoul 2100 (brief 42), s5's Below section: the circulation's layout steps (seoul_below.py is the entry).

The stage pit with its square spiral, the stage lift and the hub under it; galleries A to D; the riser vestibules and
their branches; the rooms along the galleries; the L1 to L2 switchbacks; the concourse stairs and their arcs. Each step
adds records to the Layout (seoul_below_base) in the local frame; seoul_below_layout.layout(ctx) runs them in order.
"""
import math
import sys
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))   # the sibling seoul_below_* modules
from seoul_below_clear import OTHER_SOLIDS, axis_entry, blocks, clear, l12_reserve, towers_clear  # noqa: E402
from seoul_below_stair import KEY_HEAD  # noqa: E402
from seoul_below_base import (  # noqa: E402
    AISLE, BOH, BRANCH_LEGS, CHOICES, DOOR_H, DOOR_OFF, FLUSH, GALLERY_ROUTES, GRID, GUARD_T, HEAD_MARGIN, JUNCTIONS,
    L12_STAIRS, LEAD_IN, LEG1, LEG1_MAX, LIFT_IDS, LIFT_VALUES, PIT_SIDES, PRIMARY, RING_SIGNS, ROOMS, SPIRAL_PER_SIDE,
    STAIR_RISER, STAIR_T, STAIR_TREAD, STEP, SUMP, TURN_MAX, TURN_STEP, VEST, add, angle_gap, at, box_poly,
    chord_corridors, corridor, cpoly, dirv, gallery_yaw, grow, heading, inside_convex, level_z, ngon, open_corridor,
    patch, project, rect_poly, ring_reach, room, room_on, rpoly, sat_depth, seg_poly, side_point, side_yaw, DOOR_OPENING,
)

# ---- the stage pit, its square spiral, the stage lift and the hub --------------------------------------------------
def stage(L):
    """The pit (the archive's retaining wall as s2's 60-gon), the stage lift (the archive's shaft) in its core, the
    largest square spiral round it inside the wall's inner face, and the round L2 hub under the pit."""
    ctx, O, H = L.ctx, L.O, L.H
    pw = ctx.objects["basement.stage_pit_retaining.001"]["geometry"]
    pc = (ctx.studs(pw["center_xy"][0]), ctx.studs(pw["center_xy"][1]))
    r_c, t = ctx.studs(pw["centerline_radius_m"]), ctx.studs(pw["thickness_m"])
    cos_h = math.cos(math.radians(180 / PIT_SIDES))
    inner = ngon(pc, r_c - t / 2 / cos_h, PIT_SIDES, 0)
    outer = ngon(pc, r_c + t / 2 / cos_h, PIT_SIDES, 0)
    # the spiral climbs whole risers to the deck top, so the pit floor stands that many risers under it, a fraction of
    # a riser over L1: each gallery's entry takes a threshold wedge for the step (the fit-out's)
    L.spiral_n = round((O["deck_top"] - H["L1"]) / STAIR_RISER)
    L.pit = dict(c=pc, r=r_c, t=t, z0=O["deck_top"] - L.spiral_n * STAIR_RISER, z1=O["slab_under"], inner=inner,
                 outer=outer, openings=[])
    L.floors.append(("pit", inner, "L1", "aisle"))
    L.solids.append(("pit", outer, H["L1Slab"], O["slab_under"], "pit"))
    lift = O["lift"]
    core = (lift["w"] + 2 * L.RWT, lift["d"] + 2 * L.RWT)
    lo, hi = max(core) / 2, r_c
    for _ in range(60):
        mid = (lo + hi) / 2
        if all(inside_convex(p, inner) for p in rect_poly(lift["c"], 0, 2 * mid, 2 * mid)):
            lo = mid
        else:
            hi = mid
    spiral(L, lift["c"], core, math.floor(lo / GRID) * GRID)
    L.obstacles.append(("stage lift core", rect_poly(lift["c"], 0, *core), "L1"))
    L.hub = dict(c=pc, r=r_c, t=t, z0=H["L2"], z1=H["L2RoofTop"], inner=inner, outer=outer, openings=[])
    L.floors.append(("hub", inner, "L2", "primary"))
    L.solids.append(("hub", outer, H["L2Slab"], H["L2RoofTop"], "hub"))
    L.sumps.append(dict(name="Hub sump", c=pc, level="L2", w=SUMP["w"],
                        z0=H["L2Slab"] - SUMP["depth"], z1=H["L2"]))
    L.spots.append(("L2", at(pc, 90, 0, AISLE + SUMP["w"]), H["L2"], 90.0))


SPIRAL_CORNERS = ("+-", "++", "-+", "--")   # counter-clockwise: side k runs from corner k to corner k + 1
EPS_PLAN = 1e-6    # why: plan lengths under this are rounding, not a gap


def spiral_layouts(L, sc, core, Hs):
    """Every square spiral round the core: from a foot corner (on the floor), counter-clockwise or clockwise, a first
    flight of m0 risers, then flights as long as each side holds treads, corner landings between, the last flight
    reaching the deck top. Yields (start, turn, m0, pieces); a piece is (kind, side or corner, poly, z_low, z_top,
    flight) with z_low its lowest tread's top. A flight is its band's full width, so its open edge and the corner
    landings' lie in one plane and its other edge on the core's face."""
    O, H = L.O, L.H
    n = L.spiral_n
    riser = STAIR_RISER
    z_pit = O["deck_top"] - n * riser
    hu, hv = core[0] / 2, core[1] / 2
    bu, bv = Hs - hu, Hs - hv
    corner = {"+-": (hu + bu / 2, -hv - bv / 2), "++": (hu + bu / 2, hv + bv / 2),
              "-+": (-hu - bu / 2, hv + bv / 2), "--": (-hu - bu / 2, -hv - bv / 2)}
    band = {0: rect_poly(add(sc, (hu + bu / 2, 0)), 0, bu, 2 * hv), 1: rect_poly(add(sc, (0, hv + bv / 2)), 0, 2 * hu, bv),
            2: rect_poly(add(sc, (-hu - bu / 2, 0)), 0, bu, 2 * hv), 3: rect_poly(add(sc, (0, -hv - bv / 2)), 0, 2 * hu,
                                                                                     bv)}
    for start in range(4):
        for turn in (1, -1):
            per0 = None
            for m0 in range(1, SPIRAL_PER_SIDE + 1):
                pieces, k, ci = [], 0, start
                key = SPIRAL_CORNERS[ci]
                pieces.append(("landing", key, rect_poly(add(sc, corner[key]), 0, bu, bv), z_pit, z_pit, None))
                first = True
                ok = True
                while k < n:
                    cj = (ci + turn) % 4
                    side = ci if turn > 0 else cj
                    along_v = side in (0, 2)
                    per = min(SPIRAL_PER_SIDE, int((2 * (hv if along_v else hu)) // STAIR_TREAD) + 1)
                    m = min(m0 if first else per, n - k)
                    if m > per:
                        ok = False
                        break
                    first = False
                    a, b = add(sc, corner[SPIRAL_CORNERS[ci]]), add(sc, corner[SPIRAL_CORNERS[cj]])
                    d = dirv(heading(a, b))
                    fa = add(a, d, (bv if along_v else bu) / 2)
                    fb = add(fa, d, (m - 1) * STAIR_TREAD)
                    z0 = z_pit + k * riser
                    fl = dict(a=fa, b=fb, width=bu if along_v else bv, z0=z0, z1=z0 + m * riser, risers=m)
                    pieces.append(("flight", side, band[side], z0 + riser, z0 + m * riser, fl))
                    k += m
                    ci = cj
                    key = SPIRAL_CORNERS[ci]
                    z = z_pit + k * riser
                    pieces.append(("landing", key, rect_poly(add(sc, corner[key]), 0, bu, bv), z, z, None))
                if ok:
                    yield start, turn, m0, pieces, riser, (bu, bv), corner
            del per0


def spiral_fails(L, pieces, riser, door_side):
    """Why a spiral can't be built (an empty list when it can): headroom over every piece from the one above it,
    the head (pieces under DOOR_H of the deck's underside) inside s2's radius, and in front of the lift's door
    headroom at L1 and plain deck at the top."""
    O, H = L.O, L.H
    why = []
    pc = L.pit["c"]
    for i, p in enumerate(pieces):
        for q in pieces[i + 1:]:
            if q[3] > p[4] and sat_depth(p[2], q[2]) > 1e-6 and q[3] - riser - STAIR_T - p[4] < DOOR_H - 1e-6:
                why.append(f"headroom {q[3] - riser - STAIR_T - p[4]:.2f} over {p[0]} {p[1]}")
    for p in pieces:
        head = O["deck_under"] - p[4] < DOOR_H and p[4] < O["deck_top"] - 1e-6
        if head and max(math.dist(pc, c) for c in p[2]) > O["head_r"] + 1e-6:
            why.append(f"head piece {p[0]} {p[1]} reaches r {max(math.dist(pc, c) for c in p[2]):.2f}")
        if p[0] == "flight" and p[1] == door_side:
            if p[3] - riser - STAIR_T < L.pit["z0"] + DOOR_H - 1e-6:
                why.append(f"under DOOR_H over the lift door at L1 ({p[3] - riser - STAIR_T - L.pit['z0']:.2f})")
            if head:
                why.append("the deck in front of the lift door is in the head")
    return why


def spiral(L, sc, core, Hs):
    """The square spiral round the stage lift's core: the first buildable layout (spiral_layouts' order) with the
    lift's door toward gallery A (archive +v, plan +x), else toward -v (b3: a lift door faces plan +x or -x)."""
    O, H = L.O, L.H
    found = None
    for door_side, door_yaw in ((1, 90.0), (3, -90.0)):
        for start, turn, m0, pieces, riser, (bu, bv), corner in spiral_layouts(L, sc, core, Hs):
            if not spiral_fails(L, pieces, riser, door_side):
                found = (door_side, door_yaw, start, turn, m0, pieces, riser, (bu, bv), corner)
                break
        if found is not None:
            break
        L.notes.append(f"stage spiral: no layout with the lift door toward archive {door_yaw:+.0f} deg")
    if found is None:
        door_side, door_yaw = 3, -90.0
        start, turn, m0, pieces, riser, (bu, bv), corner = next(spiral_layouts(L, sc, core, Hs))
        L.notes.append("stage spiral: no layout passes; " + "; ".join(spiral_fails(L, pieces, riser, 3)[:3]))
    L.spiral = dict(sc=sc, core=core, H=Hs, band=(bu, bv), riser=riser, pieces=pieces, door_side=door_side,
                    door_yaw=door_yaw, start=SPIRAL_CORNERS[start], turn="ccw" if turn > 0 else "cw", m0=m0)
    flights = [p[5] for p in pieces if p[0] == "flight"]
    landings = spiral_landings(sc, pieces, corner, (bu, bv))
    for p in pieces:
        if p[3] - riser - STAIR_T < L.pit["z0"] + DOOR_H and not (p[0] == "landing" and p[4] <= L.pit["z0"] + 1e-6):
            L.obstacles.append((f"spiral {p[0]} {p[1]} at {p[4] - L.pit['z0']:.1f}", p[2], "L1"))
    foot = pieces[0]
    fc = add(sc, corner[SPIRAL_CORNERS[start]])
    L.arrivals.append(("stage spiral foot", fc, "L1", "aisle"))
    L.targets.append(("stage spiral foot", fc, "L1", "aisle"))
    L.floors.append(("stage spiral foot", foot[2], "L1", "aisle"))
    lift = O["lift"]
    for p in pieces:
        if O["deck_under"] - p[4] < DOOR_H and p[4] < O["deck_top"] - 1e-6:
            L.heads.append(dict(name=f"Stage spiral {p[0]} {p[1]} at riser {round(p[4] - L.pit['z0'])}", owner="s2",
                                poly=p[2],
                                z=O["deck_top"], limit="stage"))
    L.heads.append(dict(name="Stage lift deck footprint", owner="s2", poly=rect_poly(lift["c"], 0, *core),
                        z=O["deck_top"], limit="stage"))
    # no well: the spiral arrives through s2's deck, whose underside is its head (seoul_below_stair's KEY_HEAD)
    L.stairs.append(dict(name="Stage spiral", kind="spiral", level="L1", flights=flights, landings=landings,
                         well=None, core=dict(c=sc, yaw=0.0, w=core[0], d=core[1]),
                         width=min(f["width"] for f in flights), cls="aisle", **{KEY_HEAD: O["deck_under"]}))
    L.solids.append(("stage spiral", rect_poly(sc, 0, 2 * Hs, 2 * Hs), H["L1"], O["deck_top"], "spiral"))
    stage_lift(L, core, door_yaw)


def spiral_landings(sc, pieces, corner, band):
    """The spiral's landing records: each corner's square, carried back along the band of the flight arriving at it
    from that flight's last riser line, at its top, so the flight's head meets the landing (a flight is whole treads,
    shorter than its band). The pieces keep the corner squares: the flight's band piece already holds the carried part
    at the flight's top (headroom, s2's deck heads)."""
    bu, bv = band
    out, prev = [], None
    for p in pieces:
        if p[0] == "flight":
            prev = p[5]
            continue
        c, w, d = add(sc, corner[p[1]]), bu, bv
        if prev is not None and prev["risers"] > 1:
            u = dirv(heading(prev["a"], prev["b"]))
            along_v = abs(u[1]) > abs(u[0])
            gap = math.dist(prev["b"], c) - (bv if along_v else bu) / 2
            if gap > EPS_PLAN:
                c = add(c, u, -gap / 2)
                w, d = (w, d + gap) if along_v else (w + gap, d)
        out.append(dict(c=c, yaw=0.0, w=w, d=d, z=p[4]))
        prev = None
    return out


def stage_lift(L, core, door_yaw):
    """The stage lift: the archive's shaft as its void in a core of the kit's walls, its one door toward door_yaw,
    stops PIT (L1) and STAGE (the deck, its glass head s2's). STAGE is flush (the lifts module): its door face is the
    edge of s2's deck opening, the lift's footprint and its trim."""
    O = L.O
    lift = O["lift"]
    front = at(lift["c"], door_yaw, core[1] / 2 + AISLE / 2 + GRID, 0)
    deck = "STAGE"
    add_lift(L, "stage", lift["c"], lift["w"], lift["d"], door_yaw, [
        ("PIT", L.pit["z0"], None, False, front), (deck, O["deck_top"], None, True, None)], players_only=True)
    L.lifts[-1][FLUSH] = (deck,)
    L.targets.append(("stage lift door", front, "L1", "aisle"))
    spot = at(L.pit["c"], door_yaw - 90, min(math.dist(L.pit["c"], q) for q in L.pit["inner"]) - AISLE, 0)
    L.spots.append(("L1 stage pit", spot, L.pit["z0"], door_yaw + 90))


def add_lift(L, key, c, void_face, void_deep, door_yaw, stops, players_only=False):
    """A lift: its void (void_face along its door face, void_deep across it) inside the kit's walls, its one door
    toward door_yaw (archive +v or -v: plan +x or -x), the car inside (the lifts module's running gaps and car walls),
    and its stops (key, floor z, lobby room or None, head, staff point or None)."""
    v = LIFT_VALUES
    car = (void_face - 2 * v["CAR_WALL"] - 2 * v["CAR_GAP"], void_deep - v["CAR_FRONT"] - v["CAR_WALL"] -
           2 * v["CAR_GAP"], DOOR_H + HEAD_MARGIN)
    L.lifts.append(dict(id=LIFT_IDS[key], c=c, face=void_face + 2 * L.RWT, deep=void_deep + 2 * L.RWT,
                        door_yaw=door_yaw, players_only=players_only, car=car, stops=stops))


# ---- galleries ------------------------------------------------------------------------------------------------------
def galleries(L):
    """A, B and C from the pit along the archive's routes to where each axis enters its tower's footprint
    (ctx.footprints(), less a wall; seoul_below_slots runs each on into its raft slot), each with an L2 twin to its
    plant reach; D (spur) to the arrival stair."""
    ctx, O = L.ctx, L.O
    W, pit = L.GW, L.pit
    for key in GALLERY_ROUTES:
        yaw = gallery_yaw(ctx, key)
        face = axis_entry(O["towers"][key]["poly"], pit["c"], yaw)
        if face is None:
            raise ValueError(f"seoul_below: gallery {key}'s axis never meets {O['towers'][key]['name']}'s footprint")
        s0 = ring_reach(pit, yaw, 0.0, W / 2 + L.WT)       # on the pit wall's outer face (module docstring)
        g = corridor(L, f"Gallery {key}", at(pit["c"], yaw, s0, 0), at(pit["c"], yaw, face - L.WT, 0), W, "L1",
                     "primary", kind="gallery")
        g["axis"], g["key"], g["o"], g["tower"] = yaw, key, pit["c"], O["towers"][key]["name"]
        L.gallery[key] = g
        ring_opening(L, pit, g, "pit")
    if CHOICES["spur_d"]:
        gallery_d(L)


def ring_opening(L, ring, cor, ring_name):
    """An opening in a round wall (the pit or the hub) where corridor cor meets it, and the floor through it. The
    corridor starts on the wall's outer face, open (no end wall); the opening is the ring's: its cut, centred on the
    corridor's axis (offset from the radial line), and its portal, the fill squaring the opening off to the
    corridor's end line across the corridor's walls, from its slab's underside to its roof's top."""
    yaw = cor["yaw"]
    off, reach = project(cor["a"], ring["c"], yaw)[::-1]
    zb, zt = level_z(L, cor["level"])[:2]
    ring["openings"].append(dict(yaw=yaw, width=cor["width"], height=DOOR_H, to=cor["name"], c=cor["a"], offset=off,
                                 portal=dict(reach=reach, half=cor["width"] / 2 + L.WT, z0=zb, z1=zt)))
    open_corridor(cor, cor["a"], cor["width"], ring_name, sign=RING_SIGNS[ring_name])
    depth = 2 * L.WT + cor["width"] / 4
    L.patches.append((rect_poly(at(cor["a"], yaw, -depth / 2, 0), yaw, depth + 2 * GRID, cor["width"]),
                      cor["level"], cor["name"], ring_name, cor["cls"]))


def gallery_d(L):
    """D: along -v from the pit, its centre line moved toward -u the least that keeps a wall's width of earth off T08's
    pad and riser well, then a jog chord onto the arrival axis (u 0) and a lead of AISLE on the axis to the arrival
    stair's foot (the jog's end square to the well, the walk's arrival point on the lead), the knee the nearest the pit
    (whole STEPs out from the vertex that set the move) whose chords keep that earth too; the arrival stair is
    straight on the axis, descending inward from the grand entrance's threshold."""
    O, H, W, pit = L.O, L.H, L.GW, L.pit
    yaw = -90.0
    reach = W / 2 + L.WT
    near = [grow(box_poly(p), L.WT) for p in O["pads"] + [r for r in O["risers"]]
            if p["c"][1] < 0 and min(q[0] for q in box_poly(p)) < reach and max(q[0] for q in box_poly(p)) > -reach]
    lo_u, lo_s = min([min((q[0], -q[1]) for q in poly) for poly in near] + [(reach, 0.0)])
    shift = min(0.0, lo_u - reach)
    L.d_shift = shift
    s0 = ring_reach(pit, yaw, shift, W / 2 + L.WT)
    rise = O["concourse_top"] - H["L1"]
    n = math.ceil(rise / STAIR_RISER - 1e-9)
    run = (n - 1) * STAIR_TREAD
    top = O["threshold"]
    foot = top - run
    end = (0.0, -(foot - L.RWT))
    lead = (0.0, end[1] + AISLE)
    knee = None
    if shift < 0:
        s_k = max(lo_s, s0)
        while s_k < -lead[1]:
            envs = [grow(seg_poly(a, b, W), L.WT) for a, b in (((shift, -s_k), lead), (lead, end))]
            if all(sat_depth(e, q) <= 1e-6 for e in envs for q in near):
                knee = (shift, -s_k)
                break
            s_k += STEP
        if knee is None:
            raise ValueError("seoul_below: gallery D finds no jog onto the arrival axis clear of T08")
    g = corridor(L, "Gallery D", (shift, -s0), knee or end, W, "L1", "primary", kind="gallery")
    g["axis"], g["key"], g["o"] = yaw, "D", (shift, 0.0)
    L.gallery["D"] = g
    ring_opening(L, pit, g, "pit")
    last = g
    if knee is not None:
        jog = corridor(L, "Gallery D jog", knee, lead, W, "L1", "primary", kind="gallery")
        last = corridor(L, "Gallery D lead", lead, end, W, "L1", "primary", kind="gallery")
        g["chain"] = [jog, last]
        patch(L, knee, heading(g["a"], lead), W, W / 4, "L1", g["name"], jog["name"], "primary")
        patch(L, lead, heading(knee, end), W, W / 4, "L1", jog["name"], last["name"], "primary")
    width = PRIMARY
    c = (0.0, -(foot + top) / 2)
    st = dict(name="Arrival stair D", kind="straight", level="L1", width=width, cls="primary",
              flights=[dict(a=(0.0, -foot), b=(0.0, -top), width=width, z0=H["L1"], z1=O["concourse_top"],
                            risers=n)], landings=[], core=None,
              well=dict(c=c, yaw=yaw, w=run, d=width, z0=H["L1"], z1=O["slab_under"]))
    L.stairs.append(st)
    open_corridor(last, end, W, st["name"], height=H["H1"])    # open on the well's outer face; the well's exit
    patch(L, (0.0, -foot), yaw, width, 2 * L.RWT, "L1", last["name"], st["name"], "primary")
    poly = rect_poly(c, yaw, run, width)
    L.solids.append((st["name"], grow(poly, L.RWT), H["L1Slab"], O["slab_under"], "stair"))
    L.heads.append(dict(name="Arrival stair D", owner="s2", poly=straight_head(L, st, O["slab_under"]),
                        z=O["concourse_top"], limit="concourse"))
    L.arrivals.append(("arrival stair D foot", at(end, yaw, -AISLE, 0), "L1", "primary"))


# ---- risers, vestibules and branches --------------------------------------------------------------------------------
def risers(L):
    """Each compound's riser well under s3's riser box, notched into the pad from the riser to the pad face, a
    vestibule abutting that face, and a branch: a leg out along the face's normal, then square into its gallery."""
    O, H = L.O, L.H
    for i, (pad, ris) in enumerate(zip(O["pads"], O["risers"]), start=1):
        normal = ris["yaw"]
        s_n, s_t = project(ris["c"], pad["c"], normal)
        k = round(((normal - pad["yaw"]) % 180) / 90) % 2
        half = (pad["w"] if k == 0 else pad["d"]) / 2
        inner = s_n - ris["w"] / 2
        depth = half - inner
        well = dict(c=at(pad["c"], normal, inner + depth / 2, s_t), yaw=normal, w=depth, d=ris["d"], z0=H["L1"],
                    z1=ris["z1"])
        face = at(pad["c"], normal, half, s_t)
        # the vestibule stands off the pad face by its own wall (the well's outer face meets that wall's outer face)
        v = room(L, f"Riser vestibule T0{i}", "vestibule", "L1", at(face, normal, L.RWT + VEST / 2, 0), normal - 90,
                 VEST, VEST)
        # the well's own wall opens its full width to the vestibule's ceiling: the vestibule's wall opens with it
        v["doors"].append(dict(side="v-", s=0.0, width=ris["d"] - 2 * GRID, to=f"Riser well T0{i}", kind=DOOR_OPENING))
        patch(L, at(face, normal, L.RWT / 2, 0), normal, ris["d"] - 2 * GRID, L.RWT, "L1", v["name"],
              f"Riser well T0{i}")
        L.floors.append((f"riser well T0{i}", box_poly(well), "L1", "aisle"))
        L.risers.append(dict(compound=i, well=well, vestibule=v, face=face, yaw=normal, pad=pad, riser=ris))
        # the ladder foot is a step inside the well's opening: the walk reaches the vestibule floor in front of it
        L.targets.append((f"T0{i} ladder foot", at(face, normal, L.RWT + AISLE / 2 + GRID, 0), "L1", "aisle"))
        L.solids.append((f"Riser well T0{i}", grow(box_poly(well), L.WT), H["L1Slab"], pad["z0"], "well"))
        branch(L, i, v, face, normal)


def branch_route(L, i, start, normal, g, side):
    """Branch T0i's legs as points [start, knee(s)..., wall]: leg 1 along the vestibule's normal, the last leg square
    into the gallery's wall, a middle leg between them when two legs can't clear the pads, footings and other
    corridors. Each turn at most 60 degrees, every leg at least half a branch's width (its mitre), the last a branch's
    width. None when no route is clear."""
    O = L.O
    solid = [box_poly(p) for p in O["pads"]] + [box_poly(f) for f in O["footings"]]
    solid += [grow(cpoly(c), L.WT) for c in L.corridors if c["level"] == "L1" and c["kind"] != "gallery"
              and not c["name"].startswith(f"Branch T0{i}")]
    solid += [grow(rpoly(r), L.RWT) for r in L.rooms if r["level"] == "L1" and r["name"] != f"Riser vestibule T0{i}"]
    wall_t = g["width"] / 2 + L.WT
    perp = g["yaw"] - 90 * side

    def tail(p):
        s_j, t_k = project(p, g["o"], g["yaw"])
        return at(g["o"], g["yaw"], s_j, side * wall_t), side * t_k - wall_t

    def clear(pts):
        for a, b in zip(pts, pts[1:]):
            env = grow(seg_poly(a, b, BOH), L.WT)
            if any(sat_depth(env, q) > 0 for q in solid):
                return False
        turns = [abs(angle_gap(heading(b, c), heading(a, b))) for a, b, c in zip(pts, pts[1:], pts[2:])]
        return all(t <= TURN_MAX + 1e-6 for t in turns)

    def mitre(turn):
        return (BOH / 2 + L.WT) * math.tan(math.radians(abs(turn) / 2)) + GRID

    best = None
    # plain floats (numpy's would reach the plan's records)
    for lam in [LEG1] + [float(v) for v in np.arange(LEG1 - GRID, 0, -GRID)] + \
            [float(v) for v in np.arange(LEG1 + GRID, LEG1_MAX, GRID)]:
        knee = at(start, normal, lam, 0)
        wall, last = tail(knee)
        turn = angle_gap(perp, normal)
        if lam >= mitre(turn) and last >= mitre(turn) and clear([start, knee, wall]):
            return [start, knee, wall]
    # more legs: headings in TURN_STEP steps, each turn at most TURN_MAX, the shortest clear route
    for n_mid in (1, 2):
        for lam in BRANCH_LEGS:
            k1 = at(start, normal, lam, 0)
            frontier = [([start, k1], normal, lam)]
            for _ in range(n_mid):
                nxt = []
                for pts, hd, total in frontier:
                    for dt in range(-TURN_MAX, TURN_MAX + 1, TURN_STEP):
                        if dt == 0:
                            continue
                        for ln in BRANCH_LEGS:
                            q = at(pts[-1], hd + dt, ln, 0)
                            nxt.append((pts + [q], hd + dt, total + ln))
                frontier = nxt
            for pts, hd, total in sorted(frontier, key=lambda f: f[2]):
                if abs(angle_gap(perp, hd)) > TURN_MAX:
                    continue
                wall, last = tail(pts[-1])
                if last >= BOH and (best is None or total < best[0]) and clear(pts + [wall]):
                    best = (total, pts + [wall])
                    break
        if best is not None:
            return best[1]
    return None


def branch(L, i, v, face, normal):
    """Branch T0i from its vestibule to its gallery along branch_route's legs."""
    H = L.H
    g = L.gallery[JUNCTIONS[i]]
    start = at(face, normal, 2 * L.RWT + VEST, 0)
    side = 1 if project(start, g["o"], g["yaw"])[1] > 0 else -1
    pts = branch_route(L, i, start, normal, g, side)
    if pts is None:
        L.notes.append(f"branch T0{i}: no route clear of the pads; one leg along its vestibule's normal")
        rate = dirv(normal)[0] * dirv(g["yaw"] + 90)[0] + dirv(normal)[1] * dirv(g["yaw"] + 90)[1]
        t_s = project(start, g["o"], g["yaw"])[1]
        pts = [start, add(start, dirv(normal), (side * (g["width"] / 2 + L.WT) - t_s) / rate)]
    name = f"Branch T0{i}"
    legs = [corridor(L, f"{name} leg {k + 1}", a, b, BOH, "L1", "aisle", kind="branch")
            for k, (a, b) in enumerate(zip(pts, pts[1:]))]
    for a, b in zip(legs, legs[1:]):
        patch(L, a["b"], a["yaw"], BOH, BOH, "L1", a["name"], b["name"])
        patch(L, a["b"], b["yaw"], BOH, BOH, "L1", a["name"], b["name"])
    wall = pts[-1]
    v["doors"].append(dict(side="v+", s=0.0, width=BOH, to=legs[0]["name"]))
    open_corridor(legs[0], start, BOH, v["name"])
    patch(L, at(start, normal, -L.RWT / 2, 0), normal, BOH, L.RWT, "L1", v["name"], legs[0]["name"])
    open_corridor(g, wall, BOH, legs[-1]["name"], height=H["H1"])
    open_corridor(legs[-1], wall, BOH, g["name"], height=H["H1"])
    patch(L, wall, legs[-1]["yaw"], BOH, 2 * L.WT, "L1", legs[-1]["name"], g["name"])
    L.junctions[i] = (g["key"], project(wall, g["o"], g["yaw"])[0], side)
    v["branch"] = [c["name"] for c in legs]


# ---- rooms along the galleries --------------------------------------------------------------------------------------
def gallery_rooms(L):
    """ROOMS beside each gallery (the headliner's WC is inside its suite, the crew module's), each at its own s0 on its
    own side when it stands there clear of what is placed and short of its tower's footprint; else at the nearest s0
    that is, along that side from its own outward, then along the other side. A room its own gallery can't hold waits
    in L.room_moves for moved_rooms, which runs after the plaza pieces (the dock, the service stair) have their
    places."""
    L.room_moves = []
    for key, rows in ROOMS.items():
        for row in rows:
            if not _place_room(L, key, key, row):
                L.room_moves.append((key, row))


def moved_rooms(L):
    """The rooms gallery_rooms couldn't hold beside their own gallery, each beside another (in reverse key order, the
    arrival spur D first), a note naming the move; one that fits nowhere is left out with a note."""
    for key, row in L.room_moves:
        if not any(_place_room(L, key, k, row) for k in reversed(list(L.gallery)) if k != key):
            L.notes.append(f"room {row[0]}: no place beside any gallery short of its tower; left out")


def _place_room(L, key, k, row):
    """Room row (of gallery key's ROOMS) beside gallery k at its own spot or the nearest that fits; False if none."""
    name, kind, side, s0, length, depth, door_w = row
    spot = _room_spot(L, L.gallery[k], side, s0, length, depth)
    if spot is None:
        return False
    if (k, spot) != (key, (side, s0)):
        L.notes.append(f"room {name} moves from s {s0} ({'left' if side > 0 else 'right'}) of gallery {key} to s "
                       f"{spot[1]:g} ({'left' if spot[0] > 0 else 'right'}) of gallery {k}, clear of its tower")
    off = DOOR_OFF.get(name)
    room_on(L, L.gallery[k], spot[0], spot[1], length, depth, name, kind, door_w=door_w,
            door_s=None if off is None else spot[1] + length / 2 + off)
    return True


def _room_spot(L, g, side, s0, length, depth):
    """(side, s0) where a room of length x depth stands beside g short of its raft slot, its walls clear of every
    block (walls may touch, never overlap), the L1<->L2 stairs' envelopes, the towers' footprints and every space's
    clear floor (its preferred spot first), or None."""
    blk = [b for b in blocks(L, g["level"], skip=(g["name"],)) + l12_reserve(L)]
    solid = [b for b in blk if b[0].startswith(OTHER_SOLIDS)]      # the other sections' solids: off its walls too
    floors = [(r["name"], rpoly(r)) for r in L.rooms if r["level"] == g["level"]] + solid
    floors += [(c["name"], cpoly(c)) for c in L.corridors if c["level"] == g["level"] and c is not g]
    t_face = g["width"] / 2 + L.WT
    slot = getattr(L, "slots", {}).get(g.get("key"))
    reach = (min(project(q, g["o"], g["yaw"])[0] for r in slot["polys"] for q in r) if slot is not None
             else math.dist(g["o"], g["b"]))

    def fits(sd, s):
        if s < AISLE or s + length + L.RWT > reach:
            return False
        c = at(g["o"], g["yaw"], s + length / 2, sd * (t_face + depth / 2))
        poly = rect_poly(c, g["yaw"], length, depth)
        walls = grow(poly, L.RWT)
        return towers_clear(L, walls, 0.0) and not clear(walls, blk) and not clear(walls, floors)

    if fits(side, s0):
        return (side, s0)
    for sd in (side, -side):
        for k in range(1, int(reach / STEP)):
            for s in (s0 - k * STEP, s0 + k * STEP):
                if fits(sd, s):
                    return (sd, float(s))
    return None


def room_door(L, r, side, s, width, other, other_side, other_s):
    """A door between two rooms through their shared wall (r's side omitted: the other's wall)."""
    r["doors"].append(dict(side=side, s=s, width=width, to=other["name"]))
    other["doors"].append(dict(side=other_side, s=other_s, width=width, to=r["name"]))
    patch(L, at(side_point(r, side, s), side_yaw(r, side), L.RWT / 2, 0), side_yaw(r, side), width, L.RWT,
          r["level"], r["name"], other["name"])
    L.targets.append((f"{r['name']} door", at(side_point(r, side, s), side_yaw(r, side), -AISLE / 2 - GRID, 0),
                      r["level"], "aisle"))


# ---- switchback stairs ----------------------------------------------------------------------------------------------
def switchback_runs(rise_from, rise_to, n_low=None):
    """A switchback's flights (switchback's): (risers in flight 1, in flight 2, the riser, flight 1's run, flight 2's
    run), flight 1 taking n_low risers when given, else the larger half."""
    n = math.ceil((rise_to - rise_from) / STAIR_RISER - 1e-9)
    riser = (rise_to - rise_from) / n
    n1 = n_low if n_low is not None else n - n // 2
    n2 = n - n1
    return n1, n2, riser, (n1 - 1) * STAIR_TREAD, (n2 - 1) * STAIR_TREAD


def switchback(L, name, g, side, s_far, toward, t_in, t_out, rise_from, rise_to, width, n_low=None):
    """A switchback beside corridor g: its two flights side by side across t_in..t_out (t measured outward on `side`),
    along the axis from its far end (the mid landing) at s_far running `toward` (+1 or -1 in s) to its near end, where
    its foot and top both are. Flight 1 (the inner strip, from the foot) rises to the mid landing; flight 2 (the outer
    strip) rises back to the top. Returns the stair record (local) and its key points."""
    n1, n2, riser, run1, run2 = switchback_runs(rise_from, rise_to, n_low)
    land = width       # a landing as deep as its flights are wide
    ax, yaw = g.get("o", g["a"]), g["yaw"]

    def P(s, t):
        return at(ax, yaw, s, side * t)

    t1 = t_in + width / 2
    t2 = t_out - width / 2
    s_mid_edge = s_far + toward * land
    f1 = dict(a=P(s_mid_edge + toward * run1, t1), b=P(s_mid_edge, t1), width=width, z0=rise_from,
              z1=rise_from + n1 * riser, risers=n1)
    f2 = dict(a=P(s_mid_edge, t2), b=P(s_mid_edge + toward * run2, t2), width=width, z0=f1["z1"], z1=rise_to,
              risers=n2)
    s_near = s_mid_edge + toward * (run1 + land)
    length = abs(s_near - s_far)
    s_c = (s_far + s_near) / 2
    well = dict(c=P(s_c, (t_in + t_out) / 2), yaw=yaw, w=length, d=t_out - t_in, z0=rise_from, z1=rise_to)
    landings = [dict(c=P(s_far + toward * land / 2, (t_in + t_out) / 2), yaw=yaw, w=land, d=t_out - t_in,
                     z=f1["z1"]),
                dict(c=P(s_near - toward * land / 2, t1), yaw=yaw, w=land, d=width, z=rise_from)]
    st = dict(name=name, kind="switchback", level=g["level"], flights=[f1, f2], landings=landings, well=well,
              core=None, width=width, cls="primary" if width >= PRIMARY else "aisle")
    L.stairs.append(st)
    return st, dict(foot=P(s_near - toward * land / 2, t1), s_near=s_near, s_far=s_far, top_s=s_mid_edge +
                    toward * run2, P=P, riser=riser)


def beside_corridors(L, st, side, cors):
    """The stair's well beside corridors (on `side` of their axis, its clear face on their walls' outer face): one wall
    between them, the corridors' (the well's `beside`, the stair module's)."""
    st["well"]["beside"] = [dict(side="v-" if side > 0 else "v+", z0=level_z(L, c["level"])[0],
                                 z1=c.get("top", level_z(L, c["level"])[1]), t=L.WT) for c in cors]


def l12_stairs(L):
    """The L1<->L2 switchbacks beside A and C (primary flights): the top at L1 opens into the gallery, the foot at L2
    into the L2 corridor under it, both at the near end."""
    H = L.H
    for key, (side, s0) in L12_STAIRS.items():
        g, g2 = L.gallery[key], L.l2[key]
        t_in = g["width"] / 2 + L.WT
        t_out = t_in + 2 * PRIMARY + L.RWT
        st, k = switchback(L, f"Stair L1-L2 {key}", g, side, s0, 1, t_in, t_out, H["L2"], H["L1"], PRIMARY)
        st["level"] = "L2-L1"
        st["well"]["z1"] = H["L1Ceiling"]
        # the stair arrives inside its well: the top landing across the well from flight 2's head to the near wall
        # carries L1 to the gallery's opening
        st["landings"].append(dict(c=k["P"]((k["top_s"] + k["s_near"]) / 2, (t_in + t_out) / 2), yaw=g["yaw"],
                                   w=abs(k["s_near"] - k["top_s"]), d=t_out - t_in, z=H["L1"]))
        beside_corridors(L, st, side, (g, g2))
        near = k["P"](k["s_near"] - PRIMARY / 2, t_in)
        for cor, level, z in ((g, "L1", H["L1"]), (g2, "L2", H["L2"])):
            open_corridor(cor, near, PRIMARY, st["name"])
            patch(L, near, g["yaw"] + 90 * side, PRIMARY, 2 * L.WT, level, st["name"], cor["name"], "primary")
            land = rect_poly(k["P"](k["s_near"] - PRIMARY / 2, t_in + PRIMARY + L.RWT / 2), g["yaw"], PRIMARY,
                             2 * PRIMARY + L.RWT)
            L.floors.append((f"{st['name']} landing {level}", land, level, "primary"))
        top = k["P"](k["s_near"] - PRIMARY / 2, t_in + PRIMARY / 2)
        L.targets.append((f"{st['name']} top", top, "L1", "aisle"))
        L.targets.append((f"{st['name']} opening", at(near, g["yaw"] + 90 * side, -(L.WT + PRIMARY / 2 + GRID), 0), "L1",
                          "primary"))
        L.arrivals.append((f"{st['name']} foot", top, "L2", "primary"))
        L.solids.append((st["name"], grow(box_poly(st["well"]), L.RWT), H["L2Slab"], H["RoofTop"], "stair"))


# ---- the concourse stairs and their arcs ----------------------------------------------------------------------------
def straight_head(L, st, slab_under):
    """The head over a straight stair's treads whose headroom under s2's slab is under DOOR_H, a guard's width
    longer at its low end (s2's guard line across the opening)."""
    pts = []
    for f in st["flights"]:
        d = dirv(heading(f["a"], f["b"]))
        riser = (f["z1"] - f["z0"]) / f["risers"]
        for k in range(f["risers"]):
            if slab_under - (f["z0"] + (k + 1) * riser) < DOOR_H:
                pts.append(add(f["a"], d, k * STAIR_TREAD))
        if pts:
            pts.append(f["b"])           # the last riser line: past it the concourse floor
    first, last = pts[0], pts[-1]
    yaw = heading(first, last)
    first = at(first, yaw, -GUARD_T, 0)
    c = ((first[0] + last[0]) / 2, (first[1] + last[1]) / 2)
    return rect_poly(c, yaw, math.dist(first, last), st["width"])


def concourse_stairs(L):
    """s2's three straight tangential stairs (two flights in line, a mid landing), each in the band, its outer
    corners on the band's outer face; its foot at the counter-clockwise end, joined to its gallery by a 12-wide arc
    of chords at the foot's radius."""
    O, H = L.O, L.H
    rise = O["concourse_top"] - H["L1"]
    n = math.ceil(rise / STAIR_RISER - 1e-9)
    n1 = n - n // 2
    riser = rise / n
    width = PRIMARY
    run = (n1 - 1) * STAIR_TREAD + width + (n - n1 - 1) * STAIR_TREAD
    half, outer = run / 2, width / 2 + L.RWT
    for key, ang in O["stair_angles"].items():
        g = L.gallery[key]
        d_c = math.sqrt(O["band"][1] ** 2 - half ** 2) - outer
        c = add((0, 0), dirv(ang), d_c)
        down = ang + 90                         # walking down: toward the foot, counter-clockwise
        foot, top = at(c, down, half, 0), at(c, down, -half, 0)
        mid_a = at(foot, down, -(n1 - 1) * STAIR_TREAD, 0)
        mid_b = at(mid_a, down, -width, 0)
        name = f"Concourse stair {key}"
        st = dict(name=name, kind="straight", level="L1", width=width, cls="primary",
                  flights=[dict(a=foot, b=mid_a, width=width, z0=H["L1"], z1=H["L1"] + n1 * riser, risers=n1),
                           dict(a=mid_b, b=top, width=width, z0=H["L1"] + n1 * riser, z1=O["concourse_top"],
                                risers=n - n1)],
                  landings=[dict(c=at(mid_a, down, -width / 2, 0), yaw=down, w=width, d=width,
                                 z=H["L1"] + n1 * riser)],
                  well=dict(c=c, yaw=down, w=run, d=width, z0=H["L1"], z1=O["slab_under"]), core=None)
        L.stairs.append(st)
        poly = rect_poly(c, down, run, width)
        L.solids.append((name, grow(poly, L.RWT), H["L1Slab"], O["slab_under"], "stair"))
        L.heads.append(dict(name=name, owner="s2", poly=straight_head(L, st, O["slab_under"]), z=O["concourse_top"],
                            limit="band"))
        # the arc leaves the well's outer face square, a lead-in chord on the stair's line, then curves at its radius
        face = at(foot, down, L.RWT, 0)
        start = at(face, down, LEAD_IN, 0)
        r_f = math.hypot(*start)
        a0 = heading((0, 0), start)
        a1 = g["axis"] - math.degrees(math.asin((g["width"] / 2 + L.WT) / r_f))
        arc = chord_corridors(L, f"Arc {key}", (0, 0), r_f, a0, a1, L.GW, "L1", "primary", lead=face)
        open_corridor(arc[0], face, L.GW, name, height=H["H1"])
        patch(L, foot, down, width, 2 * L.RWT, "L1", name, arc[0]["name"], "primary")
        end = arc[-1]["b"]
        open_corridor(g, end, L.GW, arc[-1]["name"], height=H["H1"])
        patch(L, end, arc[-1]["yaw"], L.GW, 2 * L.WT + L.GW / 4, "L1", arc[-1]["name"], g["name"], "primary")
        L.arrivals.append((f"{name} foot", at(foot, arc[0]["yaw"], AISLE + GRID, 0), "L1", "primary"))
        L.floors.append((f"{name} foot", rect_poly(at(foot, down, -width / 2, 0), down, width, width), "L1",
                         "primary"))
        st["arc"] = [a["name"] for a in arc]
        st["angle"] = ang
