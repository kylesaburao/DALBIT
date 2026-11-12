#!/usr/bin/env python3
"""The towers' floors' shared layout (brief 42, s4): the values, names and helpers the ground lobbies
(seoul_towers_lobby), their lift lobby (seoul_towers_lift), the lobby checks (seoul_towers_lobby_checks) and the sky
floors (seoul_towers_sky) share, so each is defined once. Pure Python, no rows of its own.

What it holds
- Kit and plan values: Kit's text read by name (kit_number, kit_field, kit_detail: Python can't run Kit), Moonlight's
  plan values (RP, plans/render_plan.py), the facade's values (seoul_towers, context_plan), the house's lounge seating.
- Names: models, parts, floors, kinds, table keys, the model path, the house roles, finishes, light kinds and flags:
  one table, read by every towers floor module.
- Plan geometry: 2D vectors (vsub, vdot, vlen, vunit, vlerp), area, ccw, inset (a convex polygon moved inward), clip
  (a half-plane), inside, seg_dist, poly_dist, hull.
- Flat parts through s1's writer: flat_wedge (a horizontal right triangle as one WedgePart), plate (a convex polygon
  as boxes and wedges), region_plate (any region, holes included, as plate's bands), box_at (a box along a
  direction), facing (a box whose Front face looks along a direction).
- Polylines and regions of any shape: contains (even-odd), dedupe, offset_chain (an open polyline moved sideways,
  mitred).
- The lobby's plan: Ring (a closed polygon by arc length), Chain (an open one, with part and nearest), crossing
  (where a gallery-frame line meets a polygon), gallery_id, lobby_plan(ctx, tower) (the base polygon, the glass line,
  the gallery's frame and measures, the gallery's open arc and the street entrance's arc), canopy_box(plan).
- Reading the section's rows back for checks: View(tables) (decoded through seoul_rows.reader; boxes() every part's
  aabb as numpy arrays), overlap and hits
  (convex footprints against a box), free_grid and region_free_grid (the route grid over a convex polygon or any
  region, with other sections' obstacles: clearance per cell), reach and cell (flood fill on a grid of any step),
  rect_gap.
"""
import math
import re
import runpy
import sys
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
REPO = HERE.parent.parent
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(HERE.parent / "gates"))
import seoul_rows as SR  # noqa: E402
import seoul_towers as ST  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402
import seoul_towers_terrace_names as TN  # noqa: E402


from kit_source import kit_text  # noqa: E402

RP = runpy.run_path(str(REPO / "plans" / "render_plan.py"), run_name="notmain")   # Moonlight's plan values
CP = ST.CP
_KIT = kit_text()


def kit_number(pattern, what):
    """A number in Kit's text: the first match of pattern's group 1."""
    m = re.search(pattern, _KIT, re.M)
    if m is None:
        raise ValueError("seoul_towers_lobby: Kit has no %s" % what)
    return float(m.group(1))


def kit_field(anchor, field):
    """The first `field = <number>` after the line matching anchor (a nested Kit table's field)."""
    start = re.search(anchor, _KIT, re.M)
    if start is None:
        raise ValueError("seoul_towers_lobby: Kit has no %s" % anchor)
    m = re.compile(r"\b" + field + r" = (-?[\d.]+)").search(_KIT, start.end())
    if m is None:
        raise ValueError("seoul_towers_lobby: Kit has no %s after %s" % (field, anchor))
    return float(m.group(1))


def kit_detail(name):
    return kit_number(r"^\t(?:d\.)?" + name + r" = (-?[\d.]+)", "Kit.Detail." + name)


# ---------------------------------------------------------------------------------------------------- plan values
LOBBY_H, DOOR_H = RP["LOBBY_H"], RP["DOOR_H"]
CORE_WALL = RP["CORE_WALL"]
CLEAR_PRIMARY, CLEAR_AISLE = RP["CLEAR_PRIMARY"], RP["CLEAR_AISLE"]
AVATAR_H = RP["AVATAR_H"]
ENTRANCE_W = RP["PORTAL_DOOR"][1] - RP["PORTAL_DOOR"][0]   # the house's sliding openings (README section 2)
CHAIR_W, CHAIR_DEPTH, CHAIR_GAP = RP["CHAIR_W"], RP["CHAIR_DEPTH"], RP["CHAIR_GAP"]
SEAT_Z = RP["SEAT_Z"]                          # a chair's seat top over its floor
BACK_TOP = RP["LOUNGE_SOFA_H"]                 # a lounge seat's back top: the house's lounge sofas'
BACK_T = RP["COL_BENCH_BACK"]                  # a lounge seat's back pad
TABLE_HALF = RP["CLUB_TABLE_HALF"]             # a seating group's low table, half its side
TABLE_H = RP["LOUNGE_TABLE_H"]                 # its top over the floor
CANOPY_T = RP["LANDING_SLAB"]                  # the canopy: thin, a landing slab's depth

