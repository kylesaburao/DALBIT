#!/usr/bin/env python3
"""The towers' ground lobbies (brief 42, s4; answers 6, 22, 26, 49, 52): seoul_towers.section(ctx) runs this module's
`add(ctx, rows, towers)` and `checks(ctx, tables)`. Each tower gets a Model `Lobby` (stream default) in its Persistent
model, holding the lobby band (z 0 to seoul_towers.LOBBY_TOP, the ground floor's two storeys): its clear glazing with
the gallery junction and the street entrance, the stone floor with brass lines, the oak ceiling with its hidden cove,
the board-formed concrete core with the lift lobby (`LiftLobby`, b3's lift bank landing), the canopy over the street
entrance and the fit-out (reception desk, seating groups, planted trees, the tower's name and the way to the stadium).
Rows through s1's writer (seoul_rows.RowWriter, docs/detail-notes/seoul/rows.md); placement only through ctx and the
tower records (seoul_towers.tower_records), never world coordinates.

API
    add(ctx, rows, towers) -> {"Lifts": ..., "LobbyOpenings": ...}
    checks(ctx, tables) -> [(passed, message)]
    openings(ctx, record) -> [[(x, y), ...], ...]: plan polygons the megaframe's legs keep clear of (the street
        entrance with its canopy, and the gallery junction), from the record alone (seoul_towers_frame reads it)
    lift_layout(ctx, tower) -> dict: the lift bank's plan geometry (the same for every floor of the tower, so landings
        stack): s (the hall's side along plan x, +1 or -1), faceX, door spans, shaft voids, the hall, the core
    lift_lobby(rows, tower, z_floor, parent_model, *, ctx, ids, floor_key, z_base=None, z_top=None) -> (model, row):
        builds the Model `LiftLobby` under parent_model (a Models index) at finished floor z_floor and returns its
        Models index and its `Lifts` row (below). The sky floors call it with floor_key "SkyFloor" and their own
        z_floor, ids a seoul_towers_rows.HouseIds of their own (roles start lobby_ here; pass the sky's ids, the roles
        stay these). z_base: where the walls start (default z_floor less the car's floor slab, so the shaft pit is
        closed); z_top: where the shaft walls stop (default the hall's ceiling top).
        It builds: the lift wall (LobbyWall pieces, BlackStone) with two door openings (LIFT_DOOR wide, LIFT_DOOR_H
        high, shafts LIFT_SIZE wide at LIFT_PITCH), two LiftDoor leaves per door and the LiftSeam strip (Walls.door's
        "closed" two-leaf layout with Kit.Lifts.Seam; leaves not structural, seams decor), a LiftHeadInfill from
        LIFT_DOOR_H to DOOR_H and LobbyWall over it to LOBBY_H, a stainless sill under each door, the hall's two return
        walls (LobbyWall), the LobbyCeiling (LOBBY_H, LOBBY_CEILING_T thick), the LiftHallZone (P:Invisible, decor, an
        Interiors row LiftHall: Kit.interior's LiftHall entry), the LiftHall cladding (BlackStone wainscot and walnut
        panels on the returns, a walnut ceiling with Glow slots, a LiftDoorSpot downlight over each door) and the shaft
        enclosure (ShaftWall: back, ends, the divider, the fill beside the bank, the pit slab, the front over the hall).
        Nothing stands in a shaft void or on the lift wall's hall face: b3 builds the call panel, the floor displays,
        the held strips and the directory plate there.

The `Lifts` table (b3's fields; one row per tower and landing): Lifts[towerKey][floorKey] with floorKey "Lobby" (here)
or "SkyFloor" (the sky floors, through lift_lobby):
    z            the finished floor's z (studs above the street)
    path         the LiftLobby model's dotted path, Workspace.DalbitSeoul.Towers.<Key>.Lobby.LiftLobby
    faceX        the lift wall's hall face, plan x
    inward       +1 or -1 along plan x from the lift wall into the hall (LiftGeometry's Door.inward)
    door1Y       door 1's middle, plan y; door i's middle is door1Y + (i - 1) * pitch (plan +y), each LIFT_DOOR wide
    pitch        the shafts' pitch along y (Plan LIFT_PITCH)
    doors        the bank's cars (answer 52: two, 1호기 and 2호기)
    callPanel    {x, y, z}: the call panel's centre on the wall face, between the two doors (Kit.Lifts.CallPanel.z up)
    directory    {x, y, z}: the directory plate's centre on the wall face, in the bay past door 2
                 (Kit.Lifts.Directory.z up)
    teleport     {x, y, z}: the staff teleport point on the hall floor, in front of the directory bay
The sky module adds its rows to the same Lifts[towerKey] (seoul_towers merges modules' tables by key: s4 to settle
whether the sky returns its own key or base merges per tower).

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
import re
import runpy
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO = HERE.parent.parent
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(HERE.parent / "gates"))
import seoul_rows as SR  # noqa: E402
import seoul_towers as ST  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402
from kit_source import kit_text  # noqa: E402

RP = runpy.run_path(str(REPO / "plans" / "render_plan.py"), run_name="notmain")   # Moonlight's plan values
CP = ST.CP
_KIT = kit_text()


def _kit(pattern, what):
    """A number in Kit's text: the first match of pattern's group 1."""
    m = re.search(pattern, _KIT, re.M)
    if m is None:
        raise ValueError("seoul_towers_lobby: Kit has no %s" % what)
    return float(m.group(1))


def _kit_after(anchor, field):
    """The first `field = <number>` after the line matching anchor (a nested Kit table's field)."""
    start = re.search(anchor, _KIT, re.M)
    if start is None:
        raise ValueError("seoul_towers_lobby: Kit has no %s" % anchor)
    m = re.compile(r"\b" + field + r" = (-?[\d.]+)").search(_KIT, start.end())
    if m is None:
        raise ValueError("seoul_towers_lobby: Kit has no %s after %s" % (field, anchor))
    return float(m.group(1))


def _detail(name):
    return _kit(r"^\t(?:d\.)?" + name + r" = (-?[\d.]+)", "Kit.Detail." + name)


# ---------------------------------------------------------------------------------------------------- plan values
LIFT_DOOR, LIFT_DOOR_H, LIFT_SIZE = RP["LIFT_DOOR"], RP["LIFT_DOOR_H"], RP["LIFT_SIZE"]
LIFT_PITCH, LOBBY_H, DOOR_H = RP["LIFT_PITCH"], RP["LOBBY_H"], RP["DOOR_H"]
LOBBY_WALL, CORE_WALL = RP["LOBBY_WALL"], RP["CORE_WALL"]
CLEAR_PRIMARY, CLEAR_AISLE = RP["CLEAR_PRIMARY"], RP["CLEAR_AISLE"]
AVATAR_H = RP["AVATAR_H"]
# Moonlight's shaft depth: the lift lobby wall's back face to the core wall's inner face (LiftGeometry.shaft)
SHAFT_D = (RP["LOBBY"][0] - LOBBY_WALL) - (RP["CORE"][0] + CORE_WALL)
ENTRANCE_W = RP["PORTAL_DOOR"][1] - RP["PORTAL_DOOR"][0]   # the house's sliding openings (README section 2)
CHAIR_W, CHAIR_DEPTH, CHAIR_GAP = RP["CHAIR_W"], RP["CHAIR_DEPTH"], RP["CHAIR_GAP"]
SEAT_Z = RP["SEAT_Z"]                          # a chair's seat top over its floor
BACK_TOP = RP["LOUNGE_SOFA_H"]                 # a lounge seat's back top: the house's lounge sofas'
BACK_T = RP["COL_BENCH_BACK"]                  # a lounge seat's back pad
TABLE_HALF = RP["CLUB_TABLE_HALF"]             # a seating group's low table, half its side
TABLE_H = RP["LOUNGE_TABLE_H"]                 # its top over the floor
DESK_L, DESK_D = 2 * RP["HOST_DESK_W"], RP["HOST_DESK_D"]  # the reception desk: two of the house's host desks long
DESK_H = RP["COUNTER_Z"]                       # its top: the house's counter height
PLANTER = 2 * RP["UMBRA_POT"]                  # a tree planter's side: twice the house's potted tree's pot
PLATE_T = RP["DOOR_PLATE_T"]                   # a sign plate's thickness: the house's door plates'
CANOPY_T = RP["LANDING_SLAB"]                  # the canopy: thin, a landing slab's depth

# ---------------------------------------------------------------------------------------------------- Kit values
SEAM_W = _detail("SEAM_W")
SET = ST.SET                                   # Kit.Detail.COPLANAR_SET
RECESS = _detail("RECESS")
LEAF_T = _detail("LEAF_T")
MULLION_W = ST.MULLION_W                       # Kit.Detail.MULLION (and LIFT_FRAME_W)
GLASS_T = ST.KIT_GLASS_T
CAR_SLAB = _detail("LOBBY_CEILING_T")          # Kit.Lifts.CarFloorT and CarCeilingT, and the lift hall's ceiling
CAR_H = (LOBBY_H + DOOR_H) / 2                 # Kit.Lifts.CarH's rule: midway between the door head and the ceiling
BAND = _detail("BAND")                         # board-formed concrete's band
RING_H = _detail("RING_H")                     # a brass ring line's height
SEAT_T = _detail("SEAT_T")
WAINSCOT_H = _detail("UMBRA_POT_H")            # Kit.LiftHall.WAINSCOT_H = HWA_PLANTER_H = UMBRA_POT_H
PANEL_D = _detail("PANELLING_D")               # the lift hall's cladding off its wall
GLOW_SLOTS = int(_kit(r"^LH\.GLOW_SLOTS = (\d+)", "Kit.LiftHall.GLOW_SLOTS"))   # the hall ceiling's glowing slots
TREE_H = _detail("TREE_H")
TRUNK = _detail("PLANTER_TREE_TRUNK")
STEMS = int(_detail("PLANTER_TREE_STEMS"))
TREE_LEVELS = int(_detail("PLANTER_TREE_LEVELS"))
TREE_LEAN = _detail("PLANTER_TREE_LEAN")
TAPER = _detail("PLANTER_TREE_TAPER")
FOLIAGE = _detail("FOLIAGE")
AGENT_R = _kit(r"^\tAgentRadius = (-?[\d.]+)", "Kit.House.AgentRadius")
CALL_W = _kit_after(r"^\tCallPanel = \{", "w")
CALL_H = _kit_after(r"^\tCallPanel = \{", "h")
CALL_Z = _kit_after(r"^\tCallPanel = \{", "z")
DISPLAY_GAP = _kit_after(r"^\tDisplay = \{", "gap")   # Kit.Lifts.Display (the first tab-indented Display table)
DISPLAY_H = _kit_after(r"^\tDisplay = \{", "h")
DISPLAY_Z0 = LIFT_DOOR_H + MULLION_W + DISPLAY_GAP   # Kit.Lifts.Display.z0's rule
DIRECTORY_Z = _kit_after(r"^\tDirectory = \{", "z")
HELD_W = _kit_after(r"^\tHeldStrip = \{", "w")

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
LIFTS = 2                      # answer 52: two cars per tower bank (1호기, 2호기)
FRONT_CLEAR = 7.5              # b3: clear floor in front of the doors (its NPC spots)
HALL_D = FRONT_CLEAR + CORE_WALL   # the hall's depth: the clear floor plus a core wall, so the mouth stands clear of it
DIR_BAY = LIFT_PITCH - LIFT_DOOR   # the wall past the bank for the directory: as wide as the wall between two doors
HEAD_H = FIN2_W                # the entrance's head member: a mullion's face, laid flat
LEAF_SET = GLASS_T + SEAM_W    # a parked entrance leaf's centre line inside the glass line's inner face
CANOPY_D = ENTRANCE_W          # the canopy's reach past the envelope: as deep as the opening is wide
CANOPY_W = ENTRANCE_W + 2 * ST.MULLION_PITCH   # a mullion bay past each side of the opening
CANOPY_SOFFIT_T = _detail("WALL_SHELF_T")      # its oak soffit board
CANOPY_EDGE = 2 * MULLION_W    # its stainless edge band
CANOPY_LIGHTS = 2              # downlights each way under it
CANOPY_SAMPLES = 8             # the glass line sampled this many steps across the canopy's width (its back edge)
CHAIRS = 4                     # a seating group's lounge chairs: one on each side of its table
PLANTER_RIM = 2 * MULLION_W    # a planter's rim round its planting: a mullion's face twice
DOWNLIGHT = 2 * MULLION_W      # a downlight's square face
DESK_ALONG = 0.55              # the desk and the front seating group: this share of the way from the core to the
                               # street entrance
SIDE_ALONG = 0.0               # the two side seating groups: level with the core
NAME_BAND = 8                  # the name sign's English plate starts this many board bands up (over the hall)
PYLON_W, PYLON_D = 3 * BAND, BAND / 2   # the stadium sign's pylon: three bands wide, a half band deep
PYLON_H = DOOR_H               # a door's height
LOBBY_BUDGET = 1000            # the brief's parts per lobby, about
TOL = 0.05                     # b3's door and void dimensions: within this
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
            sign="lobby_sign", inlay="lobby_inlay", jamb="lobby_gallery_jamb")
