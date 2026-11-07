"""Seoul 2100 (brief 42), s5's Below section: the layout's base (seoul_below.py is the entry).

The house values (Plan.luau's, Kit.luau's and the district plate's text, never retyped), the design choices and s5's
named constants, the plane geometry every layout step uses, the adapter to the other sections (`_others(ctx)`: the one
place that reads their tables, else the archive or their agreed figures), the Layout object the steps fill, the level
table, and the small room, corridor and door builders the steps share.

Frames. The work is done in a local frame of studs on the archive's axes: (u, v) = archive (x, y) / M_PER_STUD, z
studs above the street, angles in archive degrees CCW from +u. A record's frame: origin (cx, cy), u along yaw, v 90
degrees to its left, z its finished floor.
"""
import ast
import math
import re
import runpy
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "gates"))
from kit_source import kit_text  # noqa: E402
from seoul_below_signs import ROOM_SIGNS  # noqa: E402 (the door plates' words)

CP = runpy.run_path(str(HERE / "context_plan.py"), run_name="notmain")
M_PER_STUD = CP["M_PER_STUD"]
PLAN_TEXT = (HERE.parent / "build" / "Plan.luau").read_text()
KIT_TEXT = kit_text()
DISTRICT_TEXT = (HERE / "district_plan.py").read_text()

# The design choices (brief 42 answers 43 to 48); each switch is one value here.
CHOICES = dict(
    level2="compact",          # answer 43: three corridors and plant rooms off a hub under the pit
    lifts="working",           # answer 44: every lift a shaft with landings and doors at each stop, for b3
    stage_stair="square_spiral",   # answer 45: a square spiral round a solid core, the one way between pit and stage
    spur_d=True,               # answer 46: gallery D from the pit to the grand entrance's arrival stair
    loading="ramp",            # answer 47: a truck ramp from the yard down to a dock hall at L1
    interiors="LiftHall",      # answer 48: each space's interior zone takes the LiftHall entry
)
IMPLEMENTED = dict(level2=("compact",), lifts=("working",), stage_stair=("square_spiral",), spur_d=(True, False),
                   loading=("ramp",), interiors=("LiftHall",))


# ---------------------------------------------------------------------------------------------------- house values
def plan_scalar(name):
    return float(re.search(r"^\t" + name + r" = (-?[\d.]+),", PLAN_TEXT, re.M).group(1))


def plan_list(name):
    return [float(v) for v in re.search(r"^\t" + name + r" = \{([^}]*)\},", PLAN_TEXT, re.M).group(1).split(",")]


def kit_scalar(name):
    return float(re.search(r"^\t" + name + r" = (-?[\d.]+),", KIT_TEXT, re.M).group(1))


def district_scalar(name):
    """A number of district_plan.py's DETAIL_GROUND (the ground plate under the streets), from its text."""
    block = DISTRICT_TEXT[DISTRICT_TEXT.index("DETAIL_GROUND = dict("):]
    return float(re.search(r"^\s+" + name + r"=(-?[\d.]+),", block, re.M).group(1))


DOOR_H = plan_scalar("DOOR_H")
STAIR_RISER = plan_scalar("STAIR_RISER")
STAIR_TREAD = plan_scalar("STAIR_TREAD")
LIFT_DOOR = plan_scalar("LIFT_DOOR")
LIFT_DOOR_H = plan_scalar("LIFT_DOOR_H")
PRIMARY = plan_scalar("CLEAR_PRIMARY")      # README section 4: primary routes
AISLE = plan_scalar("CLEAR_AISLE")          # README section 4: aisles
FINISH_T = kit_scalar("FINISH_T")
_SVC = plan_list("SVC_LIFT")                 # the house's service lift shaft (x0, y0, x1, y1)
SVC_SHAFT = (_SVC[3] - _SVC[1], _SVC[2] - _SVC[0])   # (across its door face, deep): the house's service lift
ROAD_Z = district_scalar("road_z")           # the district's asphalt top: the yard's and the ramp head's surface
PLATE_UNDER = ROAD_Z - district_scalar("ground_t")   # the district ground plate's underside
GALLERY_GAP = district_scalar("curb_w")      # s1's kerb width: each plaza opening of mine stands this clear of a
                                             # tower's gallery footprint, and of the drum's plinth
SETBACK = float(re.search(r"^SETBACK = (-?[\d.]+)", DISTRICT_TEXT, re.M).group(1))   # the district's tower plaza
                                             # setback: the dock, the ramp, the goods lift and the plaza stairs keep it
                                             # off the towers' footprints (answer 78)
PLAZA_FLOOR = float(re.search(r"^LEVELS = dict\(.*\bstreet=(-?[\d.]+)", DISTRICT_TEXT, re.M).group(1))   # the
                                             # district's walking level: the plaza's paving top a street landing meets
PRODUCTION_KEY, STADIUM_KEY, TOWERS_KEY = "Production", "Stadium", "Towers"   # seoul_plan.SECTIONS' keys of the tables
OTHERS_TABLES = (PRODUCTION_KEY, STADIUM_KEY, TOWERS_KEY)   # every section table _others reads, through its calls too
LOBBY_FLOOR_KEY = "floor_z"                  # scene.json's constant s4 lays each tower lobby's floor at


def _site_tree():
    """seoul_landscape_base.py (s1's site frame) parsed, never run: it runs district_plan.py at its top level, which
    calls plate_openings and so this layout."""
    return ast.parse((HERE / SITE_FRAME_FILE).read_text())


def site_design(key):
    """A number of the Site's design table (seoul_landscape_base's `D = dict(...)`), from its source."""
    for node in _site_tree().body:
        if isinstance(node, ast.Assign) and [getattr(t, "id", None) for t in node.targets] == [SITE_DESIGN]:
            for kw in getattr(node.value, "keywords", []):
                if kw.arg == key:
                    return float(ast.literal_eval(kw.value))
    raise ValueError(f"seoul_below_base: {SITE_FRAME_FILE}'s {SITE_DESIGN} has no number {key}")