# ---------------------------------------------------------------------------------------------------- Kit values
SEAM_W = kit_detail("SEAM_W")
SET = ST.SET                                   # Kit.Detail.COPLANAR_SET
RECESS = kit_detail("RECESS")
MULLION_W = ST.MULLION_W                       # Kit.Detail.MULLION (and LIFT_FRAME_W)
GLASS_T = ST.KIT_GLASS_T
CAR_SLAB = kit_detail("LOBBY_CEILING_T")       # Kit.Lifts.CarFloorT and CarCeilingT, and the lift hall's ceiling
WAINSCOT_H = kit_detail("UMBRA_POT_H")         # Kit.LiftHall.WAINSCOT_H = HWA_PLANTER_H = UMBRA_POT_H
AGENT_R = kit_number(r"^\tAgentRadius = (-?[\d.]+)", "Kit.House.AgentRadius")

# ---------------------------------------------------------------------------------------------------- facade values
GLASS_IN = ST.TIER["glass_in"]                 # the glass line inside the outline, as the facade's
FIN2_W, FIN2_D = ST.TIER["fin2_w"], ST.TIER["fin2_d"]   # mullions and transoms: the facade's fin2 section
EDGE = CP["DETAIL"]["floor"]["edge"]           # the facade's first slab edge hangs this far under LOBBY_TOP
CEILING_T = ST.ROOF_SLAB_T                     # the lobby's ceiling slab: the towers' slab (the gallery roof's)
FLOOR = ST.FLOOR                               # the storey line: a transom across each bay
LOBBY_TOP = ST.LOBBY_TOP
TOP_GLASS = LOBBY_TOP - EDGE                   # the glass and the ceiling slab stop under the facade's slab edge
ZC = TOP_GLASS - CEILING_T                     # the lobby's ceiling (the slab's underside)

# ---------------------------------------------------------------------------------------------------- decisions
CANOPY_D = ENTRANCE_W          # the canopy's reach past the envelope: as deep as the opening is wide
CANOPY_W = ENTRANCE_W + 2 * ST.MULLION_PITCH   # a mullion bay past each side of the opening
CANOPY_SAMPLES = 8             # the glass line sampled this many steps across the canopy's width (its back edge)
DOWNLIGHT = 2 * MULLION_W      # a downlight's square face
ROUTE_CELL = 0.5               # the route check's grid
STAND_Z = 0.1                  # a part reaching under this over the floor is floor, not an obstacle

# ---------------------------------------------------------------------------------------------------- names
P = SR.FINISH_PALETTE
FIN_GLASS, FIN_FIN, FIN_STAINLESS, FIN_BRASS = P + "Glass", P + "Fin", P + "Stainless", P + "Brass"
FIN_STONE, FIN_BLACKSTONE, FIN_CONCRETE, FIN_OAK = P + "Stone", P + "BlackStone", P + "Concrete", P + "Oak"
FIN_WALNUT, FIN_GLOW, FIN_HOOD, FIN_INVISIBLE = P + "Walnut", P + "Glow", P + "Hood", P + "Invisible"
FIN_LINEN, FIN_FOLIAGE, FIN_BARK = P + "OatmealLinen", P + "Foliage", P + "Bark"
FIN_LIFT_DOOR = SR.FINISH_KIT + "SeoulTowers" + SR.FINISH_KIT_SEP + "LiftDoor"   # Kit.Finish.LiftDoorDark's alias
FIN_SIGN_PLATE, FIN_SIGN_TEXT = FIN_BRASS, FIN_BLACKSTONE   # Kit.Finish.SignPlate, SignText
SIGN_FONT = "LabelFont"        # Kit.Display.LabelFont
SIGN_FACE = "Front"
DOWN_FACE = "Bottom"
LIGHT_COVE = ST.LIGHT_COVE
LIGHT_DOOR_SPOT = SR.LIGHT_KIT + "LiftDoorSpot"
LIGHT_DOWN = SR.LIGHT_KIT + "ShopDown"   # a downlight's look (the district shops')
INTERIOR_LIFT_HALL = "LiftHall"          # Kit.Atmosphere.Interiors.Entries.LiftHall
STADIUM_KO, STADIUM_EN = "한마당", "CONVERGENCE"   # answer 21

M_LOBBY, M_LIFT, M_SHELL, M_GLAZING, M_CORE, M_FITOUT = (
    "Lobby", "LiftLobby", "Shell", "Glazing", "Core", "Fitout")
N_DOOR, N_SEAM, N_INFILL, N_WALL, N_CEILING, N_ZONE = (
    "LiftDoor", "LiftSeam", "LiftHeadInfill", "LobbyWall", "LobbyCeiling", "LiftHallZone")
N_SILL, N_SHAFT, N_SPOT, N_WAINSCOT, N_PANEL, N_SLOT = (
    "LiftSill", "ShaftWall", "LiftDoorSpot", "LiftHallWainscot", "LiftHallPanel", "LiftHallSlot")