S, D, DN = SR.FLAG_STRUCTURAL, SR.FLAG_DECOR, SR.FLAG_DECOR + SR.FLAG_NO_SHADOW
PCOL = {c: i for i, c in enumerate(SR.FIELDS[SR.KEY_PARTS])}     # decoded rows (rows.decoded(), reader().decoded())
MCOL = {c: i for i, c in enumerate(SR.FIELDS[SR.KEY_MODELS])}
EPS = 1e-6


# ---------------------------------------------------------------------------------------------------- plan geometry
def _sub(a, b):
    return (a[0] - b[0], a[1] - b[1])


def _dot(a, b):
    return a[0] * b[0] + a[1] * b[1]


def _len(a):
    return math.hypot(a[0], a[1])


def _unit(a):
    n = _len(a)
    if n < EPS:
        raise ValueError("seoul_towers_lobby: a zero-length direction")
    return (a[0] / n, a[1] / n)


def _lerp(a, b, t):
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
        t = _unit(_sub(b, a))
        nrm = (-t[1], t[0])
        lines.append(((a[0] + nrm[0] * d, a[1] + nrm[1] * d), t))
    out = []
    for k in range(n):
        (p, t), (q, s) = lines[k - 1], lines[k]
        den = t[0] * s[1] - t[1] * s[0]
        w = _sub(q, p)
        f = (w[0] * s[1] - w[1] * s[0]) / den
        out.append((p[0] + t[0] * f, p[1] + t[1] * f))
    return out


def clip(poly, nrm, c):
    """The part of a convex polygon where nrm . p >= c (Sutherland-Hodgman, one half-plane)."""
    out = []
    n = len(poly)
    for k in range(n):
        a, b = poly[k], poly[(k + 1) % n]
        da, db = _dot(nrm, a) - c, _dot(nrm, b) - c
        if da >= 0:
            out.append(a)
        if (da >= 0) != (db >= 0):
            out.append(_lerp(a, b, da / (da - db)))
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
    ab = _sub(b, a)
    t = max(0.0, min(1.0, _dot(_sub(p, a), ab) / max(_dot(ab, ab), EPS)))
    return _len(_sub(p, _lerp(a, b, t)))