def site_kit(name):
    """A constant of the Site's frame that reads one Kit number (`NAME = kit_detail("KIT_KEY")`): that Kit number."""
    for node in _site_tree().body:
        if isinstance(node, ast.Assign) and [getattr(t, "id", None) for t in node.targets] == [name]:
            call = node.value
            if isinstance(call, ast.Call) and getattr(call.func, "id", None) == SITE_KIT_READER and call.args:
                return kit_scalar(ast.literal_eval(call.args[0]))
    raise ValueError(f"seoul_below_base: {SITE_FRAME_FILE}'s {name} isn't a {SITE_KIT_READER} of a Kit number")


SITE_FRAME_FILE = "seoul_landscape_base.py"   # s1's site frame: its design table D and its Kit reads
SITE_DESIGN, SITE_KIT_READER = "D", "kit_detail"
SITE_BRASS = site_kit("BRASS_W")             # s1's brass line along each edge of an exit's paved band
SITE_PLAZA_R = site_design("plaza_r")        # s1's ring plaza's outer edge: an exit's band is paved out to it
SITE_HEAD_MARGIN = site_design("wall") + site_design("frame")   # s1's pavilion round a service head: its walls and
                                             # the dark-stone kerb round them
EXIT_ROUTE_ROLE = "exit_route"               # the archive's public exit routes (operations.exit_route.*)
_RIG_PATH = HERE / "seoul_production_rig.py"
_RIG_MARGIN = re.search(r"^BASE_PLATE_MARGIN = (-?[\d.]+)", _RIG_PATH.read_text(), re.M) if _RIG_PATH.exists() else None
FOOT_MARGIN = float(_RIG_MARGIN.group(1)) if _RIG_MARGIN else None   # s3's megacolumn base plate's reach past each
                                             # column face: a megacolumn's foot zone, which a raft slot keeps clear of
LIFTS = runpy.run_path(str(HERE / "seoul_below_lifts.py"), run_name="notmain")
# The fit-out kit's house values (seoul_below_kit.house(): the walls and slabs every fit-out module builds), so the
# layout's spaces sit exactly inside what the kit builds round them.
KIT = runpy.run_path(str(HERE / "seoul_below_kit.py"), run_name="notmain")
HOUSE = KIT["house"]()
DOOR_LIFT = KIT["DOOR_LIFT"]                 # a Room door's kind: a lift's landing in its wall (the kit's)
DOOR_OPENING = KIT["DOOR_OPENING"]           # a Room door's kind: a plain opening to its ceiling (the kit's)
DOCK_PASSAGE = KIT["DOCK_PASSAGE"]           # the Dock record's passage Room key (the kit's)
WALL_T = HOUSE["WALL_T"]                     # a back-of-house wall (the house's partition)
SLAB_T = HOUSE["SLAB_T"]                     # a room's floor and roof slab (the house's landing slab)
LIFT_VALUES = LIFTS["lift_values"](HOUSE)    # the lifts module's car walls and running gaps

# ---------------------------------------------------------------------------------------------------- my constants
L1_M, L2_M = -6.0, -12.0   # answer 11: the board's section, the two levels' finished floors in archive metres
HEAD_MARGIN = 2        # why: clear height over DOOR_H for door heads, signs and sprinkler heads (60 cm)
STAIR_T = 1            # why: a flight's waist and tread slab under its treads (30 cm)
GUARD_T = 0.5          # why: an open stair edge's guard inside its band (the district's brass rail width)
BOH = 8                # why: a back-of-house branch, stair flight and single door (aisle class, over AISLE)
WIDE = 12              # why: the double door of docks, stores and plant (the contract's widths)
VEST = 12              # why: a riser vestibule (3.6 m square): room for a crew of two at the ladder foot
SLAB_SPAN = 48         # why: 14.4 m, the most a post-tensioned slab under fill spans before it needs a column
COL = 2                # why: a 60 cm square concrete column of a hall's grid
DOCK_H = 4             # why: 1.2 m, a truck bed above the apron (the raised dock's height)
DOCK_D = 44            # why: 13 m of dock behind the bays: pallets, a forklift turn and the goods lift clear of them
BAY_W = 12             # why: a 3.6 m truck bay
BAYS = 2               # why: answer 133, two truck bays, so the hall's ends take the steps and the trolley ramp
DOCK_END = 11          # why: past the outer bay to the hall's clear end: the bay door's post and bollard (0.8 past
                       # the bay), the steps' 8 and a stud to the end wall, held FIT_OFF off it (whole studs)
DOCK_LEN = BAYS * BAY_W + 2 * DOCK_END   # the dock hall's clear length along its gallery (answer 133: about 46)
APRON = 46             # why: 14 m of apron, a 10 m rigid truck plus its swing to back onto a bay
RAMP_W = 24            # why: two 3.6 m lanes and kerbs (the brief's 24)
RAMP_SLOPE = 1 / 8     # why: the brief's steepest truck ramp
RAMP_DRAIN_W = 3       # why: a 0.9 m grated drain across the ramp's level foot, outside the hall's portal
TRUCK_CLEAR = 14       # why: 4.2 m, a box truck's height and its clearance under the hall's portal
ROAD_MEET_TOL = 1      # why: s1 sets the service road's centre lines on whole studs
RAMP_HEAD = "TruckRamp"   # s1 reads the ramp's axis and head from this PlateOpenings entry
RAMP_HEAD_KEY = "head"    # the TruckRamp entry's head point {x, y}: the ramp's top end, where the road meets it
YARD_STAIR = "Yard service stair"   # s1's name for the stair down from the yard (seoul_site.YARD_STAIR)
CAR_GAP = 0.5          # why: a lift car's running clearance to its shaft on each side
LOBBY = 12             # why: a lift lobby's depth in front of the doors (the house's 12 lift lobby door)
SUMP = dict(w=6, depth=4)   # why: a 1.8 m square drainage sump, 1.2 m deep
DRAIN_W = 1            # why: a 30 cm grated trench along one wall of every gallery
DRAIN_FALL = 1 / 200   # why: a trench's fall toward its sump
PIT_SIDES = 60         # s2: the pit retaining wall is a 60-gon, a vertex at archive 0 deg
SPIRAL_PER_SIDE = 4    # why: s5's spiral, four whole risers (three treads) a side round its core
SPIRAL_LAYOUT = ("+-", 1, 3)   # why: the spiral as designed: its foot corner, turn (1 counter-clockwise) and first
                               # flight's risers, one of seoul_below_routes.spiral_layouts
