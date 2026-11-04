#!/usr/bin/env python3
"""The towers' ground lobbies (brief 42, s4; answers 6, 22, 26, 49, 52): seoul_towers.section(ctx) runs this module's
`add(ctx, rows, towers)` and `checks(ctx, tables)`. Each tower gets a Model `Lobby` (stream default) in its Persistent
model, holding the lobby band (z 0 to seoul_towers.LOBBY_TOP, the ground floor's two storeys): its clear glazing with
the gallery junction and the street entrance, the stone floor with brass lines, the oak ceiling with its hidden cove,
the board-formed concrete core with the lift lobby (`LiftLobby`, b3's lift bank landing), the canopy over the street
entrance and the fit-out (reception desk, seating groups, planted trees, the tower's name and the way to the stadium).
Rows through s1's writer (seoul_rows.RowWriter, docs/detail-notes/seoul/rows.md); placement only through ctx and the
tower records (seoul_towers.tower_records), never world coordinates. That is an archive tower's lobby (its record's
source ARCHIVE); a design tower's (answers 87 to 91, 96 to 100) is seoul_towers_lobby_design's, which add() runs for
every design record, and openings() and checks() dispatch the same way.

API
    add(ctx, rows, towers) -> {"Lifts": ..., "LobbyOpenings": ...}, and with a design tower among them also
        "Arrivals" and "Terraces" (seoul_towers_lobby_design's docstring)
    checks(ctx, tables, towers=None) -> [(passed, message)]: seoul_towers_lobby_checks'
    openings(ctx, record) -> [[(x, y), ...], ...]: plan polygons the megaframe's legs keep clear of (the street
        entrance with its canopy, and the gallery junction; a design tower's canopy and joint), from the record alone
        (seoul_towers_frame reads it)
    canopy(rows, plan, kw, box=None): the street entrance's canopy in plan["frame"] (box its (u0, u1, half width),
        default the archive lobby's canopy_box)
    lift_layout, lift_lobby: seoul_towers_lift's (importable from here too; the module docstring there has their
        contract); the shared values, names and helpers are seoul_towers_layout's, the checks
        seoul_towers_lobby_checks', all importable from here
    cove(rows, glass_poly, kw, z_ceiling=ZC), core_skin(rows, lay, kw, z_floor=0.0, z_ceiling=ZC): the hidden cove
        round a glass line and the board-formed core over a lift lobby, at any floor
    tree(rows, plan, c, kw, z_floor=0.0, yaw=None), entrance_leaves(rows, plan, kw, set_in=None, z_floor=0.0): a
        planter tree and the parked entrance leaves, at any floor (the terrace's trees and door use them)

The `Lifts` table: Lifts[towerKey]["Lobby"], the rows lift_lobby returns; their fields are listed in
seoul_towers_lift's docstring.

The `LobbyOpenings` table: per tower key, a list of {kind ("entrance" | "gallery"), poly = [{x, y}, ...] (plan polygon,
as openings()), z0, z1}.

Finishes. Every row's finish is a Kit.Palette entry (P:) but the lift door leaves, "K:SeoulTowers.LiftDoor":
Kit.Finish.LiftDoorDark, which a row can't name (K: reads Kit[table].Finish[entry]); the kit implementer adds
`LiftDoor = Kit.Finish.LiftDoorDark` to Kit.SeoulTowers.Finish; check_kit() (run by this module's suite) fails until
it is there.
Signs: plates P:Brass (Kit.Finish.SignPlate), text P:BlackStone (Kit.Finish.SignText), font key LabelFont; bilingual
plates are two parts, Korean then English. No part takes a CITY feature name (CityLights switches those).

The gallery junction (base's Galleries, recomputed with seoul_towers.gallery_geometry): the gallery's floor and roof
run to uFar inside the envelope; the lobby floor is the base polygon less the gallery's rectangle (u <= uFar,
|v| <= halfWidth), the lobby glass is open under the gallery roof between v = +/- halfWidth, a head over each open bay
from the gallery ceiling to the roof top carries the glass above it, and a glass jamb on each side closes the
gallery's side between its wall's end (the base polygon) and the lobby glass.

The suite: python3 studio/context/tests/seoul_towers_lobby_test.py
"""
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO = HERE.parent.parent
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(HERE.parent / "gates"))
import seoul_rows as SR  # noqa: E402
import seoul_towers as ST  # noqa: E402
import seoul_towers_lobby_design_plan as DP  # noqa: E402
import seoul_towers_loft as TL  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402
from seoul_towers_layout import (  # noqa: E402
    AGENT_R, BACK_T, BACK_TOP, CANOPY_T, CANOPY_W, CAR_SLAB, CHAIR_DEPTH, CHAIR_GAP, CHAIR_W, CLEAR_AISLE,
    CLEAR_PRIMARY, CORE_WALL, D, DN, DOOR_H, DOWNLIGHT, DOWN_FACE, ENTRANCE_W, EPS, FIN2_D, FIN2_W, FIN_BARK,
    FIN_BLACKSTONE, FIN_BRASS, FIN_CONCRETE, FIN_FIN, FIN_FOLIAGE, FIN_GLASS, FIN_GLOW, FIN_LINEN, FIN_OAK,
    FIN_SIGN_PLATE, FIN_SIGN_TEXT, FIN_STAINLESS, FIN_STONE, FIN_WALNUT, FLOOR, FLOOR_LOBBY, FLOOR_SKY, GLASS_IN,
    GLASS_T, GROUP, KEY_LIFTS, KEY_OPENINGS, KIND_ENTRANCE, KIND_GALLERY, KIND_NORMAL, LIGHT_COVE, LIGHT_DOWN,
    LOBBY_H, MCOL, MULLION_W, M_CORE, M_FITOUT, M_GLAZING, M_LIFT, M_LOBBY, M_SHELL, N_COVE, N_SEAT, PATH_ROOT,
    PATH_SEP, PCOL, RECESS, ROLE, ROUTE_CELL, RP, S, SEAM_W, SEAT_Z, SET, SIGN_FACE, SIGN_FONT, STADIUM_EN,
    STADIUM_KO, STAND_Z, TABLE_H, TABLE_HALF, TOP_GLASS, View, WAINSCOT_H, ZC, area, box_at, canopy_box, ccw, cell,
    clip, crossing, facing, flat_wedge, free_grid, hits, hull, inset, inside, kit_detail, lobby_plan, overlap, plate,
    poly_dist, reach, vdot, vlen, vlerp, vsub, vunit)
