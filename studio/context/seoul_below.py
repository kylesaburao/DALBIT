#!/usr/bin/env python3
"""Seoul 2100 (brief 42): the technical levels under the stadium, s5's section of SeoulPlan (`Below`).

Step A: the layout, its checks and its exports. No part rows: the fit-out modules build from these records (the
contract: s5's "Layout records"). s1's seoul_plan.py loads this file with runpy and calls:
    section(ctx) -> dict            the Below table: plan studs (x east, y north), z studs above the street
    checks(ctx, tables) -> list     (passed, message) pairs
    layout(ctx) -> Layout           the same layout in the local frame (the render and the fit-out tests)

Frames. The work is done in a local frame of studs on the archive's axes: (u, v) = archive (x, y) / M_PER_STUD, z
studs above the street, angles in archive degrees CCW from +u. Exports go through ctx: ctx.xy(u * M, v * M) for a
plan point, ctx.yaw(angle) for a plan yaw (a pure rotation, so a record's left stays its left). A record's frame:
origin (cx, cy), u along yaw, v 90 degrees to its left, z its finished floor.

Sources. Archive objects come through ctx; every other section's solid or datum (s2's slabs, deck and head limits, s3's
pads, risers and rig footings, s4's tower foundations and podium galleries, s1's yard) only through `_others(ctx)`,
which reads their tables when present and otherwise derives the same shapes from the archive or their agreed figures.
House values come from Plan.luau's and Kit.luau's text and the district plate from district_plan.py's DETAIL_GROUND
text; none is retyped.

Exports: Levels, Pit, Hub, Rooms, Corridors, Galleries, Stairs, Lifts, Risers, Dock, Structure, Drainage, Zones, Heads,
PlateOpenings, StaffSpots, Lowest, PartEstimate, Choices. Records as the contract's Room, Corridor, Stair, Lift, Pit,
Riser and Dock; Hub is a Pit-shaped record (the round L2 hall under the pit). Room door `s` runs along the wall in the
room's +u (sides v-, v+) or +v (sides u-, u+) direction from the wall's middle. Walls and slabs are built from the
Room and Corridor records (the kit's room_shell and the corridor module); Structure holds what isn't: the perimeter
footing's segments and lintels, hall columns, the ramp's retaining walls and the sumps.
"""
import math
import re
import runpy
import sys
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "gates"))
from kit_source import kit_text  # noqa: E402

CP = runpy.run_path(str(HERE / "context_plan.py"), run_name="notmain")
M_PER_STUD = CP["M_PER_STUD"]
PLAN_TEXT = (HERE.parent / "build" / "Plan.luau").read_text()
KIT_TEXT = kit_text()
DISTRICT_TEXT = (HERE / "district_plan.py").read_text()

# The design choices (brief 42 answers 43 to 48); each switch is one value here.
CHOICES = dict(
    level2="compact",          # answer 43: three corridors and plant rooms off a hub under the pit
    lifts="working",           # answer 44: every lift a shaft with landings and doors at each stop, for b3
    stage_stair="square_spiral",   # answer 45: a square spiral round the stage lift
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
LIFTS = runpy.run_path(str(HERE / "seoul_below_lifts.py"), run_name="notmain")
# The fit-out kit's house values (seoul_below_kit.house(): the walls and slabs every fit-out module builds), so the
# layout's spaces sit exactly inside what the kit builds round them.
KIT = runpy.run_path(str(HERE / "seoul_below_kit.py"), run_name="notmain")
HOUSE = KIT["house"]()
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
BAYS = 3
APRON = 46             # why: 14 m of apron, a 10 m rigid truck plus its swing to back onto a bay
RAMP_W = 24            # why: two 3.6 m lanes and kerbs (the brief's 24)
RAMP_SLOPE = 1 / 8     # why: the brief's steepest truck ramp
TRUCK_CLEAR = 14       # why: 4.2 m, a box truck's height and its clearance under the hall's portal
ROAD_MEET_TOL = 1      # why: s1 sets the service road's centre lines on whole studs
RAMP_HEAD = "TruckRamp"   # s1 reads the ramp's axis and head from this PlateOpenings entry
CAR_GAP = 0.5          # why: a lift car's running clearance to its shaft on each side
LOBBY = 12             # why: a lift lobby's depth in front of the doors (the house's 12 lift lobby door)
SUMP = dict(w=6, depth=4)   # why: a 1.8 m square drainage sump, 1.2 m deep
DRAIN_W = 1            # why: a 30 cm grated trench along one wall of every gallery
DRAIN_FALL = 1 / 200   # why: a trench's fall toward its sump
PIT_SIDES = 60         # s2: the pit retaining wall is a 60-gon, a vertex at archive 0 deg
SPIRAL_PER_SIDE = 4    # why: s5's spiral, four whole risers (three treads) a side round the stage lift's core
CHORD_DEG = 4          # why: an arc corridor's chords turn at most this much (a wall joint under a stud)
GRID = 0.5             # why: the walk check's point grid (README section 4)
PARTS_RANGE = (25000, 60000)   # answer 39 item 6: the two fitted technical levels
# Rough parts per element for the estimate (Moonlight's lower floor fitted at about these densities): a room's
# shell and fit-out per 100 sq studs of floor plus a base, a corridor's per 8 studs, a stair's per riser and landing.
EST = dict(room_base=60, room_per100=14, corridor_per8=9, corridor_base=12, riser=4, landing=8, stair_base=24,
           lift_base=60, lift_stop=36, footing=2, column=3, sump=6, drain_per8=2, zone=1, ramp_per8=6)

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
       ("Fixture spares cage", "spares_cage", 1, 68, 20, 20, WIDE), ("Workshop", "workshop", 1, 184, 30, 22, WIDE),
       ("Electrical substation", "substation", 1, 256, 30, 18, WIDE), ("Comms room", "comms", -1, 256, 20, 16, BOH)],
)
PLANT_L2 = [   # (name, kind, L2 corridor, side, s0, length, depth): the plant module's kinds and least sizes
    ("HV switch room", "hv_switch", "A", 1, 32, 50, 36), ("Transformer room 1", "transformer", "A", -1, 32, 44, 30),
    ("Transformer room 2", "transformer", "A", -1, 80, 44, 30), ("Generator room", "generator", "B", 1, 32, 50, 36),
    ("Chiller plant", "chiller", "B", -1, 32, 50, 36), ("Pump room", "pump", "B", 1, 86, 50, 40),
    ("Water tanks", "water_tanks", "B", -1, 86, 50, 36), ("Data room", "data", "C", -1, 32, 60, 40),
    ("Deep storage", "deep_storage", "C", -1, 96, 30, 24),
]
# Where each gallery's fixed pieces sit: the L1<->L2 stair (side, s0), the podium stair's side, the service lift's side,
# and each riser branch's gallery (the one its archive cable route runs to).
L12_STAIRS = dict(A=(1, 108), C=(1, 92))
PODIUM_SIDE = dict(A=-1, B=-1, C=1)       # A: the dock's side (+u) is A's right; B and C mirror it about the arrival axis
JUNCTIONS = {1: "B", 2: "A", 3: "A", 4: "A", 5: "C", 6: "C", 7: "C", 8: "B"}
LEG1 = BOH             # why: a branch leaves its vestibule square for one branch width before it turns for its gallery
TURN_MAX = 60          # the corridor module's sharpest chord turn
TURN_STEP = 15         # why: a branch's middle legs turn in 15 degree steps (a search grid, not a look)
BRANCH_LEGS = (4, 8, 16, 24, 32, 48, 64)   # why: a middle leg's lengths tried (the search grid), shortest route kept
LEG1_MAX = 120         # why: the farthest leg 1 runs on to clear a pad before it turns (a compound's spacing)
SHOW_CONTROL = dict(side=1, length=32, depth=48)   # the crew module's 48 x 32, its door on a short wall
NE_SERVICE = dict(side=1, s0=0)      # A's left, its foot at the first r clear of the -u megacolumn footing
STOP_NAMES = dict(   # b3 (answers 59 to 61): each stop's names, Korean over English, and its display figure
    STAGE=("무대", "STAGE", "S"), PIT=("피트", "PIT", "B1"), DOCK=("하역장", "DOCK", "B1"), YARD=("야적장", "YARD", "L"),
    PLANT=("기계층", "PLANT", "B2"), SERVICE=("서비스층", "SERVICE", "B1"), PODIUM=("포디움", "PODIUM", "L"))
TELEPORT_STOPS = ("PIT", "DOCK", "PLANT")   # answer 61: the staff teleport's three stops
ENTRANCE_COLUMN = "stadium.perimeter_column.017"   # answer 14: the grand entrance stands in its place
LIFT_IDS = dict(stage="StageLift", goods="GoodsLift", A="ServiceLiftA", B="ServiceLiftB", C="ServiceLiftC")

# The other sections' agreed figures until their tables publish them (s5's messages, 2026-11-02).
S2_DECK_SLAB_M = 0.3            # s2: the deck slab, top +2.5 m, underside +2.2 m
S2_HEAD_R_M = 7.0               # s2: the stage head lies inside r 7.0 m (the DJs' walkway is r 7 to 10 m)
S2_BAND_M = (64.7, 69.0)        # s2: the tangential stairs' band (its outer guard face at 69.0 m)
S2_STAIR_ANGLES = dict(A=60.0, C=180.0, B=300.0)   # s2: one 30 deg clockwise of each tower gallery's axis
S2_ARC_DEG = 24.0               # s2: a tangential stair's arc length at most
S4_HEAD_R_M = (100.0, 110.0)    # s4: the podium heads and service lift landings lie at r 100 to 110 m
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
    prod = ctx.tables.get("Production") or {}
    comps = prod.get("Compounds") or []
    if comps:
        pads = [_plan_box(ctx, c["Pad"], c["Pad"]["Id"]) for c in comps]
        risers = [_plan_box(ctx, c["Riser"], c["Riser"]["Id"]) for c in comps]
    else:
        pads = [_archive_box(ctx, o) for o in ctx.role("independent_foundation")]
        risers = _riser_fallback(ctx, pads)
    foot = (prod.get("Rig") or {}).get("Footings") or []
    footings = ([_plan_box(ctx, f, f["Id"]) for f in foot] if foot
                else [_archive_box(ctx, o) for o in ctx.role("portal_footing")])
    grade = ctx.objects["site.grade_slab.001"]["geometry"]
    conc = ctx.objects["site.concourse_slab.001"]["geometry"]
    perim = ctx.objects["site.perimeter_footing.001"]["geometry"]
    stage = ctx.objects["stage.stage_base.001"]["geometry"]
    entrance = ctx.objects[ENTRANCE_COLUMN]["geometry"]
    podium = [_archive_box(ctx, o) for o in ctx.role("podium_gallery")]
    for p in podium:
        p["z0"] = 0.0      # s4: each podium gallery's floor is at the street
    return dict(
        pads=pads, risers=risers, footings=footings, podium=podium,
        foundations=[_archive_box(ctx, o) for o in ctx.role("tower_foundation")],
        columns=[_archive_box(ctx, o) for o in ctx.role("perimeter_column")],
        lift=_archive_box(ctx, ctx.objects["stage.access_lift.001"]),
        slab_under=ctx.z(grade["z_min"]), slab_top=ctx.z(grade["z_max"]), disc_r=ctx.studs(conc["outer_radius_m"]),
        concourse_top=ctx.z(conc["z_max"]),
        perim=dict(r0=ctx.studs(perim["inner_radius_m"]), r1=ctx.studs(perim["outer_radius_m"]),
                   z0=ctx.z(perim["z_min"]), z1=ctx.z(perim["z_max"])),
        deck_top=ctx.z(stage["z_max"]), deck_under=ctx.z(stage["z_max"] - S2_DECK_SLAB_M),
        head_r=ctx.studs(S2_HEAD_R_M), band=(ctx.studs(S2_BAND_M[0]), ctx.studs(S2_BAND_M[1])),
        stair_angles=S2_STAIR_ANGLES, arc_max=S2_ARC_DEG,
        threshold=ctx.studs(math.hypot(*entrance["center"][:2]) - entrance["size"][0] / 2),
        podium_r=(ctx.studs(S4_HEAD_R_M[0]), ctx.studs(S4_HEAD_R_M[1])),
        street=ctx.z(0.0),     # archive grade (0 m) is the street: the yard, the podium floors
    )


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
        self.pit = self.hub = self.dock = self.spiral = None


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