PIT_SPOT_YAW = 180.0   # why: the pit's staff spot stands on the side away from gallery A, facing back over the pit
CHORD_DEG = 4          # why: an arc corridor's chords turn at most this much (a wall joint under a stud)
LEAD_IN = 12           # why: an arc's straight lead-in off a stair's foot, a primary route's width, so the walk leaves
                       # the stair square before the arc turns
GRID = 0.5             # why: the walk check's point grid (README section 4)
PARTS_RANGE = (25000, 60000)   # answer 39 item 6: the two fitted technical levels
# Rough parts per element for the estimate (Moonlight's lower floor fitted at about these densities): a room's
# shell and fit-out per 100 sq studs of floor plus a base, a corridor's per 8 studs, a stair's per riser and landing.
EST = dict(room_base=60, room_per100=14, corridor_per8=9, corridor_base=12, riser=4, landing=8, stair_base=24,
           lift_base=60, lift_stop=36, footing=2, column=3, sump=6, drain_per8=2, zone=1, ramp_per8=6)

# ROOM_SIGNS (a room kind's plate words) is seoul_below_signs': one table for the layout and the fit-out.
RING_SIGNS = dict(pit=("무대", "STAGE"), hub=("허브", "HUB"))   # a gallery's open end onto the pit or the hub
SIGN_KO, SIGN_EN = "ko", "en"                                   # an opening's `sign` fields
NO_SIGN = ("", "")                                              # an opening's sign the corridor's names choose
# Rooms by gallery: (name, kind, side, s0, length, depth, door width); side +1 left, -1 right walking out from the pit.
ROOMS = dict(   # the fit-out modules' kinds and least clear sizes (crew, stores)
    A=[("Headliner suite", "green_headliner", 1, 32, 36, 26, BOH), ("DJ green room", "green_dj", 1, 72, 32, 24, BOH),
       ("Wardrobe and makeup", "wardrobe", -1, 32, 26, 22, BOH),
       ("Artist lounge", "artist_lounge", -1, 62, 36, 26, BOH)],
    B=[("Staff lounge", "staff_lounge", 1, 32, 40, 28, BOH), ("Canteen", "canteen", 1, 76, 44, 26, WIDE),
       ("Changing room 1", "changing", 1, 124, 28, 22, BOH), ("First aid", "first_aid", -1, 32, 22, 20, BOH),
       ("Security office", "security", -1, 58, 24, 20, BOH), ("Crew offices", "crew_office", -1, 86, 34, 22, BOH),
       ("Changing room 2", "changing", -1, 152, 28, 22, BOH)],
    C=[("Equipment store 1", "store_equipment", -1, 32, 26, 24, WIDE),
       ("Equipment store 2", "store_equipment", -1, 62, 26, 24, WIDE),
       ("Equipment store 3", "store_equipment", -1, 92, 26, 24, WIDE),
       ("Cable and rigging store", "store_cable", 1, 40, 24, 24, WIDE),
       ("Fixture spares cage", "spares_cage", 1, 222, 30, 30, WIDE), ("Workshop", "workshop", 1, 184, 34, 22, WIDE),
       ("Electrical substation", "substation", 1, 256, 36, 23, WIDE), ("Comms room", "comms", -1, 291, 24, 28, BOH)],
)
PLANT_L2 = [   # (name, kind, L2 corridor, side, s0, length, depth): the plant module's kinds and least sizes
    ("HV switch room", "hv_switch", "A", 1, 32, 50, 36), ("Transformer room 1", "transformer", "A", -1, 32, 44, 30),
    ("Transformer room 2", "transformer", "A", -1, 80, 44, 30), ("Generator room", "generator", "B", 1, 32, 50, 36),
    ("Chiller plant", "chiller", "B", -1, 32, 50, 36), ("Pump room", "pump", "B", 1, 86, 50, 40),
    ("Water tanks", "water_tanks", "B", -1, 86, 50, 36), ("Data room", "data", "C", -1, 32, 60, 40),
    ("Deep storage", "deep_storage", "C", -1, 96, 30, 24),
]
# Where each gallery's fixed pieces sit: the L1<->L2 stair (side, s0), and each riser branch's gallery (the one its
# archive cable route runs to).
L12_STAIRS = dict(A=(1, 108), C=(1, 92))
DOCK_SIDE = -1                             # the dock leaves gallery A on its right: +u, the ramp's direction (plan south)
# A door off its wall's middle (its centre's offset along the room from the room's middle, by room name): the
# workshop's welding bay and tool cabinet take one end of its corridor wall and the drill press the other (the stores
# module's WELD, CABINET and DRILL), so its double door's mouth (2 clear each side) stands between them
DOOR_OFF = {"Workshop": 6}
JUNCTIONS = {1: "B", 2: "A", 3: "A", 4: "A", 5: "C", 6: "C", 7: "C", 8: "B"}
LEG1 = BOH             # why: a branch leaves its vestibule square for one branch width before it turns for its gallery
TURN_MAX = 60          # the corridor module's sharpest chord turn
TURN_STEP = 15         # why: a branch's middle legs turn in 15 degree steps (a search grid, not a look)
BRANCH_LEGS = (4, 8, 16, 24, 32, 48, 64)   # why: a middle leg's lengths tried (the search grid), shortest route kept
LEG1_MAX = 120         # why: the farthest leg 1 runs on to clear a pad before it turns (a compound's spacing)
SHOW_CONTROL = dict(side=1, length=32, depth=48)   # the crew module's 48 x 32, its door on a short wall
NE_SERVICE = dict(side=1)            # A's left (archive -u, plan north): its passage leaves A there
STEP = 1               # why: the placement searches step a stud at a time (the ramp's axis stays on whole studs)
STOP_NAMES = dict(   # b3 (answers 59 to 61): each stop's or level's names, Korean over English, and its display figure
    STAGE=("무대", "STAGE", "S"), PIT=("피트", "PIT", "B1"), DOCK=("하역장", "DOCK", "B1"), PLAZA=("광장", "PLAZA", "L"),
    PLANT=("기계층", "PLANT", "B2"), SERVICE=("서비스층", "SERVICE", "B1"), LOBBY=("로비", "LOBBY", "L"))