from seoul_towers_lift import (  # noqa: E402
    FRONT_CLEAR, LIFTS, check_clear, check_doors, check_wall, front_clear, lift_layout, lift_lobby, local_box,
    local_rect, shaft_voids)
from seoul_towers_lobby_checks import (  # noqa: E402
    check_kit, check_routes, checks)

# this module's API and the names it hands on from the modules above
__all__ = [
    "add", "build_lobby", "canopy", "core_skin", "cove", "desk", "entrance_leaves", "facet_splits", "fitout_spots",
    "floor_and_ceiling", "floor_pieces", "gallery_jambs", "glazing", "inlays", "name_sign", "openings", "plates",
    "seating", "stadium_sign", "tree", "AGENT_R", "BACK_T", "BACK_TOP", "CAR_SLAB", "CORE_WALL", "FLOOR_LOBBY",
    "FLOOR_SKY", "KEY_LIFTS", "KEY_OPENINGS", "LIFTS", "LOBBY_H", "MCOL", "M_CORE", "M_GLAZING", "M_SHELL", "M_LIFT",
    "PATH_ROOT", "FRONT_CLEAR", "PATH_SEP", "PCOL", "ROUTE_CELL", "RP", "STAND_Z", "TABLE_H", "TABLE_HALF", "View",
    "area", "box_at", "ccw", "cell", "check_clear", "check_doors", "check_kit", "check_routes", "check_wall",
    "checks", "clip", "facing", "flat_wedge", "free_grid", "front_clear", "hits", "hull", "inset", "inside",
    "lift_layout", "lift_lobby", "overlap", "plate", "poly_dist", "reach", "shaft_voids"]

# ---------------------------------------------------------------------------------------------------- plan values
DESK_L, DESK_D = 2 * RP["HOST_DESK_W"], RP["HOST_DESK_D"]  # the reception desk: two of the house's host desks long
DESK_H = RP["COUNTER_Z"]                       # its top: the house's counter height
PLANTER = 2 * RP["UMBRA_POT"]                  # a tree planter's side: twice the house's potted tree's pot
PLATE_T = RP["DOOR_PLATE_T"]                   # a sign plate's thickness: the house's door plates'

# ---------------------------------------------------------------------------------------------------- Kit values
BAND = kit_detail("BAND")                      # board-formed concrete's band
RING_H = kit_detail("RING_H")                  # a brass ring line's height
SEAT_T = kit_detail("SEAT_T")
TREE_H = kit_detail("TREE_H")
TRUNK = kit_detail("PLANTER_TREE_TRUNK")
STEMS = int(kit_detail("PLANTER_TREE_STEMS"))
TREE_LEVELS = int(kit_detail("PLANTER_TREE_LEVELS"))
TREE_LEAN = kit_detail("PLANTER_TREE_LEAN")
TAPER = kit_detail("PLANTER_TREE_TAPER")
FOLIAGE = kit_detail("FOLIAGE")

# ---------------------------------------------------------------------------------------------------- decisions
HEAD_H = FIN2_W                # the entrance's head member: a mullion's face, laid flat
LEAF_SET = GLASS_T + SEAM_W    # a parked entrance leaf's centre line inside the glass line's inner face
CANOPY_SOFFIT_T = kit_detail("WALL_SHELF_T")   # its oak soffit board
CANOPY_EDGE = 2 * MULLION_W    # its stainless edge band
CANOPY_LIGHTS = 2              # downlights each way under it
CHAIRS = 4                     # a seating group's lounge chairs: one on each side of its table
PLANTER_RIM = 2 * MULLION_W    # a planter's rim round its planting: a mullion's face twice
DESK_ALONG = 0.55              # the desk and the front seating group: this share of the way from the core to the
                               # street entrance
SIDE_ALONG = 0.0               # the two side seating groups: level with the core
NAME_BAND = 8                  # the name sign's English plate starts this many board bands up (over the hall)
PYLON_W, PYLON_D = 3 * BAND, BAND / 2   # the stadium sign's pylon: three bands wide, a half band deep
PYLON_H = DOOR_H               # a door's height
GROUP_HALF = TABLE_HALF + CHAIR_GAP + CHAIR_DEPTH   # a seating group's half side (table, gap, chair)



# ---------------------------------------------------------------------------------------------------- the glazing


def _out(t):
    """The outward normal of a CCW ring's edge with unit tangent t."""
    return (t[1], -t[0])