N_HALL_CEILING = "LiftHallCeiling"
N_COVE = ST.COVE_NAMES         # CoveLedge, CoveLip, CoveGlow (Fitout.cove's)
N_NAME_SIGN, N_WAY_SIGN, N_SEAT = "TowerNameSign", "StadiumSign", "LoungeSeat"
FLOOR_LOBBY, FLOOR_SKY = "Lobby", "SkyFloor"
KIND_ENTRANCE, KIND_GALLERY, KIND_NORMAL = "entrance", "gallery", "normal"
KEY_LIFTS, KEY_OPENINGS = "Lifts", "LobbyOpenings"
PATH_ROOT = "Workspace.DalbitSeoul.Towers"
PATH_SEP = "."
GROUP = TR.GROUP
ROLE = dict(glazing="lobby_glazing", floor="lobby_floor", ceiling="lobby_ceiling", cove="lobby_cove",
            core="lobby_core", lift="lobby_lift_lobby", door="lobby_lift_door", canopy="lobby_canopy",
            entrance="lobby_entrance", desk="lobby_desk", seating="lobby_seating", planter="lobby_planter",
            sign="lobby_sign", inlay="lobby_inlay", jamb="lobby_gallery_jamb",
            fin="lobby_ring_fin", foot="lobby_ring_foot", roof="lobby_ring_roof", neck="lobby_joint_roof",
            neck_glass="lobby_joint_glazing", light="lobby_downlight")
# the plates cut round every rig column they meet, COLUMN_GAP clear: the design lobby's
# (seoul_towers_lobby_design.slabs, seoul_towers_lobby_design_plan.column_holes;
# seoul_towers_lobby_design_checks.check_rig holds that gap) and the terrace hall's floor and ceiling
# (seoul_towers_terrace.hall, seoul_towers_terrace_hall.hall_rings)
COLUMN_HOLED = (frozenset(ROLE[k] for k in ("floor", "ceiling", "roof", "neck"))
                | frozenset(TN.ROLE[k] for k in ("floor", "ceiling")))
# a design tower's lobby (seoul_towers_lobby_design): its sub-models beside M_SHELL, M_GLAZING, M_CORE and M_FITOUT,
# its LobbyOpenings kind, and the tables it exports
M_RING, M_CEILING = "Ring", "Ceiling"
COMPONENT_LOBBY = "lobby"      # the Lobby model's ComponentType
KIND_JOINT = "joint"
KEY_ARRIVALS, KEY_TERRACES = "Arrivals", "Terraces"
# the part flags, every set locked (docs/ops/gates.md "Structural lock": all of DalbitSeoul, lights included): S
# solid, D decor (no collision), DN decor without a shadow, SEAT a Seat
S = SR.FLAG_STRUCTURAL
D, DN, SEAT = SR.FLAG_DECOR + S, SR.FLAG_DECOR + SR.FLAG_NO_SHADOW + S, SR.FLAG_SEAT + S
PCOL = {c: i for i, c in enumerate(SR.FIELDS[SR.KEY_PARTS])}     # decoded rows (rows.decoded(), reader().decoded())
MCOL = {c: i for i, c in enumerate(SR.FIELDS[SR.KEY_MODELS])}
EPS = 1e-6



# ---------------------------------------------------------------------------------------------------- plan geometry


def vsub(a, b):
    return (a[0] - b[0], a[1] - b[1])


def vdot(a, b):
    return a[0] * b[0] + a[1] * b[1]


def vlen(a):
    return math.hypot(a[0], a[1])


def vunit(a):
    n = vlen(a)
    if n < EPS:
        raise ValueError("seoul_towers_lobby: a zero-length direction")
    return (a[0] / n, a[1] / n)


def vlerp(a, b, t):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)


def area(poly):
    return sum(poly[k][0] * poly[(k + 1) % len(poly)][1] - poly[(k + 1) % len(poly)][0] * poly[k][1]
               for k in range(len(poly))) / 2


def ccw(poly):
    return list(poly) if area(poly) > 0 else list(reversed(poly))


def inset(poly, d):
    """A convex CCW polygon's edges moved d inward, meeting at their new corners."""
    n = len(poly)
    lines = []
    for k in range(n):
        a, b = poly[k], poly[(k + 1) % n]
        t = vunit(vsub(b, a))
        nrm = (-t[1], t[0])
        lines.append(((a[0] + nrm[0] * d, a[1] + nrm[1] * d), t))
    out = []
    for k in range(n):
        (p, t), (q, s) = lines[k - 1], lines[k]
        den = t[0] * s[1] - t[1] * s[0]
        w = vsub(q, p)
        f = (w[0] * s[1] - w[1] * s[0]) / den
        out.append((p[0] + t[0] * f, p[1] + t[1] * f))
    return out


def clip(poly, nrm, c):
    """The part of a convex polygon where nrm . p >= c (Sutherland-Hodgman, one half-plane)."""
    out = []
    n = len(poly)
    for k in range(n):
        a, b = poly[k], poly[(k + 1) % n]
        da, db = vdot(nrm, a) - c, vdot(nrm, b) - c
        if da >= 0:
            out.append(a)
        if (da >= 0) != (db >= 0):
            out.append(vlerp(a, b, da / (da - db)))
    return out if len(out) >= 3 and abs(area(out)) > EPS else []