TELEPORT_STOPS = ("DOCK", "PLANT")   # the staff teleport's stops
PIT_STOP = "StagePit_PIT"           # the staff teleport on the pit floor, no lift's (the panel's key), at the pit's spot
STAGE_LEVELS = ("PIT", "STAGE")     # the stage spiral's two levels, named by STOP_NAMES: no lift stops at them
ENTRANCE_COLUMN = "stadium.perimeter_column.017"   # answer 14: the grand entrance stands in its place
LIFT_IDS = dict(goods="GoodsLift", A="ServiceLiftA", B="ServiceLiftB", C="ServiceLiftC")
FLUSH = LIFTS["FLUSH"]   # a Lift record stop's flush flag (the lifts module's), and a layout lift's flush stop keys
ENCLOSED = LIFTS["ENCLOSED"]   # a Lift record stop's flag that another section builds its landing (the lifts
                              # module's), and a layout lift's enclosed stop keys
LANDING = LIFTS["LANDING"]     # an enclosed stop's landing path (the lifts module's), and a layout lift's {key: path}
GOODS_PLAZA = "GoodsLiftPlaza"              # the goods lift's head at the street (shaft and landing), s1's name
SERVICE_SHAFT = "Service lift %s shaft"     # a service lift's shaft head (s4 opens its lobby floor) by gallery key
HEADS_ERROR = "error"                       # lobby_heads' key for why a tower's interiors give no heads
LOBBY_Z, FLOOR_TOP, FLOOR_BOTTOM = "z", "floor_top", "floor_bottom"   # design_lobby's z and its lobby floor's faces

# The other sections' agreed figures until their tables publish them (s5's messages, 2026-11-02).
S2_DECK_SLAB_M = 0.3            # s2: the deck slab, top +2.5 m, underside +2.2 m
S2_HEAD_R_M = 7.0               # s2: the stage head lies inside r 7.0 m (the DJs' walkway is r 7 to 10 m)
S2_BAND_M = (64.7, 69.0)        # s2: the tangential stairs' band (its outer guard face at 69.0 m)
S2_STAIR_ANGLES = dict(A=60.0, C=180.0, B=300.0)   # s2: one 30 deg clockwise of each tower gallery's axis
S2_ARC_DEG = 24.0               # s2: a tangential stair's arc length at most
S1_ROUTE = ((1253, -200), (1253, -791), (None, -791), (None, None))   # s1's stated service road (answer 62, option
                                                   # a), the ramp's x and head y where None, until DistrictPlan has it
S1_PLATE_CUT = (1450, -450, 1950, 50)              # s1: the plate is cut under the stadium in this square (plan studs);
                                                   # an opening inside it is s2's (Heads), outside it s1's plate


# ---------------------------------------------------------------------------------------------------- geometry
def dirv(deg):
    a = math.radians(deg)
    return (math.cos(a), math.sin(a))


def add(p, q, k=1.0):
    return (p[0] + k * q[0], p[1] + k * q[1])


def at(c, yaw, u, v):
    """The point (u, v) of a frame at c turned by yaw (archive degrees)."""
    d, n = dirv(yaw), dirv(yaw + 90)
    return (c[0] + u * d[0] + v * n[0], c[1] + u * d[1] + v * n[1])


def rect_poly(c, yaw, w, d):
    return [at(c, yaw, su * w / 2, sv * d / 2) for su, sv in ((-1, -1), (1, -1), (1, 1), (-1, 1))]


def heading(a, b):
    return math.degrees(math.atan2(b[1] - a[1], b[0] - a[0]))


def seg_poly(a, b, width):
    return rect_poly(((a[0] + b[0]) / 2, (a[1] + b[1]) / 2), heading(a, b), math.dist(a, b), width)


def ngon(c, r_vertex, sides, start):
    return [add(c, dirv(start + 360 * k / sides), r_vertex) for k in range(sides)]


def project(p, a, yaw):
    """(s along yaw from a, t to its left) of point p."""
    d, n = dirv(yaw), dirv(yaw + 90)
    q = (p[0] - a[0], p[1] - a[1])
    return (q[0] * d[0] + q[1] * d[1], q[0] * n[0] + q[1] * n[1])


def ring_reach(ring, yaw, off, half):
    """How far along yaw from a ring's centre its outer face reaches at most across the band of laterals off - half
    to off + half (lateral to yaw's left): where a corridor of that outer half width, its axis off the radial line
    by off, starts clear of the ring's wall (the ring squares its opening off to that line)."""
    pts = [project(p, ring["c"], yaw) for p in ring["outer"]]
    lo, hi = off - half, off + half
    best = -math.inf
    for (fa, la), (fb, lb) in zip(pts, pts[1:] + pts[:1]):
        cand = [(fa, la), (fb, lb)]
        for x in (lo, hi):
            if (la - x) * (lb - x) < 0:
                cand.append((fa + (fb - fa) * (x - la) / (lb - la), x))
        best = max([best] + [f for f, lt in cand if lo - 1e-9 <= lt <= hi + 1e-9])
    return best


def angle_gap(a, b):
    return (a - b + 180) % 360 - 180