def _kind(plan, s):
    glass = plan["glass"]
    if glass.within(s, *plan["gallery"]):
        return KIND_GALLERY
    if glass.within(s, *plan["entrance"]):
        return KIND_ENTRANCE
    return KIND_NORMAL


def _edge_arcs(plan):
    return [e % plan["glass"].length for e in plan["gallery"] + plan["entrance"]]


def facet_splits(plan, k):
    """The split arcs of the glass ring's facet k, its ends included: the facade's mullion fractions of the envelope's
    facet (seoul_towers.mullions), the openings' edges, none inside the street entrance or a bay from an edge."""
    glass, env = plan["glass"], plan["env"]
    a, b = glass.cum[k], glass.cum[k + 1]
    w = vlen(vsub(env[(k + 1) % len(env)], env[k]))
    m = ST.mullions(w)
    edges = [e for e in _edge_arcs(plan) if a + EPS < e < b - EPS]
    e0, e1 = plan["entrance"]
    pts = []
    for q in range(1, m + 1):
        s = a + (b - a) * q / (m + 1)
        if glass.within(s, e0, e1) or any(abs(s - e) < ST.MIN_BAY for e in edges):
            continue
        pts.append(s)
    return sorted([a, b] + pts + edges)


def _z_from(plan, s):
    """A mullion's foot at arc s: inside an opening it starts over the opening's head."""
    if any(abs((s - e + plan["glass"].length / 2) % plan["glass"].length - plan["glass"].length / 2) < EPS
           for e in _edge_arcs(plan)):
        return 0.0
    kind = _kind(plan, s)
    if kind == KIND_GALLERY:
        return plan["g"]["roof_top"] + SET
    if kind == KIND_ENTRANCE:
        return DOOR_H + HEAD_H
    return 0.0


def _mullion(rows, p, t, z0, kw):
    c = (p[0] + _out(t)[0] * (GLASS_T + FIN2_D) / 2, p[1] + _out(t)[1] * (GLASS_T + FIN2_D) / 2)
    return box_at(rows, c, t, FIN2_W, FIN2_D, z0, TOP_GLASS, finish=FIN_FIN, flags=S, **kw)


def _bay(rows, plan, p0, p1, t, kind, kw):
    """One bay's glass, transom and head (by its kind)."""
    mid, length = vlerp(p0, p1, 0.5), vlen(vsub(p1, p0))
    o = _out(t)
    lo = 0.0
    if kind == KIND_ENTRANCE:
        box_at(rows, mid, t, length, FIN2_D, DOOR_H, DOOR_H + HEAD_H, finish=FIN_STAINLESS, flags=S, **kw)
        lo = DOOR_H + HEAD_H
    elif kind == KIND_GALLERY:
        g = plan["g"]
        depth = GLASS_IN + GLASS_T / 2
        c = (mid[0] + o[0] * (depth / 2 - GLASS_T / 2), mid[1] + o[1] * (depth / 2 - GLASS_T / 2))
        box_at(rows, c, t, length, depth, g["ceiling"] + SET, g["roof_top"] + SET, finish=FIN_CONCRETE, flags=S,
               **kw)
        lo = g["roof_top"] + SET
    cuts = [(lo, ZC)]
    if lo < FLOOR - FIN2_W:
        cuts = [(lo, FLOOR - FIN2_W / 2), (FLOOR + FIN2_W / 2, ZC)]
        c = (mid[0] + o[0] * (GLASS_T + FIN2_D) / 2, mid[1] + o[1] * (GLASS_T + FIN2_D) / 2)
        box_at(rows, c, t, length - FIN2_W, FIN2_D, FLOOR - FIN2_W / 2, FLOOR + FIN2_W / 2, finish=FIN_FIN, flags=S,
               **kw)
    for z0, z1 in cuts:
        box_at(rows, mid, t, length, GLASS_T, z0, z1, finish=FIN_GLASS, flags=S, **kw)


def glazing(rows, plan, kw):
    glass = plan["glass"]
    for k in range(glass.n):
        a, _, t = glass.edge(k)
        _, _, t_prev = glass.edge(k - 1)
        splits = facet_splits(plan, k)
        corner = vunit((t[0] + t_prev[0], t[1] + t_prev[1]))
        for i, s in enumerate(splits[:-1]):
            p = glass.point(s)[0] if i > 0 else a
            _mullion(rows, p, t if i > 0 else corner, _z_from(plan, s), kw)
        for s0, s1 in zip(splits, splits[1:]):
            p0 = vlerp(a, glass.edge(k)[1], (s0 - glass.cum[k]) / (glass.cum[k + 1] - glass.cum[k]))
            p1 = vlerp(a, glass.edge(k)[1], (s1 - glass.cum[k]) / (glass.cum[k + 1] - glass.cum[k]))
            _bay(rows, plan, p0, p1, t, _kind(plan, (s0 + s1) / 2), kw)


def _arc_pieces(glass, s0, s1):
    """(p0, p1, t) per facet over the arc s0..s1."""
    out = []
    for k in range(glass.n):
        for shift in (-glass.length, 0.0, glass.length):
            a, b = max(s0, glass.cum[k] + shift), min(s1, glass.cum[k + 1] + shift)
            if b - a > TR.MIN_LEG:
                pa, pb, t = glass.edge(k)
                f = glass.cum[k + 1] - glass.cum[k]
                out.append((vlerp(pa, pb, (a - shift - glass.cum[k]) / f),
                            vlerp(pa, pb, (b - shift - glass.cum[k]) / f), t))
    return out