def open_corridor(cor, p, width, to, height=DOOR_H):
    """An opening in corridor cor's wall at p: a side wall (L or R) or an end (A at a, B at b)."""
    s, t = project(p, cor["a"], cor["yaw"])
    length = math.dist(cor["a"], cor["b"])
    if abs(t) < cor["width"] / 2 - 1e-6:
        side = "A" if s < length / 2 else "B"
    else:
        side = "L" if t > 0 else "R"
    cor["openings"].append(dict(side=side, s=s, width=width, height=height, to=to))


def patch(L, p, yaw, width, depth, level, a, b, cls="aisle"):
    """Floor through a wall: a rect at p, depth along yaw (reaching a grid step into both sides), width across."""
    L.patches.append((rect_poly(p, yaw, depth + 4 * GRID, width), level, a, b, cls))


def door_to_corridor(L, r, side, s, width, cor, depth=None):
    r["doors"].append(dict(side=side, s=s, width=width, to=cor["name"]))
    p = side_point(r, side, s)
    open_corridor(cor, p, width, r["name"])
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


def chord_corridors(L, name, centre, radius, a0, a1, width, level, cls):
    """An arc at `radius` from angle a0 to a1 as straight chords whose ends meet (each turning at most CHORD_DEG)."""
    n = max(1, math.ceil(abs(a1 - a0) / CHORD_DEG))
    pts = [add(centre, dirv(a0 + (a1 - a0) * k / n), radius) for k in range(n + 1)]
    out = []
    for k in range(n):
        out.append(corridor(L, f"{name} chord {k + 1}", pts[k], pts[k + 1], width, level, cls, kind="arc"))
        if k:
            patch(L, pts[k], heading(pts[k - 1], pts[k + 1]), width, width / 4, level, out[-2]["name"],
                  out[-1]["name"], cls)
    return out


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


def spiral_layouts(L, sc, core, Hs):
    """Every square spiral round the core: from a foot corner (on the floor), counter-clockwise or clockwise, a first
    flight of m0 risers, then flights as long as each side holds treads, corner landings between, the last flight
    reaching the deck top. Yields (start, turn, m0, pieces); a piece is (kind, side or corner, poly, z_low, z_top,
    flight) with z_low its lowest tread's top."""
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
                    fl = dict(a=fa, b=fb, width=(bu if along_v else bv) - GUARD_T, z0=z0, z1=z0 + m * riser, risers=m)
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
    landings = [dict(c=add(sc, corner[p[1]]), yaw=0.0, w=bu, d=bv, z=p[4]) for p in pieces if p[0] == "landing"]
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
    L.stairs.append(dict(name="Stage spiral", kind="spiral", level="L1", flights=flights, landings=landings,
                         well=None, core=dict(c=sc, yaw=0.0, w=core[0], d=core[1]),
                         width=min(f["width"] for f in flights), cls="aisle"))
    L.solids.append(("stage spiral", rect_poly(sc, 0, 2 * Hs, 2 * Hs), H["L1"], O["deck_top"], "spiral"))
    stage_lift(L, core, door_yaw)


def stage_lift(L, core, door_yaw):
    """The stage lift: the archive's shaft as its void in a core of the kit's walls, its one door toward door_yaw,
    stops PIT (L1) and STAGE (the deck, its glass head s2's)."""
    O, H = L.O, L.H
    lift = O["lift"]
    front = at(lift["c"], door_yaw, core[1] / 2 + AISLE / 2 + GRID, 0)
    add_lift(L, "stage", lift["c"], lift["w"], lift["d"], door_yaw, [
        ("PIT", L.pit["z0"], None, False, front), ("STAGE", O["deck_top"], None, True, None)], players_only=True)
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
    """A, B and C from the pit to their tower foundation's stadium-side face less a wall, each with an L2 twin to its
    plant reach; D (spur) to the arrival stair."""
    ctx, O = L.ctx, L.O
    W, pit = L.GW, L.pit
    r_out = max(math.dist(pit["c"], p) for p in pit["outer"])
    for key, rid in (("A", 1), ("B", 2), ("C", 3)):
        pts = ctx.objects[f"basement.underground_route.00{rid}"]["geometry"]["points_m"]
        yaw = heading(pts[0], pts[1])
        f = min(O["foundations"], key=lambda fd: abs(angle_gap(heading((0, 0), fd["c"]), yaw)))
        face = math.hypot(*f["c"]) - f["w"] / 2
        s0 = math.sqrt(r_out ** 2 - (W / 2 + L.WT) ** 2)
        g = corridor(L, f"Gallery {key}", at(pit["c"], yaw, s0, 0), at(pit["c"], yaw, face - L.WT, 0), W, "L1",
                     "primary", kind="gallery")
        g["axis"], g["key"], g["o"] = yaw, key, pit["c"]
        L.gallery[key] = g
        ring_opening(L, pit, g, "pit")
        L.targets.append((f"Gallery {key} end", at(g["b"], yaw, -AISLE, 0), "L1", "primary"))
    if CHOICES["spur_d"]:
        gallery_d(L)


def ring_opening(L, ring, cor, ring_name):
    """An opening in a round wall (the pit or the hub) where corridor cor meets it, and the floor through it."""
    yaw = cor["yaw"]
    ring["openings"].append(dict(yaw=yaw, width=cor["width"], height=DOOR_H, to=cor["name"], c=cor["a"]))
    depth = 2 * L.WT + cor["width"] / 4
    L.patches.append((rect_poly(at(cor["a"], yaw, -depth / 2, 0), yaw, depth + 2 * GRID, cor["width"]),
                      cor["level"], cor["name"], ring_name, cor["cls"]))


def gallery_d(L):
    """D: along -v from the pit to the arrival stair's foot, its centre line moved toward -u the least that keeps a
    wall's width of earth off T08's pad and riser well; the arrival stair is straight on D's line, descending inward
    from the grand entrance's threshold."""
    O, H, W, pit = L.O, L.H, L.GW, L.pit
    yaw = -90.0
    reach = W / 2 + L.WT
    near = [grow(box_poly(p), L.WT) for p in O["pads"] + [r for r in O["risers"]]
            if p["c"][1] < 0 and min(q[0] for q in box_poly(p)) < reach and max(q[0] for q in box_poly(p)) > -reach]
    lo_u = min([min(q[0] for q in poly) for poly in near] + [reach])
    shift = min(0.0, lo_u - reach)
    L.d_shift = shift
    r_out = max(math.dist(pit["c"], p) for p in pit["outer"])
    s0 = math.sqrt(r_out ** 2 - (abs(shift) + W / 2 + L.WT) ** 2)
    rise = O["concourse_top"] - H["L1"]
    n = math.ceil(rise / STAIR_RISER - 1e-9)
    run = (n - 1) * STAIR_TREAD
    top = math.sqrt(O["threshold"] ** 2 - shift ** 2)
    foot = top - run
    g = corridor(L, "Gallery D", (shift, -s0), (shift, -foot), W, "L1", "primary", kind="gallery")
    g["axis"], g["key"], g["o"] = yaw, "D", (shift, 0.0)
    L.gallery["D"] = g
    ring_opening(L, pit, g, "pit")
    width = PRIMARY
    c = (shift, -(foot + top) / 2)
    st = dict(name="Arrival stair D", kind="straight", level="L1", width=width, cls="primary",
              flights=[dict(a=(shift, -foot), b=(shift, -top), width=width, z0=H["L1"], z1=O["concourse_top"],
                            risers=n)], landings=[], core=None,
              well=dict(c=c, yaw=yaw, w=run, d=width, z0=H["L1"], z1=O["slab_under"]))
    L.stairs.append(st)
    open_corridor(g, g["b"], width, st["name"], height=H["H1"])
    patch(L, g["b"], yaw, width, 2 * GRID, "L1", g["name"], st["name"], "primary")
    poly = rect_poly(c, yaw, run, width)
    L.solids.append((st["name"], grow(poly, L.RWT), H["L1Slab"], O["slab_under"], "stair"))
    L.heads.append(dict(name="Arrival stair D", owner="s2", poly=straight_head(L, st, O["slab_under"]),
                        z=O["concourse_top"], limit="concourse"))
    L.arrivals.append(("arrival stair D foot", at(g["b"], yaw, -AISLE, 0), "L1", "primary"))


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
        v["doors"].append(dict(side="v-", s=0.0, width=ris["d"] - 2 * GRID, to=f"Riser vestibule T0{i}",
                               kind="opening", height=pad["z0"] - H["L1"]))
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
    for lam in [LEG1] + list(np.arange(LEG1 - GRID, 0, -GRID)) + list(np.arange(LEG1 + GRID, LEG1_MAX, GRID)):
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
    """ROOMS beside each gallery (the headliner's WC is inside its suite, the crew module's)."""
    for key, rows in ROOMS.items():
        g = L.gallery[key]
        for name, kind, side, s0, length, depth, door_w in rows:
            room_on(L, g, side, s0, length, depth, name, kind, door_w=door_w)


def room_door(L, r, side, s, width, other, other_side, other_s):
    """A door between two rooms through their shared wall (r's side omitted: the other's wall)."""
    r["doors"].append(dict(side=side, s=s, width=width, to=other["name"]))
    other["doors"].append(dict(side=other_side, s=other_s, width=width, to=r["name"]))
    patch(L, at(side_point(r, side, s), side_yaw(r, side), L.RWT / 2, 0), side_yaw(r, side), width, L.RWT,
          r["level"], r["name"], other["name"])
    L.targets.append((f"{r['name']} door", at(side_point(r, side, s), side_yaw(r, side), -AISLE / 2 - GRID, 0),
                      r["level"], "aisle"))


# ---- switchback stairs ----------------------------------------------------------------------------------------------
def switchback(L, name, g, side, s_far, toward, t_in, t_out, rise_from, rise_to, width, n_low=None):
    """A switchback beside corridor g: its two flights side by side across t_in..t_out (t measured outward on `side`),
    along the axis from its far end (the mid landing) at s_far running `toward` (+1 or -1 in s) to its near end, where
    its foot and top both are. Flight 1 (the inner strip, from the foot) rises to the mid landing; flight 2 (the outer
    strip) rises back to the top. Returns the stair record (local) and its key points."""
    n = math.ceil((rise_to - rise_from) / STAIR_RISER - 1e-9)
    riser = (rise_to - rise_from) / n
    n1 = n_low if n_low is not None else n - n // 2
    n2 = n - n1
    land = max(width, LANDING_MIN if False else width)
    run1, run2 = (n1 - 1) * STAIR_TREAD, (n2 - 1) * STAIR_TREAD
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


def l12_stairs(L):
    """The L1<->L2 switchbacks beside A and C (primary flights): the top at L1 opens into the gallery, the foot at L2
    into the L2 corridor under it, both at the near end."""
    H = L.H
    for key, (side, s0) in L12_STAIRS.items():
        g, g2 = L.gallery[key], L.l2[key]
        t_in = g["width"] / 2 + L.WT
        st, k = switchback(L, f"Stair L1-L2 {key}", g, side, s0, 1, t_in, t_in + 2 * PRIMARY + L.RWT, H["L2"],
                           H["L1"], PRIMARY)
        st["level"] = "L2-L1"
        st["well"]["z1"] = H["L1Ceiling"]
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
        r_f = math.hypot(*foot)
        a0 = heading((0, 0), foot)
        a1 = g["axis"] - math.degrees(math.asin((g["width"] / 2 + L.WT) / r_f))
        arc = chord_corridors(L, f"Arc {key}", (0, 0), r_f, a0, a1, L.GW, "L1", "primary")
        open_corridor(arc[0], foot, width, name, height=H["H1"])
        patch(L, foot, down, width, 2 * L.WT, "L1", name, arc[0]["name"], "primary")
        end = arc[-1]["b"]
        open_corridor(g, end, L.GW, arc[-1]["name"], height=H["H1"])
        patch(L, end, arc[-1]["yaw"], L.GW, 2 * L.WT + L.GW / 4, "L1", arc[-1]["name"], g["name"], "primary")
        L.arrivals.append((f"{name} foot", at(foot, arc[0]["yaw"], AISLE + GRID, 0), "L1", "primary"))
        L.floors.append((f"{name} foot", rect_poly(at(foot, down, -width / 2, 0), down, width, width), "L1",
                         "primary"))
        st["arc"] = [a["name"] for a in arc]
        st["angle"] = ang