def poly_dist(poly, p):
    """Distance from p to a convex CCW polygon (0 inside)."""
    if inside(poly, p):
        return 0.0
    return min(seg_dist(p, poly[k], poly[(k + 1) % len(poly)]) for k in range(len(poly)))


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
    loc = [(_dot(p, ax), _dot(p, ay)) for p in poly]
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


def box_at(rows, centre, along, length, across, z0, z1, **kw):
    """A box centred at plan centre, length along the unit direction `along`, across wide, z0 to z1."""
    yaw = math.degrees(math.atan2(along[1], along[0]))
    return rows.box(centre[0], centre[1], (z0 + z1) / 2, length, across, z1 - z0, yaw, **kw)


def facing(rows, centre, normal, width, depth, z0, z1, **kw):
    """A box whose Front face looks along the unit plan direction normal (yaw = its angle - 90)."""
    yaw = math.degrees(math.atan2(normal[1], normal[0])) - 90
    return rows.box(centre[0], centre[1], (z0 + z1) / 2, width, depth, z1 - z0, yaw, **kw)


# ---------------------------------------------------------------------------------------------------- the lobby plan
def _gallery_id(tower):
    for row in ST.TOWERS:
        if row[0] == tower["key"]:
            return row[6]
    raise ValueError("seoul_towers_lobby: %s isn't one of seoul_towers.TOWERS" % tower["key"])


def _crossing(poly, frame, v, far_side):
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
    return _lerp(poly[k], poly[(k + 1) % n], f), k, f


class Ring:
    """A closed convex polygon by arc length from its vertex 0."""

    def __init__(self, poly):
        self.poly = poly
        self.n = len(poly)
        self.cum = [0.0]
        for k in range(self.n):
            self.cum.append(self.cum[-1] + _len(_sub(poly[(k + 1) % self.n], poly[k])))
        self.length = self.cum[-1]

    def arc(self, k, f):
        return self.cum[k] + f * (self.cum[k + 1] - self.cum[k])

    def edge(self, k):
        a, b = self.poly[k], self.poly[(k + 1) % self.n]
        return a, b, _unit(_sub(b, a))

    def point(self, s):
        s %= self.length
        for k in range(self.n):
            if s <= self.cum[k + 1] + EPS:
                a, b, t = self.edge(k)
                return _lerp(a, b, (s - self.cum[k]) / max(self.cum[k + 1] - self.cum[k], EPS)), k, t
        return self.poly[0], 0, self.edge(0)[2]

    def within(self, s, a, b):
        """s on the arc from a to b (going forward, wrapping)."""
        return (s - a) % self.length <= (b - a) % self.length + EPS


def lobby_plan(ctx, tower):
    """The lobby's plan: the base polygon (env), the glass line (glass, a Ring), the gallery frame and its measures,
    the gallery's open arc and the street entrance's arc on the glass line, and the axis crossings."""
    env = ccw(tower["rings"][0][1])
    glass = Ring(inset(env, GLASS_IN))
    frame, g = ST.gallery_geometry(ctx, tower, _gallery_id(tower))
    half = g["half"]
    arcs = {}
    for side in (-1, 1):
        _, k, f = _crossing(glass.poly, frame, side * half, False)
        arcs[side] = glass.arc(k, f)
    g_lo, g_hi = sorted(arcs.values())
    mid_near, k, f = _crossing(glass.poly, frame, 0.0, False)
    s_near = glass.arc(k, f)
    if not glass.within(s_near, g_lo, g_hi):
        g_lo, g_hi = g_hi, g_lo
    mid_far, k, f = _crossing(glass.poly, frame, 0.0, True)
    s_far = glass.arc(k, f)
    entrance = (s_far - ENTRANCE_W / 2, s_far + ENTRANCE_W / 2)
    return dict(env=env, glass=glass, frame=frame, g=g, gallery=(g_lo, g_hi), entrance=entrance,
                near=mid_near, far=mid_far, axis=frame.d, centre=tower["centre"])


def lift_layout(ctx, tower):
    """The bank's plan geometry for the tower (every floor's): see the module docstring."""
    cx, cy = tower["centre"]
    s = 1 if cx >= ctx.root.x else -1     # the hall opens toward the street entrance's side along plan x
    l_u = CORE_WALL + SHAFT_D + LOBBY_WALL + HALL_D
    ub = -l_u / 2
    u_shaft = ub + CORE_WALL
    u_back = u_shaft + SHAFT_D            # the lift wall's back face
    uf = u_back + LOBBY_WALL              # its hall face
    um = uf + HALL_D                      # the hall's mouth
    bank = (LIFTS - 1) * LIFT_PITCH + LIFT_SIZE
    hall_w = bank + DIR_BAY
    v0 = -(hall_w + 2 * CORE_WALL) / 2 + CORE_WALL
    v1 = v0 + hall_w
    jamb = (LIFT_SIZE - LIFT_DOOR) / 2
    doors = [(v0 + i * LIFT_PITCH + jamb, v0 + i * LIFT_PITCH + jamb + LIFT_DOOR) for i in range(LIFTS)]
    shafts = [(v0 + i * LIFT_PITCH, v0 + i * LIFT_PITCH + LIFT_SIZE) for i in range(LIFTS)]

    def x(u):
        return cx + s * u

    return dict(s=s, cx=cx, cy=cy, x=x, ub=ub, u_shaft=u_shaft, u_back=u_back, uf=uf, um=um, v0=v0, v1=v1,
                vb0=v0 - CORE_WALL, vb1=v1 + CORE_WALL, bank=bank, doors=doors, shafts=shafts,
                faceX=x(uf), dir_v=(doors[-1][1] + v1) / 2, call_v=(doors[0][1] + doors[1][0]) / 2)


def _rect(lay, u0, u1, v0, v1):
    """A local (u, v) rectangle as plan (x0, y0, x1, y1)."""
    xa, xb = sorted((lay["x"](u0), lay["x"](u1)))
    return (xa, lay["cy"] + v0, xb, lay["cy"] + v1)