def inside(poly, p):
    """p within a convex CCW polygon (edges included)."""
    n = len(poly)
    for k in range(n):
        a, b = poly[k], poly[(k + 1) % n]
        if (b[0] - a[0]) * (p[1] - a[1]) - (b[1] - a[1]) * (p[0] - a[0]) < -EPS:
            return False
    return True


def seg_dist(p, a, b):
    ab = vsub(b, a)
    t = max(0.0, min(1.0, vdot(vsub(p, a), ab) / max(vdot(ab, ab), EPS)))
    return vlen(vsub(p, vlerp(a, b, t)))


def poly_dist(poly, p):
    """Distance from p to a convex CCW polygon (0 inside)."""
    if inside(poly, p):
        return 0.0
    px, py = p
    best = math.inf
    ax, ay = poly[-1]
    for bx, by in poly:   # seg_dist(p, a, b) per edge, the same arithmetic in line; min over the edges in any order
        abx, aby = bx - ax, by - ay
        t = max(0.0, min(1.0, ((px - ax) * abx + (py - ay) * aby) / max(abx * abx + aby * aby, EPS)))
        d = math.hypot(px - (ax + abx * t), py - (ay + aby * t))
        if d < best:
            best = d
        ax, ay = bx, by
    return best


def hull(points):
    pts = sorted(set((round(p[0], 6), round(p[1], 6)) for p in points))
    if len(pts) < 3:
        return pts

    def half(seq):
        h = []
        for p in seq:
            while len(h) >= 2 and ((h[-1][0] - h[-2][0]) * (p[1] - h[-2][1])
                                   - (h[-1][1] - h[-2][1]) * (p[0] - h[-2][0])) <= 0:
                h.pop()
            h.append(p)
        return h

    lo, hi = half(pts), half(reversed(pts))
    return lo[:-1] + hi[:-1]


# ---------------------------------------------------------------------------------------------------- flat parts


def flat_wedge(rows, p, e1, l1, e2, l2, z0, z1, **kw):
    """A horizontal right triangle (right angle at plan p, legs l1 along unit e1 and l2 along unit e2) z0 to z1: one
    WedgePart (its full-height face along e1, its slope falling toward e2's end)."""
    x_axis = TR.cross((e1[0], e1[1], 0.0), (-e2[0], -e2[1], 0.0))
    yaw, pitch, roll = TR.angles(x_axis, (e1[0], e1[1], 0.0))
    cx = p[0] + e1[0] * l1 / 2 + e2[0] * l2 / 2
    cy = p[1] + e1[1] * l1 / 2 + e2[1] * l2 / 2
    return rows.wedge(cx, cy, (z0 + z1) / 2, z1 - z0, l2, l1, yaw, pitch, roll, **kw)


def _edges_at(loc, t):
    """The s values where the line at t crosses the polygon's edges (loc: (s, t) points), with the edge's ends."""
    hits = []
    n = len(loc)
    for k in range(n):
        a, b = loc[k], loc[(k + 1) % n]
        if (a[1] - t) * (b[1] - t) < 0:
            hits.append((a[0] + (b[0] - a[0]) * (t - a[1]) / (b[1] - a[1]), a, b))
    return hits


def _s_on(a, b, t):
    return a[0] + (b[0] - a[0]) * (t - a[1]) / (b[1] - a[1])


def plate(rows, poly, z0, z1, yaw=0.0, **kw):
    """A convex plan polygon as a flat plate z0 to z1: swept across levels at its vertices in the frame turned yaw
    (s along the frame's x, t along its y), each band a box with a right-triangle wedge at either slanted end (a band
    whose two sides lean so far one way that no box fits between them is halved until one does)."""
    ax = (math.cos(math.radians(yaw)), math.sin(math.radians(yaw)))
    ay = (-ax[1], ax[0])
    loc = [(vdot(p, ax), vdot(p, ay)) for p in poly]
    levels = []
    for t in sorted(p[1] for p in loc):
        if len(levels) == 0 or t - levels[-1] > TR.MIN_LEG:
            levels.append(t)
    frame = (ax, ay)
    out = []
    for t0, t1 in zip(levels, levels[1:]):
        hits = sorted(_edges_at(loc, (t0 + t1) / 2))
        if len(hits) >= 2:
            _band(rows, frame, (hits[0][1], hits[0][2]), (hits[-1][1], hits[-1][2]), t0, t1, z0, z1, kw, out)
    return out