def sat_depth(P, Q):
    """The least overlap depth of two convex polygons along their edge normals (<= 0: apart or touching)."""
    best = math.inf
    for poly in (P, Q):
        for i in range(len(poly)):
            e = (poly[(i + 1) % len(poly)][0] - poly[i][0], poly[(i + 1) % len(poly)][1] - poly[i][1])
            n = math.hypot(*e)
            if n < 1e-12:
                continue
            n = (-e[1] / n, e[0] / n)
            pa = [p[0] * n[0] + p[1] * n[1] for p in P]
            pb = [p[0] * n[0] + p[1] * n[1] for p in Q]
            best = min(best, min(max(pa), max(pb)) - max(min(pa), min(pb)))
    return best


def inside_convex(p, poly, eps=1e-6):
    sign = 0
    for i in range(len(poly)):
        a, b = poly[i], poly[(i + 1) % len(poly)]
        c = (b[0] - a[0]) * (p[1] - a[1]) - (b[1] - a[1]) * (p[0] - a[0])
        if abs(c) <= eps:
            continue
        s = 1 if c > 0 else -1
        if sign == 0:
            sign = s
        elif s != sign:
            return False
    return True


def grow(poly, k):
    """A convex polygon's outward offset by k (k < 0 shrinks it)."""
    n = len(poly)
    area = sum(poly[i][0] * poly[(i + 1) % n][1] - poly[(i + 1) % n][0] * poly[i][1] for i in range(n))
    sgn = 1 if area > 0 else -1
    lines = []
    for i in range(n):
        a, b = poly[i], poly[(i + 1) % n]
        L = math.dist(a, b)
        nx, ny = sgn * (b[1] - a[1]) / L, -sgn * (b[0] - a[0]) / L
        lines.append(((a[0] + nx * k, a[1] + ny * k), (b[0] - a[0], b[1] - a[1])))
    out = []
    for i in range(n):
        (p, d), (q, e) = lines[i - 1], lines[i]
        den = d[0] * e[1] - d[1] * e[0]
        t = ((q[0] - p[0]) * e[1] - (q[1] - p[1]) * e[0]) / den
        out.append((p[0] + t * d[0], p[1] + t * d[1]))
    return out


def box_poly(b):
    return rect_poly(b["c"], b["yaw"], b["w"], b["d"])


# ---------------------------------------------------------------------------------------------------- the adapter
def _archive_box(ctx, obj):
    g = obj["geometry"]
    sz = g["size"]
    z0 = ctx.z(g["center"][2] - sz[2] / 2)
    return dict(id=obj["id"], c=(ctx.studs(g["center"][0]), ctx.studs(g["center"][1])),
                yaw=g.get("rotation_z_deg", 0.0), w=ctx.studs(sz[0]), d=ctx.studs(sz[1]), z0=z0,
                z1=z0 + ctx.studs(sz[2]))


def _plan_box(ctx, box, ident):
    """A section's {C, S, Yaw} plan box in the local frame (plan yaw = archive yaw + ctx.yaw(0))."""
    (x, y, z), (sx, sy, sz), yaw = box["C"], box["S"], box["Yaw"]
    return dict(id=ident, c=(ctx.studs(ctx.root.y - y) * M_PER_STUD, ctx.studs(x - ctx.root.x) * M_PER_STUD),
                yaw=yaw - ctx.yaw(0), w=sx, d=sy, z0=z - sz / 2, z1=z + sz / 2)


def _others(ctx):
    """Every other section's solid and datum this section reads, in the local frame: from its table when it has the
    value, else derived from the archive (or the owner's agreed figure above) the same way. The one place that knows."""
    prod = ctx.tables.get(PRODUCTION_KEY) or {}
    comps = prod.get("Compounds") or []
    if comps:
        pads = [_plan_box(ctx, c["Pad"], c["Pad"]["Id"]) for c in comps]
        risers = [_plan_box(ctx, c["Riser"], c["Riser"]["Id"]) for c in comps]
    else:
        # the archive stores a plinth's size (along y, along x) of its own frame: swapped to (w along x, d along y)
        boxes = [_archive_box(ctx, o) for o in ctx.role("independent_foundation")]
        pads = [dict(b, w=b["d"], d=b["w"]) for b in boxes]
        risers = _riser_fallback(ctx, pads)
    foot = (prod.get("Rig") or {}).get("Footings") or []
    footings = ([_plan_box(ctx, f, f["Id"]) for f in foot] if foot
                else [_archive_box(ctx, o) for o in ctx.role("portal_footing")])
    grade = ctx.objects["site.grade_slab.001"]["geometry"]
    conc = ctx.objects["site.concourse_slab.001"]["geometry"]
    perim = ctx.objects["site.perimeter_footing.001"]["geometry"]
    stage = ctx.objects["stage.stage_base.001"]["geometry"]
    entrance = ctx.objects[ENTRANCE_COLUMN]["geometry"]
    cols = (prod.get("Rig") or {}).get("Columns") or []
    megacolumns = ([_plan_box(ctx, c, c["Id"]) for c in cols] if cols
                   else [_archive_box(ctx, o) for o in ctx.role("portal_column")])
    omitted = {o["id"] for o in (ctx.tables.get(STADIUM_KEY) or {}).get("omitted") or []} | {ENTRANCE_COLUMN}
    columns = [_archive_box(ctx, o) for o in ctx.role("perimeter_column")]
    raft = [_archive_box(ctx, o) for o in ctx.role("tower_foundation")]
    stadium = (ctx.tables.get(STADIUM_KEY) or {}).get("interfaces") or {}
    return dict(
        pads=pads, risers=risers, footings=footings, towers=_towers(ctx),
        raft_z=(min(f["z0"] for f in raft), max(f["z1"] for f in raft)),
        foot_zones=[(f"foot zone {c['id']}", grow(box_poly(c), FOOT_MARGIN if FOOT_MARGIN is not None else 0.0))
                    for c in megacolumns],
        foot_margin_found=FOOT_MARGIN is not None,
        columns=columns, free_columns=[c for c in columns if c["id"] not in omitted],
        plaza_r=max(ctx.studs(conc["outer_radius_m"]), stadium.get("finR", 0.0)) + GALLERY_GAP,
        stage_core=_archive_box(ctx, ctx.objects["stage.access_lift.001"]),   # the footprint the spiral winds round
        slab_under=ctx.z(grade["z_min"]), slab_top=ctx.z(grade["z_max"]), disc_r=ctx.studs(conc["outer_radius_m"]),
        concourse_top=ctx.z(conc["z_max"]),
        perim=dict(r0=ctx.studs(perim["inner_radius_m"]), r1=ctx.studs(perim["outer_radius_m"]),
                   z0=ctx.z(perim["z_min"]), z1=ctx.z(perim["z_max"])),
        deck_top=ctx.z(stage["z_max"]), deck_under=ctx.z(stage["z_max"] - S2_DECK_SLAB_M),
        head_r=ctx.studs(S2_HEAD_R_M), band=(ctx.studs(S2_BAND_M[0]), ctx.studs(S2_BAND_M[1])),
        stair_angles=S2_STAIR_ANGLES, arc_max=S2_ARC_DEG,
        threshold=ctx.studs(math.hypot(*entrance["center"][:2]) - entrance["size"][0] / 2),
        street=ctx.z(0.0),     # archive grade (0 m) is the street: the yard
        lobby_floor=ctx.z(ctx.constants[LOBBY_FLOOR_KEY]),   # s4's lobby floor (seoul_towers_gallery's g["floor"])
        plaza_floor=PLAZA_FLOOR,
        exits=_exit_routes(ctx),
    )