def entrance_leaves(rows, plan, kw, set_in=None, z_floor=0.0):
    """The sliding leaves, parked open behind the glass beside the opening (always walkable), their middle set_in in
    from the glass's centre line (LEAF_SET past its inner face when None), standing on the floor at z_floor. plan
    needs only "glass" (a Ring or Chain) and "entrance" (its arc s0, s1 on it)."""
    e0, e1 = plan["entrance"]
    if set_in is None:
        set_in = GLASS_T / 2 + LEAF_SET
    for s0, s1 in ((e0 - ENTRANCE_W / 2, e0), (e1, e1 + ENTRANCE_W / 2)):
        for p0, p1, t in _arc_pieces(plan["glass"], s0, s1):
            n_in = (-_out(t)[0], -_out(t)[1])
            mid = vlerp(p0, p1, 0.5)
            c = (mid[0] + n_in[0] * set_in, mid[1] + n_in[1] * set_in)
            length = vlen(vsub(p1, p0))
            box_at(rows, c, t, length, GLASS_T, z_floor, z_floor + DOOR_H - HEAD_H, finish=FIN_GLASS, **kw)
            box_at(rows, c, t, length, GLASS_T + 2 * SET, z_floor + DOOR_H - HEAD_H, z_floor + DOOR_H,
                   finish=FIN_STAINLESS, **kw)


def gallery_jambs(rows, plan, kw):
    """The glass closing each side of the gallery from its wall's end (the base polygon) to the lobby glass."""
    frame, g = plan["frame"], plan["g"]
    for side in (-1, 1):
        u_env = frame.uv(crossing(plan["env"], frame, side * g["half"], False)[0])[0]
        u_glass = frame.uv(crossing(plan["glass"].poly, frame, side * g["half"], False)[0])[0]
        vs = sorted((side * g["half"], side * (g["half"] - ST.GALLERY_GLASS_T)))
        frame.box(rows, u_env, u_glass, vs[0], vs[1], g["floor"], g["ceiling"], finish=FIN_GLASS, flags=S, **kw)


# ---------------------------------------------------------------------------------------------------- floor, ceiling


def floor_pieces(plan, core_rect):
    """The base polygon less the gallery's rectangle (u <= uFar, |v| <= half) and the core's footprint."""
    frame, g = plan["frame"], plan["g"]
    env = plan["env"]
    n = frame.n
    on = vdot(frame.o, n)
    od = vdot(frame.o, frame.d)
    half = g["half"]
    pieces = [clip(env, n, on + half), clip(env, (-n[0], -n[1]), -(on - half))]
    mid = clip(clip(clip(env, n, on - half), (-n[0], -n[1]), -(on + half)), frame.d, od + g["far"])
    x0, y0, x1, y1 = core_rect
    for corner in ((x0, y0), (x1, y0), (x1, y1), (x0, y1)):
        if not inside(ccw(mid), corner):
            raise ValueError("seoul_towers_lobby: the core's footprint leaves the floor's middle piece")
    band = clip(clip(mid, (0.0, 1.0), y0), (0.0, -1.0), -y1)
    pieces += [clip(mid, (0.0, -1.0), -y0), clip(mid, (0.0, 1.0), y1), clip(band, (-1.0, 0.0), -x0),
               clip(band, (1.0, 0.0), x1)]
    return [ccw(p) for p in pieces if len(p) > 0]


def floor_and_ceiling(rows, plan, lay, kw_floor, kw_ceiling):
    g = plan["g"]
    core = local_rect(lay, lay["ub"], lay["uf"], lay["vb0"], lay["vb1"])
    for piece in floor_pieces(plan, core):
        plate(rows, piece, g["bottom"], g["floor"], finish=FIN_STONE, flags=S, **kw_floor)
    plate(rows, plan["glass"].poly, ZC, TOP_GLASS, finish=FIN_OAK, flags=S, **kw_ceiling)


def cove(rows, glass_poly, kw, z_ceiling=ZC):
    """Fitout.cove round the glass's inner face (glass_poly: the glass line, a convex CCW polygon) under the ceiling
    at z_ceiling: ledge (a trapezoid per facet), lip, glow strip."""
    wall = inset(glass_poly, GLASS_T / 2)
    inner = inset(wall, ST.COVE_D)
    lip = inset(wall, ST.COVE_D - ST.COVE_T / 2)
    glow = inset(wall, ST.COVE_D - ST.COVE_T - ST.GLOW_W / 2)
    z0 = z_ceiling - ST.COVE_DROP
    z_top = z0 + ST.COVE_T
    z_lip = z_ceiling - ST.COVE_DROP / 2
    n = len(wall)
    for k in range(n):
        j = (k + 1) % n
        t = vunit(vsub(wall[j], wall[k]))
        yaw = math.degrees(math.atan2(t[1], t[0]))
        for part in plate(rows, [wall[k], wall[j], inner[j], inner[k]], z0, z_top, yaw, finish=FIN_CONCRETE,
                          flags=S, **kw):
            rows.name(part, N_COVE[0])
        zl = (z_top + z_lip) / 2
        part = TR.member(rows, lip[k] + (zl,), lip[j] + (zl,), ST.COVE_T, z_lip - z_top, finish=FIN_CONCRETE,
                         flags=S, **kw)
        rows.name(part, N_COVE[1])
        zg = z_top + ST.DIFFUSER_T / 2
        part = TR.member(rows, glow[k] + (zg,), glow[j] + (zg,), ST.GLOW_W, ST.DIFFUSER_T, finish=FIN_GLOW,
                         flags=DN, **kw)
        rows.name(part, N_COVE[2])
        rows.light(part, LIGHT_COVE, "", 0, 0, 0, "", shadows=True)