# ---- the podium stairs, service lifts, show control and the north-east service entrance ----------------------------
def podium_box(L, key):
    g = L.gallery[key]
    return min(L.O["podium"], key=lambda p: abs(angle_gap(heading((0, 0), p["c"]), g["axis"])))


def podium(L, key):
    """At r 100 to 110 m (s4): a back-of-house switchback on PODIUM_SIDE whose head lies inside the podium gallery
    against its side wall (its foot's run reaching on past r 110 m below), and on the other side the service lift."""
    O, H = L.O, L.H
    g = L.gallery[key]
    pod = podium_box(L, key)
    r0 = O["podium_r"][0]
    side = PODIUM_SIDE[key]
    t_out = min(pod["w"], pod["d"]) / 2 - L.RWT        # inside s4's side wall (a wall of my thickness assumed)
    t_in = t_out - 2 * BOH - L.RWT
    st, k = switchback(L, f"Podium stair {key}", g, side, r0, 1, t_in, t_out, H["L1"], 0.0, BOH, n_low=12)
    st["well"]["z1"] = 0.0
    head = rect_poly(k["P"]((r0 + k["top_s"]) / 2, (t_in + t_out) / 2), g["yaw"], k["top_s"] - r0, t_out - t_in)
    L.heads.append(dict(name=f"Podium stair {key}", owner="s4", poly=head, z=0.0, limit=f"podium {key}"))
    L.solids.append((st["name"], grow(box_poly(st["well"]), L.RWT), H["L1Slab"], 0.0, "stair"))
    s_d = k["s_near"] - BOH / 2
    wall = k["P"](s_d, g["width"] / 2 + L.WT)
    open_corridor(g, wall, BOH, st["name"])
    gap = t_in - (g["width"] / 2 + L.WT)
    patch(L, k["P"](s_d, (g["width"] / 2 + t_in) / 2), g["yaw"] + 90 * side, BOH, gap + 2 * L.WT, "L1",
          st["name"], g["name"])
    foot = k["P"](s_d, t_in + BOH / 2)
    L.floors.append((f"{st['name']} foot", rect_poly(foot, g["yaw"], BOH, BOH), "L1", "aisle"))
    L.arrivals.append((f"{st['name']} foot", foot, "L1", "aisle"))
    service_lift(L, key, g, -side, pod)


def service_lift(L, key, g, side, pod):
    """The service lift on the gallery's other side: an axis-aligned shaft (b3: its door faces plan +x or -x, archive
    +v or -v) inside the podium's footprint, its lobby in front of the door with the podium landing over it at r 100
    to 110 m. Beside A (on the archive's axes) the lobby abuts the gallery; beside B and C a passage runs on along -v
    from the lobby's far side to the gallery's wall."""
    O, H = L.O, L.H
    across, deep = SVC_SHAFT
    oa, od = across + 2 * L.RWT, deep + 2 * L.RWT              # the shaft's outer envelope
    inside = grow(box_poly(pod), -L.RWT)
    toward = dirv(g["yaw"] - 90 * side)
    along = abs(toward[1]) < 0.5                               # the gallery runs along v (A)
    door_yaw = 90.0 if along or toward[1] > 0 else -90.0
    wall_t = g["width"] / 2 + L.WT
    ld = LOBBY if along else BOH          # beside B and C a back-of-house door's depth, so it fits the podium's band
    best = None
    for s_c in np.arange(O["podium_r"][0], O["podium_r"][1], GRID):
        if along:
            t_list = [wall_t + oa / 2]
        else:
            t_list = np.arange(wall_t, min(pod["w"], pod["d"]) / 2 + od + ld, GRID)   # nearest the gallery first
        for t_c in t_list:
            c = at(g["o"], g["yaw"], s_c, side * t_c)
            lobby_c = at(c, door_yaw, od / 2 + ld / 2, 0)
            lobby = rect_poly(lobby_c, 0, oa, ld)
            pieces = rect_poly(c, 0, oa, od) + grow(lobby, L.RWT)
            r_s = [project(p, g["o"], g["yaw"])[0] for p in lobby]
            t_min = min(side * project(p, g["o"], g["yaw"])[1] for p in pieces)
            need = (rect_poly(c, 0, oa, od) if along else []) + lobby
            if (all(inside_convex(p, inside) for p in need) and min(r_s) >= O["podium_r"][0]
                    and max(r_s) <= O["podium_r"][1] and (along or t_min >= wall_t + GRID)):
                best = (c, lobby_c)
                break
        if best is not None:
            break
    if best is None:
        L.notes.append(f"service lift {key}: no axis-aligned place inside the podium with its landing at r 100-110 m")
        return
    c, lobby_c = best
    omit = ["v-" if door_yaw > 0 else "v+"]
    if along:
        omit.append("u+" if toward[0] > 0 else "u-")         # the gallery's wall is its side there
    lob = room(L, f"Service lift lobby {key}", "lobby", "L1", lobby_c, 0.0, oa, ld, omit=omit)
    if along:
        sname = omit[1]
        p = side_point(lob, sname, 0.0)
        lob["doors"].append(dict(side=sname, s=0.0, width=BOH, to=g["name"]))
        open_corridor(g, p, BOH, lob["name"])
        patch(L, at(p, side_yaw(lob, sname), L.WT / 2, 0), side_yaw(lob, sname), BOH, L.WT, "L1", lob["name"], g["name"])
        lob["on"] = g["name"]
    else:
        start = at(lobby_c, -90.0 if door_yaw > 0 else 90.0, -ld / 2 - L.RWT, 0)
        pd_yaw = heading(lobby_c, start)
        s_st, t_st = project(start, g["o"], g["yaw"])
        rate = dirv(pd_yaw)[0] * dirv(g["yaw"] + 90)[0] + dirv(pd_yaw)[1] * dirv(g["yaw"] + 90)[1]
        end = add(start, dirv(pd_yaw), (side * wall_t - t_st) / rate)
        slant = 1 / abs(rate)
        pas = corridor(L, f"Service lift passage {key}", start, end, BOH, "L1", "aisle")
        sname = "v-" if door_yaw > 0 else "v+"
        lob["doors"].append(dict(side=sname, s=0.0, width=BOH, to=pas["name"]))
        open_corridor(pas, start, BOH, lob["name"])
        patch(L, at(start, pd_yaw, -L.RWT / 2, 0), pd_yaw, BOH, L.RWT, "L1", lob["name"], pas["name"])
        open_corridor(g, end, BOH * slant, pas["name"])
        open_corridor(pas, end, BOH, g["name"])
        patch(L, end, pd_yaw, BOH, 2 * L.WT * slant + BOH, "L1", pas["name"], g["name"])
    front = at(c, door_yaw, od / 2 + LIFT_DOOR, 0)
    add_lift(L, key, c, across, deep, door_yaw, [("SERVICE", H["L1"], lob["name"], False, None),
                                                ("PODIUM", L.O["street"], None, True, None)])
    L.targets.append((f"service lift {key} door", front, "L1", "aisle"))
    landing = rect_poly(lobby_c, 0, oa, ld)
    shaft = rect_poly(c, 0, oa, od)
    L.heads.append(dict(name=f"Service lift {key} landing", owner="s4", poly=landing, z=L.O["street"],
                        limit=f"podium {key}"))
    in_pod = all(inside_convex(p, inside) for p in shaft)
    L.heads.append(dict(name=f"Service lift {key} shaft", owner="s4" if in_pod else "s1", poly=shaft, z=L.O["street"],
                        limit=f"podium footprint {key}" if in_pod else "plaza"))
    L.solids.append((f"Service lift {key} shaft", shaft, H["L1Slab"], L.O["street"], "shaft"))
    L.obstacles.append((f"service lift {key} shaft", shaft, "L1"))
    L.lobby_end[key] = max(project(p, g["o"], g["yaw"])[0] for p in grow(landing, L.RWT) + shaft)


def show_control(L):
    """Show control on A's left from past the service lift's lobby to the gallery's end, under NEEDLE's podium: turned
    so a short wall (its u- side) is on the gallery, the door there, the long walls free for the screen wall."""
    g = L.gallery["A"]
    side = SHOW_CONTROL["side"]
    s0 = L.lobby_end.get("A", L.O["podium_r"][0]) + L.RWT
    length, depth = SHOW_CONTROL["length"], SHOW_CONTROL["depth"]
    t0 = g["width"] / 2 + L.WT
    c = at(g["o"], g["yaw"], s0 + length / 2, side * (t0 + depth / 2))
    sc = room(L, "Show control", "show_control", "L1", c, g["yaw"] + 90 * side, depth, length, omit=("u-",))
    sc["on"] = g["name"]
    door_to_corridor(L, sc, "u-", 0.0, BOH, g)
    end = s0 + length + L.RWT
    face = math.dist(g["o"], g["b"]) + L.WT
    if end > face + 1e-6:
        L.notes.append(f"show control: its end wall reaches r {end:.1f}, past the foundation's face {face:.1f}")
    L.notes.append(f"show control centred at r {s0 + length / 2:.1f} studs (the archive point "
                   f"{L.ctx.studs(L.ctx.objects['operations.show_control_center.001']['geometry']['position_m'][1]):.1f})")


def ne_service(L):
    """The north-east service entrance: a back-of-house switchback beyond A's podium side wall (its head on the plaza,
    s1's), its foot reached from A by a passage at L1."""
    O, H = L.O, L.H
    g = L.gallery["A"]
    pod = podium_box(L, "A")
    side = NE_SERVICE["side"]
    t_in = min(pod["w"], pod["d"]) / 2 + L.RWT
    t_out = t_in + 2 * BOH + L.RWT
    n = math.ceil((0.0 - H["L1"]) / STAIR_RISER - 1e-9)
    land, run1 = BOH, (12 - 1) * STAIR_TREAD
    near = [grow(box_poly(f), L.RWT) for f in O["footings"]
            if abs(angle_gap(heading((0, 0), f["c"]), g["axis"])) < 30 and project(f["c"], g["o"], g["yaw"])[1] * side > 0]
    s0 = max([NE_SERVICE["s0"]] + [max(project(q, g["o"], g["yaw"])[0] for q in poly) + L.RWT for poly in near])
    s_far = s0 + 2 * land + run1
    st, k = switchback(L, "North-east service stair", g, side, s_far, -1, t_in, t_out, H["L1"], 0.0, BOH, n_low=12)
    st["well"]["z1"] = 0.0
    head = rect_poly(k["P"]((s_far + k["top_s"]) / 2, (t_in + t_out) / 2), g["yaw"], abs(s_far - k["top_s"]),
                     t_out - t_in)
    L.heads.append(dict(name="North-east service stair", owner="s1", poly=head, z=0.0, limit="plaza"))
    L.solids.append((st["name"], grow(box_poly(st["well"]), L.RWT), H["L1Slab"], 0.0, "stair"))
    s_p = k["s_near"] + BOH / 2
    a = k["P"](s_p, g["width"] / 2 + L.WT)
    b = k["P"](s_p, t_in)
    pas = corridor(L, "North-east service passage", a, b, BOH, "L1", "aisle")
    open_corridor(g, a, BOH, pas["name"])
    open_corridor(pas, a, BOH, g["name"])
    patch(L, a, pas["yaw"], BOH, 2 * L.WT, "L1", g["name"], pas["name"])
    open_corridor(pas, b, BOH, st["name"])
    patch(L, b, pas["yaw"], BOH, 2 * L.WT, "L1", pas["name"], st["name"])
    L.floors.append((f"{st['name']} foot", rect_poly(k["P"](s_p, t_in + BOH / 2), g["yaw"], BOH, BOH), "L1",
                     "aisle"))
    L.arrivals.append((f"{st['name']} foot", k["P"](s_p, t_in + BOH / 2), "L1", "aisle"))