def _exit_routes(ctx):
    """The archive's public exit routes in the local frame: {id, a, b (its polyline's ends), half (half its paved
    band: half the route's width and s1's brass edge, SITE_BRASS)}."""
    out = []
    for o in ctx.role(EXIT_ROUTE_ROLE):
        g = o["geometry"]
        pts = [(ctx.studs(p[0]), ctx.studs(p[1])) for p in g["points_m"]]
        out.append(dict(id=o["id"], a=pts[0], b=pts[-1], half=ctx.studs(g["width_m"]) / 2 + SITE_BRASS))
    return out


GALLERY_ROUTES = dict(A=1, B=2, C=3)   # each tower gallery's archive route (basement.underground_route.00n)


def gallery_yaw(ctx, key):
    """Gallery key's axis (archive degrees): its archive route's first leg."""
    pts = ctx.objects[f"basement.underground_route.00{GALLERY_ROUTES[key]}"]["geometry"]["points_m"]
    return heading(pts[0], pts[1])


def _local(ctx, pts):
    """Plan points -> the local frame (the inverse of ctx.xy: plan x east = ROOT x + v, plan y = ROOT y - u)."""
    return [(ctx.root.y - y, x - ctx.root.x) for x, y in pts]


def _ray_entry(poly, yaw):
    """How far along the ray from the stadium's centre at yaw it first meets the convex polygon (None: it misses)."""
    d = dirv(yaw)
    best = None
    for i in range(len(poly)):
        a, b = poly[i], poly[(i + 1) % len(poly)]
        e = (b[0] - a[0], b[1] - a[1])
        den = d[0] * e[1] - d[1] * e[0]
        if abs(den) < 1e-9:
            continue
        s = (a[0] * e[1] - a[1] * e[0]) / den
        k = (a[0] * d[1] - a[1] * d[0]) / den
        if s >= 0 and -1e-9 <= k <= 1 + 1e-9 and (best is None or s < best):
            best = s
    return best


def _towers(ctx):
    """Each tower gallery's tower, by position: the tower whose footprint (ctx.footprints(), s4's or the archive's) the
    gallery's axis meets first, never a fixed mapping. By gallery key: {name, poly (its PART_TOWER polygon in the local
    frame, counter-clockwise), galleries [its PART_GALLERY polygons]}."""
    fps = ctx.footprints()
    names = sorted({f[ctx.FP_NAME] for f in fps})
    polys = {}
    for name in names:
        towers = [f for f in fps if f[ctx.FP_NAME] == name and f[ctx.FP_PART] == ctx.PART_TOWER]
        if len(towers) != 1:
            raise ValueError(f"seoul_below: {name} has {len(towers)} tower footprints in ctx.footprints() "
                             f"({ctx.footprint_source()}); its raft slot needs one")
        polys[name] = _ccw(_local(ctx, towers[0][ctx.FP_POINTS]))
    out = {}
    for key in GALLERY_ROUTES:
        yaw = gallery_yaw(ctx, key)
        hits = sorted((s, name) for name, poly in polys.items() for s in [_ray_entry(poly, yaw)] if s is not None)
        if not hits:
            raise ValueError(f"seoul_below: gallery {key}'s axis meets no tower's footprint ({ctx.footprint_source()})")
        name = hits[0][1]
        out[key] = dict(name=name, poly=polys[name], ko=_tower_ko(ctx, name), lobby=lobby_heads(ctx, name),
                        galleries=[_ccw(_local(ctx, f[ctx.FP_POINTS])) for f in fps
                                   if f[ctx.FP_NAME] == name and f[ctx.FP_PART] == ctx.PART_GALLERY])
    if len({tw["name"] for tw in out.values()}) != len(out):
        raise ValueError(f"seoul_below: two galleries meet one tower: {[(k, tw['name']) for k, tw in out.items()]}")
    return out