def _band(rows, frame, left, right, t0, t1, z0, z1, kw, out):
    ax, ay = frame

    def at(s, t):
        return (ax[0] * s + ay[0] * t, ax[1] * s + ay[1] * t)

    l0, l1 = _s_on(*left, t0), _s_on(*left, t1)
    r0, r1 = _s_on(*right, t0), _s_on(*right, t1)
    s0, s1 = max(l0, l1), min(r0, r1)
    if s1 - s0 < -TR.MIN_LEG:
        mid = (t0 + t1) / 2
        _band(rows, frame, left, right, t0, mid, z0, z1, kw, out)
        _band(rows, frame, left, right, mid, t1, z0, z1, kw, out)
        return
    if s1 - s0 > TR.MIN_LEG:
        c = at((s0 + s1) / 2, (t0 + t1) / 2)
        yaw = math.degrees(math.atan2(ax[1], ax[0]))
        out.append(rows.box(c[0], c[1], (z0 + z1) / 2, s1 - s0, t1 - t0, z1 - z0, yaw, **kw))
    for lo, hi, sgn in ((l0, l1, -1), (r0, r1, 1)):
        w = abs(hi - lo)
        if w <= TR.MIN_LEG:
            continue
        # the right angle at the slanted edge's inner end: on the box's side, at the level where the edge is in
        t_in = t0 if (sgn < 0) == (lo < hi) else t1
        e_out = (ax[0] * sgn, ax[1] * sgn)
        e_t = ay if t_in == t0 else (-ay[0], -ay[1])
        s_in = (s0 if sgn < 0 else s1)
        out.append(flat_wedge(rows, at(s_in, t_in), e_out, w, e_t, t1 - t0, z0, z1, **kw))


def region_plate(rows, rings, z0, z1, yaw=0.0, **kw):
    """A plan region of any shape as a flat plate z0 to z1: rings are closed polygons read even-odd (an outline and
    the holes in it), swept across levels at every ring's vertices in the frame turned yaw; each band's edge
    crossings pair left to right, each pair one of plate's bands (a box with a right-triangle wedge at either slanted
    end). plate() is its convex case."""
    ax = (math.cos(math.radians(yaw)), math.sin(math.radians(yaw)))
    ay = (-ax[1], ax[0])
    locs = [[(vdot(p, ax), vdot(p, ay)) for p in ring] for ring in rings]
    levels = []
    for t in sorted(p[1] for loc in locs for p in loc):
        if len(levels) == 0 or t - levels[-1] > TR.MIN_LEG:
            levels.append(t)
    out = []
    for t0, t1 in zip(levels, levels[1:]):
        hits = sorted((h for loc in locs for h in _edges_at(loc, (t0 + t1) / 2)), key=lambda h: h[0])
        if len(hits) % 2 != 0:
            raise ValueError("seoul_towers_layout: a region's rings cross a level an odd number of times")
        for a, b in zip(hits[0::2], hits[1::2]):
            _band(rows, (ax, ay), (a[1], a[2]), (b[1], b[2]), t0, t1, z0, z1, kw, out)
    return out


def contains(rings, p):
    """p inside a region of closed polygons read even-odd (any shape, holes among the rings)."""
    within = False
    for ring in rings:
        n = len(ring)
        for k in range(n):
            a, b = ring[k], ring[(k + 1) % n]
            if (a[1] > p[1]) != (b[1] > p[1]):
                if a[0] + (p[1] - a[1]) * (b[0] - a[0]) / (b[1] - a[1]) > p[0]:
                    within = not within
    return within


def dedupe(points):
    """A polyline without consecutive points closer than seoul_towers_rows.MIN_LEG."""
    out = []
    for p in points:
        if len(out) == 0 or vlen(vsub(p, out[-1])) > TR.MIN_LEG:
            out.append(p)
    return out


def offset_chain(points, d):
    """An open polyline moved d to the left of its travel (negative: to the right): each segment's line moved, the
    neighbours meeting at their mitred corners, the two ends square to their segments."""
    lines = []
    for a, b in zip(points, points[1:]):
        t = vunit(vsub(b, a))
        lines.append(((a[0] - t[1] * d, a[1] + t[0] * d), (b[0] - t[1] * d, b[1] + t[0] * d), t))
    out = [lines[0][0]]
    for (p, _, t), (q, _, s) in zip(lines, lines[1:]):
        den = t[0] * s[1] - t[1] * s[0]
        if abs(den) < EPS:
            out.append(q)
            continue
        w = vsub(q, p)
        f = (w[0] * s[1] - w[1] * s[0]) / den
        out.append((p[0] + t[0] * f, p[1] + t[1] * f))
    out.append(lines[-1][1])
    return out


def box_at(rows, centre, along, length, across, z0, z1, **kw):
    """A box centred at plan centre, length along the unit direction `along`, across wide, z0 to z1."""
    yaw = math.degrees(math.atan2(along[1], along[0]))
    return rows.box(centre[0], centre[1], (z0 + z1) / 2, length, across, z1 - z0, yaw, **kw)


def facing(rows, centre, normal, width, depth, z0, z1, **kw):
    """A box whose Front face looks along the unit plan direction normal (yaw = its angle - 90)."""
    yaw = math.degrees(math.atan2(normal[1], normal[0])) - 90
    return rows.box(centre[0], centre[1], (z0 + z1) / 2, width, depth, z1 - z0, yaw, **kw)


# ---------------------------------------------------------------------------------------------------- the lobby plan