# ---- the dock, its ramp and the goods lift --------------------------------------------------------------------------
def dock(L):
    """The dock hall on A's right between the +u megacolumn footing and the podium stair: a raised dock along the
    gallery (its top at L1) with BAYS bays on its edge, the apron a dock's height down, the goods lift on the dock
    outside the podium's footprint, and the truck ramp from the hall's portal up to the yard, running +u."""
    O, H = L.O, L.H
    g = L.gallery["A"]
    side = PODIUM_SIDE["A"]
    t0 = g["width"] / 2 + L.WT
    depth = DOCK_D + APRON
    near = [grow(box_poly(f), L.WT) for f in O["footings"]
            if abs(angle_gap(heading((0, 0), f["c"]), g["axis"])) < 30 and project(f["c"], g["o"], g["yaw"])[1] * side > 0]
    s_lo = max(max(project(p, g["o"], g["yaw"])[0] for p in poly) for poly in near) + L.WT
    s_hi = O["podium_r"][0] - 2 * L.RWT
    hall = room_on(L, g, side, s_lo, s_hi - s_lo, depth, "Dock hall", "dock", door_w=0)
    door_to_corridor(L, hall, "v-", 0.0, WIDE, g)
    hall["floor"] = H["L1"] - DOCK_H
    L.walk_skip.add(hall["name"])

    def P(s, t):
        return at(g["o"], g["yaw"], s, side * t)

    s_m = (s_lo + s_hi) / 2
    platform = dict(c=P(s_m, t0 + DOCK_D / 2), yaw=g["yaw"], w=s_hi - s_lo, d=DOCK_D, z0=H["L1"] - DOCK_H,
                    z1=H["L1"])
    L.floors.append(("dock platform", box_poly(platform), "L1", "aisle"))
    edge = t0 + DOCK_D
    bays = [dict(c=P(s_m + (k - (BAYS - 1) / 2) * BAY_W, edge), yaw=g["yaw"] - 90 * side, width=BAY_W)
            for k in range(BAYS)]
    for k in range(1, BAYS):
        L.columns.append(dict(name=f"Dock column {k}", c=P(s_m + (k - BAYS / 2) * BAY_W, edge), w=COL,
                              z0=H["L1"] - DOCK_H, z1=H["RoofUnder"]))
    # the goods lift on the dock, outside the podium's footprint, its door toward plan +x
    across, deep = SVC_SHAFT
    pod_half = min(podium_box(L, "A")["w"], podium_box(L, "A")["d"]) / 2
    c = P(s_lo + L.RWT + deep / 2, pod_half + 2 * L.RWT + across / 2)
    door_yaw = 90.0
    front = at(c, door_yaw, deep / 2 + L.RWT + LIFT_DOOR, 0)
    L.solids.append(("Goods lift shaft", grow(rect_poly(c, 0, across, deep), L.RWT), H["L2Slab"], O["street"],
                     "shaft"))
    L.obstacles.append(("goods lift shaft", grow(rect_poly(c, 0, across, deep), L.RWT), "L1"))
    L.goods = dict(c=c, door_yaw=door_yaw, across=across, deep=deep)
    # the ramp
    rise = O["street"] - (H["L1"] - DOCK_H)
    length = rise / RAMP_SLOPE
    s_r = float(round(s_m))          # the hall's middle on a whole stud (s1's road runs on its axis)
    foot = P(s_r, t0 + depth)
    head = P(s_r, t0 + depth + length)
    hall["omit"].append("v+")        # the ramp meets the hall square on that side: its portal
    ramp = dict(a=head, b=foot, width=RAMP_W, z_top=O["street"], z_bottom=H["L1"] - DOCK_H)
    ramp_poly = seg_poly(foot, head, RAMP_W)
    for sgn in (-1, 1):      # the ramp's width takes in its retaining walls
        L.retaining.append(dict(name=f"Ramp wall {'LR'[(sgn + 1) // 2]}",
                                a=at(foot, heading(foot, head), 0, sgn * (RAMP_W - L.RWT) / 2),
                                b=at(head, heading(foot, head), 0, sgn * (RAMP_W - L.RWT) / 2),
                                t=L.RWT, z0=H["L1"] - DOCK_H - SLAB_T, z1=O["street"]))
    L.solids.append(("Truck ramp", ramp_poly, H["L1"] - DOCK_H - SLAB_T, O["street"], "ramp"))
    L.heads.append(dict(name=RAMP_HEAD, owner="s1", poly=ramp_poly, z=O["street"], limit="plaza", walls_in=True))
    L.dock = dict(hall=hall, platform=platform, bays=bays, ramp=ramp)
    L.sumps.append(dict(name="Dock sump", c=P(s_r, t0 + depth - SUMP["w"]), level="L1", w=SUMP["w"],
                        z0=H["L1"] - DOCK_H - FINISH_T - SLAB_T - SUMP["depth"], z1=H["L1"] - DOCK_H))
    L.arrivals.append(("dock", P(s_m, t0 + AISLE), "L1", "aisle"))
    L.targets.append(("goods lift door", front, "L1", "aisle"))
    L.spots.append(("L1 dock", P(s_hi - AISLE - BAY_W / 2, t0 + DOCK_D / 2), H["L1"], g["yaw"] - 90 * side))


def goods_lift(L):
    """The goods lift's stops: the yard at the street (a head for s1), the dock at L1, and L2 (a lobby off A's L2
    corridor by a passage)."""
    H = L.H
    gl, g2 = L.goods, L.l2["A"]
    c, door_yaw, across, deep = gl["c"], gl["door_yaw"], gl["across"], gl["deep"]
    front = at(c, door_yaw, deep / 2 + L.RWT + LIFT_DOOR, 0)
    lobby_c = at(c, door_yaw, deep / 2 + L.RWT + LOBBY / 2, 0)
    lob = room(L, "Goods lift lobby L2", "lobby", "L2", lobby_c, 0.0, across, LOBBY, omit=("v-",))
    under_dock = L.dock["hall"]["floor"] - FINISH_T - SLAB_T     # the apron's slab underside over it
    lob["top"] = under_dock
    side = 1 if project(lobby_c, g2["a"], g2["yaw"])[1] > 0 else -1
    s_l = project(lobby_c, g2["a"], g2["yaw"])[0]
    a = at(g2["a"], g2["yaw"], s_l, side * (g2["width"] / 2 + L.WT))
    b = at(lobby_c, g2["yaw"] + 90 * side, -(across / 2), 0)
    b = at(g2["a"], g2["yaw"], s_l, project(b, g2["a"], g2["yaw"])[1])
    pas = corridor(L, "Goods lift passage L2", a, b, BOH, "L2", "aisle")
    pas["top"] = under_dock
    open_corridor(g2, a, BOH, pas["name"])
    open_corridor(pas, a, BOH, g2["name"])
    patch(L, a, pas["yaw"], BOH, 2 * L.WT, "L2", g2["name"], pas["name"])
    side_name = "u-" if side > 0 else "u+"
    lob["doors"].append(dict(side=side_name if False else ("u+" if project(a, lobby_c, 0)[0] > 0 else "u-"), s=0.0,
                             width=BOH, to=pas["name"]))
    open_corridor(pas, b, BOH, lob["name"])
    patch(L, b, pas["yaw"], BOH, 2 * L.WT, "L2", pas["name"], lob["name"])
    yard_front = at(c, door_yaw, deep / 2 + L.RWT + LOBBY / 2, 0)
    add_lift(L, "goods", c, across, deep, door_yaw, [
        ("PLANT", H["L2"], lob["name"], False, at(c, door_yaw, deep / 2 + L.RWT + LIFT_DOOR, 0)),
        ("DOCK", H["L1"], None, False, front), ("YARD", L.O["street"], None, True, None)])
    L.arrivals.append(("goods lift L2", at(lobby_c, door_yaw, 0, 0), "L2", "aisle"))
    L.heads.append(dict(name="Goods lift yard landing", owner="s1",
                        poly=rect_poly(lobby_c, 0, across, LOBBY), z=L.O["street"], limit="plaza"))
    L.heads.append(dict(name="Goods lift shaft", owner="s1", poly=rect_poly(c, 0, across, deep), z=L.O["street"],
                        limit="plaza"))
    L.solids.append(("Goods lift lobby L2", grow(rect_poly(lobby_c, 0, across, LOBBY), L.RWT), H["L2Slab"],
                     H["L2RoofTop"], "room"))