def inlays(rows, plan, lay, kw):
    """Brass lines in the floor: a ring round the core, and the route's two edges from the gallery to the street
    entrance (the entrance's width apart), stopping at the ring."""
    pad = CORE_WALL
    z0, z1 = SET - ST.BRASS_LINE_D, SET
    r = local_rect(lay, lay["ub"] - pad, lay["um"] + pad, lay["vb0"] - pad, lay["vb1"] + pad)
    x0, y0, x1, y1 = r
    w = ST.BRASS_LINE
    for p, q in (((x0 - w / 2, y0), (x1 + w / 2, y0)), ((x0 - w / 2, y1), (x1 + w / 2, y1)),
                 ((x0, y0 + w / 2), (x0, y1 - w / 2)), ((x1, y0 + w / 2), (x1, y1 - w / 2))):
        box_at(rows, vlerp(p, q, 0.5), vunit(vsub(q, p)), vlen(vsub(q, p)), w, z0, z1, finish=FIN_BRASS, flags=D,
               **kw)
    frame = plan["frame"]
    u_end = frame.uv(plan["far"])[0] - GLASS_T / 2 - SET
    outer = (x0 - w / 2, y0 - w / 2, x1 + w / 2, y1 + w / 2)
    for v in (-ENTRANCE_W / 2, ENTRANCE_W / 2):
        cut = _line_rect(frame, v, outer)
        for a, b in ((plan["g"]["far"], cut[0]), (cut[1], u_end)):
            if b - a > TR.MIN_LEG:
                frame.box(rows, a, b, v - w / 2, v + w / 2, z0, z1, finish=FIN_BRASS, flags=D, **kw)


def _line_rect(frame, v, rect):
    """The u range where the gallery frame's line at v crosses a plan rect (Liang-Barsky)."""
    x0, y0, x1, y1 = rect
    p = frame.plan(0.0, v)
    lo, hi = -math.inf, math.inf
    for d, a, b0, b1 in ((frame.d[0], p[0], x0, x1), (frame.d[1], p[1], y0, y1)):
        if abs(d) < EPS:
            if not b0 <= a <= b1:
                raise ValueError("seoul_towers_lobby: the route line misses the core")
            continue
        t0, t1 = sorted(((b0 - a) / d, (b1 - a) / d))
        lo, hi = max(lo, t0), min(hi, t1)
    if lo > hi:
        raise ValueError("seoul_towers_lobby: the route line misses the core")
    return lo, hi


# ---------------------------------------------------------------------------------------------------- the core