def gallery_id(tower):
    for row in ST.TOWERS:
        if row[0] == tower["key"]:
            return row[6]
    raise ValueError("seoul_towers_lobby: %s isn't one of seoul_towers.TOWERS" % tower["key"])


def crossing(poly, frame, v, far_side):
    """Where the polygon's boundary crosses the gallery frame's line at v: (point, edge index, fraction) on the far
    side (largest u) or the near side (least u)."""
    best = None
    n = len(poly)
    for k in range(n):
        a, b = frame.uv(poly[k]), frame.uv(poly[(k + 1) % n])
        if (a[1] - v) * (b[1] - v) > 0 or abs(b[1] - a[1]) < EPS:
            continue
        f = (v - a[1]) / (b[1] - a[1])
        u = a[0] + (b[0] - a[0]) * f
        if best is None or (u > best[0] if far_side else u < best[0]):
            best = (u, k, f)
    if best is None:
        raise ValueError("seoul_towers_lobby: the line v = %.3f misses the polygon" % v)
    u, k, f = best
    return vlerp(poly[k], poly[(k + 1) % n], f), k, f


class Ring:
    """A closed convex polygon by arc length from its vertex 0."""

    def __init__(self, poly):
        self.poly = poly
        self.n = len(poly)
        self.cum = [0.0]
        for k in range(self.n):
            self.cum.append(self.cum[-1] + vlen(vsub(poly[(k + 1) % self.n], poly[k])))
        self.length = self.cum[-1]

    def arc(self, k, f):
        return self.cum[k] + f * (self.cum[k + 1] - self.cum[k])

    def edge(self, k):
        a, b = self.poly[k], self.poly[(k + 1) % self.n]
        return a, b, vunit(vsub(b, a))

    def point(self, s):
        s %= self.length
        for k in range(self.n):
            if s <= self.cum[k + 1] + EPS:
                a, b, t = self.edge(k)
                return vlerp(a, b, (s - self.cum[k]) / max(self.cum[k + 1] - self.cum[k], EPS)), k, t
        return self.poly[0], 0, self.edge(0)[2]

    def within(self, s, a, b):
        """s on the arc from a to b (going forward, wrapping)."""
        return (s - a) % self.length <= (b - a) % self.length + EPS


class Chain(Ring):
    """An open polyline by arc length from its first point: Ring's interface (n segments, cum, length, arc, edge,
    point, within) without the closing segment or the wrap."""

    def __init__(self, points):
        self.poly = list(points)
        self.n = len(self.poly) - 1
        self.cum = [0.0]
        for k in range(self.n):
            self.cum.append(self.cum[-1] + vlen(vsub(self.poly[k + 1], self.poly[k])))
        self.length = self.cum[-1]

    def edge(self, k):
        a, b = self.poly[k], self.poly[k + 1]
        return a, b, vunit(vsub(b, a))

    def point(self, s):
        s = max(0.0, min(self.length, s))
        for k in range(self.n):
            if s <= self.cum[k + 1] + EPS:
                a, b, t = self.edge(k)
                return vlerp(a, b, (s - self.cum[k]) / max(self.cum[k + 1] - self.cum[k], EPS)), k, t
        return self.poly[-1], self.n - 1, self.edge(self.n - 1)[2]

    def within(self, s, a, b):
        return a - EPS <= s <= b + EPS

    def part(self, s0, s1):
        """The chain's points from arc s0 to s1 (s0 < s1), its vertices between them included."""
        return dedupe([self.point(s0)[0]] + [q for q, c in zip(self.poly, self.cum) if s0 < c < s1]
                      + [self.point(s1)[0]])

    def nearest(self, p):
        """The arc length of the chain's point nearest p."""
        best = None
        for k in range(self.n):
            a, b, t = self.edge(k)
            f = max(0.0, min(self.cum[k + 1] - self.cum[k], vdot(vsub(p, a), t)))
            d = vlen(vsub(p, (a[0] + t[0] * f, a[1] + t[1] * f)))
            if best is None or d < best[0]:
                best = (d, self.cum[k] + f)
        return best[1]


def lobby_plan(ctx, tower):
    """The lobby's plan: the base polygon (env), the glass line (glass, a Ring), the gallery frame and its measures,
    the gallery's open arc and the street entrance's arc on the glass line, and the axis crossings."""
    env = ccw(tower["rings"][0][1])
    glass = Ring(inset(env, GLASS_IN))
    frame, g = ST.gallery_geometry(ctx, tower, gallery_id(tower))
    half = g["half"]
    arcs = {}
    for side in (-1, 1):
        _, k, f = crossing(glass.poly, frame, side * half, False)
        arcs[side] = glass.arc(k, f)
    g_lo, g_hi = sorted(arcs.values())
    mid_near, k, f = crossing(glass.poly, frame, 0.0, False)
    s_near = glass.arc(k, f)
    if not glass.within(s_near, g_lo, g_hi):
        g_lo, g_hi = g_hi, g_lo
    mid_far, k, f = crossing(glass.poly, frame, 0.0, True)
    s_far = glass.arc(k, f)
    entrance = (s_far - ENTRANCE_W / 2, s_far + ENTRANCE_W / 2)
    return dict(env=env, glass=glass, frame=frame, g=g, gallery=(g_lo, g_hi), entrance=entrance,
                near=mid_near, far=mid_far, axis=frame.d, centre=tower["centre"])