def lobby_heads(ctx, name):
    """The tower interiors' below-street heads for the tower named name (seoul_towers_lobby_design_plan's
    below_heads_named, which reads only ctx and the archive), in the local frame: {stair {poly (the floor's cut, CCW),
    open, arrival [a, b], wallT}, shaft {poly, centre, doorX (+1 or -1: plan +x or -x), wallT}, landing {poly}, z
    {floor_top, floor_bottom}}; or {error: why} when the interiors' plan has no room for them."""
    import seoul_towers_lobby_design_plan as DP   # here: it loads the towers' modules, which never load Below at import
    try:
        h = DP.below_heads_named(ctx, name)
        z = DP.design_lobby(ctx, name)[LOBBY_Z]
    except ValueError as e:
        return {HEADS_ERROR: str(e)}
    st, sh = h[DP.HEAD_STAIR], h[DP.HEAD_SHAFT]
    return dict(stair=dict(poly=_ccw(_local(ctx, st["poly"])), open=_ccw(_local(ctx, st["open"])),
                           arrival=_local(ctx, st["arrival"]), wallT=st["wallT"]),
                shaft=dict(poly=_ccw(_local(ctx, sh["poly"])), centre=_local(ctx, [sh["centre"]])[0],
                           doorX=sh["doorX"], wallT=sh["wallT"]),
                landing=dict(poly=_ccw(_local(ctx, h[DP.HEAD_LANDING]["poly"]))),
                z=dict(floor_top=z[FLOOR_TOP], floor_bottom=z[FLOOR_BOTTOM]))


def tower_heads_path(name):
    """The path under Workspace of the tower interiors' heads model in the lobby of the tower named name (an enclosed
    service lift stop's landing, where they build its door): <SeoulNames ROOT>.<Models.Towers>.<the tower's key in
    seoul_towers_values.TOWERS>.<seoul_towers_layout.M_LOBBY>.<seoul_towers_lobby_design_plan.M_HEADS>."""
    import seoul_towers_layout as TL   # here: the towers' modules never load Below at import (as lobby_heads)
    import seoul_towers_lobby_design_plan as DP
    from seoul_towers_values import TOWERS
    keys = [row[0] for row in TOWERS if row[3] == name]
    if len(keys) != 1:
        raise ValueError(f"seoul_below: {name!r} is {len(keys)} of seoul_towers_values.TOWERS' towers, not one")
    names = LIFTS["NAMES"]
    return LIFTS["PATH_SEP"].join((names["root"], names["towers"], keys[0], TL.M_LOBBY, DP.M_HEADS))


def _tower_ko(ctx, name):
    """A tower's Korean name from s4's Towers table (its Facade's tower records), None until that table is in ctx."""
    for t in (((ctx.tables.get(TOWERS_KEY) or {}).get("Facade") or {}).get("towers") or []):
        if t.get("nameEn") == name:
            return t.get("nameKo")
    return None


def _ccw(poly):
    n = len(poly)
    area = sum(poly[i][0] * poly[(i + 1) % n][1] - poly[(i + 1) % n][0] * poly[i][1] for i in range(n))
    return poly if area > 0 else poly[::-1]


def _riser_fallback(ctx, pads):
    """s3's riser boxes when its table isn't in ctx: seoul_production.riser_boxes(ctx) when that file is here, else
    the archive shaft at the middle of the pad face its cable route leaves through (the 1.9 m along the route)."""
    path = HERE / "seoul_production.py"
    if path.exists():
        mod = runpy.run_path(str(path), run_name="notmain")
        if "riser_boxes" in mod:
            return [_plan_box(ctx, r, r["Id"]) for r in mod["riser_boxes"](ctx)]
    out = []
    for pad, shaft, route in zip(pads, ctx.role("production_shaft"), ctx.role("buried_cable_route")):
        pts = route["geometry"]["points_m"]
        head = heading(pts[0], pts[-1])
        k = max(range(4), key=lambda i: math.cos(math.radians(pad["yaw"] + 90 * i - head)))
        normal = pad["yaw"] + 90 * k
        half = (pad["w"] if k % 2 == 0 else pad["d"]) / 2
        g = shaft["geometry"]
        depth, across = ctx.studs(g["size"][1]), ctx.studs(g["size"][0])
        z0 = ctx.z(g["center"][2] - g["size"][2] / 2)
        out.append(dict(id=shaft["id"], c=at(pad["c"], normal, half - depth / 2, 0), yaw=normal, w=depth, d=across,
                        z0=z0, z1=z0 + ctx.studs(g["size"][2])))
    return out


# ---------------------------------------------------------------------------------------------------- the layout
class Layout:
    """The section's elements in the local frame as they are built up; export() turns them into plan records."""

    def __init__(self, ctx, O, H):
        self.ctx, self.O, self.H = ctx, O, H
        tunnel = ctx.objects["basement.service_tunnel_wall.001"]["geometry"]
        route = ctx.objects["basement.underground_route.001"]["geometry"]
        # walls: a corridor's are the archive tunnel wall's section (the corridor module builds them so); a room's,
        # a stair well's and a lift shaft's are the kit's WALL_T
        self.WT = ctx.studs(tunnel["section_width_m"])
        self.RWT = WALL_T
        # a gallery's clear width: the archive's, between its walls centred on the route's edges
        self.GW = ctx.studs(route["width_m"] - tunnel["section_width_m"])
        self.rooms, self.corridors, self.stairs, self.lifts, self.risers = [], [], [], [], []
        self.patches = []      # floor through a wall: (poly, level, space a, space b, class)
        self.heads, self.solids, self.obstacles, self.floors = [], [], [], []
        self.arrivals, self.targets, self.spots = [], [], []
        self.footing, self.lintels, self.columns, self.retaining, self.sumps, self.drains = [], [], [], [], [], []
        self.notes, self.gallery, self.l2, self.lobby_end = [], {}, {}, {}
        self.walk_skip, self.junctions = set(), {}
        self.pit = self.hub = self.dock = self.spiral = self.goods = None