def _box(rows, r, z0, z1, **kw):
    x0, y0, x1, y1 = r
    return rows.box((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2, x1 - x0, y1 - y0, z1 - z0, **kw)


def _lbox(rows, lay, u0, u1, v0, v1, z0, z1, **kw):
    return _box(rows, _rect(lay, u0, u1, v0, v1), z0, z1, **kw)


def shaft_voids(lay, z_floor):
    """b3's clear voids: each shaft's rect (plan) and z range, its car's floor slab to its ceiling slab's top."""
    return [dict(rect=_rect(lay, lay["u_shaft"], lay["u_back"], a, b), z0=z_floor - CAR_SLAB,
                 z1=z_floor + CAR_H + CAR_SLAB) for a, b in lay["shafts"]]


def front_clear(lay, z_floor):
    """b3's clear floor in front of the doors."""
    return dict(rect=_rect(lay, lay["uf"], lay["uf"] + FRONT_CLEAR, lay["doors"][0][0], lay["doors"][-1][1]),
                z0=z_floor + STAND_Z, z1=z_floor + DOOR_H)


def lifts_row(lay, tower, z_floor, path):
    x = lay["faceX"]
    return dict(z=z_floor, path=path, faceX=x, inward=lay["s"], door1Y=lay["cy"] + sum(lay["doors"][0]) / 2,
                pitch=LIFT_PITCH, doors=LIFTS,
                callPanel=dict(x=x, y=lay["cy"] + lay["call_v"], z=z_floor + CALL_Z),
                directory=dict(x=x, y=lay["cy"] + lay["dir_v"], z=z_floor + DIRECTORY_Z),
                teleport=dict(x=lay["x"](lay["uf"] + HALL_D / 2), y=lay["cy"] + lay["dir_v"], z=z_floor))


# ---------------------------------------------------------------------------------------------------- the lift lobby
def _lift_walls(rows, lay, z_floor, z_base, kw, door_kw):
    """The lift wall (piers, heads, infills), the doors' leaves and seams (door_kw), the sills and the hall's
    returns."""
    zt = z_floor + LOBBY_H
    ub, uf = lay["u_back"], lay["uf"]
    edges = [lay["v0"]] + [e for d in lay["doors"] for e in d] + [lay["v1"]]
    for a, b in zip(edges[0::2], edges[1::2]):
        rows.name(_lbox(rows, lay, ub, uf, a, b, z_base, zt, finish=FIN_BLACKSTONE, flags=S, **kw), N_WALL)
    mid_u = (ub + uf) / 2
    for a0, a1 in lay["doors"]:
        rows.name(_lbox(rows, lay, ub, uf, a0, a1, z_floor + DOOR_H, zt, finish=FIN_BLACKSTONE, flags=S, **kw),
                  N_WALL)
        rows.name(_lbox(rows, lay, ub, uf, a0, a1, z_floor + LIFT_DOOR_H, z_floor + DOOR_H, finish=FIN_BLACKSTONE,
                        flags=S, **kw), N_INFILL)
        rows.name(_lbox(rows, lay, ub, uf, a0, a1, z_base, z_floor, finish=FIN_STAINLESS, flags=S, **kw), N_SILL)
        mid = (a0 + a1) / 2
        for v0, v1 in ((a0, mid - SEAM_W), (mid, a1)):
            rows.name(_lbox(rows, lay, mid_u - LEAF_T / 2, mid_u + LEAF_T / 2, v0, v1, z_floor,
                            z_floor + LIFT_DOOR_H, finish=FIN_LIFT_DOOR, **door_kw), N_DOOR)
        c = LEAF_T / 2 - RECESS
        rows.name(_lbox(rows, lay, mid_u - c, mid_u + c, mid - SEAM_W, mid, z_floor, z_floor + LIFT_DOOR_H,
                        finish=FIN_HOOD, flags=D, **door_kw), N_SEAM)
    for v0, v1 in ((lay["vb0"], lay["v0"]), (lay["v1"], lay["vb1"])):
        rows.name(_lbox(rows, lay, uf, lay["um"], v0, v1, z_floor, zt + CAR_SLAB, finish=FIN_CONCRETE, flags=S,
                        **kw), N_WALL)


def _lift_hall(rows, lay, z_floor, kw):
    """The hall's ceiling, its zone, its cladding, its slot ceiling and its door spots (Kit.LiftHall's look)."""
    zt = z_floor + LOBBY_H
    uf, um, v0, v1 = lay["uf"], lay["um"], lay["v0"], lay["v1"]
    rows.name(_lbox(rows, lay, lay["u_back"], um, v0, v1, zt, zt + CAR_SLAB, finish=FIN_BLACKSTONE, flags=S, **kw),
              N_CEILING)
    zone = _lbox(rows, lay, lay["u_back"], um, v0, v1, z_floor, zt, finish=FIN_INVISIBLE, flags=DN, **kw)
    rows.name(zone, N_ZONE)
    rows.interior(zone, INTERIOR_LIFT_HALL)
    for a, b in ((v0, v0 + PANEL_D), (v1 - PANEL_D, v1)):
        rows.name(_lbox(rows, lay, uf, um, a, b, z_floor, z_floor + WAINSCOT_H, finish=FIN_BLACKSTONE, flags=S,
                        **kw), N_WAINSCOT)
        rows.name(_lbox(rows, lay, uf, um, a, b, z_floor + WAINSCOT_H, zt, finish=FIN_WALNUT, flags=S, **kw),
                  N_PANEL)
    # the slot ceiling: walnut boards with GLOW_SLOTS glowing slots across the hall, a slot as wide as a downlight
    zc0 = zt - CAR_SLAB
    a, b = v0 + PANEL_D, v1 - PANEL_D
    step = (um - uf) / (GLOW_SLOTS + 1)
    cuts = [uf]
    for i in range(1, GLOW_SLOTS + 1):
        c = uf + i * step
        cuts += [c - DOWNLIGHT / 2, c + DOWNLIGHT / 2]
        rows.name(_lbox(rows, lay, c - DOWNLIGHT / 2, c + DOWNLIGHT / 2, a, b, zc0 + RECESS, zt, finish=FIN_GLOW,
                        flags=DN, **kw), N_SLOT)
    cuts.append(um)
    for p, q in zip(cuts[0::2], cuts[1::2]):
        rows.name(_lbox(rows, lay, p, q, a, b, zc0, zt, finish=FIN_WALNUT, flags=S, **kw), N_HALL_CEILING)
    for a0, a1 in lay["doors"]:
        mid = (a0 + a1) / 2
        spot = _lbox(rows, lay, uf + LIFT_DOOR / 2 - DOWNLIGHT / 2, uf + LIFT_DOOR / 2 + DOWNLIGHT / 2,
                     mid - DOWNLIGHT / 2, mid + DOWNLIGHT / 2, zc0 - SET, zc0, finish=FIN_STAINLESS, flags=DN, **kw)
        rows.name(spot, N_SPOT)
        rows.light(spot, LIGHT_DOOR_SPOT, DOWN_FACE, 0, 0, 0, "", shadows=True)


def _shafts(rows, lay, z_floor, z_base, z_top, kw):
    """The shaft enclosure: back wall, end walls, the divider, the fill past the bank, the pit, the front over the
    hall ceiling."""
    us, ub = lay["u_shaft"], lay["u_back"]
    v0, v1, bank = lay["v0"], lay["v1"], lay["bank"]
    parts = [_lbox(rows, lay, lay["ub"], us, lay["vb0"], lay["vb1"], z_base, z_top, **kw)]
    for a, b in ((lay["vb0"], v0), (v1, lay["vb1"])):
        parts.append(_lbox(rows, lay, us, lay["uf"], a, b, z_base, z_top, **kw))
    for (_, a), (b, _) in zip(lay["shafts"], lay["shafts"][1:]):
        parts.append(_lbox(rows, lay, us, ub, a, b, z_base, z_top, **kw))
    if v1 - (v0 + bank) > TR.MIN_LEG:
        parts.append(_lbox(rows, lay, us, ub, v0 + bank, v1, z_base, z_top, **kw))
    if z_floor - CAR_SLAB - z_base > TR.MIN_LEG:
        parts.append(_lbox(rows, lay, us, ub, v0, v0 + bank, z_base, z_floor - CAR_SLAB, **kw))
    z_over = z_floor + LOBBY_H + CAR_SLAB
    if z_top - z_over > TR.MIN_LEG:
        parts.append(_lbox(rows, lay, ub, lay["uf"], v0, v1, z_over, z_top, **kw))
    for p in parts:
        rows.name(p, N_SHAFT)


def lift_lobby(rows, tower, z_floor, parent_model, *, ctx, ids, floor_key, z_base=None, z_top=None):
    """The LiftLobby model and its Lifts row (module docstring)."""
    lay = lift_layout(ctx, tower)
    if z_base is None:
        z_base = z_floor - CAR_SLAB
    if z_top is None:
        z_top = z_floor + LOBBY_H + CAR_SLAB
    placement = tower["key"] + PATH_SEP + floor_key
    model = rows.model(M_LIFT, parent_model, SR.STREAM_DEFAULT, attrs={
        ST.ATTR_SOURCE: ids.next(ROLE["lift"]), ST.ATTR_GROUP: GROUP, ST.ATTR_COMPONENT: ROLE["lift"],
        ST.ATTR_PLACEMENT: placement})
    kw = dict(meta=rows.meta(ids.next(ROLE["lift"]), GROUP, ROLE["lift"], placement), model=model)
    door_kw = dict(meta=rows.meta(ids.next(ROLE["door"]), GROUP, ROLE["door"], placement), model=model)
    _lift_walls(rows, lay, z_floor, z_base, kw, door_kw)
    _lift_hall(rows, lay, z_floor, kw)
    _shafts(rows, lay, z_floor, z_base, z_top, dict(kw, finish=FIN_CONCRETE, flags=S))
    path = PATH_SEP.join(_model_path(rows, model))
    return model, lifts_row(lay, tower, z_floor, path)


def _model_path(rows, model):
    models = rows.decoded()[SR.KEY_MODELS]
    out = []
    m = model
    while m != 0:
        row = models[m - 1]
        out.append(row[MCOL["name"]])
        m = row[MCOL["parent"]]
    return PATH_ROOT.split(PATH_SEP) + list(reversed(out))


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
    w = _len(_sub(env[(k + 1) % len(env)], env[k]))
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
    mid, length = _lerp(p0, p1, 0.5), _len(_sub(p1, p0))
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
        corner = _unit((t[0] + t_prev[0], t[1] + t_prev[1]))
        for i, s in enumerate(splits[:-1]):
            p = glass.point(s)[0] if i > 0 else a
            _mullion(rows, p, t if i > 0 else corner, _z_from(plan, s), kw)
        for s0, s1 in zip(splits, splits[1:]):
            p0 = _lerp(a, glass.edge(k)[1], (s0 - glass.cum[k]) / (glass.cum[k + 1] - glass.cum[k]))
            p1 = _lerp(a, glass.edge(k)[1], (s1 - glass.cum[k]) / (glass.cum[k + 1] - glass.cum[k]))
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
                out.append((_lerp(pa, pb, (a - shift - glass.cum[k]) / f),
                            _lerp(pa, pb, (b - shift - glass.cum[k]) / f), t))
    return out


def entrance_leaves(rows, plan, kw):
    """The sliding leaves, parked open behind the glass beside the opening (always walkable)."""
    e0, e1 = plan["entrance"]
    set_in = GLASS_T / 2 + LEAF_SET
    for s0, s1 in ((e0 - ENTRANCE_W / 2, e0), (e1, e1 + ENTRANCE_W / 2)):
        for p0, p1, t in _arc_pieces(plan["glass"], s0, s1):
            n_in = (-_out(t)[0], -_out(t)[1])
            mid = _lerp(p0, p1, 0.5)
            c = (mid[0] + n_in[0] * set_in, mid[1] + n_in[1] * set_in)
            length = _len(_sub(p1, p0))
            box_at(rows, c, t, length, GLASS_T, 0.0, DOOR_H - HEAD_H, finish=FIN_GLASS, **kw)
            box_at(rows, c, t, length, GLASS_T + 2 * SET, DOOR_H - HEAD_H, DOOR_H, finish=FIN_STAINLESS, **kw)


def gallery_jambs(rows, plan, kw):
    """The glass closing each side of the gallery from its wall's end (the base polygon) to the lobby glass."""
    frame, g = plan["frame"], plan["g"]
    for side in (-1, 1):
        u_env = frame.uv(_crossing(plan["env"], frame, side * g["half"], False)[0])[0]
        u_glass = frame.uv(_crossing(plan["glass"].poly, frame, side * g["half"], False)[0])[0]
        vs = sorted((side * g["half"], side * (g["half"] - ST.GALLERY_GLASS_T)))
        frame.box(rows, u_env, u_glass, vs[0], vs[1], g["floor"], g["ceiling"], finish=FIN_GLASS, flags=S, **kw)


# ---------------------------------------------------------------------------------------------------- floor, ceiling
def floor_pieces(plan, core_rect):
    """The base polygon less the gallery's rectangle (u <= uFar, |v| <= half) and the core's footprint."""
    frame, g = plan["frame"], plan["g"]
    env = plan["env"]
    n = frame.n
    on = _dot(frame.o, n)
    od = _dot(frame.o, frame.d)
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
    core = _rect(lay, lay["ub"], lay["uf"], lay["vb0"], lay["vb1"])
    for piece in floor_pieces(plan, core):
        plate(rows, piece, g["bottom"], g["floor"], finish=FIN_STONE, flags=S, **kw_floor)
    plate(rows, plan["glass"].poly, ZC, TOP_GLASS, finish=FIN_OAK, flags=S, **kw_ceiling)


def cove(rows, plan, kw):
    """Fitout.cove round the glass's inner face under the ceiling: ledge (a trapezoid per facet), lip, glow strip."""
    wall = inset(plan["glass"].poly, GLASS_T / 2)
    inner = inset(wall, ST.COVE_D)
    lip = inset(wall, ST.COVE_D - ST.COVE_T / 2)
    glow = inset(wall, ST.COVE_D - ST.COVE_T - ST.GLOW_W / 2)
    z0 = ZC - ST.COVE_DROP
    z_top = z0 + ST.COVE_T
    z_lip = ZC - ST.COVE_DROP / 2
    n = len(wall)
    for k in range(n):
        j = (k + 1) % n
        t = _unit(_sub(wall[j], wall[k]))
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
    r = _rect(lay, lay["ub"] - pad, lay["um"] + pad, lay["vb0"] - pad, lay["vb1"] + pad)
    x0, y0, x1, y1 = r
    w = ST.BRASS_LINE
    for p, q in (((x0 - w / 2, y0), (x1 + w / 2, y0)), ((x0 - w / 2, y1), (x1 + w / 2, y1)),
                 ((x0, y0 + w / 2), (x0, y1 - w / 2)), ((x1, y0 + w / 2), (x1, y1 - w / 2))):
        box_at(rows, _lerp(p, q, 0.5), _unit(_sub(q, p)), _len(_sub(q, p)), w, z0, z1, finish=FIN_BRASS, flags=D,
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
def core_skin(rows, lay, kw):
    """Over the lift lobby to the ceiling: the hall's upper sides and lintel; the board-formed bands (every other
    band RECESS proud) on the back, the sides and the lintel; brass ring lines at the foot and the head."""
    ub, uf, um = lay["ub"], lay["uf"], lay["um"]
    vb0, vb1, v0, v1 = lay["vb0"], lay["vb1"], lay["v0"], lay["v1"]
    z_hall = LOBBY_H + CAR_SLAB
    for a, b in ((vb0, v0), (v1, vb1)):
        _lbox(rows, lay, uf, um, a, b, z_hall, ZC, finish=FIN_CONCRETE, flags=S, **kw)
    _lbox(rows, lay, um - CORE_WALL, um, v0, v1, z_hall, ZC, finish=FIN_CONCRETE, flags=S, **kw)
    r = RECESS
    for j in range(1, int(ZC // BAND) + 1, 2):
        z0, z1 = j * BAND, min((j + 1) * BAND, ZC)
        if z1 - z0 <= TR.MIN_LEG:
            continue
        _lbox(rows, lay, ub - r, ub, vb0 - r, vb1 + r, z0, z1, finish=FIN_CONCRETE, flags=S, **kw)
        _lbox(rows, lay, ub, um, vb0 - r, vb0, z0, z1, finish=FIN_CONCRETE, flags=S, **kw)
        _lbox(rows, lay, ub, um, vb1, vb1 + r, z0, z1, finish=FIN_CONCRETE, flags=S, **kw)
        if z1 - max(z0, z_hall) > TR.MIN_LEG:
            _lbox(rows, lay, um, um + r, vb0 - r, vb1 + r, max(z0, z_hall), z1, finish=FIN_CONCRETE, flags=S, **kw)
    r2 = 2 * RECESS
    for z0, z1 in ((0.0, RING_H), (ZC - RING_H, ZC)):
        ring = dict(finish=FIN_BRASS, flags=S, **kw)
        _lbox(rows, lay, ub - r2, ub, vb0 - r2, vb1 + r2, z0, z1, **ring)
        _lbox(rows, lay, ub, um, vb0 - r2, vb0, z0, z1, **ring)
        _lbox(rows, lay, ub, um, vb1, vb1 + r2, z0, z1, **ring)
        if z0 > 0:
            _lbox(rows, lay, um, um + r2, vb0 - r2, vb1 + r2, z0, z1, **ring)
        else:
            _lbox(rows, lay, um, um + r2, vb0 - r2, v0, z0, z1, **ring)
            _lbox(rows, lay, um, um + r2, v1, vb1 + r2, z0, z1, **ring)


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
    normal, centre, _ = max(_core_faces(lay), key=lambda f: _dot(f[0], d))
    off = 2 * RECESS + PLATE_T / 2
    c = (centre[0] + normal[0] * off, centre[1] + normal[1] * off)
    width = (lay["um"] - lay["ub"]) - 2 * CORE_WALL
    z = NAME_BAND * BAND
    plates(rows, c, normal, width, [(tower["nameKo"], z + 2 * BAND, z + 4 * BAND), (tower["nameEn"], z, z + BAND)],
           dict(kw, flags=""))
    return normal


# ---------------------------------------------------------------------------------------------------- the entrance
def canopy_box(plan):
    """The canopy's (u0, u1, half width) in the gallery frame: from clear of the entrance's mullions out CANOPY_D past
    the envelope."""
    frame = plan["frame"]
    half = CANOPY_W / 2
    vs = [half * (2 * i / CANOPY_SAMPLES - 1) for i in range(CANOPY_SAMPLES + 1)]
    u_glass = max(frame.uv(_crossing(plan["glass"].poly, frame, v, True)[0])[0] for v in vs)
    u_env = frame.uv(_crossing(plan["env"], frame, 0.0, True)[0])[0]
    return u_glass + GLASS_T / 2 + FIN2_D + SET, u_env + CANOPY_D, half


def canopy(rows, plan, kw):
    """A flat thin canopy over the street entrance: oak soffit, dark deck, a stainless edge, downlights under it."""
    frame = plan["frame"]
    u0, u1, half = canopy_box(plan)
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
    """Plan polygons the megaframe's legs keep clear of: the street entrance with its canopy, the gallery junction."""
    plan = lobby_plan(ctx, record)
    frame, g = plan["frame"], plan["g"]
    u0, u1, half = canopy_box(plan)
    u_near = min(frame.uv(_crossing(plan["env"], frame, v, False)[0])[0] for v in (-g["half"], 0.0, g["half"]))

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


GROUP_HALF = TABLE_HALF + CHAIR_GAP + CHAIR_DEPTH   # a seating group's half side (table, gap, chair)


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


def tree(rows, plan, c, kw):
    """A planter (concrete, planted) with a planter tree: STEMS stems of TREE_LEVELS segments leaning out, a foliage
    cube on every joint and tip (the house's planter trees)."""
    body = dict(kw, flags="")
    yaw = math.degrees(math.atan2(plan["frame"].d[1], plan["frame"].d[0]))
    rows.box(c[0], c[1], WAINSCOT_H / 2, PLANTER, PLANTER, WAINSCOT_H, yaw, finish=FIN_CONCRETE, **body)
    rim = PLANTER_RIM
    rows.box(c[0], c[1], WAINSCOT_H - RECESS / 2 + SET, PLANTER - 2 * rim, PLANTER - 2 * rim, RECESS, yaw,
             finish=FIN_FOLIAGE, **body)
    seg = TREE_H / TREE_LEVELS
    for i in range(STEMS):
        h = math.radians(yaw + 360 * (i + 0.5) / STEMS)
        heading = (math.cos(h), math.sin(h), 0.0)
        p = (c[0], c[1], WAINSCOT_H - RECESS)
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
    core = _rect(lay, lay["ub"], lay["um"], lay["vb0"], lay["vb1"])
    corners = [(core[0], core[1]), (core[2], core[1]), (core[2], core[3]), (core[0], core[3])]
    core_v = max(abs(frame.uv(p)[1] - vc) for p in corners)
    side = core_v + CLEAR_PRIMARY + CLEAR_AISLE + GROUP_HALF
    front = DESK_ALONG * reach
    groups = [(front, -(CLEAR_PRIMARY + GROUP_HALF)), (SIDE_ALONG * reach, side), (SIDE_ALONG * reach, -side)]
    desk_at = (front, CLEAR_PRIMARY + DESK_D)
    p_across = ENTRANCE_W / 2 + CLEAR_AISLE + PLANTER / 2
    planters = []
    for sgn in (-1, 1):
        u_g = frame.uv(_crossing(plan["glass"].poly, frame, vc + sgn * p_across, True)[0])[0]
        planters.append((u_g - uc - CLEAR_AISLE - PLANTER / 2, sgn * p_across))
        across = g["half"] + CLEAR_AISLE + PLANTER / 2
        u_n = frame.uv(_crossing(plan["glass"].poly, frame, vc + sgn * across, False)[0])[0]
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
    cove(rows, plan, meta("cove", M_SHELL))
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
        row, ops = build_lobby(ctx, rows, tower, ids)
        lifts[tower["key"]] = {FLOOR_LOBBY: row}
        opens[tower["key"]] = ops
    return {KEY_LIFTS: lifts, KEY_OPENINGS: opens}


# ---------------------------------------------------------------------------------------------------- checks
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

    def corners(self, i):
        if i not in self._corners:
            self._corners[i] = SR.corners(self.parts[i - 1])
        return self._corners[i]

    def aabb(self, i):
        c = self.corners(i)
        return (min(p[0] for p in c), min(p[1] for p in c), min(p[2] for p in c),
                max(p[0] for p in c), max(p[1] for p in c), max(p[2] for p in c))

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


def _overlap(pa, pb, tol):
    """Two convex plan polygons overlap by more than tol (separating axes)."""
    for poly in (pa, pb):
        n = len(poly)
        for k in range(n):
            e = _sub(poly[(k + 1) % n], poly[k])
            if _len(e) < EPS:
                continue
            ax = _unit((-e[1], e[0]))
            a = [_dot(ax, p) for p in pa]
            b = [_dot(ax, p) for p in pb]
            if min(a) >= max(b) - tol or min(b) >= max(a) - tol:
                return False
    return True


def _hits(view, i, box, tol=SET):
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
    return _overlap(ccw(foot), [(x0, y0), (x1, y0), (x1, y1), (x0, y1)], tol)


def check_doors(view, lift, lay, z_floor, key):
    out = []
    leaves = [i for i in view.under(lift) if view.names.get(i) == N_DOOR]
    seams = [i for i in view.under(lift) if view.names.get(i) == N_SEAM]
    for n, (a0, a1) in enumerate(lay["doors"], start=1):
        lo_y, hi_y = lay["cy"] + a0 - TOL, lay["cy"] + a1 + TOL
        mine = [i for i in leaves + seams if lo_y <= view.aabb(i)[1] and view.aabb(i)[4] <= hi_y]
        lo = min(view.aabb(i)[1] for i in mine) if mine else 0
        hi = max(view.aabb(i)[4] for i in mine) if mine else 0
        heights = {round(view.aabb(i)[5] - view.aabb(i)[2], 3) for i in mine}
        n_leaves = sum(1 for i in mine if i in leaves)
        flags_ok = all(SR.FLAG_STRUCTURAL not in view.col(i, "flags") for i in mine) and \
            all(SR.FLAG_DECOR in view.col(i, "flags") for i in mine if i in seams)
        ok = n_leaves == 2 and abs((hi - lo) - LIFT_DOOR) <= TOL and heights == {LIFT_DOOR_H} and flags_ok
        out.append((ok, f"{key} door {n}: {n_leaves} {N_DOOR} leaves and a seam, {hi - lo:.3f} wide (LIFT_DOOR "
                        f"{LIFT_DOOR}), {sorted(heights)} high (LIFT_DOOR_H {LIFT_DOOR_H}), leaves unlocked"))
        infill = [i for i in view.under(lift) if view.names.get(i) == N_INFILL
                  and abs(view.aabb(i)[1] - (lay["cy"] + a0)) <= TOL]
        ok = len(infill) == 1 and abs(view.aabb(infill[0])[2] - (z_floor + LIFT_DOOR_H)) <= TOL and \
            abs(view.aabb(infill[0])[5] - (z_floor + DOOR_H)) <= TOL
        out.append((ok, f"{key} door {n}: {N_INFILL} from LIFT_DOOR_H {LIFT_DOOR_H} to DOOR_H {DOOR_H}"))
    return out


def check_clear(view, lay, z_floor, key):
    """The shaft voids and the clear floor in front of the doors: no part of the section in them (the hall's zone
    and its decor fittings at the ceiling aside)."""
    out = []
    every = range(1, len(view.parts) + 1)
    for n, void in enumerate(shaft_voids(lay, z_floor), start=1):
        x0, y0, x1, y1 = void["rect"]
        box = (x0, y0, void["z0"], x1, y1, void["z1"])
        hit = [i for i in every if _hits(view, i, box)]
        depth, width = x1 - x0, y1 - y0
        ok = len(hit) == 0 and abs(width - LIFT_SIZE) <= TOL and depth >= SHAFT_D - TOL and \
            void["z1"] - void["z0"] >= CAR_H + 2 * CAR_SLAB - TOL
        out.append((ok, f"{key} shaft {n}: void {width:.2f} wide, {depth:.2f} deep, z {void['z0']:.2f} to "
                        f"{void['z1']:.2f}, {len(hit)} parts in it"))
    fc = front_clear(lay, z_floor)
    x0, y0, x1, y1 = fc["rect"]
    box = (x0, y0, fc["z0"], x1, y1, fc["z1"])
    hit = [i for i in every if _hits(view, i, box) and view.names.get(i) != N_ZONE]
    out.append((len(hit) == 0 and x1 - x0 >= FRONT_CLEAR - TOL,
                f"{key}: {x1 - x0:.2f} clear in front of the doors (b3's {FRONT_CLEAR}), {len(hit)} parts there"))
    return out


def check_wall(view, lift, lay, z_floor, key):
    """The lift wall's hall face is bare for b3's call panel, displays, held strips and directory, and each of those
    spots fits on it clear of the doors."""
    x = lay["faceX"]
    s = lay["s"]
    box = (min(x, x + s), lay["cy"] + lay["v0"] + PANEL_D, z_floor + STAND_Z, max(x, x + s),
           lay["cy"] + lay["v1"] - PANEL_D, z_floor + LOBBY_H - CAR_SLAB)
    hit = [i for i in range(1, len(view.parts) + 1) if _hits(view, i, box)
           and view.names.get(i) not in (N_ZONE, N_DOOR, N_SEAM)]
    d1, d2 = lay["doors"][0], lay["doors"][-1]
    call_ok = d1[1] + HELD_W < lay["call_v"] - CALL_W / 2 and lay["call_v"] + CALL_W / 2 < d2[0] - HELD_W
    dir_ok = d2[1] + HELD_W < lay["dir_v"] < lay["v1"]
    disp_ok = DISPLAY_Z0 + DISPLAY_H < LOBBY_H
    return [(len(hit) == 0 and call_ok and dir_ok and disp_ok,
             f"{key}: the lift wall's face bare ({len(hit)} parts on it); the call panel between the doors, the "
             f"displays {DISPLAY_Z0:.2f} to {DISPLAY_Z0 + DISPLAY_H:.2f} under the hall ceiling {LOBBY_H}, the "
             f"directory in the bay past door {LIFTS}")]


def _free_grid(view, env, z_floor, radius_max):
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
    ex0, ey0, ex1, ey1 = x0, y0, x0 + nx * ROUTE_CELL, y0 + ny * ROUTE_CELL
    for k in range(1, len(view.parts) + 1):
        if SR.FLAG_DECOR in view.col(k, "flags"):
            continue
        a = view.aabb(k)
        if a[5] <= z_floor + STAND_Z or a[2] >= z_floor + AVATAR_H:
            continue
        if a[3] < ex0 - radius_max or a[0] > ex1 + radius_max or a[4] < ey0 - radius_max or a[1] > ey1 + radius_max:
            continue
        foot = ccw(hull([(p[0], p[1]) for p in view.corners(k)]))
        if len(foot) < 3:
            continue
        i0 = max(0, int((a[0] - radius_max - x0) / ROUTE_CELL))
        i1 = min(nx - 1, int((a[3] + radius_max - x0) / ROUTE_CELL) + 1)
        j0 = max(0, int((a[1] - radius_max - y0) / ROUTE_CELL))
        j1 = min(ny - 1, int((a[4] + radius_max - y0) / ROUTE_CELL) + 1)
        for j in range(j0, j1 + 1):
            row = grid[j]
            for i in range(i0, i1 + 1):
                if row[i] > 0:
                    row[i] = min(row[i], poly_dist(foot, (x0 + i * ROUTE_CELL, y0 + j * ROUTE_CELL)))
    return grid, x0, y0


def _reach(grid, x0, y0, start, radius):
    """Cells reachable from start through cells at least radius clear (4-connected)."""
    ny, nx = len(grid), len(grid[0])
    si, sj = int(round((start[0] - x0) / ROUTE_CELL)), int(round((start[1] - y0) / ROUTE_CELL))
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


def _cell(x0, y0, p):
    return (int(round((p[0] - x0) / ROUTE_CELL)), int(round((p[1] - y0) / ROUTE_CELL)))


def check_routes(ctx, view, tower, lobby):
    """Primary routes (CLEAR_PRIMARY wide) from the street entrance to the lift hall's mouth and to the gallery
    junction; every seat reachable (Kit.House.AgentRadius) from the entrance; the seating groups CLEAR_AISLE apart
    and CLEAR_AISLE off the core, the glass and every other piece."""
    key = tower["key"]
    plan = lobby_plan(ctx, tower)
    lay = lift_layout(ctx, tower)
    z = plan["g"]["floor"]
    half = CLEAR_PRIMARY / 2
    grid, x0, y0 = _free_grid(view, plan["env"], z, half + ROUTE_CELL)
    start = plan["far"]
    hall = (lay["x"](lay["um"]), lay["cy"] + (lay["v0"] + lay["v1"]) / 2)
    gallery = plan["near"]
    wide = _reach(grid, x0, y0, start, half)
    out = [(_cell(x0, y0, hall) in wide, f"{key}: a {CLEAR_PRIMARY}-wide route from the street entrance to the lift "
                                         f"hall ({ROUTE_CELL} grid)"),
           (_cell(x0, y0, gallery) in wide, f"{key}: a {CLEAR_PRIMARY}-wide route from the street entrance to the "
                                            f"gallery")]
    walk = _reach(grid, x0, y0, start, AGENT_R)
    seats = [i for i in view.under(lobby) if SR.FLAG_SEAT in view.col(i, "flags")]
    near = CHAIR_DEPTH / 2 + AGENT_R + 2 * ROUTE_CELL
    lost = 0
    for i in seats:
        c = view.aabb(i)
        cx, cy = (c[0] + c[3]) / 2, (c[1] + c[4]) / 2
        ci, cj = _cell(x0, y0, (cx, cy))
        span = int(near / ROUTE_CELL) + 1
        if not any((a, b) in walk and math.hypot(a - ci, b - cj) * ROUTE_CELL <= near
                   for a in range(ci - span, ci + span + 1) for b in range(cj - span, cj + span + 1)):
            lost += 1
    out.append((len(seats) > 0 and lost == 0, f"{key}: {len(seats) - lost} of {len(seats)} seats reachable"))
    return out


def _rect_gap(a, b):
    dx = max(0.0, max(a[0], b[0]) - min(a[2], b[2]))
    dy = max(0.0, max(a[1], b[1]) - min(a[3], b[3]))
    return math.hypot(dx, dy)


def check_aisles(ctx, view, tower, lobby):
    key = tower["key"]
    plan = lobby_plan(ctx, tower)
    pieces = {}
    for i in view.under(lobby):
        m = view.col(i, "meta")
        if m == 0:
            continue
        sid = view.metas[m - 1][0]
        a = view.aabb(i)
        r = pieces.get(sid)
        pieces[sid] = (a[0], a[1], a[3], a[4]) if r is None else (min(r[0], a[0]), min(r[1], a[1]), max(r[2], a[3]),
                                                                   max(r[3], a[4]))
    fit = [ROLE[r] for r in ("seating", "desk", "planter")]
    core_roles = (ROLE["core"], ROLE["lift"], ROLE["door"])
    groups = {s: r for s, r in pieces.items() if ROLE["seating"] in s}
    others = {s: r for s, r in pieces.items() if any(f in s for f in fit) or any(c in s for c in core_roles)}
    worst = math.inf
    for s, r in groups.items():
        for o, q in others.items():
            if o != s:
                worst = min(worst, _rect_gap(r, q))
    room = ccw(inset(plan["glass"].poly, CLEAR_AISLE))
    off_glass = all(inside(room, p) for r in groups.values()
                    for p in ((r[0], r[1]), (r[2], r[1]), (r[2], r[3]), (r[0], r[3])))
    return [(len(groups) >= 2 and worst >= CLEAR_AISLE and off_glass,
             f"{key}: {len(groups)} seating groups floating, at least {worst:.2f} from each other, the desk, the "
             f"planters and the core (CLEAR_AISLE {CLEAR_AISLE}), all {CLEAR_AISLE} off the glass")]


def check_counts(view, lobby, key):
    parts = view.under(lobby)
    per_model = {}
    for i in parts:
        per_model[view.col(i, "model")] = per_model.get(view.col(i, "model"), 0) + 1
    ok = len(parts) <= LOBBY_BUDGET and all(n <= ST.CHUNK_CAP for n in per_model.values())
    detail = ", ".join("%s %d" % (view.models[m - 1][MCOL["name"]], n) for m, n in sorted(per_model.items()))
    return [(ok, f"{key}: {len(parts)} parts in the lobby (about {LOBBY_BUDGET}): {detail}")]


def check_names_signs(view, lobby, key):
    reserved = set(CP["CITY"]["features"]) | {CP["CITY"]["panel"], CP["CITY"]["person"]}
    mine = set(view.under(lobby))
    bad = sorted({view.names[i] for i in mine if view.names.get(i) in reserved})
    signs = [s for s in view.signs if s[0] in mine]
    dot = any(SR.MIDDLE_DOT in s[2] for s in signs)
    hangul = [bool(re.search("[가-힣]", s[2])) for s in signs]
    paired = len(signs) % 2 == 0 and all(hangul[k] and not hangul[k + 1] for k in range(0, len(signs), 2))
    plates = all(view.col(s[0], "finish") == FIN_SIGN_PLATE for s in signs)
    named = f"{key}: no lobby part takes a CITY feature name {sorted(reserved)}" + (f" ({bad})" if bad else "")
    return [(not bad, named),
            (len(signs) > 0 and not dot and paired and plates,
             f"{key}: {len(signs)} sign rows, Korean then English on brass plates, no middle dot")]


def check_approach(ctx, view, tower, lobby):
    """Nothing of the section's but the lobby's own stands in the street entrance's approach under the canopy (the
    megaframe's legs and shoes keep off it)."""
    plan = lobby_plan(ctx, tower)
    frame = plan["frame"]
    u0, u1, half = canopy_box(plan)
    poly = [frame.plan(u0, -half), frame.plan(u1, -half), frame.plan(u1, half), frame.plan(u0, half)]
    mine = set(view.under(lobby))
    hit = []
    for i in range(1, len(view.parts) + 1):
        if i in mine:
            continue
        a = view.aabb(i)
        if a[2] >= LOBBY_H + CANOPY_T or a[5] <= STAND_Z:
            continue
        foot = hull([(p[0], p[1]) for p in view.corners(i)])
        if len(foot) >= 3 and _overlap(ccw(foot), ccw(poly), SET):
            hit.append(i)
    return [(len(hit) == 0, f"{tower['key']}: the street entrance's approach under the canopy clear of other "
                            f"sections' parts ({len(hit)} there)")]


def check_kit():
    """The lift door leaves' finish alias is in Kit (the lobby's suite runs it; the section's checks don't, so the
    towers' suites stay green while the kit implementer adds it)."""
    m = re.search(r"^Kit\.SeoulTowers = \{.*?^\}", _KIT, re.M | re.S)
    has = m is not None and re.search(r"\bLiftDoor = ", m.group(0)) is not None
    return [(has, "Kit.SeoulTowers.Finish.LiftDoor (Kit.Finish.LiftDoorDark, the lift door leaves' finish) is in Kit")]


def checks(ctx, tables):
    view = View(tables)
    out = []
    lifts = tables.get(KEY_LIFTS, {})
    for tower in ST.tower_records(ctx):
        key = tower["key"]
        model = view.model_named(key, 0)
        lobby = view.model_named(M_LOBBY, model)
        lift = view.model_named(M_LIFT, lobby)
        row = lifts.get(key, {}).get(FLOOR_LOBBY)
        path = PATH_SEP.join([PATH_ROOT, key, M_LOBBY, M_LIFT])
        ok = lobby != 0 and lift != 0 and row is not None and row["path"] == path
        out.append((ok, f"{key}: {path} and its Lifts row"))
        if not ok:
            continue
        lay = lift_layout(ctx, tower)
        z = row["z"]
        out += check_doors(view, lift, lay, z, key)
        out += check_clear(view, lay, z, key)
        out += check_wall(view, lift, lay, z, key)
        out += check_routes(ctx, view, tower, lobby)
        out += check_aisles(ctx, view, tower, lobby)
        out += check_counts(view, lobby, key)
        out += check_names_signs(view, lobby, key)
        out += check_approach(ctx, view, tower, lobby)
    return out