def canopy_box(plan):
    """The canopy's (u0, u1, half width) in the gallery frame: from clear of the entrance's mullions out CANOPY_D past
    the envelope."""
    frame = plan["frame"]
    half = CANOPY_W / 2
    vs = [half * (2 * i / CANOPY_SAMPLES - 1) for i in range(CANOPY_SAMPLES + 1)]
    u_glass = max(frame.uv(crossing(plan["glass"].poly, frame, v, True)[0])[0] for v in vs)
    u_env = frame.uv(crossing(plan["env"], frame, 0.0, True)[0])[0]
    return u_glass + GLASS_T / 2 + FIN2_D + SET, u_env + CANOPY_D, half


# ---------------------------------------------------------------------------------------------------- reading rows back


class View:
    """The section's tables read back: parts with their names, flags, plan corners and model chains."""

    def __init__(self, tables):
        rows = SR.reader(tables).decoded()
        self.parts = rows.get(SR.KEY_PARTS, [])
        self.models = rows.get(SR.KEY_MODELS, [])
        self.metas = rows.get(SR.KEY_META, [])
        self.names = {}
        for part, name in rows.get(SR.KEY_PART_NAMES, []):
            self.names[part] = name
        self.signs = rows.get(SR.KEY_SIGNS, [])
        self._corners = {}
        self._boxes = None

    def corners(self, i):
        if i not in self._corners:
            self._corners[i] = SR.corners(self.parts[i - 1])
        return self._corners[i]

    def aabb(self, i):
        c = self.corners(i)
        return (min(p[0] for p in c), min(p[1] for p in c), min(p[2] for p in c),
                max(p[0] for p in c), max(p[1] for p in c), max(p[2] for p in c))

    def boxes(self):
        """(lo, hi): every part's aabb as numpy arrays (row i - 1 for Parts index i, columns x, y, z), built once; the
        values are aabb's floats."""
        if self._boxes is None:
            rows = [self.aabb(i) for i in range(1, len(self.parts) + 1)]
            grid = np.array(rows, dtype=float).reshape(len(rows), 6)
            self._boxes = (grid[:, :3], grid[:, 3:])
        return self._boxes

    def col(self, i, name):
        return self.parts[i - 1][PCOL[name]]

    def chain(self, model):
        out = []
        while model != 0:
            out.append(model)
            model = self.models[model - 1][MCOL["parent"]]
        return out

    def under(self, model):
        """Part indices in the model or below it."""
        return [i for i in range(1, len(self.parts) + 1) if model in self.chain(self.col(i, "model"))]

    def model_named(self, name, parent):
        for m, row in enumerate(self.models, start=1):
            if row[MCOL["name"]] == name and row[MCOL["parent"]] == parent:
                return m
        return 0


def overlap(pa, pb, tol):
    """Two convex plan polygons overlap by more than tol (separating axes)."""
    for poly in (pa, pb):
        n = len(poly)
        for k in range(n):
            e = vsub(poly[(k + 1) % n], poly[k])
            if vlen(e) < EPS:
                continue
            ax = vunit((-e[1], e[0]))
            a = [vdot(ax, p) for p in pa]
            b = [vdot(ax, p) for p in pb]
            if min(a) >= max(b) - tol or min(b) >= max(a) - tol:
                return False
    return True


def hits(view, i, box, tol=SET):
    """Part i reaches into box (x0, y0, z0, x1, y1, z1) by more than tol: its z range and its plan footprint (the hull
    of its corners)."""
    x0, y0, z0, x1, y1, z1 = box
    a = view.aabb(i)
    if not (a[0] < x1 - tol and a[3] > x0 + tol and a[1] < y1 - tol and a[4] > y0 + tol and a[2] < z1 - tol
            and a[5] > z0 + tol):
        return False
    foot = hull([(p[0], p[1]) for p in view.corners(i)])
    if len(foot) < 3:
        return True
    return overlap(ccw(foot), [(x0, y0), (x1, y0), (x1, y1), (x0, y1)], tol)


def free_grid(view, env, z_floor, radius_max):
    """Clearance per cell of a grid over the base polygon: the distance to the nearest standing obstacle (a part,
    not decor, reaching between STAND_Z and AVATAR_H over the floor), capped at radius_max; -1 outside the
    polygon."""
    x0, y0 = min(p[0] for p in env), min(p[1] for p in env)
    nx = int((max(p[0] for p in env) - x0) / ROUTE_CELL) + 1
    ny = int((max(p[1] for p in env) - y0) / ROUTE_CELL) + 1
    grid = [[radius_max] * nx for _ in range(ny)]
    for j in range(ny):
        for i in range(nx):
            if not inside(env, (x0 + i * ROUTE_CELL, y0 + j * ROUTE_CELL)):
                grid[j][i] = -1.0
    _clearances(grid, x0, y0, ROUTE_CELL, _standing(view, z_floor), radius_max)
    return grid, x0, y0