def level_table(ctx, O):
    """The level stack: L1's and L2's finished floors (answer 11); my roof slab's top at the lower of s2's slab
    underside and the district plate's; each ceiling lining (FINISH_T) right under its roof slab, as the kit's
    room_shell builds it (the services hang under the lining on its grid); L2's roof slab under L1's floor slab."""
    cslab = ctx.studs(ctx.objects["basement.service_tunnel_floor.001"]["geometry"]["section_height_m"])
    t = dict(L1=ctx.z(L1_M), L2=ctx.z(L2_M), RoofTop=min(O["slab_under"], PLATE_UNDER), CorridorSlab=cslab,
             RoomSlab=SLAB_T)
    t["L1Slab"] = t["L1"] - FINISH_T - max(cslab, SLAB_T)       # the lowest L1 floor slab's underside
    t["L2RoofTop"] = t["L1Slab"]
    t["L2Slab"] = t["L2"] - FINISH_T - max(cslab, SLAB_T)
    for lv, top in (("1", t["RoofTop"]), ("2", t["L2RoofTop"])):
        z = t["L" + lv]
        t["H" + lv] = top - cslab - FINISH_T - z               # a corridor's floor to lining (its roof the thicker)
        t["H" + lv + "Room"] = top - SLAB_T - FINISH_T - z     # a room's (the kit's roof slab)
    t["L1Ceiling"] = t["L1"] + t["H1"]
    t["L2Ceiling"] = t["L2"] + t["H2"]
    t["RoofUnder"] = t["RoofTop"] - cslab
    t["L2RoofUnder"] = t["L2RoofTop"] - cslab
    return t


def level_z(L, level):
    H = L.H
    return {"L1": (H["L1Slab"], H["RoofTop"], H["L1"], H["H1"]),
            "L2": (H["L2Slab"], H["L2RoofTop"], H["L2"], H["H2"])}[level]


# ---- rooms, corridors, doors ----------------------------------------------------------------------------------------
def corridor(L, name, a, b, width, level, cls, kind="corridor"):
    c = dict(name=name, kind=kind, cls=cls, level=level, a=a, b=b, width=width, openings=[], yaw=heading(a, b))
    L.corridors.append(c)
    return c


def room(L, name, kind, level, c, yaw, w, d, omit=(), cls="aisle"):
    r = dict(name=name, kind=kind, level=level, c=c, yaw=yaw, w=w, d=d, doors=[], omit=list(omit), cls=cls)
    L.rooms.append(r)
    return r


def side_point(r, side, s):
    w, d = r["w"], r["d"]
    u, v = {"u-": (-w / 2, s), "u+": (w / 2, s), "v-": (s, -d / 2), "v+": (s, d / 2)}[side]
    return at(r["c"], r["yaw"], u, v)


def side_yaw(r, side):
    return r["yaw"] + {"u-": 180, "u+": 0, "v-": -90, "v+": 90}[side]


def open_corridor(cor, p, width, to, height=DOOR_H, sign=None):
    """An opening in corridor cor's wall at p: a side wall (L or R) or an end (A at a, B at b); sign (ko, en), the
    plate over it where `to` names no wayfinding destination. Every opening carries a sign, empty strings where the
    corridor module's names choose the plate (one record shape for the generated plan's typed rows)."""
    s, t = project(p, cor["a"], cor["yaw"])
    length = math.dist(cor["a"], cor["b"])
    if abs(t) < cor["width"] / 2 - 1e-6:
        side = "A" if s < length / 2 else "B"
    else:
        side = "L" if t > 0 else "R"
    ko, en = NO_SIGN if sign is None else sign
    cor["openings"].append(dict(side=side, s=s, width=width, height=height, to=to, sign={SIGN_KO: ko, SIGN_EN: en}))


def patch(L, p, yaw, width, depth, level, a, b, cls="aisle"):
    """Floor through a wall: a rect at p, depth along yaw (reaching a grid step into both sides), width across."""
    L.patches.append((rect_poly(p, yaw, depth + 4 * GRID, width), level, a, b, cls))


def door_to_corridor(L, r, side, s, width, cor, depth=None):
    r["doors"].append(dict(side=side, s=s, width=width, to=cor["name"]))
    p = side_point(r, side, s)
    open_corridor(cor, p, width, r["name"], sign=ROOM_SIGNS.get(r["kind"]))
    L.targets.append((f"{r['name']} door", at(p, side_yaw(r, side), -AISLE / 2 - GRID, 0), r["level"], "aisle"))
    patch(L, p, side_yaw(r, side), width, 2 * L.WT if depth is None else depth, r["level"], r["name"], cor["name"])


def room_on(L, cor, side, s0, length, depth, name, kind, door_w=BOH, door_s=None, level=None, gap=0.0):
    """A room beside corridor cor: side +1 left / -1 right of a->b, along s0..s0+length from a, `depth` out from the
    corridor's wall (and `gap` beyond it). Its corridor side is v-: omitted (the corridor's wall) when gap is 0."""
    t_face = cor["width"] / 2 + L.WT + gap
    mid = s0 + length / 2
    o = cor.get("o", cor["a"])
    c = at(o, cor["yaw"], mid, side * (t_face + depth / 2))
    yaw = cor["yaw"] if side > 0 else cor["yaw"] + 180
    r = room(L, name, kind, level or cor["level"], c, yaw, length, depth, omit=("v-",) if gap == 0 else ())
    r["on"] = cor["name"]
    if door_w:
        off = 0.0 if door_s is None else door_s - mid
        door_to_corridor(L, r, "v-", off if side > 0 else -off, door_w, cor,
                         depth=(2 * L.WT + 2 * gap) if gap else None)
    return r


def rpoly(r):
    return rect_poly(r["c"], r["yaw"], r["w"], r["d"])


def cpoly(c):
    return seg_poly(c["a"], c["b"], c["width"])


def chord_corridors(L, name, centre, radius, a0, a1, width, level, cls, lead=None):
    """An arc at `radius` from angle a0 to a1 as straight chords whose ends meet (each turning at most CHORD_DEG),
    after a straight lead-in chord from the point `lead` to the arc's start when one is given."""
    n = max(1, math.ceil(abs(a1 - a0) / CHORD_DEG))
    pts = ([] if lead is None else [lead]) + [add(centre, dirv(a0 + (a1 - a0) * k / n), radius) for k in range(n + 1)]
    n = len(pts) - 1
    out = []
    for k in range(n):
        out.append(corridor(L, f"{name} chord {k + 1}", pts[k], pts[k + 1], width, level, cls, kind="arc"))
        if k:
            patch(L, pts[k], heading(pts[k - 1], pts[k + 1]), width, width / 4, level, out[-2]["name"],
                  out[-1]["name"], cls)
    return out