# ---- level 2 --------------------------------------------------------------------------------------------------------
def level2(L):
    """The compact level 2: corridors under A, B and C from the hub to their plant rooms (A's on to the goods lift)."""
    H = L.H
    hub = L.hub
    r_out = max(math.dist(hub["c"], p) for p in hub["outer"])
    n = math.ceil((H["L1"] - H["L2"]) / STAIR_RISER - 1e-9)
    l12_len = 2 * PRIMARY + (n - n // 2 - 1) * STAIR_TREAD
    for key in ("A", "B", "C"):
        g = L.gallery[key]
        s0 = math.sqrt(r_out ** 2 - (L.GW / 2 + L.WT) ** 2)
        reach = [s + ln for name, kind, k, side, s, ln, dp in PLANT_L2 if k == key]
        if key in L12_STAIRS:
            reach.append(L12_STAIRS[key][1] + l12_len)
        if key == "A":
            reach.append(project(L.goods["c"], g["o"], g["yaw"])[0] + SVC_SHAFT[1] / 2 + L.RWT + LOBBY)
        s1 = max(reach) + AISLE
        c2 = corridor(L, f"Level 2 {key}", at(hub["c"], g["axis"], s0, 0), at(hub["c"], g["axis"], s1, 0), L.GW, "L2",
                      "primary")
        c2["o"], c2["axis"] = hub["c"], g["axis"]
        if key == "A" and L.dock is not None:      # it runs under the dock hall's apron slab
            c2["top"] = L.dock["hall"]["floor"] - FINISH_T - SLAB_T
        L.l2[key] = c2
        ring_opening(L, hub, c2, "hub")
        L.targets.append((f"Level 2 {key} end", at(c2["b"], c2["yaw"], -AISLE, 0), "L2", "primary"))
    for name, kind, key, side, s0, length, depth in PLANT_L2:
        room_on(L, L.l2[key], side, s0, length, depth, name, kind, door_w=WIDE)


# ---- structure, drainage, zones -------------------------------------------------------------------------------------
def annulus_angles(poly, r0, r1):
    """The angles of a convex polygon's points inside the annulus r0..r1: its vertices there and its edges' crossings
    of both circles (exact)."""
    out = []
    n = len(poly)
    for i in range(n):
        a, b = poly[i], poly[(i + 1) % n]
        if r0 - 1e-6 <= math.hypot(*a) <= r1 + 1e-6:
            out.append(heading((0, 0), a))
        d = (b[0] - a[0], b[1] - a[1])
        A = d[0] ** 2 + d[1] ** 2
        B = 2 * (a[0] * d[0] + a[1] * d[1])
        for R in (r0, r1):
            C = a[0] ** 2 + a[1] ** 2 - R * R
            disc = B * B - 4 * A * C
            if disc < 0:
                continue
            for t in ((-B - math.sqrt(disc)) / (2 * A), (-B + math.sqrt(disc)) / (2 * A)):
                if 0 <= t <= 1:
                    out.append(heading((0, 0), add(a, d, t)))
    return out


def perimeter_footing(L):
    """site.perimeter_footing.001 (mine): ring segments (chords) breaking wherever one of my elements crosses its
    annulus; over each break a lintel from the element's top to the footing's top, under it a beam from the
    footing's bottom to the element's bottom, where there's room."""
    O = L.O
    f = O["perim"]
    breaks = []
    for name, poly, z0, z1, kind in L.solids + [(c["name"], grow(cpoly(c), L.WT), *level_z(L, c["level"])[:2], "c")
                                                for c in L.corridors] + [(n, grow(pl, t), z0, z1, "space") for
                                                                         n, pl, t, z0, z1, lv in spaces(L)]:
        if z1 <= f["z0"] or z0 >= f["z1"]:
            continue
        angs = annulus_angles(poly, f["r0"] * math.cos(math.radians(CHORD_DEG / 2)), f["r1"])
        if not angs:
            continue
        mid = angs[0]
        rel = [angle_gap(a, mid) for a in angs]
        breaks.append((mid + min(rel), mid + max(rel), name, z0, z1))
    breaks.sort()
    merged = []
    for b in breaks:
        if merged and angle_gap(b[0], merged[-1][1]) <= 0:
            m = merged[-1]
            merged[-1] = (m[0], max(m[1], b[1], key=lambda x: angle_gap(x, m[0])), m[2], min(m[3], b[3]),
                          max(m[4], b[4]))
        else:
            merged.append(b)
    breaks = merged
    for a0, a1, name, z0, z1 in breaks:
        r_mid = (f["r0"] + f["r1"]) / 2
        c = add((0, 0), dirv((a0 + a1) / 2), r_mid)
        span = 2 * math.radians((a1 - a0) / 2) * f["r1"]
        if z1 < f["z1"]:
            L.lintels.append(dict(name=f"Footing lintel over {name}", c=c, yaw=(a0 + a1) / 2 + 90, w=span,
                                  d=f["r1"] - f["r0"], z0=z1, z1=f["z1"]))
        if z0 > f["z0"]:
            L.lintels.append(dict(name=f"Footing beam under {name}", c=c, yaw=(a0 + a1) / 2 + 90, w=span,
                                  d=f["r1"] - f["r0"], z0=f["z0"], z1=z0))
    L.footing_breaks = breaks
    edges = [(b[1], b[0]) for b in breaks]          # (start of a solid run, end of it) round the ring
    runs = []
    for i, (start, _) in enumerate(edges):
        end = edges[(i + 1) % len(edges)][1] + (360 if i == len(edges) - 1 else 0)
        runs.append((start, end))
    for start, end in runs:
        n = max(1, math.ceil((end - start) / CHORD_DEG))
        for k in range(n):
            b0, b1 = start + (end - start) * k / n, start + (end - start) * (k + 1) / n
            p0, p1 = add((0, 0), dirv(b0), f["r0"]), add((0, 0), dirv(b1), f["r0"])
            q0, q1 = add((0, 0), dirv(b0), f["r1"]), add((0, 0), dirv(b1), f["r1"])
            L.footing.append(dict(a0=b0, a1=b1, poly=[p0, p1, q1, q0], z0=f["z0"], z1=f["z1"]))


def drainage(L):
    """A grated trench along each gallery's right wall falling to the pit (A, B, C, D), the pit's drain down to the
    hub sump, and each L2 corridor's trench falling to the hub; the dock's sump in the apron."""
    H = L.H
    for g in list(L.gallery.values()) + list(L.l2.values()):
        z = H["L1"] if g["level"] == "L1" else H["L2"]
        a = at(g["b"], g["yaw"], 0, -(g["width"] / 2 - DRAIN_W / 2))
        b = at(g["a"], g["yaw"], 0, -(g["width"] / 2 - DRAIN_W / 2))
        length = math.dist(a, b)
        L.drains.append(dict(name=f"Drain {g['name']}", a=a, b=b, width=DRAIN_W, z_high=z - FINISH_T - DRAIN_W,
                             z_low=z - FINISH_T - DRAIN_W - length * DRAIN_FALL, to="Hub sump"))


def columns(L):
    """A column grid in any room both of whose sides pass SLAB_SPAN (the dock hall's are on its bay lines)."""
    for r in L.rooms:
        if r["name"] == "Dock hall" or min(r["w"], r["d"]) <= SLAB_SPAN:
            continue
        nu, nv = math.ceil(r["w"] / SLAB_SPAN), math.ceil(r["d"] / SLAB_SPAN)
        for i in range(1, nu):
            for j in range(1, nv):
                c = at(r["c"], r["yaw"], -r["w"] / 2 + r["w"] * i / nu, -r["d"] / 2 + r["d"] * j / nv)
                z0, _, zf, h = level_z(L, r["level"])
                L.columns.append(dict(name=f"{r['name']} column {i}.{j}", c=c, w=COL, z0=zf, z1=zf + h))
    for col in L.columns:
        L.obstacles.append((col["name"], rect_poly(col["c"], 0, col["w"], col["w"]), "L1"))


# ---- the layout ----------------------------------------------------------------------------------------------------
def layout(ctx):
    """The whole layout in the local frame, cached on ctx for the Production table it was made with (plate_openings
    runs before the sections, on the archive's shapes; section() after s3's)."""
    key = id(ctx.tables.get("Production"))
    cache = getattr(ctx, "_below_layout", None)
    if cache is not None and cache[0] == key:
        return cache[1]
    for k, v in CHOICES.items():
        if v not in IMPLEMENTED[k]:
            raise ValueError(f"seoul_below: CHOICES[{k!r}] = {v!r} isn't built (built: {IMPLEMENTED[k]})")
    O = _others(ctx)
    L = Layout(ctx, O, level_table(ctx, O))
    stage(L)
    galleries(L)
    risers(L)
    gallery_rooms(L)
    concourse_stairs(L)
    for key in ("A", "B", "C"):
        podium(L, key)
    show_control(L)
    ne_service(L)
    dock(L)
    level2(L)
    l12_stairs(L)
    goods_lift(L)
    perimeter_footing(L)
    drainage(L)
    columns(L)
    ctx._below_layout = (key, L)
    return L


# ---------------------------------------------------------------------------------------------------- export
class Exporter:
    """Local frame -> plan: points through ctx.xy, angles through ctx.yaw, sizes and heights unchanged."""

    def __init__(self, ctx):
        self.ctx = ctx

    def p(self, q):
        x, y = self.ctx.xy(q[0] * M_PER_STUD, q[1] * M_PER_STUD)
        return [x, y]

    def y(self, a):
        return self.ctx.yaw(a)

    def box(self, c, yaw, w, d, **extra):
        x, y = self.p(c)
        return dict(cx=x, cy=y, yaw=self.y(yaw), w=w, d=d, **extra)

    def poly(self, poly):
        return [self.p(q) for q in poly]

    def aabb(self, poly, name):
        pts = self.poly(poly)
        xs, ys = [q[0] for q in pts], [q[1] for q in pts]
        return dict(x0=min(xs), y0=min(ys), x1=max(xs), y1=max(ys), name=name)


def room_record(E, L, r):
    z = r.get("floor", level_z(L, r["level"])[2])
    top = r.get("top", L.H["RoofTop"] if r["level"] == "L1" else L.H["L2RoofTop"])
    return E.box(r["c"], r["yaw"], r["w"], r["d"], name=r["name"], kind=r["kind"], level=r["level"], z=z,
                 h=top - SLAB_T - FINISH_T - z, doors=[dict(d) for d in r["doors"]], omit=list(r["omit"]))


def corridor_record(E, L, c):
    z, h = level_z(L, c["level"])[2:]
    if "top" in c:
        h = c["top"] - L.H["CorridorSlab"] - FINISH_T - z
    return dict(name=c["name"], kind=c["kind"], level=c["level"], a=E.p(c["a"]), b=E.p(c["b"]),
                width=c["width"], z=z, h=h, openings=[dict(o) for o in c["openings"]], **{"class": c["cls"]})


def stair_record(E, st):
    rec = dict(name=st["name"], kind=st["kind"], level=st["level"], width=st["width"],
               flights=[dict(a=E.p(f["a"]), b=E.p(f["b"]), width=f["width"], z0=f["z0"], z1=f["z1"],
                             risers=f["risers"]) for f in st["flights"]],
               landings=[dict(E.box(ld["c"], ld["yaw"], ld["w"], ld["d"]), z=ld["z"]) for ld in st["landings"]],
               **{"class": st["cls"]})
    if st.get("well") is not None:
        w = st["well"]
        rec["well"] = E.box(w["c"], w["yaw"], w["w"], w["d"], z0=w["z0"], z1=w["z1"])
    if st.get("core") is not None:
        c = st["core"]
        rec["core"] = E.box(c["c"], c["yaw"], c["w"], c["d"])
    if "arc" in st:
        rec["arc"] = list(st["arc"])
    return rec


def lift_record(E, L, lf, rooms):
    """A Lift record (the lifts module's): the shaft's outer envelope turned to its door, the car, the stops."""
    door = E.y(lf["door_yaw"])
    x, y = E.p(lf["c"])
    stops = []
    for key, z, lobby, head, staff in lf["stops"]:
        ko, en, label = STOP_NAMES[key]
        stop = dict(key=key, ko=ko, en=en, label=label, z=z, head=head)
        if lobby:                      # SeoulPlan holds no None: an absent lobby (or well, core) is None
            stop["lobby"] = rooms[lobby]
        if key in TELEPORT_STOPS and staff is not None:
            stop["staff"] = E.p(staff) + [z]
        stops.append(stop)
    return dict(id=lf["id"], shaft=dict(cx=x, cy=y, yaw=door, w=lf["deep"], d=lf["face"]),
                car=dict(w=lf["car"][0], d=lf["car"][1], h=lf["car"][2]), door_yaw=door,
                players_only=lf["players_only"], stops=stops)


def ring_record(E, ring, sides=PIT_SIDES):
    x, y = E.p(ring["c"])
    return dict(cx=x, cy=y, r=ring["r"], t=ring["t"], z0=ring["z0"], z1=ring["z1"], sides=sides,
                vertex_yaw=E.y(0.0), openings=[dict(yaw=E.y(o["yaw"]), width=o["width"], height=o["height"],
                                                   to=o["to"]) for o in ring["openings"]])


def part_estimate(L):
    """A rough part count per kind from each element's size (EST's densities)."""
    est = dict(rooms=0, corridors=0, stairs=0, lifts=0, structure=0, drainage=0, zones=0, ramp=0)
    for r in L.rooms:
        est["rooms"] += EST["room_base"] + EST["room_per100"] * r["w"] * r["d"] / 100
    for c in L.corridors:
        est["corridors"] += EST["corridor_base"] + EST["corridor_per8"] * math.dist(c["a"], c["b"]) / 8
    for st in L.stairs:
        est["stairs"] += EST["stair_base"] + sum(EST["riser"] * f["risers"] for f in st["flights"]) + \
            EST["landing"] * len(st["landings"])
    for lf in L.lifts:
        est["lifts"] += EST["lift_base"] + EST["lift_stop"] * len(lf["stops"])
    est["structure"] = EST["footing"] * (len(L.footing) + len(L.lintels)) + EST["column"] * len(L.columns) + \
        EST["sump"] * len(L.sumps)
    est["drainage"] = sum(EST["drain_per8"] * math.dist(d["a"], d["b"]) / 8 for d in L.drains)
    est["zones"] = EST["zone"] * (len(L.rooms) + len(L.corridors) + len(L.stairs) + 2)
    if L.dock is not None:
        rp = L.dock["ramp"]
        est["ramp"] = EST["ramp_per8"] * math.dist(rp["a"], rp["b"]) / 8
    est = {k: int(round(v)) for k, v in est.items()}
    est["total"] = sum(est.values())
    return est


def lowest(L):
    zs = [z0 for _, _, z0, _, _ in L.solids] + [s["z0"] for s in L.sumps] + [L.H["L2Slab"]]
    return min(zs)


def rect_union_outline(rects):
    """The outline of a union of axis-aligned rects (x0, y0, x1, y1) as one counter-clockwise vertex loop (the
    union is one simply connected piece), collinear vertices dropped."""
    def coords(vals):
        out = []
        for v in sorted(vals):
            if not out or v - out[-1] > 1e-6:      # the same line met by two rects within rounding
                out.append(v)
        return out

    xs = coords(v for r in rects for v in (r[0], r[2]))
    ys = coords(v for r in rects for v in (r[1], r[3]))

    def filled(i, j):
        if not (0 <= i < len(xs) - 1 and 0 <= j < len(ys) - 1):
            return False
        cx, cy = (xs[i] + xs[i + 1]) / 2, (ys[j] + ys[j + 1]) / 2
        return any(r[0] <= cx <= r[2] and r[1] <= cy <= r[3] for r in rects)

    nxt = {}
    for i in range(len(xs) - 1):
        for j in range(len(ys) - 1):
            if not filled(i, j):
                continue
            # boundary edges with the filled cell on their left (counter-clockwise)
            if not filled(i, j - 1):
                nxt[(i, j)] = (i + 1, j)
            if not filled(i + 1, j):
                nxt[(i + 1, j)] = (i + 1, j + 1)
            if not filled(i, j + 1):
                nxt[(i + 1, j + 1)] = (i, j + 1)
            if not filled(i - 1, j):
                nxt[(i, j + 1)] = (i, j)
    start = min(nxt)
    loop, k = [start], nxt[start]
    while k != start:
        loop.append(k)
        k = nxt[k]
    pts = [(xs[i], ys[j]) for i, j in loop]
    out = []
    for n, q in enumerate(pts):
        a, b = pts[n - 1], pts[(n + 1) % len(pts)]
        if abs((q[0] - a[0]) * (b[1] - q[1]) - (q[1] - a[1]) * (b[0] - q[0])) > 1e-9:
            out.append(q)
    return out


def ccw(points):
    n = len(points)
    area = sum(points[i][0] * points[(i + 1) % n][1] - points[(i + 1) % n][0] * points[i][1] for i in range(n))
    return points if area > 0 else points[::-1]


def step_off(E, f):
    """Where people step onto a flight from the floor above: the middle of its last riser line, facing down it."""
    x, y = E.p(f["b"])
    return dict(x=x, y=y, yaw=E.y(heading(f["b"], f["a"])))


def stadium_heads(ctx):
    """s2's slab cuts, the one source of the Heads s2 owns (it reads no section table): each straight stair's cut
    over its treads lacking DOOR_H under the slab plus the guard line, the spiral's opening over its pieces lacking
    DOOR_H under the deck, the stage lift's footprint at the deck. Plan studs, counter-clockwise vertices."""
    L = layout(ctx)
    E = Exporter(ctx)
    O = L.O
    out = dict(concourse=[])
    for st in L.stairs:
        if "angle" in st or st["name"].startswith("Arrival"):
            rec = dict(poly=ccw(E.poly(straight_head(L, st, O["slab_under"]))), step_off=step_off(E, st["flights"][-1]))
            if "angle" in st:
                rec["name"] = f"Concourse{round(st['angle']) % 360:03d}"
                out["concourse"].append(rec)
            else:
                rec["name"] = f"Arrival{round(L.gallery['D']['axis']) % 360:03d}"
                out["arrival"] = rec
    out["concourse"].sort(key=lambda r: r["name"])
    rects = []
    for p in L.spiral["pieces"]:
        if O["deck_under"] - p[4] < DOOR_H and p[4] < O["deck_top"] - 1e-6:
            xs, ys = [q[0] for q in p[2]], [q[1] for q in p[2]]
            rects.append((min(xs), min(ys), max(xs), max(ys)))
    last = [p[5] for p in L.spiral["pieces"] if p[0] == "flight"][-1]
    out["deck_spiral"] = dict(name="DeckSpiral", poly=ccw(E.poly(rect_union_outline(rects))), step_off=step_off(E, last),
                              pieces=[ccw(E.poly([(r[0], r[1]), (r[2], r[1]), (r[2], r[3]), (r[0], r[3])]))
                                      for r in rects])
    lift, core = O["lift"], L.spiral["core"]
    out["deck_lift"] = dict(name="DeckLift", poly=ccw(E.poly(rect_poly(lift["c"], 0, *core))))
    return out


def plate_openings(ctx):
    """Everything of mine piercing the district plate outside s1's cut under the stadium: each head (with my walls
    round it) that isn't wholly inside S1_PLATE_CUT, as a plan rect {x0, y0, x1, y1, name}. Reads no section table, so
    district_plan.py can call it before the sections run."""
    L = layout(ctx)
    E = Exporter(ctx)
    x0, y0, x1, y1 = S1_PLATE_CUT
    out = []
    for h in L.heads:
        r = E.aabb(h["poly"] if h.get("walls_in") else grow(h["poly"], L.RWT), h["name"])
        if not (r["x0"] >= x0 and r["x1"] <= x1 and r["y0"] >= y0 and r["y1"] <= y1):
            out.append(r)
    return out


def section(ctx):
    """The Below table (module docstring), plan studs, z above the street."""
    L = layout(ctx)
    E = Exporter(ctx)
    rooms = {r["name"]: room_record(E, L, r) for r in L.rooms}
    vest = {rz["vestibule"]["name"] for rz in L.risers}
    hall = L.dock["hall"]["name"] if L.dock is not None else None
    sh = stadium_heads(ctx)
    heads = [dict(name=h["name"], owner="s2", points=h["poly"], z=L.O["concourse_top"])
             for h in sh["concourse"] + [sh["arrival"]]]
    heads += [dict(name=sh[k]["name"], owner="s2", points=sh[k]["poly"], z=L.O["deck_top"])
              for k in ("deck_spiral", "deck_lift")]
    for h in L.heads:
        if h["owner"] != "s2":
            heads.append(dict(name=h["name"], owner=h["owner"], points=E.poly(h["poly"]), z=h["z"]))
    plate = plate_openings(ctx)
    f = L.O["perim"]
    table = dict(
        Choices=dict(CHOICES),
        Levels={k: v for k, v in L.H.items()},
        Pit=ring_record(E, L.pit), Hub=ring_record(E, L.hub),
        Rooms=[rooms[r["name"]] for r in L.rooms if r["name"] not in vest and r["name"] != hall],
        Corridors=[corridor_record(E, L, c) for c in L.corridors],
        Galleries=[dict(key=k, name=g["name"], axis=E.y(g["axis"]), level2=L.l2[k]["name"] if k in L.l2 else "")
                   for k, g in L.gallery.items()],
        Stairs=[stair_record(E, st) for st in L.stairs],
        Lifts=[lift_record(E, L, lf, rooms) for lf in L.lifts],
        Risers=[dict(compound=rz["compound"], riser=rz["riser"]["id"],
                     well=E.box(rz["well"]["c"], rz["well"]["yaw"], rz["well"]["w"], rz["well"]["d"],
                                z0=rz["well"]["z0"], z1=rz["well"]["z1"]),
                     vestibule=rooms[rz["vestibule"]["name"]], branch=list(rz["vestibule"]["branch"]))
                for rz in L.risers],
        Structure=dict(
            Footing=[dict(E.box(((sg["poly"][0][0] + sg["poly"][1][0] + sg["poly"][2][0] + sg["poly"][3][0]) / 4,
                                 (sg["poly"][0][1] + sg["poly"][1][1] + sg["poly"][2][1] + sg["poly"][3][1]) / 4),
                                (sg["a0"] + sg["a1"]) / 2 + 90, math.dist(sg["poly"][2], sg["poly"][3]),
                                f["r1"] - f["r0"]), z0=sg["z0"], z1=sg["z1"]) for sg in L.footing],
            Lintels=[dict(E.box(li["c"], li["yaw"], li["w"], li["d"]), name=li["name"], z0=li["z0"], z1=li["z1"])
                     for li in L.lintels],
            Columns=[dict(E.box(c["c"], 0.0, c["w"], c["w"]), name=c["name"], z0=c["z0"], z1=c["z1"])
                     for c in L.columns],
            Retaining=[dict(name=w["name"], a=E.p(w["a"]), b=E.p(w["b"]), t=w["t"], z0=w["z0"], z1=w["z1"])
                       for w in L.retaining]),
        Drainage=dict(Channels=[dict(name=d["name"], a=E.p(d["a"]), b=E.p(d["b"]), width=d["width"],
                                     z_high=d["z_high"], z_low=d["z_low"], to=d["to"]) for d in L.drains],
                      Sumps=[dict(E.box(sm["c"], 0.0, sm["w"], sm["w"]), name=sm["name"], level=sm["level"],
                                  z0=sm["z0"], z1=sm["z1"]) for sm in L.sumps]),
        Zones=zones(E, L),
        Heads=heads, PlateOpenings=plate,
        StaffSpots=[dict(name=n, x=E.p(p)[0], y=E.p(p)[1], z=z, yaw=E.y(a)) for n, p, z, a in L.spots],
        Lowest=lowest(L), PartEstimate=part_estimate(L),
    )
    if L.dock is not None:
        d = L.dock
        table["Dock"] = dict(hall=rooms[hall], platform=E.box(d["platform"]["c"], d["platform"]["yaw"],
                                                              d["platform"]["w"], d["platform"]["d"],
                                                              z0=d["platform"]["z0"], z1=d["platform"]["z1"]),
                             bays=[dict(E.box(b["c"], b["yaw"], b["width"], 0), width=b["width"]) for b in d["bays"]],
                             ramp=dict(a=E.p(d["ramp"]["a"]), b=E.p(d["ramp"]["b"]), width=d["ramp"]["width"],
                                       z_top=d["ramp"]["z_top"], z_bottom=d["ramp"]["z_bottom"]))
    for b in table.get("Dock", {}).get("bays", []):
        b.pop("w", None)
        b.pop("d", None)
    return table


def zones(E, L):
    """One interior zone a space (answer 48's LiftHall entry): a room's or corridor's clear box, a stair well's, the
    pit's and the hub's bounding squares."""
    out = []
    for r in L.rooms:
        zf = r.get("floor", level_z(L, r["level"])[2])
        out.append(dict(E.box(r["c"], r["yaw"], r["w"], r["d"]), name=r["name"], z0=zf,
                        z1=level_z(L, r["level"])[2] + level_z(L, r["level"])[3], entry=CHOICES["interiors"]))
    for c in L.corridors:
        z, h = level_z(L, c["level"])[2:]
        mid = ((c["a"][0] + c["b"][0]) / 2, (c["a"][1] + c["b"][1]) / 2)
        out.append(dict(E.box(mid, c["yaw"], math.dist(c["a"], c["b"]), c["width"]), name=c["name"], z0=z, z1=z + h,
                        entry=CHOICES["interiors"]))
    for st in L.stairs:
        if st.get("well") is not None:
            w = st["well"]
            out.append(dict(E.box(w["c"], w["yaw"], w["w"], w["d"]), name=st["name"], z0=w["z0"], z1=w["z1"],
                            entry=CHOICES["interiors"]))
    for ring, nm in ((L.pit, "Stage pit"), (L.hub, "Hub")):
        r_in = min(math.dist(ring["c"], q) for q in ring["inner"])
        out.append(dict(E.box(ring["c"], 0.0, 2 * r_in, 2 * r_in), name=nm, z0=ring["z0"], z1=ring["z1"],
                        entry=CHOICES["interiors"]))
    return out


# ---------------------------------------------------------------------------------------------------- the walk check
def _raster(polys, x0, y0, nx, ny):
    """A boolean grid (rows y, columns x) of the points GRID apart from (x0, y0) inside any of the convex polygons."""
    m = np.zeros((ny, nx), dtype=bool)
    for poly in polys:
        xs, ys = [q[0] for q in poly], [q[1] for q in poly]
        i0, i1 = max(0, int((min(xs) - x0) / GRID) - 1), min(nx, int((max(xs) - x0) / GRID) + 2)
        j0, j1 = max(0, int((min(ys) - y0) / GRID) - 1), min(ny, int((max(ys) - y0) / GRID) + 2)
        if i0 >= i1 or j0 >= j1:
            continue
        gx = x0 + GRID * np.arange(i0, i1)[None, :]
        gy = y0 + GRID * np.arange(j0, j1)[:, None]
        inside = np.ones((j1 - j0, i1 - i0), dtype=bool)
        n = len(poly)
        area = sum(poly[k][0] * poly[(k + 1) % n][1] - poly[(k + 1) % n][0] * poly[k][1] for k in range(n))
        sgn = 1 if area > 0 else -1
        for k in range(n):
            a, b = poly[k], poly[(k + 1) % n]
            inside &= sgn * ((b[0] - a[0]) * (gy - a[1]) - (b[1] - a[1]) * (gx - a[0])) >= -1e-9
        m[j0:j1, i0:i1] |= inside
    return m


def _shift(m, dy, dx):
    out = np.zeros_like(m)
    ny, nx = m.shape
    out[max(0, dy):ny + min(0, dy), max(0, dx):nx + min(0, dx)] = m[max(0, -dy):ny - max(0, dy), max(0, -dx):nx - max(0, dx)]
    return out


def _dilate(blocked, r):
    """Points closer than r to a blocked point (a disc, built as row runs)."""
    R = int(math.ceil(r / GRID))
    rows = [blocked]
    for w in range(1, R + 1):
        rows.append(rows[-1] | _shift(blocked, 0, w) | _shift(blocked, 0, -w))
    out = np.zeros_like(blocked)
    for dy in range(-R, R + 1):
        w2 = (r / GRID) ** 2 - dy * dy
        if w2 <= 0:
            continue
        w = int(math.ceil(math.sqrt(w2)) - 1)
        out |= _shift(rows[min(w, R)], dy, 0)
    return out


def _label(m):
    """Connected components (8-neighbour) of a boolean grid by row runs and a union-find."""
    parent = []

    def find(a):
        while parent[a] != a:
            parent[a] = parent[parent[a]]
            a = parent[a]
        return a

    lab = np.zeros(m.shape, dtype=np.int32)
    prev = []
    for j in range(m.shape[0]):
        row = m[j]
        d = np.diff(np.concatenate(([0], row.astype(np.int8), [0])))
        starts, ends = np.flatnonzero(d == 1), np.flatnonzero(d == -1)
        cur = []
        k = 0
        for a, b in zip(starts, ends):
            idx = len(parent)
            parent.append(idx)
            while k < len(prev) and prev[k][1] < a:
                k += 1
            q = k
            while q < len(prev) and prev[q][0] <= b:
                pa, pb = find(prev[q][2]), find(idx)
                if pa != pb:
                    parent[pb] = pa
                q += 1
            cur.append((a, b, idx))
            lab[j, a:b] = idx + 1
        prev = cur
    if not parent:
        return lab
    roots = np.array([find(i) for i in range(len(parent))], dtype=np.int32)
    flat = lab.ravel()
    nz = flat > 0
    flat[nz] = roots[flat[nz] - 1] + 1
    return lab


def walk(L, level):
    """Flood the level's floor on a GRID point grid: walkable at a class's width where every point is at least half
    that width from anything not floor (walls, earth, obstacles); arrivals reach every target at its class.
    Returns (results [(passed, message)], masks for the render)."""
    floors, cls = [], {}
    for r in L.rooms:
        if r["level"] == level and r["name"] not in L.walk_skip:
            floors.append(rpoly(r))
    for c in L.corridors:
        if c["level"] == level:
            floors.append(cpoly(c))
    for poly, lv, a, b, k in L.patches:
        if lv == level:
            floors.append(poly)
    for name, poly, lv, k in L.floors:
        if lv == level:
            floors.append(poly)
    obst = [poly for name, poly, lv in L.obstacles if lv == level]
    pts = [q for poly in floors for q in poly]
    x0, y0 = min(q[0] for q in pts) - 8, min(q[1] for q in pts) - 8
    nx = int((max(q[0] for q in pts) + 8 - x0) / GRID) + 1
    ny = int((max(q[1] for q in pts) + 8 - y0) / GRID) + 1
    free = _raster(floors, x0, y0, nx, ny) & ~_raster(obst, x0, y0, nx, ny)
    blocked = ~free
    out, masks = [], dict(origin=(x0, y0), free=free)
    for cname, width in (("aisle", AISLE), ("primary", PRIMARY)):
        ok = free & ~_dilate(blocked, width / 2)
        lab = _label(ok)
        masks[cname] = ok

        def cell(p):
            i, j = int(round((p[0] - x0) / GRID)), int(round((p[1] - y0) / GRID))
            best = 0
            for dj in (-1, 0, 1):
                for di in (-1, 0, 1):
                    if 0 <= j + dj < ny and 0 <= i + di < nx and lab[j + dj, i + di]:
                        best = lab[j + dj, i + di]
            return best

        arr = [a for a in L.arrivals if a[2] == level and (cname == "aisle" or a[3] == "primary")]
        seeds = {cell(a[1]) for a in arr} - {0}
        lost_arr = [a[0] for a in arr if cell(a[1]) == 0]
        tg = [t for t in L.targets if t[2] == level and (cname == "aisle" or t[3] == "primary")]
        if cname == "aisle":
            tg = [t for t in L.targets if t[2] == level]
        missed = [t[0] for t in tg if cell(t[1]) not in seeds]
        out.append((not missed and not lost_arr,
                    f"walk {level} at {width:g} ({cname}): {len(arr)} arrivals reach {len(tg) - len(missed)} of "
                    f"{len(tg)} targets" + (f"; unreached {missed[:6]}" if missed else "") +
                    (f"; arrivals off the walkable floor {lost_arr}" if lost_arr else "")))
    return out, masks


# ---------------------------------------------------------------------------------------------------- checks
def spaces(L):
    """Every space as (name, clear poly, its wall's thickness, z0 slab bottom, z1 roof top, level)."""
    H = L.H
    out = []
    for r in L.rooms:
        zb, zt = level_z(L, r["level"])[:2]
        zt = r.get("top", zt)
        if r.get("floor") is not None:
            zb = r["floor"] - FINISH_T - SLAB_T
        out.append((r["name"], rpoly(r), L.RWT, zb, zt, r["level"]))
    for c in L.corridors:
        zb, zt = level_z(L, c["level"])[:2]
        out.append((c["name"], cpoly(c), L.WT, zb, c.get("top", zt), c["level"]))
    for st in L.stairs:
        if st.get("well") is not None:
            w = st["well"]
            out.append((st["name"], box_poly(w), L.RWT, w["z0"] - FINISH_T - SLAB_T, w["z1"], st["level"]))
    for lf in L.lifts:
        zs = [s[1] for s in lf["stops"]]
        w, d = (lf["face"], lf["deep"]) if abs(lf["door_yaw"]) == 90 else (lf["deep"], lf["face"])
        out.append((lf["id"], rect_poly(lf["c"], 0, w - 2 * L.RWT, d - 2 * L.RWT), L.RWT, min(zs) - FINISH_T - SLAB_T,
                    max(zs) + lf["car"][2], "lift"))
    for rz in L.risers:
        w = rz["well"]
        out.append((f"Riser well T0{rz['compound']}", box_poly(w), L.WT, w["z0"] - FINISH_T - SLAB_T, w["z1"], "L1"))
    out.append(("pit", L.pit["inner"], L.pit["t"], H["L1Slab"], L.O["slab_under"], "L1"))
    out.append(("hub", L.hub["inner"], L.hub["t"], H["L2Slab"], H["L2RoofTop"], "L2"))
    return out


def joined_pairs(L):
    pairs = {frozenset((a, b)) for _, _, a, b, _ in L.patches}
    pairs |= {frozenset((r["name"], r["on"])) for r in L.rooms if "on" in r and "v-" in r["omit"]}
    by_prefix = {}
    for c in L.corridors:
        if c["kind"] in ("arc", "branch"):
            by_prefix.setdefault(c["name"].rsplit(" ", 2)[0], []).append(c["name"])
    for names in by_prefix.values():
        for a, b in zip(names, names[1:]):
            pairs.add(frozenset((a, b)))
    for lf in L.lifts:
        for key, z, lobby, head, staff in lf["stops"]:
            if lobby:
                pairs.add(frozenset((lf["id"], lobby)))
    pairs.add(frozenset((LIFT_IDS["stage"], "pit")))
    if L.dock is not None:
        pairs.add(frozenset((LIFT_IDS["goods"], L.dock["hall"]["name"])))
    for st in L.stairs:
        for a in st.get("arc", [])[:1]:
            pairs.add(frozenset((st["name"], a)))
    return pairs


def check_overlaps(L):
    """No two of my spaces overlap, a space's clear never reaching into another's walls, unless they are joined."""
    sp = spaces(L)
    pairs = joined_pairs(L)
    bad = []
    for i, (na, pa, ta, za0, za1, la) in enumerate(sp):
        for nb, pb, tb, zb0, zb1, lb in sp[i + 1:]:
            if za1 <= zb0 + 1e-6 or zb1 <= za0 + 1e-6 or frozenset((na, nb)) in pairs:
                continue
            d = max(sat_depth(pa, grow(pb, tb - 1e-3)), sat_depth(grow(pa, ta - 1e-3), pb))
            if d > 1e-3:
                bad.append(f"{na} / {nb} ({d:.2f})")
    return (not bad, f"no overlaps among {len(sp)} spaces (clear against walls; {len(pairs)} declared joins)"
            + (f": {len(bad)} overlap, {bad[:8]}" if bad else ""))


def check_others(L):
    """My spaces and structure (with their walls and slabs) against every other section's solid: s3's pads (a riser
    well only in its own pad's notch) and rig footings, s4's tower foundations; the perimeter footing's segments."""
    O = L.O
    sol = [(f"pad {p['id']}", box_poly(p), p["z0"], p["z1"]) for p in O["pads"]]
    sol += [(f"footing {p['id']}", box_poly(p), p["z0"], p["z1"]) for p in O["footings"]]
    sol += [(f"foundation {p['id']}", box_poly(p), p["z0"], p["z1"]) for p in O["foundations"]]
    mine = [(n, grow(pl, t), z0, z1) for n, pl, t, z0, z1, lv in spaces(L)]
    mine += [(n, pl, z0, z1) for n, pl, z0, z1, k in L.solids if k in ("ramp", "shaft", "stair", "spiral")]
    mine += [(c["name"], rect_poly(c["c"], 0, c["w"], c["w"]), c["z0"], c["z1"]) for c in L.columns]
    bad = []
    for n, pl, z0, z1 in mine:
        for m, q, w0, w1 in sol:
            if z1 <= w0 + 1e-6 or w1 <= z0 + 1e-6:
                continue
            if n.startswith("Riser well T0") and m.startswith("pad ") and \
                    L.risers[int(n[-1]) - 1]["pad"]["id"] == m[4:]:
                continue
            d = sat_depth(pl, q)
            if d > 1e-3:
                bad.append(f"{n} / {m} ({d:.2f})")
    f = L.O["perim"]
    for sg in L.footing:
        for n, pl, z0, z1 in mine:
            if z1 > f["z0"] and z0 < f["z1"] and sat_depth(sg["poly"], pl) > 1e-3:
                bad.append(f"{n} / perimeter footing at {sg['a0']:.1f} deg")
    return (not bad, f"{len(mine)} of my elements clear of {len(sol)} other sections' solids and the perimeter "
            f"footing's {len(L.footing)} segments" + (f": {len(bad)} hit, {bad[:8]}" if bad else ""))


def check_rising(L):
    """Inside the stadium disc nothing of mine rises past s2's slab underside except inside a head s2 cuts."""
    O = L.O
    heads = [grow(h["poly"], L.RWT + 1e-3) for h in L.heads if h["owner"] == "s2"]
    pit = grow(L.pit["outer"], 1e-3)
    bad = []
    for n, pl, z0, z1, k in L.solids:
        if z1 <= O["slab_under"] + 1e-6 or max(math.hypot(*q) for q in pl) > O["disc_r"]:
            continue
        if not (all(inside_convex(q, pit) for q in pl) or any(all(inside_convex(q, h) for q in pl) for h in heads)):
            bad.append(n)
    return (not bad, "inside the disc only the pit and s2's heads rise past its slab underside "
            f"(z {O['slab_under']:.2f})" + (f": {bad}" if bad else ""))


def check_stairs(L):
    out = []
    H = L.H
    for st in L.stairs:
        why = []
        for f in st["flights"]:
            r = (f["z1"] - f["z0"]) / f["risers"]
            run = math.dist(f["a"], f["b"])
            if r > STAIR_RISER + 1e-6:
                why.append(f"riser {r:.3f}")
            if abs(run - (f["risers"] - 1) * STAIR_TREAD) > 1e-6:
                why.append(f"run {run:.2f} for {f['risers']} risers")
        heads = [h["poly"] for h in L.heads if h["name"].startswith(st["name"]) or h["name"] == st["name"]]
        ceiling = H["RoofUnder"] if st["level"] != "L2-L1" else H["L1Ceiling"] + FINISH_T
        if st["kind"] == "switchback":
            for f in st["flights"]:
                d = dirv(heading(f["a"], f["b"]))
                for k in range(f["risers"]):
                    q = add(f["a"], d, k * STAIR_TREAD)
                    z = f["z0"] + (k + 1) * (f["z1"] - f["z0"]) / f["risers"]
                    if not any(inside_convex(q, h) for h in heads) and ceiling - z < DOOR_H - 1e-6:
                        why.append(f"headroom {ceiling - z:.2f} at riser {k + 1} outside the head")
        if st["kind"] == "spiral":
            why += spiral_fails(L, L.spiral["pieces"], L.spiral["riser"], L.spiral["door_side"])
            turn = sum(f["risers"] for f in st["flights"][:4]) * L.spiral["riser"]
            if turn < DOOR_H + STAIR_T:
                why.append(f"a turn rises {turn:.2f}")
        cls = PRIMARY if st["cls"] == "primary" else AISLE
        if st["width"] < cls - 1e-6:
            why.append(f"width {st['width']:.2f} under {cls:g}")
        n = sum(f["risers"] for f in st["flights"])
        out.append((not why, f"stair {st['name']} ({st['kind']}, {st['cls']}): {n} risers of "
                    f"{(st['flights'][-1]['z1'] - st['flights'][0]['z0']) / n:.3f}, treads {STAIR_TREAD:g}, clear "
                    f"{st['width']:.2f}" + (f": {why[:4]}" if why else "")))
    return out


def check_heads(L):
    """Each head inside its owner's limit: the stage's within s2's radius, a podium's inside its podium gallery at
    r 100 to 110 m, a concourse stair's inside the band's outer face (its inner face's dip reported)."""
    O = L.O
    out = []
    for h in L.heads:
        lim = h.get("limit", "")
        rs = [math.hypot(*q) for q in h["poly"]]
        if lim == "stage":
            ok = max(math.dist(L.pit["c"], q) for q in h["poly"]) <= O["head_r"] + 1e-6
            msg = f"r to {max(math.dist(L.pit['c'], q) for q in h['poly']):.2f} (limit {O['head_r']:.2f})"
        elif lim.startswith("podium footprint"):
            pod = grow(box_poly(podium_box(L, lim[-1])), -L.RWT + 1e-3)
            ok = all(inside_convex(q, pod) for q in h["poly"])
            msg = "inside the podium gallery's footprint"
        elif lim.startswith("podium"):
            g = L.gallery[lim[-1]]
            pod = grow(box_poly(podium_box(L, lim[-1])), -L.RWT + 1e-3)
            ss = [project(q, g["o"], g["yaw"])[0] for q in h["poly"]]
            ok = all(inside_convex(q, pod) for q in h["poly"]) and min(ss) >= O["podium_r"][0] - 1e-6 and \
                max(ss) <= O["podium_r"][1] + 1e-6
            msg = f"inside the podium gallery, r {min(ss):.1f}..{max(ss):.1f} (s4: {O['podium_r'][0]:.1f}.." \
                  f"{O['podium_r'][1]:.1f})"
        elif lim == "band":
            ok = max(rs) <= O["band"][1] + 1e-6
            arc = abs(angle_gap(heading((0, 0), h["poly"][0]), heading((0, 0), h["poly"][1])))
            ok = ok and arc <= O["arc_max"] + 1e-6
            msg = f"r {min(rs):.2f}..{max(rs):.2f} (band {O['band'][0]:.2f}..{O['band'][1]:.2f}; the inner face's " \
                  f"middle dips to the chord), {arc:.1f} deg of arc"
        else:
            ok, msg = True, f"r {min(rs):.1f}..{max(rs):.1f}"
        out.append((ok, f"head {h['name']} ({h['owner']}): {msg}"))
    return out


def check_doors(L):
    """Every door or opening joins two spaces of the network (no door into the earth)."""
    names = {n for n, *_ in spaces(L)} | set(LIFT_IDS.values())
    polys = {n: pl for n, pl, *_ in spaces(L)}
    bad = []
    for poly, lv, a, b, k in L.patches:
        for n in (a, b):
            if n not in names:
                bad.append(f"{a}/{b}: {n} is no space")
            elif sat_depth(poly, polys[n]) <= 0:
                bad.append(f"{a}/{b}: its floor doesn't reach {n}")
    for c in L.corridors:
        for o in c["openings"]:
            if o["to"] not in names:
                bad.append(f"{c['name']} opening to {o['to']}")
    for r in L.rooms:
        if not r["doors"]:
            bad.append(f"{r['name']} has no door")
    return (not bad, f"{len(L.patches)} doors and openings each join two spaces" + (f": {bad[:6]}" if bad else ""))


def check_footing(L):
    f = L.O["perim"]
    cols = [c for c in L.O["columns"] if c["id"] != ENTRANCE_COLUMN]
    off = []
    for c in cols:
        a = heading((0, 0), c["c"])
        on = any(angle_gap(a, sg["a0"]) >= -1e-6 and angle_gap(sg["a1"], a) >= -1e-6 for sg in L.footing)
        if not on:
            off.append(c["id"])
    names = sorted({b[2] for b in L.footing_breaks})
    return [(not off, f"perimeter footing r {f['r0']:.2f}..{f['r1']:.2f}: {len(L.footing)} segments, "
             f"{len(L.footing_breaks)} breaks ({names}), {len(L.lintels)} lintels and beams; every perimeter "
             f"column ({len(cols)}) stands on a segment" + (f"; off: {off}" if off else ""))]


def check_ramp(L):
    out = []
    if L.dock is None:
        return out
    rp = L.dock["ramp"]
    slope = (rp["z_top"] - rp["z_bottom"]) / math.dist(rp["a"], rp["b"])
    out.append((slope <= RAMP_SLOPE + 1e-9, f"ramp slope 1:{1 / slope:.2f} (at most 1:{1 / RAMP_SLOPE:g}), "
                f"{math.dist(rp['a'], rp['b']):.1f} long, {rp['width']:g} wide, z {rp['z_bottom']:.2f} to "
                f"{rp['z_top']:.2f}"))
    E = Exporter(L.ctx)
    head, foot = E.p(rp["a"]), E.p(rp["b"])
    a, b, width, src = service_road_leg(L.ctx, head)
    on_axis = abs(a[0] - head[0]) <= ROAD_MEET_TOL and abs(b[0] - head[0]) <= ROAD_MEET_TOL
    north = b[1] > a[1] and (foot[1] - head[1]) * (b[1] - a[1]) > 0
    meets = abs(b[1] - head[1]) <= ROAD_MEET_TOL
    out.append((on_axis and north and meets, f"the service road's last leg ({src}: x {a[0]:g}, y {a[1]:g} to {b[1]:g}) "
                f"runs on the ramp's axis (x {head[0]:.1f}) into its head (y {head[1]:.1f}), trucks driving straight "
                "down"))
    out.append((rp["width"] >= width - 1e-6, f"the ramp's width {rp['width']:g} (its retaining walls inside it) takes "
                f"the road's carriageway {width:g}"))
    hall = L.dock["hall"]
    clear = L.H["RoofTop"] - SLAB_T - FINISH_T - hall["floor"]
    out.append((clear >= TRUCK_CLEAR, f"dock hall clear {clear:.2f} over the apron (a truck {TRUCK_CLEAR:g})"))
    return out


def service_road_leg(ctx, head):
    """The service road's last leg (a, b, carriageway width, source): s1's Site table when it has run, else
    DistrictPlan's last Hanmadang-gil street, else s1's stated route (S1_ROUTE) with the ramp's x and head y."""
    road = ((ctx.tables.get("Site") or {}).get("District") or {}).get("ServiceRoad")
    if road:
        a, b = road["legs"][-2], road["legs"][-1]
        return (a["x"], a["y"]), (b["x"], b["y"]), 2 * road["half"], "Site"
    text = (HERE / "DistrictPlan.luau").read_text()
    blocks = re.findall(r'\{\s*id = "(\w+)",\s*name = "Hanmadang-gil",(.*?)\n\t\t\},', text, re.S)
    if blocks:
        body = blocks[-1][1]
        num = r"(-?[\d.]+)"
        c = float(re.search(r"c = " + num, body).group(1))
        span = [float(v) for v in re.search(r"span = \{ " + num + ", " + num, body).groups()]
        rect = [float(v) for v in re.search(r"rect = \{ " + ", ".join([num] * 4), body).groups()]
        return (c, span[0]), (c, span[1]), rect[2] - rect[0], "DistrictPlan"
    pts = [(head[0] if x is None else x, head[1] if y is None else y) for x, y in S1_ROUTE]
    return pts[-2], pts[-1], RAMP_W, "s1's stated route"


def check_lifts(L, table):
    out = []
    val = LIFT_VALUES
    for rec in table["Lifts"]:
        try:
            LIFTS["check"](rec, val)
            ok, why = True, ""
        except ValueError as e:
            ok, why = False, str(e)
        out.append((ok and rec["door_yaw"] in (0, 180, -180), f"lift {rec['id']}: door yaw {rec['door_yaw']:g}, "
                    f"stops {[(s['key'], round(s['z'], 2)) for s in rec['stops']]}" + (f": {why}" if why else "")))
    return out


def checks(ctx, tables):
    """Every check as (passed, message)."""
    L = layout(ctx)
    T = tables if "Rooms" in tables else tables.get("Below", tables)
    H = L.H
    out = [(True, f"choices {CHOICES}")]
    out.append((not [n for n in L.notes if "no layout passes" in n or "no axis-aligned" in n],
                "layout notes: " + "; ".join(L.notes)))
    for lv, key, kind in (("L1", "H1", "corridor"), ("L1", "H1Room", "room"), ("L2", "H2", "corridor"),
                          ("L2", "H2Room", "room")):
        out.append((H[key] >= DOOR_H + HEAD_MARGIN, f"clear height {lv} {kind} {H[key]:.2f} (DOOR_H + margin "
                    f"{DOOR_H + HEAD_MARGIN:g})"))
    for c in L.corridors:
        need = PRIMARY if c["cls"] == "primary" else AISLE
        out.append((c["width"] >= need - 1e-6, f"width {c['name']} ({c['cls']}) {c['width']:.2f} (>= {need:g})"))
    out += check_stairs(L)
    out += check_ramp(L)
    out.append(check_overlaps(L))
    out.append(check_others(L))
    out.append(check_rising(L))
    out += check_heads(L)
    out.append(check_doors(L))
    out += check_footing(L)
    out += check_lifts(L, T)
    for lv in ("L1", "L2"):
        res, masks = walk(L, lv)
        out += res
    out.append((True, f"Lowest z {T['Lowest']:.2f} (the fall limit is the core's: GATED there)"))
    est = T["PartEstimate"]
    lo, hi = PARTS_RANGE
    note = "" if lo <= est["total"] <= hi else f" WARN outside {lo}..{hi}"
    out.append((True, f"part estimate {est['total']}{note}: {dict((k, v) for k, v in est.items() if k != 'total')}"))
    for p in T["PlateOpenings"]:
        out.append((True, f"plate opening {p['name']}: x {p['x0']:.1f}..{p['x1']:.1f}, y {p['y0']:.1f}..{p['y1']:.1f}"))
    return out