def _standing(view, z_floor):
    """(plan footprint, aabb) of every part of the view, not decor, reaching between STAND_Z and AVATAR_H over the
    floor at z_floor."""
    for k in range(1, len(view.parts) + 1):
        if SR.FLAG_DECOR in view.col(k, "flags"):
            continue
        a = view.aabb(k)
        if a[5] <= z_floor + STAND_Z or a[2] >= z_floor + AVATAR_H:
            continue
        yield ccw(hull([(p[0], p[1]) for p in view.corners(k)])), a


def _clearances(grid, x0, y0, step, obstacles, radius_max):
    """Lowers each open cell's clearance to its distance from each obstacle (plan footprint, aabb) near it. A cell whose
    distance to the obstacle's aabb is already its clearance or more keeps it, without poly_dist: the footprint lies in
    the aabb, so its distance is at least that, and EPS is slack far over the rounding of either distance."""
    ny, nx = len(grid), len(grid[0])
    ex0, ey0, ex1, ey1 = x0, y0, x0 + nx * step, y0 + ny * step
    for foot, a in obstacles:
        if a[3] < ex0 - radius_max or a[0] > ex1 + radius_max or a[4] < ey0 - radius_max or a[1] > ey1 + radius_max:
            continue
        if len(foot) < 3:
            continue
        i0 = max(0, int((a[0] - radius_max - x0) / step))
        i1 = min(nx - 1, int((a[3] + radius_max - x0) / step) + 1)
        j0 = max(0, int((a[1] - radius_max - y0) / step))
        j1 = min(ny - 1, int((a[4] + radius_max - y0) / step) + 1)
        for j in range(j0, j1 + 1):
            row = grid[j]
            py = y0 + j * step
            gap_y = max(a[1] - py, py - a[4], 0.0)
            for i in range(i0, i1 + 1):
                cell = row[i]
                if cell > 0:
                    px = x0 + i * step
                    if math.hypot(max(a[0] - px, px - a[3], 0.0), gap_y) - EPS < cell:
                        row[i] = min(cell, poly_dist(foot, (px, py)))


def region_free_grid(view, rings, z_floor, radius_max, step, extra=()):
    """free_grid over a region of any shape (rings read even-odd, as contains) at grid step, the view's standing
    parts and extra obstacles [(convex CCW plan polygon, z0, z1)] (parts of other sections, which the view doesn't
    hold) lowering the clearance; -1 outside the region."""
    pts = [p for ring in rings for p in ring]
    x0, y0 = min(p[0] for p in pts), min(p[1] for p in pts)
    nx = int((max(p[0] for p in pts) - x0) / step) + 1
    ny = int((max(p[1] for p in pts) - y0) / step) + 1
    grid = []
    for j in range(ny):
        y = y0 + j * step
        xs = sorted(a[0] + (y - a[1]) * (b[0] - a[0]) / (b[1] - a[1])
                    for ring in rings for a, b in zip(ring, ring[1:] + ring[:1]) if (a[1] > y) != (b[1] > y))
        row = [-1.0] * nx
        for xa, xb in zip(xs[0::2], xs[1::2]):
            for i in range(max(0, math.ceil((xa - x0) / step)), min(nx - 1, math.floor((xb - x0) / step)) + 1):
                row[i] = radius_max
        grid.append(row)
    others = []
    for poly, z0, z1 in extra:
        if z1 <= z_floor + STAND_Z or z0 >= z_floor + AVATAR_H:
            continue
        others.append((poly, (min(p[0] for p in poly), min(p[1] for p in poly), z0, max(p[0] for p in poly),
                              max(p[1] for p in poly), z1)))
    _clearances(grid, x0, y0, step, list(_standing(view, z_floor)) + others, radius_max)
    return grid, x0, y0


def reach(grid, x0, y0, start, radius, step=ROUTE_CELL):
    """Cells reachable from start through cells at least radius clear (4-connected), on a grid of the given step."""
    ny, nx = len(grid), len(grid[0])
    si, sj = int(round((start[0] - x0) / step)), int(round((start[1] - y0) / step))
    seen = set()
    if not (0 <= si < nx and 0 <= sj < ny) or grid[sj][si] < radius:
        return seen
    todo = [(si, sj)]
    seen.add((si, sj))
    while todo:
        i, j = todo.pop()
        for di, dj in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            a, b = i + di, j + dj
            if 0 <= a < nx and 0 <= b < ny and (a, b) not in seen and grid[b][a] >= radius:
                seen.add((a, b))
                todo.append((a, b))
    return seen


def cell(x0, y0, p, step=ROUTE_CELL):
    return (int(round((p[0] - x0) / step)), int(round((p[1] - y0) / step)))


def rect_gap(a, b):
    dx = max(0.0, max(a[0], b[0]) - min(a[2], b[2]))
    dy = max(0.0, max(a[1], b[1]) - min(a[3], b[3]))
    return math.hypot(dx, dy)