def core_skin(rows, lay, kw, z_floor=0.0, z_ceiling=ZC):
    """Over the lift lobby (finished floor z_floor) to the ceiling (z_ceiling): the hall's upper sides and lintel; the
    board-formed bands (every other band RECESS proud) on the back, the sides and the lintel; brass ring lines at the
    foot and the head."""
    ub, uf, um = lay["ub"], lay["uf"], lay["um"]
    vb0, vb1, v0, v1 = lay["vb0"], lay["vb1"], lay["v0"], lay["v1"]
    z_hall = z_floor + LOBBY_H + CAR_SLAB
    for a, b in ((vb0, v0), (v1, vb1)):
        local_box(rows, lay, uf, um, a, b, z_hall, z_ceiling, finish=FIN_CONCRETE, flags=S, **kw)
    local_box(rows, lay, um - CORE_WALL, um, v0, v1, z_hall, z_ceiling, finish=FIN_CONCRETE, flags=S, **kw)
    r = RECESS
    band = dict(finish=FIN_CONCRETE, flags=S, **kw)
    for j in range(1, int((z_ceiling - z_floor) // BAND) + 1, 2):
        z0, z1 = z_floor + j * BAND, min(z_floor + (j + 1) * BAND, z_ceiling)
        if z1 - z0 <= TR.MIN_LEG:
            continue
        local_box(rows, lay, ub - r, ub, vb0 - r, vb1 + r, z0, z1, **band)
        local_box(rows, lay, ub, um, vb0 - r, vb0, z0, z1, **band)
        local_box(rows, lay, ub, um, vb1, vb1 + r, z0, z1, **band)
        if z1 - max(z0, z_hall) > TR.MIN_LEG:
            local_box(rows, lay, um, um + r, vb0 - r, vb1 + r, max(z0, z_hall), z1, **band)
    r2 = 2 * RECESS
    for z0, z1 in ((z_floor, z_floor + RING_H), (z_ceiling - RING_H, z_ceiling)):
        ring = dict(finish=FIN_BRASS, flags=S, **kw)
        local_box(rows, lay, ub - r2, ub, vb0 - r2, vb1 + r2, z0, z1, **ring)
        local_box(rows, lay, ub, um, vb0 - r2, vb0, z0, z1, **ring)
        local_box(rows, lay, ub, um, vb1, vb1 + r2, z0, z1, **ring)
        if z0 > z_floor:
            local_box(rows, lay, um, um + r2, vb0 - r2, vb1 + r2, z0, z1, **ring)
        else:
            local_box(rows, lay, um, um + r2, vb0 - r2, v0, z0, z1, **ring)
            local_box(rows, lay, um, um + r2, v1, vb1 + r2, z0, z1, **ring)


def _core_faces(lay):
    """The core's four outer faces: (plan normal, plan centre at the face, width along it)."""
    s, cy = lay["s"], lay["cy"]
    ub, um, vb0, vb1 = lay["ub"], lay["um"], lay["vb0"], lay["vb1"]
    vm, umid = (vb0 + vb1) / 2, (ub + um) / 2
    return [((-s, 0.0), (lay["x"](ub), cy + vm), vb1 - vb0), ((s, 0.0), (lay["x"](um), cy + vm), vb1 - vb0),
            ((0.0, -1.0), (lay["x"](umid), cy + vb0), um - ub), ((0.0, 1.0), (lay["x"](umid), cy + vb1), um - ub)]


def plates(rows, centre, normal, width, rows_spec, kw):
    """Bilingual plates on a face: rows_spec [(text, z0, z1), ...] (Korean first), each its own plate and Signs row."""
    for text, z0, z1 in rows_spec:
        part = facing(rows, centre, normal, width, PLATE_T, z0 + SET, z1 - SET, finish=FIN_SIGN_PLATE, **kw)
        rows.sign(part, SIGN_FACE, text, SIGN_FONT, FIN_SIGN_TEXT)


def name_sign(rows, plan, lay, tower, kw):
    """The tower's name (answer 26) on the core's face that looks most toward the street entrance."""
    d = plan["axis"]
    normal, centre, _ = max(_core_faces(lay), key=lambda f: vdot(f[0], d))
    off = 2 * RECESS + PLATE_T / 2
    c = (centre[0] + normal[0] * off, centre[1] + normal[1] * off)
    width = (lay["um"] - lay["ub"]) - 2 * CORE_WALL
    z = NAME_BAND * BAND
    plates(rows, c, normal, width, [(tower["nameKo"], z + 2 * BAND, z + 4 * BAND), (tower["nameEn"], z, z + BAND)],
           dict(kw, flags=""))
    return normal


# ---------------------------------------------------------------------------------------------------- the entrance


def canopy(rows, plan, kw, box=None):
    """A flat thin canopy over the street entrance: oak soffit, dark deck, a stainless edge, downlights under it. box:
    its (u0, u1, half width) in plan["frame"] (default canopy_box(plan), the archive lobby's)."""
    frame = plan["frame"]
    u0, u1, half = canopy_box(plan) if box is None else box
    e = CANOPY_EDGE
    z0, z1 = LOBBY_H, LOBBY_H + CANOPY_T
    frame.box(rows, u0, u1 - e, -half + e, half - e, z0, z0 + CANOPY_SOFFIT_T, finish=FIN_OAK, flags=S, **kw)
    frame.box(rows, u0, u1 - e, -half + e, half - e, z0 + CANOPY_SOFFIT_T, z1, finish=FIN_FIN, flags=S, **kw)
    frame.box(rows, u1 - e, u1, -half, half, z0, z1, finish=FIN_STAINLESS, flags=S, **kw)
    for v0, v1 in ((-half, -half + e), (half - e, half)):
        frame.box(rows, u0, u1 - e, v0, v1, z0, z1, finish=FIN_STAINLESS, flags=S, **kw)
    for i in range(CANOPY_LIGHTS):
        for j in range(CANOPY_LIGHTS):
            u = u0 + (u1 - e - u0) * (i + 1) / (CANOPY_LIGHTS + 1)
            v = -half + CANOPY_W * (j + 1) / (CANOPY_LIGHTS + 1)
            part = frame.box(rows, u - DOWNLIGHT / 2, u + DOWNLIGHT / 2, v - DOWNLIGHT / 2, v + DOWNLIGHT / 2,
                             z0 - RECESS, z0, finish=FIN_GLOW, flags=DN, **kw)
            rows.light(part, LIGHT_DOWN, DOWN_FACE, 0, 0, 0, "", shadows=True)


def openings(ctx, record):
    """Plan polygons the megaframe's legs keep clear of: the street entrance with its canopy, the gallery junction (a
    design tower's: the canopy and the joint, seoul_towers_lobby_design_plan.openings)."""
    if record["source"] == TL.DESIGN:
        return [poly for _, poly, _, _ in DP.openings(DP.design_plan(ctx, record))]
    plan = lobby_plan(ctx, record)
    frame, g = plan["frame"], plan["g"]
    u0, u1, half = canopy_box(plan)
    u_near = min(frame.uv(crossing(plan["env"], frame, v, False)[0])[0] for v in (-g["half"], 0.0, g["half"]))

    def rect(a, b, h):
        return [frame.plan(a, -h), frame.plan(b, -h), frame.plan(b, h), frame.plan(a, h)]

    return [rect(u0, u1, half), rect(u_near, g["far"], g["half"])]


# ---------------------------------------------------------------------------------------------------- the fit-out


def _at(plan, along, across):
    """A plan point in the gallery frame about the tower's centre: along the axis toward the street, across it."""
    frame = plan["frame"]
    uc, vc = frame.uv(plan["centre"])
    return frame.plan(uc + along, vc + across)


def desk(rows, plan, along, across, kw):
    frame = plan["frame"]
    c = _at(plan, along, across)
    body = dict(kw, flags="")
    box_at(rows, c, frame.d, DESK_L, DESK_D, 0.0, DESK_H - SEAT_T, finish=FIN_BLACKSTONE, **body)
    box_at(rows, c, frame.d, DESK_L + 2 * RECESS, DESK_D + 2 * RECESS, DESK_H - SEAT_T, DESK_H, finish=FIN_OAK,
           **body)
    zl = (DESK_H - SEAT_T) / 2
    box_at(rows, c, frame.d, DESK_L + 2 * ST.BRASS_LINE_D, DESK_D + 2 * ST.BRASS_LINE_D, zl - ST.BRASS_LINE / 2,
           zl + ST.BRASS_LINE / 2, finish=FIN_BRASS, **body)


def seating(rows, plan, along, across, kw):
    """A floating group: a low oak table on a stone base, a lounge chair on each side facing it."""
    frame = plan["frame"]
    c = _at(plan, along, across)
    body = dict(kw, flags="")
    box_at(rows, c, frame.d, TABLE_HALF, TABLE_HALF, 0.0, TABLE_H - SEAT_T, finish=FIN_BLACKSTONE, **body)
    box_at(rows, c, frame.d, 2 * TABLE_HALF, 2 * TABLE_HALF, TABLE_H - SEAT_T, TABLE_H, finish=FIN_OAK, **body)
    seats = []
    r = TABLE_HALF + CHAIR_GAP + CHAIR_DEPTH / 2
    for q in range(CHAIRS):
        a = math.radians(360 * q / CHAIRS)
        out = (frame.d[0] * math.cos(a) + frame.n[0] * math.sin(a), frame.d[1] * math.cos(a) + frame.n[1] * math.sin(a))
        toward = (-out[0], -out[1])
        p = (c[0] + out[0] * r, c[1] + out[1] * r)
        facing(rows, p, toward, CHAIR_W, CHAIR_DEPTH, 0.0, SEAT_Z - SEAT_T, finish=FIN_WALNUT, **body)
        sc = (p[0] + toward[0] * BACK_T / 2, p[1] + toward[1] * BACK_T / 2)
        seat = facing(rows, sc, toward, CHAIR_W, CHAIR_DEPTH - BACK_T, SEAT_Z - SEAT_T, SEAT_Z, finish=FIN_LINEN,
                      meta=kw["meta"], flags=SR.FLAG_SEAT, model=kw["model"])
        rows.name(seat, N_SEAT)
        seats.append(seat)
        bc = (p[0] + out[0] * (CHAIR_DEPTH - BACK_T) / 2, p[1] + out[1] * (CHAIR_DEPTH - BACK_T) / 2)
        facing(rows, bc, toward, CHAIR_W, BACK_T, SEAT_Z - SEAT_T, BACK_TOP, finish=FIN_LINEN, **body)
    return seats


def tree(rows, plan, c, kw, z_floor=0.0, yaw=None):
    """A planter (concrete, planted) with a planter tree: STEMS stems of TREE_LEVELS segments leaning out, a foliage
    cube on every joint and tip (the house's planter trees), on the floor at z_floor, the planter turned yaw degrees
    (plan["frame"]'s axis when None)."""
    body = dict(kw, flags="")
    if yaw is None:
        yaw = math.degrees(math.atan2(plan["frame"].d[1], plan["frame"].d[0]))
    rows.box(c[0], c[1], z_floor + WAINSCOT_H / 2, PLANTER, PLANTER, WAINSCOT_H, yaw, finish=FIN_CONCRETE, **body)
    rim = PLANTER_RIM
    rows.box(c[0], c[1], z_floor + WAINSCOT_H - RECESS / 2 + SET, PLANTER - 2 * rim, PLANTER - 2 * rim, RECESS, yaw,
             finish=FIN_FOLIAGE, **body)
    seg = TREE_H / TREE_LEVELS
    for i in range(STEMS):
        h = math.radians(yaw + 360 * (i + 0.5) / STEMS)
        heading = (math.cos(h), math.sin(h), 0.0)
        p = (c[0], c[1], z_floor + WAINSCOT_H - RECESS)
        w = TRUNK
        for level in range(TREE_LEVELS):
            lean = math.radians(TREE_LEAN * (level + 1))
            q = (p[0] + heading[0] * seg * math.sin(lean), p[1] + heading[1] * seg * math.sin(lean),
                 p[2] + seg * math.cos(lean))
            TR.member(rows, p, q, w, w, up=heading, finish=FIN_BARK, **body)
            rows.box(q[0], q[1], q[2], FOLIAGE, FOLIAGE, FOLIAGE, math.degrees(h), finish=FIN_FOLIAGE, **body)
            p, w = q, w * TAPER


def stadium_sign(rows, plan, kw):
    """The way to the stadium (answer 21): a stone pylon past the gallery's roof, its plates facing the lobby."""
    frame, g = plan["frame"], plan["g"]
    u = g["far"] + CLEAR_AISLE + PYLON_D / 2
    v = -(g["half"] - CLEAR_AISLE - PYLON_W / 2)
    c = frame.plan(u, v)
    facing(rows, c, frame.d, PYLON_W, PYLON_D, 0.0, PYLON_H, finish=FIN_BLACKSTONE, **dict(kw, flags=""))
    off = PYLON_D / 2 + PLATE_T / 2
    pc = (c[0] + frame.d[0] * off, c[1] + frame.d[1] * off)
    width = PYLON_W - 2 * MULLION_W
    top = PYLON_H - BAND / 2
    plates(rows, pc, frame.d, width, [(STADIUM_KO, top - BAND, top), (STADIUM_EN, top - 2 * BAND, top - 3 * BAND / 2)],
           dict(kw, flags=""))


def fitout_spots(plan, lay):
    """Where the fit-out stands (along, across about the centre, gallery frame): the desk and a seating group either
    side of the entrance route, two groups beside the core, planters inside the entrance and by the gallery."""
    frame, g = plan["frame"], plan["g"]
    uc, vc = frame.uv(plan["centre"])
    reach = frame.uv(plan["far"])[0] - uc
    core = local_rect(lay, lay["ub"], lay["um"], lay["vb0"], lay["vb1"])
    corners = [(core[0], core[1]), (core[2], core[1]), (core[2], core[3]), (core[0], core[3])]
    core_v = max(abs(frame.uv(p)[1] - vc) for p in corners)
    side = core_v + CLEAR_PRIMARY + CLEAR_AISLE + GROUP_HALF
    front = DESK_ALONG * reach
    groups = [(front, -(CLEAR_PRIMARY + GROUP_HALF)), (SIDE_ALONG * reach, side), (SIDE_ALONG * reach, -side)]
    desk_at = (front, CLEAR_PRIMARY + DESK_D)
    p_across = ENTRANCE_W / 2 + CLEAR_AISLE + PLANTER / 2
    planters = []
    for sgn in (-1, 1):
        u_g = frame.uv(crossing(plan["glass"].poly, frame, vc + sgn * p_across, True)[0])[0]
        planters.append((u_g - uc - CLEAR_AISLE - PLANTER / 2, sgn * p_across))
        across = g["half"] + CLEAR_AISLE + PLANTER / 2
        u_n = frame.uv(crossing(plan["glass"].poly, frame, vc + sgn * across, False)[0])[0]
        planters.append((u_n - uc + CLEAR_AISLE + PLANTER / 2, sgn * across))
    return dict(groups=groups, desk=desk_at, planters=planters)


# ---------------------------------------------------------------------------------------------------- add


def _models(rows, tower, ids):
    key = tower["key"]
    placement = key + PATH_SEP + M_LOBBY
    lobby = rows.model(M_LOBBY, tower["model"], SR.STREAM_DEFAULT, attrs={
        ST.ATTR_SOURCE: ids.next(ROLE["glazing"]), ST.ATTR_GROUP: GROUP, ST.ATTR_COMPONENT: "lobby",
        ST.ATTR_PLACEMENT: placement})
    sub = {name: rows.model(name, lobby, SR.STREAM_DEFAULT) for name in (M_SHELL, M_GLAZING, M_CORE, M_FITOUT)}

    def meta(role, model):
        return dict(meta=rows.meta(ids.next(ROLE[role]), GROUP, ROLE[role], placement), model=sub[model])

    return lobby, sub, meta


def build_lobby(ctx, rows, tower, ids):
    """One tower's lobby; returns its Lifts row and its openings."""
    plan = lobby_plan(ctx, tower)
    lay = lift_layout(ctx, tower)
    lobby, sub, meta = _models(rows, tower, ids)
    glazing(rows, plan, meta("glazing", M_GLAZING))
    entrance_leaves(rows, plan, meta("entrance", M_GLAZING))
    gallery_jambs(rows, plan, meta("jamb", M_GLAZING))
    floor_and_ceiling(rows, plan, lay, meta("floor", M_SHELL), meta("ceiling", M_SHELL))
    cove(rows, plan["glass"].poly, meta("cove", M_SHELL))
    inlays(rows, plan, lay, meta("inlay", M_SHELL))
    canopy(rows, plan, meta("canopy", M_SHELL))
    _, row = lift_lobby(rows, tower, plan["g"]["floor"], lobby, ctx=ctx, ids=ids, floor_key=FLOOR_LOBBY,
                        z_base=plan["g"]["bottom"], z_top=ZC)
    core_skin(rows, lay, meta("core", M_CORE))
    name_sign(rows, plan, lay, tower, meta("sign", M_CORE))
    spots = fitout_spots(plan, lay)
    desk(rows, plan, *spots["desk"], meta("desk", M_FITOUT))
    for along, across in spots["groups"]:
        seating(rows, plan, along, across, meta("seating", M_FITOUT))
    for along, across in spots["planters"]:
        tree(rows, plan, _at(plan, along, across), meta("planter", M_FITOUT))
    stadium_sign(rows, plan, meta("sign", M_FITOUT))
    return row, [dict(kind=KIND_ENTRANCE, poly=[dict(x=p[0], y=p[1]) for p in poly], z0=0.0, z1=LOBBY_H + CANOPY_T)
                 if i == 0 else dict(kind=KIND_GALLERY, poly=[dict(x=p[0], y=p[1]) for p in poly], z0=0.0,
                                     z1=plan["g"]["roof_top"])
                 for i, poly in enumerate(openings(ctx, tower))]


def add(ctx, rows, towers):
    ids = TR.HouseIds()
    lifts, opens = {}, {}
    for tower in towers:
        if tower["source"] == TL.DESIGN:
            continue
        row, ops = build_lobby(ctx, rows, tower, ids)
        lifts[tower["key"]] = {FLOOR_LOBBY: row}
        opens[tower["key"]] = ops
    out = {KEY_LIFTS: lifts, KEY_OPENINGS: opens}
    design = [t for t in towers if t["source"] == TL.DESIGN]
    if len(design) > 0:   # only then: the archive's tables stay as they are, with no empty design tables
        import seoul_towers_lobby_design as LD   # lazily: it imports this module
        for key, value in LD.add_design(ctx, rows, design, ids).items():
            out.setdefault(key, {}).update(value)
    return out
