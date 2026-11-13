#!/usr/bin/env python3
"""Phase 5o Sky Garden plan: the open-air garden and observatory on JunctionAbove (floor 181).

Usage: skygarden_plan.py [OUT.svg] [SkyGardenPlan.luau]
Source of truth for the Sky Garden's layout and sizes. It prints the checks (PASS or FAIL lines,
like plans/render_plan.py), writes a plan drawing and exports the generated Luau table
SkyGardenPlan.luau, which the Sky Garden's remaining readers (ProfileAreas, the Updraft rules) use.

Frames: plan x east, plan y north on Dalbit's plate (as plans/render_plan.py). Heights in the
tables below are studs above the garden's finished floor (level 0); world Y = Z + level, with Z
the finished floor's plan z (Plan.Z_DECK_TOP + OWN.junction_gap + the deck, plus the floor
finish). Building values come read-only from studio/build/Plan.luau and Kit.luau, the junction
and the skyline from context_plan.py. Needs numpy (the walkability grid).
"""
import math
import random
import re
import runpy
import sys
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "gates"))
from kit_source import kit_text  # noqa: E402
CP = runpy.run_path(str(HERE / "context_plan.py"), run_name="notmain")
MP = runpy.run_path(str(HERE / "maple_plan.py"), run_name="notmain")   # the house's maple, shared with the district
PLAN_TEXT = (HERE.parent / "build" / "Plan.luau").read_text()
KIT_TEXT = kit_text()
P = CP["P"]                               # Plan.luau's scalars


def plan_table(name):
    m = re.search(r"^\t" + name + r" = \{([^{}]*)\},$", PLAN_TEXT, re.M)
    return [float(v) for v in m.group(1).split(",")]


def plan_pairs(name):
    m = re.search(r"^\t" + name + r" = \{(.*)\},$", PLAN_TEXT, re.M)
    return [[float(v) for v in g.split(",")] for g in re.findall(r"\{([^{}]*)\}", m.group(1))]


def kit_detail(name):
    return float(re.search(r"^\t" + name + r" = (-?[0-9.]+),", KIT_TEXT, re.M).group(1))


# ---------------------------------------------------------------- sources (read-only)
PLATE = P["PLATE"]
COLS = plan_pairs("COLS")
CORE = plan_table("CORE")                 # x0, y0, x1, y1
CORE_DOOR = plan_table("CORE_DOOR")       # x0, x1 on the core's south face
SVC_DOOR = plan_table("SVC_DOOR_MAIN")    # the main floor's pattern: service door on the west face
FIRE_DOOR = plan_table("FIRE_DOOR_MAIN")  # and the fire door in the lobby's back wall
SOBAN = plan_table("WEST_SOBAN")
COL_R = P["COL_R"]
COL_INSET = P["COL_INSET"]
RISER = P["STAIR_RISER"]                  # README section 2: changes of level use 1-stud risers
TREAD = P["STAIR_TREAD"]
GUARD_H = P["BALUSTRADE_H"]               # the house's guard height over the floor it protects
SEAT_Z = P["SEAT_Z"]
SEAT_PITCH = P["SEAT_PITCH"]
AXIS_X = P["AXIS_X"]
PAVING = P["PAVING"]
FT = kit_detail("FINISH_T")               # floor finish on its slab
JOINT = kit_detail("JOINT")
SEAT_T = kit_detail("SEAT_T")
J = CP["DETAIL"]["junction"]
OWN = CP["OWN"]
SUN = CP["SUN"]
SUN_ELEV = CP["SUN_ELEV"]
COL_CLEAR = COL_R + J["ring_out"]         # a junction column with its brass ring

# The junction above Dalbit (Context.ownTower -> Context.junction): its floor deck's top is the slab,
# and the finished floor sits one floor finish on it, as the house's floors do.
DECK_T = P["Z_DECK_TOP"] - P["Z_SOFFIT"]                       # a junction deck's thickness
SLAB = P["Z_DECK_TOP"] + OWN["junction_gap"] + DECK_T           # the floor deck's top
Z = SLAB + FT                                                  # level 0, the lift landing's floor
CEIL = P["Z_DECK_TOP"] + OWN["junction_gap"] + (P["Z_DECK_TOP"] - P["Z_DECK_BOT"]) - DECK_T  # the deck above's soffit
SEED = 20261030
CHUNK = 1000                              # parts per streamed sub-model at most, about (the brief's build chunks)

# ---------------------------------------------------------------- widths (the brief's minimums)
WALK = 8                                  # every walk
STAIR_W = 12                              # every main stair (Plan.CLEAR_PRIMARY)
STONE_MIN = 4                             # a stepping stone's narrow side
STONE_GAP = 1                             # most water between consecutive stones
MIN_WIDTH = dict(walk=WALK, stair=STAIR_W, pavilion=STONE_MIN)
assert STAIR_W == P["CLEAR_PRIMARY"]

# ---------------------------------------------------------------- the edge
GUARD = RISER                             # the guard's stone shoe at the plate edge: as tall as the deck's step and as wide
GUARD_GLASS = 0.4                         # glass thickness, centred on the shoe
GUARD_RAIL = 0.6                          # the brass top rail's width (across) and
GUARD_RAIL_H = 0.3                        # its height
DECK_RISE = RISER                         # the observation deck: a step up
GUARD_TOP = DECK_RISE + GUARD_H           # one rail height all round: Plan.BALUSTRADE_H over the deck, more on the floor
PERIM_W = math.floor(COL_INSET - COL_CLEAR - GUARD)   # the perimeter walk: from the shoe to the columns' rings
assert PERIM_W >= WALK

# ---------------------------------------------------------------- the observation deck (west)
# its east edge: a walk's width past the west columns' rings, on the 2-stud grid
DECK_X1 = math.ceil((COL_INSET + COL_CLEAR + WALK) / 2) * 2
DECK = (GUARD, GUARD, DECK_X1, PLATE - GUARD)
# the service door's pad (decision 27: the service lift's 181 stop): paving over the moss between the deck's east edge
# and the core's west face, as wide as the service door, a riser under the deck
SERVICE_PAD = (DECK_X1, SVC_DOOR[0], CORE[0], SVC_DOOR[1])
SERVICE_FRONT = (CORE[0] - WALK / 2, (SVC_DOOR[0] + SVC_DOOR[1]) / 2)   # where a walk's width stands at the door
DECK_BOARD = 1.0                          # deck board width (30 cm planks); boards run north-south
DECK_BOARD_T = 0.2                        # board thickness, as a floor finish
DECK_NOSING = 0.3                         # brass nosing along the step edge: width and height
N_SCOPES = 6
# telescopes: three between each pair of west columns, at the quarter points of the 100-stud bay
SCOPE_Y = [c + k * (COLS[3][1] - COLS[0][1]) / 4 for c in (COLS[0][1], COLS[3][1]) for k in (1, 2, 3)]
SCOPE_X = GUARD + 3                       # the stand's centre: 3 in from the shoe, the objective inside the rail
SCOPE_SPOT = 5                            # the viewer stands this far east of the stand
SCOPE = dict(base=1.4, base_t=0.2, post_r=0.3, post_h=3.4, yoke=[0.9, 0.6, 0.8], tube_r=0.45, tube_l=3.6,
             lift=0.6, ring_r=0.55, ring_l=0.5, eye_r=0.18, eye_l=0.6)   # a pedestal telescope (about 1.2 m to the eyepiece)
# the aim: along the sunset corridor (context_plan's SUN), raised by the sun's elevation
_sn = math.hypot(*SUN)
AIM = [SUN[0] / _sn * math.cos(math.radians(SUN_ELEV)), SUN[1] / _sn * math.cos(math.radians(SUN_ELEV)),
       math.sin(math.radians(SUN_ELEV))]
SUN_BEARING = (math.degrees(math.atan2(SUN[0], SUN[1])) + 360) % 360
# information plates: a slanted painted panel on a post beside each telescope, south of it
PLATE_SET = 3.2                           # plate centre south of its telescope
PLATE_PANEL = dict(w=2.4, h=1.4, t=0.1, top=3.6, tilt=35, post=0.25, text=0.42)   # tilt: degrees from level
# the towers they name: those whose bearing from the deck lies within VIEW_ARC of due west (the
# view reaches round past the deck's south and north guards), in order of bearing, south to north
VIEW_ARC = 120
NAMES = dict(  # Korean over English; the English from the designs' names in docs/context-notes.md
    hanji_lantern=("한지등", "HANJI LANTERN"), ink_stone=("벼루", "INK STONE"),
    garden_breaks=("숲마당", "GARDEN BREAKS"), lotus_star=("연꽃별", "LOTUS STAR"),
    sky_park=("하늘공원", "SKY PARK"), conservatory_ring=("지평온실", "HORIZON CONSERVATORY"),
    dancheong_frame=("단청쌍탑", "DANCHEONG FRAME"), jade_pagoda=("옥탑", "JADE PAGODA"),
    dragon_garden=("용정원", "DRAGON GARDEN"), bamboo_prism=("죽순탑", "BAMBOO PRISM"))
BENCH = dict(len=10, d=2.4, leg=1.6, slats=3, slat_gap=0.15)   # granite legs, oak slats, Seats at SEAT_Z
# deck benches face west, centred between telescope pairs and 12 in from the guard
DECK_BENCH_X = GUARD + 12

# ---------------------------------------------------------------- the core and the axis
DOOR_MID = (CORE_DOOR[0] + CORE_DOOR[1]) / 2
AXIS = (CORE_DOOR[0] - 2, None, CORE_DOOR[1] + 2)   # the axis walk: the core door with 2 each side
GARDEN_W = P["CLEAR_PRIMARY"]             # the east-west garden walk along the pool: a primary route

# ---------------------------------------------------------------- the pool (south)
POOL = (DECK_X1 + 10, math.ceil((COL_INSET + COL_CLEAR) / 2) * 2, 200, 82)
# x0: a 10-wide maple bed between the deck and the pool; y0: past the south columns' rings on the
# 2-stud grid; x1: leaves a 29-wide bed east of it for a pine before the SE column; y1: the garden walk
GARDEN = (DECK_X1, POOL[3], PLATE - GUARD - PERIM_W, POOL[3] + GARDEN_W)
AXIS = (AXIS[0], GARDEN[3], AXIS[2], CORE[1])
RIM = 2                                   # the dark stone rim: width; its top is a riser over the floor
RIM_H = RISER
WATER = 0.6                               # water surface over the basin floor: 0.4 below the rim, wadeable
LANDING = (CORE_DOOR[0], POOL[3] - 8, CORE_DOOR[1], POOL[3])   # the axis's stone landing into the pool, at rim level
STONE_L, STONE_JIT, STONE_YAW = 5.0, 0.4, 5   # a stepping stone's size, its jitter either way, its turn off the line (deg)
STONE_CLEAR = 0.4                         # water between stones at least (and at most STONE_GAP, checked)
PAV = (136.0, 56.0)                       # the jeongja's centre: east of the pool's middle, so the stones wander to it
PLINTH_HALF = 12                          # its stone island (24 square), a riser over the floor
MARU_HALF = 6                             # the raised timber floor (12 square: a one-bay jeongja), a riser over the plinth
MARU_BOARD = 1.0
POST_R = 0.55
POST_IN = 0.8                             # the four posts' centres in from the maru's corners
POST_H = 9                                # maru to the top of the posts (2.7 m)
BEAMS = dict(w=0.7, h=0.9, h2=0.6, gap=0.3, bracket=[1.2, 0.5, 0.6])   # lintel ring, plate ring above it, brackets
EAVE = 5                                  # eave overhang past the posts' outer faces
# the roof: K rings of wedges from the eave to the apex, flatter at the eave, steeper above
# (the Korean roof's concave curve): each ring's share of the half size, and its rise per stud of run
ROOF_RUN = [0.22, 0.22, 0.2, 0.18, 0.12]  # shares of the eave half size taken by each ring
ROOF_PITCH = [0.35, 0.5, 0.7, 0.95, 1.25]
ROOF = dict(ceil_t=0.3, fascia=0.5, fascia_w=0.4, rafter_r=0.22, rafter_pitch=1.3, giwa_w=0.35,
            giwa_pitch=0.8, hip_w=0.6, tip=1.6, tip_rise=1.2, cap_h=0.6, finial=[[1.0, 0.8], [0.7, 1.2], [0.45, 0.8]])
RAILING = dict(top=2.2, w=0.3, mid=1.2, low=0.4, baluster=0.25, pitch=0.9, entry=4)
LANTERN = dict(w=0.9, h=1.3, cap=0.2, drop=2.2, cord=0.08, inset=1.6)
CUSHION = dict(s=P["FLOOR_CUSHION"], h=P["FLOOR_CUSHION_H"], gap=0.6)
# the tea table: a soban's height and top, square, small enough that the cushions round it clear the railing
TEA = dict(s=4, z=P["SOBAN_Z"], t=P["TABLE_TOP_T"], leg=0.35)
SIDES = dict(E=(1, 0), W=(-1, 0), N=(0, 1), S=(0, -1))   # the tea table's sides and their plan directions out
# the jeongja's tablet place (decision 18; interfaces item 16, names in Kit.Food.Table): on the tea table's top at
# the `side` edge, for the food runtime's tablet (FoodModels.tablet), with its menu place and its key, the cushions'
# Seats its seats; its CFrame the tablet foot's centre turned as the diners it serves face (the grills' TabletAt):
# here the west cushion's sitter, who faces it across the table from the entry
TABLET = dict(side="E", place="Jeongja", key="Jeongja_1")

# ---------------------------------------------------------------- terraces (east and north of the core)
# Three concentric L-shaped terraces hug the core's east and north faces and step up toward it.
# Each rises TERRACE_RISE (two 1-stud courses of stacked stone, the upper set back by LEDGE, so no
# drop anywhere reaches 2 and no guard is needed inside the garden). Its outer lines: X (east
# face), Y (north face), Ys (south end, on the core's east face) and W (west end, on its north face).
TERRACE_RISE = 2 * RISER
ZONE = 3                                  # the wall zone inside a terrace's exposed edges: two courses
LEDGE = ZONE / 2                          # the upper course's set back (a planted ledge in front of it)
STONE_BLOCK = (1.0, 2.6)                  # stacked-stone block lengths (30 to 80 cm stones)
TONE = dict(stone=6, moss=-18, pine=-22, maple=10, azalea=-12, rock=8, bamboo=-6)  # Kit.tone steps of palette entries
T1 = dict(level=TERRACE_RISE, X=172, Y=math.floor((PLATE - COL_INSET - COL_CLEAR) / 2) * 2, Ys=CORE[1], W=CORE[0])
# T1: its south face continues the core's south face, its west end the core's west face; its north
# face stops short of the north columns' rings (on the 2-stud grid); X leaves a 40-wide east garden
BAND_E, BAND_N, END_STEP = 24, 14, 6      # east band depth, north band depth, the ends' step (a zone and a bed)
TERRACES = []
for k in range(3):
    TERRACES.append(dict(level=TERRACE_RISE * (k + 1), X=T1["X"] - k * BAND_E, Y=T1["Y"] - k * BAND_N,
                         Ys=T1["Ys"] + k * END_STEP, W=T1["W"] + k * END_STEP))
STAIR_E_Y = (CORE[1] + CORE[3]) / 2       # the east stairs on the core's centre line
STAIR_N_X = AXIS_X                        # the north stairs on the lobby's axis
STAIR_RUN = (TERRACE_RISE / RISER) * TREAD
CHEEK = 1.0                               # granite cheek blocks along each flight

# ---------------------------------------------------------------- lights and planting
BOLLARD = dict(w=0.6, h=2.4, lens=0.5, cap=0.15, set=0.8)   # set: off the walk's edge, in the bed
STEP_LIGHT = dict(w=2.0, h=0.25, d=0.05)  # a lit slot in each flight's first riser, centred
UPLIGHT = dict(w=0.8, h=0.4, set=2.2)     # a pine's uplight box, this far from its trunk
PINE = dict(h=[24, 34], trunk_r=[0.7, 1.0], pads=[8, 12], pad_r=[3.2, 6.5], pad_h=1.2, pad_top=0.6, pad_mid=0.8,
            pad_min_z=9, canopy=8, branch_r=0.3)   # a pad: three stacked discs (pad_mid, pad_top: the upper two's radii as
                                                   # shares); pads stay above head height; canopy: most reach from the trunk
MAPLE = MP["MAPLE"]                       # the maple's shape and the garden's red share (maple_plan.py)
BAMBOO = dict(culms=420, node=5, node_r=1.25, node_h=0.15, h=[22, 38], r=[0.22, 0.38], gap=1.1, leaf_share=0.4, leaf=[1.8, 3.2], clump=3.5,
              lean=1.2, leaf_h=0.5, leaf_drop=0.4)   # node: studs between a culm's node rings, node_r their radius over the culm's,
                                      # node_h their height; lean: the top's most offset; leaf_h a leaf cluster's height,
                                      # a share of its size, hung leaf_drop of its size under the culm's top
AZALEA = dict(n=110, r=[0.9, 1.8], h=[0.9, 1.6], top=0.65)
ROCK = dict(n=64, s=[1.0, 3.2], h=[0.6, 2.2], wedge=0.4)
COL_SNAP = 2                              # a column's bed cut reaches a walk or terrace edge this close (studs)
WALK_MARGIN = 0.6                         # plants stay this far off a walk or stair

N_MAPLES = 18
MAPLE_CLEAR = 1.0                         # a maple's trunk keeps this far (and the walks' margin) off a walk
PAVE_GRID = PAVING / 2                    # garden flags on half the house's paving grid (1.2 m): finer outdoors
PINES = [  # (x, y, uplit): the feature pines read from the deck: big layered canopies
    (110, 156, True),    # the top terrace's moss garden
    (196, 178, True),    # the east garden
    (204, 102, False),
    (43, 58, True),      # between the deck and the pool
    (214, 52, True),     # east of the pool
    (86, 20, False),     # south of the pool
    (162, 104, False),   # under the first terrace's south face
    (136, 160, False),   # the second terrace's east bed
    (194, 222, False),   # the east end of the bamboo grove
]


# ======================================================================================
# rects: (x0, y0, x1, y1)
def area(r):
    return max(0.0, r[2] - r[0]) * max(0.0, r[3] - r[1])


def inter(a, b):
    return (max(a[0], b[0]), max(a[1], b[1]), min(a[2], b[2]), min(a[3], b[3]))


def overlaps(a, b, eps=1e-6):
    i = inter(a, b)
    return i[2] - i[0] > eps and i[3] - i[1] > eps


def subtract(r, cuts):
    out = [r]
    for c in cuts:
        rest = []
        for p in out:
            if not overlaps(p, c):
                rest.append(p)
                continue
            i = inter(p, c)
            if p[1] < i[1]:
                rest.append((p[0], p[1], p[2], i[1]))
            if i[3] < p[3]:
                rest.append((p[0], i[3], p[2], p[3]))
            if p[0] < i[0]:
                rest.append((p[0], i[1], i[0], i[3]))
            if i[2] < p[2]:
                rest.append((i[2], i[1], p[2], i[3]))
        out = rest
    return [p for p in out if area(p) > 1e-6]


def col_cut(c):
    """A floor column's cut in the beds: its square rounded out to whole studs, each side then carried on to a
    neighbouring walk, pool or terrace edge less than COL_SNAP beyond, so no thin strip of bed is left between them
    (the beds' pieces would read as trims); its collar strips fill the cut up to the round."""
    q = col_square(c)
    r = [math.floor(q[0]), math.floor(q[1]), math.ceil(q[2]), math.ceil(q[3])]
    for o in floor_obstacles():
        if o[0] < r[2] and o[2] > r[0]:            # spans overlap along x: snap the south or north side
            if 0 < r[1] - o[3] < COL_SNAP:
                r[1] = o[3]
            if 0 < o[1] - r[3] < COL_SNAP:
                r[3] = o[1]
        if o[1] < r[3] and o[3] > r[1]:            # along y: the west or east side
            if 0 < r[0] - o[2] < COL_SNAP:
                r[0] = o[2]
            if 0 < o[0] - r[2] < COL_SNAP:
                r[2] = o[0]
    return tuple(r)


def floor_obstacles(pad=True):
    """What the floor beds are cut round (not the columns): the deck, the pool, the core, the floor walks, the
    first terrace and the stairs; without pad, the service pad's ground stays moss (the planting's beds)."""
    out = [DECK, POOL, CORE] + [w[1] for w in WALKS if w[2] == 0 and (pad or w[1] != SERVICE_PAD)]
    out += terrace_region(TERRACES[0])
    return out + [s["rect"] for s in STAIRS]


def col_square(c, grow=0.0):
    h = COL_CLEAR + grow
    return (c[0] - h, c[1] - h, c[0] + h, c[1] + h)


def rect_circle_overlap(r, cx, cy, rad):
    dx = max(r[0] - cx, 0, cx - r[2])
    dy = max(r[1] - cy, 0, cy - r[3])
    return math.hypot(dx, dy) < rad - 1e-6


def r2(v):
    return round(v, 3)


def rr(r):
    return [r2(float(v)) for v in r]


# ---------------------------------------------------------------- layout
def terrace_region(t):
    """The terrace's footprint as two rects: its east part and its north part (north of the core)."""
    return [(CORE[2], t["Ys"], t["X"], t["Y"]), (t["W"], CORE[3], CORE[2], t["Y"])]


def stairs():
    """Main flights: rect, the side of its low end, its base level, risers."""
    out = []
    lo = 0
    for t in TERRACES:
        h0 = STAIR_E_Y - STAIR_W / 2
        out.append(dict(name=f"E{t['level']}", rect=(t["X"] - STAIR_RUN, h0, t["X"], h0 + STAIR_W), low="E",
                        base=lo, risers=int(TERRACE_RISE / RISER)))
        v0 = STAIR_N_X - STAIR_W / 2
        out.append(dict(name=f"N{t['level']}", rect=(v0, t["Y"] - STAIR_RUN, v0 + STAIR_W, t["Y"]), low="N",
                        base=lo, risers=int(TERRACE_RISE / RISER)))
        lo = t["level"]
    return out


STAIRS = stairs()


def walks():
    """Walkable paved rects: (name, rect, level, kind)."""
    g, a = GARDEN, AXIS
    p0, p1 = GUARD, PLATE - GUARD
    out = [
        ("perimeter S", (DECK_X1, p0, p1, p0 + PERIM_W), 0, "walk"),
        ("perimeter N", (DECK_X1, p1 - PERIM_W, p1, p1), 0, "walk"),
        ("perimeter E", (p1 - PERIM_W, p0, p1, p1), 0, "walk"),
        ("garden walk", g, 0, "walk"),
        ("axis walk", a, 0, "walk"),
        ("east walk", (TERRACES[0]["X"], STAIR_E_Y - STAIR_W / 2, p1 - PERIM_W, STAIR_E_Y + STAIR_W / 2), 0, "walk"),
        ("north walk", (STAIR_N_X - STAIR_W / 2, TERRACES[0]["Y"], STAIR_N_X + STAIR_W / 2, p1 - PERIM_W), 0, "walk"),
        ("service door", SERVICE_PAD, 0, "walk"),
    ]
    # terrace paths: a leg along each band against the next terrace's wall, joining the two stairs'
    # landings, and each stair's landing across the band
    for k, t in enumerate(TERRACES):
        inner = TERRACES[k + 1] if k + 1 < len(TERRACES) else dict(X=CORE[2], Y=CORE[3])
        ex = inner["X"]
        ny = inner["Y"]
        out.append((f"T{k + 1} east leg", (ex, STAIR_E_Y - STAIR_W / 2, ex + WALK, ny + WALK), t["level"], "walk"))
        out.append((f"T{k + 1} north leg", (STAIR_N_X - STAIR_W / 2, ny, ex + WALK, ny + WALK), t["level"], "walk"))
        out.append((f"T{k + 1} east landing", (ex, STAIR_E_Y - STAIR_W / 2, t["X"] - STAIR_RUN, STAIR_E_Y + STAIR_W / 2),
                    t["level"], "walk"))
        out.append((f"T{k + 1} north landing", (STAIR_N_X - STAIR_W / 2, ny, STAIR_N_X + STAIR_W / 2, t["Y"] - STAIR_RUN),
                    t["level"], "walk"))
    out.append(("pool landing", LANDING, RIM_H, "walk"))
    return out


WALKS = walks()
PLINTH = (PAV[0] - PLINTH_HALF, PAV[1] - PLINTH_HALF, PAV[0] + PLINTH_HALF, PAV[1] + PLINTH_HALF)
MARU = (PAV[0] - MARU_HALF, PAV[1] - MARU_HALF, PAV[0] + MARU_HALF, PAV[1] + MARU_HALF)
PLINTH_Z = RIM_H                          # the plinth's top: the stones' and the rim's level
MARU_Z = PLINTH_Z + RISER


def exposed(k):
    """Terrace k's exposed top (minus the next terrace's footprint) and its wall zones."""
    t = TERRACES[k]
    reg = terrace_region(t)
    up = terrace_region(TERRACES[k + 1]) if k + 1 < len(TERRACES) else []
    tops = []
    for r in reg:
        tops += subtract(r, up)
    return tops


def wall_runs(k):
    """Terrace k's faces: (axis, lower a0..a1, upper a0..a1, face line, outward). axis 'y': a run along
    plan y on the face x = line; 'x': along x on y = line; outward (+1 or -1) points to the lower side.
    The east face owns both its corners; the north face and the south end butt its zone; the west end
    butts the north face's zone. The upper course stops LEDGE short where a ledge turns a corner."""
    t = TERRACES[k]
    X_, Y_, Ys, W_ = t["X"], t["Y"], t["Ys"], t["W"]
    return [
        ("y", (Ys, Y_), (Ys + LEDGE, Y_ - LEDGE), X_, 1),                 # east face
        ("x", (W_, X_ - ZONE), (W_ + LEDGE, X_ - ZONE), Y_, 1),           # north face
        ("x", (CORE[2], X_ - ZONE), (CORE[2], X_ - ZONE), Ys, -1),       # south end, from the core's east face
        ("y", (CORE[3], Y_ - ZONE), (CORE[3], Y_ - ZONE), W_, -1),       # west end, from the core's north face
    ]


def cut(segs, cuts):
    for c0, c1 in cuts:
        nxt = []
        for s0, s1 in segs:
            if c1 <= s0 or c0 >= s1:
                nxt.append((s0, s1))
            else:
                if c0 > s0:
                    nxt.append((s0, c0))
                if c1 < s1:
                    nxt.append((c1, s1))
        segs = nxt
    return segs


def courses():
    """Every stacked-stone block: (x0, y0, x1, y1, z0, z1, tone). Two courses per face, one riser each;
    the lower stands on the slab or the terrace below (a finish under its level)."""
    rng = random.Random(SEED + 1)
    blocks = []
    lo = 0
    for k, t in enumerate(TERRACES):
        for axis, low_run, up_run, c, out in wall_runs(k):
            cuts = []
            for s in STAIRS:
                r = s["rect"]
                if s["base"] == lo and axis == "y" and s["low"] == "E" and out == 1:
                    cuts.append((r[1] - CHEEK, r[3] + CHEEK))
                if s["base"] == lo and axis == "x" and s["low"] == "N" and out == 1 and abs(r[3] - c) < 1e-6:
                    cuts.append((r[0] - CHEEK, r[2] + CHEEK))
            for run, z0, z1, d0 in ((low_run, lo - FT, lo + RISER, 0), (up_run, lo + RISER, lo + 2 * RISER, LEDGE)):
                c0, c1 = sorted((c - out * d0, c - out * ZONE))
                for s0, s1 in cut([run], cuts):
                    a = s0
                    while a < s1 - 1e-6:
                        a1 = min(s1, a + rng.uniform(*STONE_BLOCK))
                        if s1 - a1 < STONE_BLOCK[0]:
                            a1 = s1
                        tone = rng.randint(-TONE["stone"], TONE["stone"])
                        if axis == "y":
                            blocks.append((c0, a, c1, a1, z0, z1, tone))
                        else:
                            blocks.append((a, c0, a1, c1, z0, z1, tone))
                        a = a1
        lo = t["level"]
    return blocks


COURSES = courses()


def cheeks():
    """Each flight's granite cheeks, stepped with its treads: (x0, y0, x1, y1, z0, z1)."""
    out = []
    for s in STAIRS:
        r, b = s["rect"], s["base"]
        for i in range(s["risers"]):
            if s["low"] == "E":
                a1 = r[2] - i * TREAD
                for y0, y1 in ((r[1] - CHEEK, r[1]), (r[3], r[3] + CHEEK)):
                    out.append((a1 - TREAD, y0, a1, y1, b - FT, b + (i + 1) * RISER))
            else:
                a1 = r[3] - i * TREAD
                for x0, x1 in ((r[0] - CHEEK, r[0]), (r[2], r[2] + CHEEK)):
                    out.append((x0, a1 - TREAD, x1, a1, b - FT, b + (i + 1) * RISER))
    return out


CHEEKS = cheeks()




def zone_rects(k):
    """Terrace k's wall-zone rects (where its courses stand), stairs included."""
    t = TERRACES[k]
    return [(t["X"] - ZONE, t["Ys"], t["X"], t["Y"]), (t["W"], t["Y"] - ZONE, t["X"], t["Y"]),
            (CORE[2], t["Ys"], t["X"], t["Ys"] + ZONE), (t["W"], CORE[3], t["W"] + ZONE, t["Y"])]


def pool_parts():
    x0, y0, x1, y1 = POOL
    basin = (x0 + RIM, y0 + RIM, x1 - RIM, y1 - RIM)
    water = subtract(basin, [PLINTH, LANDING])
    return basin, water


BASIN, WATER_RECTS = pool_parts()
# the rim's run: its centre line round the pool from the landing's east side back to its west side
RIM_RUN = [(LANDING[2], POOL[3] - RIM / 2), (POOL[2] - RIM / 2, POOL[3] - RIM / 2), (POOL[2] - RIM / 2, POOL[1] + RIM / 2),
           (POOL[0] + RIM / 2, POOL[1] + RIM / 2), (POOL[0] + RIM / 2, POOL[3] - RIM / 2), (LANDING[0], POOL[3] - RIM / 2)]


def stone_poly(st):
    c, s = math.cos(math.radians(st["yaw"])), math.sin(math.radians(st["yaw"]))
    out = []
    for u, v in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
        a, b = u * st["l"] / 2, v * st["w"] / 2
        out.append((st["c"][0] + a * c - b * s, st["c"][1] + a * s + b * c))
    return out


def seg_dist(p, a, b):
    ax, ay = b[0] - a[0], b[1] - a[1]
    t = max(0.0, min(1.0, ((p[0] - a[0]) * ax + (p[1] - a[1]) * ay) / (ax * ax + ay * ay)))
    return math.hypot(p[0] - a[0] - t * ax, p[1] - a[1] - t * ay)


def poly_dist(A, B):
    d = math.inf
    for P_, Q in ((A, B), (B, A)):
        for p in P_:
            for i in range(len(Q)):
                d = min(d, seg_dist(p, Q[i], Q[(i + 1) % len(Q)]))
    return d


def polys_overlap(A, B):
    """Two convex polygons overlap (or touch) unless an edge normal separates them by more than a hair."""
    for P_ in (A, B):
        for i in range(len(P_)):
            a, b = P_[i], P_[(i + 1) % len(P_)]
            n = (b[1] - a[1], a[0] - b[0])
            pa = [n[0] * p[0] + n[1] * p[1] for p in A]
            pb = [n[0] * p[0] + n[1] * p[1] for p in B]
            if max(pa) < min(pb) - 1e-6 or max(pb) < min(pa) - 1e-6:
                return False
    return True


def rect_poly(r):
    return [(r[0], r[1]), (r[2], r[1]), (r[2], r[3]), (r[0], r[3])]


def stones():
    """Stepping stones along a wandering line from the landing's south edge to the plinth's west face: each set
    STONE_CLEAR clear of the one before (pushed along the line until it is), the last sized to end STONE_CLEAR
    short of the plinth. The line leaves the landing and meets the plinth square to them."""
    rng = random.Random(SEED + 2)
    path = [(DOOR_MID, LANDING[1]), (DOOR_MID, LANDING[1] - 6), (DOOR_MID + 12, PAV[1] + 5),
            (DOOR_MID + 34, PAV[1] + 1), (PLINTH[0] - 6, PAV[1]), (PLINTH[0], PAV[1])]
    seg = [math.dist(path[i], path[i + 1]) for i in range(len(path) - 1)]
    total = sum(seg)

    def at(s):
        for i, L in enumerate(seg):
            if s <= L or i == len(seg) - 1:
                a, b = path[i], path[i + 1]
                t = s / L
                return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t,
                        math.degrees(math.atan2(b[1] - a[1], b[0] - a[0])))
            s -= L

    def make(s0, ln, wd, jit):
        x, y, yaw = at(s0 + ln / 2)
        return dict(c=(x, y), l=ln, w=wd, yaw=yaw + jit)
    out = []
    prev = rect_poly(LANDING)
    s0 = STONE_CLEAR
    while True:
        ln, wd = STONE_L + rng.uniform(-STONE_JIT, STONE_JIT), STONE_L + rng.uniform(-STONE_JIT, STONE_JIT)
        jit = rng.uniform(-STONE_YAW, STONE_YAW)
        last = total - s0 < 2 * ln + STONE_CLEAR
        if last:
            # the last stone fills to the plinth, square to it
            ln, jit = total - s0 - STONE_CLEAR, 0
        st = make(s0, ln, wd, jit)
        while not last and (poly_dist(stone_poly(st), prev) < STONE_CLEAR or polys_overlap(stone_poly(st), prev)):
            s0 += 0.05
            st = make(s0, ln, wd, jit)
        out.append(st)
        prev = stone_poly(st)
        s0 += st["l"] + STONE_CLEAR
        if s0 >= total - STONE_CLEAR - 1e-6:
            break
    return out


STONES = stones()


# ---------------------------------------------------------------- the deck's furniture
def towers_in_view():
    w = ((DECK[0] + DECK[2]) / 2, PLATE / 2)
    seen = []
    for t in CP["TOWERS"]:
        b = (math.degrees(math.atan2(t["c"][0] - w[0], t["c"][1] - w[1])) + 360) % 360
        off = (b - 270 + 180) % 360 - 180
        if abs(off) <= VIEW_ARC:
            seen.append((off, b, t))
    seen.sort(key=lambda s: s[0])
    return seen


VIEW = towers_in_view()
SCOPES = [dict(x=SCOPE_X, y=y) for y in SCOPE_Y]
PLATES = []
for (off, b, t), sc in zip(VIEW, SCOPES):
    ko, en = NAMES[t["design"]]
    PLATES.append(dict(x=SCOPE_X, y=sc["y"] - PLATE_SET, ko=ko, en=en, tower=t["name"], bearing=round(b)))
BENCHES = []
for i in range(0, len(SCOPE_Y), 3):
    for a, b in ((SCOPE_Y[i], SCOPE_Y[i + 1]), (SCOPE_Y[i + 1], SCOPE_Y[i + 2])):
        m = (a + b) / 2
        BENCHES.append(dict(rect=(DECK_BENCH_X - BENCH["d"] / 2, m - BENCH["len"] / 2, DECK_BENCH_X + BENCH["d"] / 2,
                                  m + BENCH["len"] / 2), facing="W", level=DECK_RISE))
# two benches on the garden walk's north edge, facing the pavilion across the pool
for x in (PAV[0] - 40, PAV[0] + 24):
    BENCHES.append(dict(rect=(x - BENCH["len"] / 2, GARDEN[3] - BENCH["d"], x + BENCH["len"] / 2, GARDEN[3]),
                        facing="S", level=0))


def bollards():
    s = BOLLARD["set"]
    g, a = GARDEN, AXIS
    pts = [(x, g[3] + s) for x in (48, 96, 144, 192)]
    pts += [(a[0] - s, (a[1] + a[3]) / 2), (a[2] + s, (a[1] + a[3]) / 2)]
    e = [w for w in WALKS if w[0] == "east walk"][0][1]
    pts += [(186, e[1] - s), (204, e[3] + s)]
    nw = [w for w in WALKS if w[0] == "north walk"][0][1]
    pts += [(nw[0] - s, (nw[1] + nw[3]) / 2)]
    p1 = PLATE - GUARD - PERIM_W
    pts += [(x, GUARD + PERIM_W + s) for x in (80, 160)]
    pts += [(p1 - s, y) for y in (60, 180)]
    pts += [(x, p1 - s) for x in (100, 180)]
    return pts


BOLLARDS = bollards()


# ---------------------------------------------------------------- beds (moss) by subtraction
def pave_pieces():
    """The walks as non-overlapping rects for the paving (each walk less the ones before it); the pool's
    landing is a solid stone block, not paving. Axis walk in granite, the rest in paving."""
    out, done = [], []
    for n, r, lv, kind in WALKS:
        if n == "pool landing":
            continue
        for p in subtract(r, done):
            out.append(dict(name=n, rect=rr(p), level=lv, axis=n == "axis walk"))
        done.append(r)
    return out


def floor_beds(pad=True):
    inner = (GUARD, GUARD, PLATE - GUARD, PLATE - GUARD)
    cuts = floor_obstacles(pad) + [col_cut(c) for c in COLS]
    return [(r, 0) for r in free_rects(inner, cuts)]


def free_rects(inner, cuts):
    """inner less the cuts as rects, merged up each column of the cuts' x lines first, then across: the pieces run
    the long way between the cuts instead of leaving thin strips along them."""
    xs = sorted({inner[0], inner[2]} | {v for c in cuts for v in (c[0], c[2]) if inner[0] < v < inner[2]})
    ys = sorted({inner[1], inner[3]} | {v for c in cuts for v in (c[1], c[3]) if inner[1] < v < inner[3]})
    cols = []
    for i in range(len(xs) - 1):
        runs, start = [], None
        for j in range(len(ys) - 1):
            cx, cy = (xs[i] + xs[i + 1]) / 2, (ys[j] + ys[j + 1]) / 2
            free = not any(c[0] < cx < c[2] and c[1] < cy < c[3] for c in cuts)
            if free and start is None:
                start = ys[j]
            if not free and start is not None:
                runs.append((start, ys[j]))
                start = None
        if start is not None:
            runs.append((start, ys[-1]))
        cols.append(runs)
    out, open_ = [], {}
    for i, runs in enumerate(cols):
        nxt = {}
        for r in runs:
            x0 = open_.pop(r, xs[i])
            nxt[r] = x0
        for r, x0 in open_.items():
            out.append((x0, r[0], xs[i], r[1]))
        open_ = nxt
    for r, x0 in open_.items():
        out.append((x0, r[0], xs[-1], r[1]))
    return sorted(out)


def terrace_beds():
    out = []
    for k, t in enumerate(TERRACES):
        cuts = zone_rects(k) + [w[1] for w in WALKS if w[2] == t["level"]] + [s["rect"] for s in STAIRS]
        cuts += [ch[:4] for ch in CHEEKS]
        for r in exposed(k):
            for b in subtract(r, cuts):
                out.append((b, t["level"]))
    return out


BEDS = floor_beds() + terrace_beds()
# The planting is laid on the beds with the service pad's ground counted as moss, then the pad clears what stands on
# it (planted()): the random draws see the same beds with or without the pad, so it moves no other plant.
PLANT_BEDS = floor_beds(pad=False) + terrace_beds()


def bodies():
    """Terrace fill: (rect, z0, z1), each terrace's footprint less its wall zones, its stairs and their
    cheeks, from the terrace below's top to a finish under its own level."""
    out = []
    lo = -FT
    for k, t in enumerate(TERRACES):
        cuts = zone_rects(k) + [s["rect"] for s in STAIRS] + [c[:4] for c in CHEEKS]
        for r in terrace_region(t):
            for p in subtract(r, cuts):
                out.append((p, lo, t["level"] - FT))
        lo = t["level"] - FT
    return out


BODIES = bodies()


def deck_pieces():
    return subtract(DECK, [col_square(c) for c in COLS])


def chord(c, x0, x1):
    """The column's (with its ring) y extent over the strip x0..x1, or None: the strips stop on its round."""
    dx = 0.0 if x0 <= c[0] <= x1 else min(abs(x0 - c[0]), abs(x1 - c[0]))
    if dx >= COL_CLEAR:
        return None
    h = math.sqrt(COL_CLEAR ** 2 - dx ** 2)
    return (c[1] - h, c[1] + h)


def strips(rect, step, cols, joint):
    """rect cut into strips `step` wide running along plan y, each stopping on the columns' rounds."""
    out = []
    x = rect[0]
    while x < rect[2] - 1e-6:
        x1 = min(rect[2], x + step)
        segs = [(rect[1], rect[3])]
        for c in cols:
            ch = chord(c, x, x1)
            if ch:
                segs = cut(segs, [ch])
        for a, b in segs:
            out.append((x, a, x1 - joint, b))
        x = x1
    return out


# the deck's boards stop on the columns' rounds (its frame on their squares, under the boards)
DECK_BOARDS = strips(DECK, DECK_BOARD, [c for c in COLS if overlaps(col_square(c), DECK)], JOINT)
# the floor beds round the other columns: moss strips filling each column's square up to its round
COLLAR_STEP = 1.0                         # collar strip width round a floor column
COLLARS = []
for _c in COLS:
    if not overlaps(col_square(_c), DECK):
        COLLARS += strips(col_cut(_c), COLLAR_STEP, [_c], 0)

# ---------------------------------------------------------------- planting
OBST_TRUNK = []                           # (x, y, r) circles placed so far, for spacing


def walk_rects_all():
    """What the planting keeps off (the service pad clears its own ground after: PLANT_BEDS)."""
    rs = [w[1] for w in WALKS if w[1] != SERVICE_PAD] + [s["rect"] for s in STAIRS] + [DECK, POOL, CORE, PLINTH]
    rs += [ch[:4] for ch in CHEEKS]
    rs += [b["rect"] for b in BENCHES]
    return rs


WALK_RECTS = walk_rects_all()


def clear_of(x, y, rad, others=True, margin=WALK_MARGIN):
    if not (GUARD + rad <= x <= PLATE - GUARD - rad and GUARD + rad <= y <= PLATE - GUARD - rad):
        return False
    for r in WALK_RECTS:
        if rect_circle_overlap(r, x, y, rad + margin):
            return False
    for c in COLS:
        if math.hypot(c[0] - x, c[1] - y) < COL_CLEAR + rad + margin:
            return False
    for b in BOLLARDS:
        if math.hypot(b[0] - x, b[1] - y) < rad + BOLLARD["w"]:
            return False
    if others:
        for o in OBST_TRUNK:
            if math.hypot(o[0] - x, o[1] - y) < o[2] + rad:
                return False
    return True


def bed_at(x, y):
    """The level of the planting's bed under (x, y), or None."""
    for r, lv in PLANT_BEDS:
        if r[0] <= x <= r[2] and r[1] <= y <= r[3]:
            return lv
    return None


def zone_of(x, y):
    if y > TERRACES[0]["Y"] or (x < TERRACES[0]["W"] and y > GARDEN[3]):
        return "bamboo"
    return "garden"


def pine(rng, x, y, base, uplit):
    h = rng.uniform(*PINE["h"])
    tr = rng.uniform(*PINE["trunk_r"])
    lean = (rng.uniform(-1, 1) * h * 0.08, rng.uniform(-1, 1) * h * 0.08)
    trunk = [(x, y, base)]
    for f in (0.35, 0.7, 1.0):
        bend = math.sin(f * math.pi) * 0.6
        trunk.append((x + lean[0] * f + lean[1] * bend * 0.3, y + lean[1] * f - lean[0] * bend * 0.3, base + h * f))
    n = rng.randint(*PINE["pads"])
    pads, branches = [], []
    for i in range(n):
        f = PINE["pad_min_z"] / h + (1 - PINE["pad_min_z"] / h) * (i / (n - 1))
        z = base + h * f
        # the trunk point at that height
        k = min(range(len(trunk) - 1), key=lambda j: abs((trunk[j][2] + trunk[j + 1][2]) / 2 - z))
        a, b = trunk[k], trunk[k + 1]
        t = (z - a[2]) / (b[2] - a[2]) if b[2] != a[2] else 0
        tp = (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, z)
        reach = (1 - f * 0.75) * PINE["canopy"] * rng.uniform(0.6, 1.0)
        ang = rng.uniform(0, 2 * math.pi) if i < n - 1 else 0
        if i == n - 1:
            reach = 0
        pr = PINE["pad_r"][1] - (PINE["pad_r"][1] - PINE["pad_r"][0]) * f + rng.uniform(-0.5, 0.5)
        px, py = tp[0] + math.cos(ang) * reach, tp[1] + math.sin(ang) * reach
        pz = z + rng.uniform(-0.5, 0.8)
        pads.append([r2(px), r2(py), r2(pz), r2(pr)])
        if reach > 0:
            branches.append([[r2(tp[0]), r2(tp[1]), r2(tp[2] - 0.6)], [r2(px), r2(py), r2(pz)]])
    return dict(x=x, y=y, base=base, trunk=[[r2(a) for a in p] for p in trunk], r=r2(tr), pads=pads,
                branches=branches, uplit=uplit, reach=max(math.hypot(p[0] - x, p[1] - y) + p[3] for p in pads))


maple = MP["maple"]


def canopy_clear(x, y, reach):
    """A canopy keeps off the columns and the core; it may hang over walks above head height."""
    for c in COLS:
        if math.hypot(c[0] - x, c[1] - y) < COL_CLEAR + reach:
            return False
    if rect_circle_overlap(CORE, x, y, reach):
        return False
    return GUARD + reach <= x <= PLATE - GUARD - reach and GUARD + reach <= y <= PLATE - GUARD - reach


def planting():
    rng = random.Random(SEED + 3)
    pines, maples, culms, leaves, azaleas, rocks = [], [], [], [], [], []
    for x, y, up in PINES:
        lv = bed_at(x, y)
        assert lv is not None, f"pine at {(x, y)} is not in a bed"
        for _ in range(50):
            p = pine(rng, x, y, lv, up)
            if canopy_clear(x, y, p["reach"]):
                break
        pines.append(p)
        OBST_TRUNK.append((x, y, 3))
    beds_garden = [(r, lv) for r, lv in PLANT_BEDS if zone_of((r[0] + r[2]) / 2, (r[1] + r[3]) / 2) == "garden"
                   and min(r[2] - r[0], r[3] - r[1]) >= 3]

    def sample(beds):
        u = rng.uniform(0, sum(area(r) for r, _ in beds))
        for r, lv in beds:
            u -= area(r)
            if u <= 0:
                return rng.uniform(r[0], r[2]), rng.uniform(r[1], r[3]), lv
        r, lv = beds[-1]
        return rng.uniform(r[0], r[2]), rng.uniform(r[1], r[3]), lv
    n_maple = N_MAPLES
    tries = 0
    while len(maples) < n_maple and tries < 4000:
        tries += 1
        x, y, lv = sample(beds_garden)
        if not clear_of(x, y, MAPLE_CLEAR):
            continue
        if any(math.hypot(x - p["x"], y - p["y"]) < 9 for p in pines + maples):
            continue
        m = maple(rng, x, y, lv, rng.random() < MAPLE["red"])
        if not canopy_clear(x, y, m["reach"]):
            continue
        maples.append(m)
        OBST_TRUNK.append((x, y, 2))
    # bamboo: clumps in the north strip and the west lane
    beds_b = [(r, lv) for r, lv in PLANT_BEDS if zone_of((r[0] + r[2]) / 2, (r[1] + r[3]) / 2) == "bamboo"
              and min(r[2] - r[0], r[3] - r[1]) >= 2]
    tries = 0
    while len(culms) < BAMBOO["culms"] and tries < 40000:
        tries += 1
        cx, cy, lv = sample(beds_b)
        for _ in range(8):
            x = cx + rng.uniform(-BAMBOO["clump"], BAMBOO["clump"])
            y = cy + rng.uniform(-BAMBOO["clump"], BAMBOO["clump"])
            r = rng.uniform(*BAMBOO["r"])
            if bed_at(x, y) is None or not clear_of(x, y, r, others=False, margin=0.3):
                continue
            if any(math.hypot(x - c["x"], y - c["y"]) < BAMBOO["gap"] for c in culms):
                continue
            if any(math.hypot(x - o[0], y - o[1]) < o[2] for o in OBST_TRUNK):
                continue
            h = rng.uniform(*BAMBOO["h"])
            culms.append(dict(x=r2(x), y=r2(y), base=lv, h=r2(h), r=r2(r), lean=[r2(rng.uniform(-1, 1)), r2(rng.uniform(-1, 1))]))
            if rng.random() < BAMBOO["leaf_share"]:
                s = rng.uniform(*BAMBOO["leaf"])
                culms[-1]["leaf"] = [r2(s), r2(rng.uniform(0, 90))]
                leaves.append(culms[-1])
            if len(culms) >= BAMBOO["culms"]:
                break
    # azaleas: on the terrace beds and the garden beds' edges
    beds_all = [(r, lv) for r, lv in PLANT_BEDS if min(r[2] - r[0], r[3] - r[1]) >= 2.5
                and zone_of((r[0] + r[2]) / 2, (r[1] + r[3]) / 2) == "garden"]
    tries = 0
    while len(azaleas) < AZALEA["n"] and tries < 20000:
        tries += 1
        x, y, lv = sample(beds_all)
        r = rng.uniform(*AZALEA["r"])
        if not clear_of(x, y, r, margin=0.2):
            continue
        if bed_at(x - r, y - r) != lv or bed_at(x + r, y + r) != lv:
            continue
        azaleas.append([r2(x), r2(y), lv, r2(r), r2(rng.uniform(*AZALEA["h"]))])
        OBST_TRUNK.append((x, y, r))
    # rocks: a cluster in the top terrace's moss garden, the rest in the beds
    t3 = [(r, lv) for r, lv in PLANT_BEDS if lv == TERRACES[-1]["level"] and area(r) > 200]
    tries = 0
    while len(rocks) < ROCK["n"] and tries < 20000:
        tries += 1
        x, y, lv = sample(t3 if len(rocks) < ROCK["n"] // 3 else beds_all)
        sx, sy = rng.uniform(*ROCK["s"]), rng.uniform(*ROCK["s"])
        rad = math.hypot(sx, sy) / 2
        if not clear_of(x, y, rad, margin=0.2):
            continue
        if bed_at(x - rad, y - rad) != lv or bed_at(x + rad, y + rad) != lv:
            continue
        rocks.append([r2(x), r2(y), lv, r2(sx), r2(sy), r2(rng.uniform(*ROCK["h"])), r2(rng.uniform(0, 90)),
                      rng.random() < ROCK["wedge"]])
        OBST_TRUNK.append((x, y, rad))
    return pines, maples, culms, leaves, azaleas, rocks


def planted(pines, maples, culms, azaleas, rocks):
    """The planting less what the service pad clears: each plant whose circle (a maple's trunk's, a culm's, a
    shrub's or a rock's), with the walks' margin, reaches the pad; and how many of each it cleared."""
    def off(x, y, rad):
        return not rect_circle_overlap(SERVICE_PAD, x, y, rad + WALK_MARGIN)
    assert all(off(p["x"], p["y"], p["r"]) for p in pines), "a feature pine stands on the service pad"
    kept = dict(maples=[m for m in maples if off(m["x"], m["y"], MAPLE_CLEAR)],
                culms=[c for c in culms if off(c["x"], c["y"], c["r"])],
                azaleas=[a for a in azaleas if off(a[0], a[1], a[3])],
                rocks=[k for k in rocks if off(k[0], k[1], math.hypot(k[3], k[4]) / 2)])
    laid = dict(maples=maples, culms=culms, azaleas=azaleas, rocks=rocks)
    return kept, {k: len(laid[k]) - len(v) for k, v in kept.items()}


_PLANTS = planting()
_KEPT, PAD_CLEARED = planted(_PLANTS[0], _PLANTS[1], _PLANTS[2], _PLANTS[4], _PLANTS[5])
PINE_LIST = _PLANTS[0]
MAPLE_LIST, CULMS, AZALEAS, ROCKS = _KEPT["maples"], _KEPT["culms"], _KEPT["azaleas"], _KEPT["rocks"]
LEAVES = [c for c in CULMS if "leaf" in c]
UPLIGHTS = []
for p in PINE_LIST:
    if p["uplit"]:
        # on the side of the trunk toward the deck (west), so the lit canopy faces the viewers
        UPLIGHTS.append((p["x"] + UPLIGHT["set"], p["y"], p["base"]) if p["x"] < DECK_X1 + 10
                        else (p["x"] - UPLIGHT["set"], p["y"], p["base"]))


# ======================================================================================
# checks
def report(ok, label):
    print(f"  {'PASS' if ok else 'FAIL'}  {label}")
    return ok


def features():
    """(name, rect) of every built footprint, for the overlap check."""
    out = [(f"walk {n}", r) for n, r, _, _ in WALKS]
    out += [(f"stair {s['name']}", s["rect"]) for s in STAIRS]
    out += [("course", b[:4]) for b in COURSES] + [("cheek", c[:4]) for c in CHEEKS]
    out += [("bed", r) for r, _ in BEDS] + [("deck", r) for r in deck_pieces()]
    out += [("collar", r) for r in COLLARS] + [("deck board", r) for r in DECK_BOARDS]
    out += [("pool", POOL), ("plinth", PLINTH), ("landing", LANDING)]
    out += [("bench", b["rect"]) for b in BENCHES]
    sc = SCOPE["base"] / 2
    out += [("telescope", (s["x"] - sc, s["y"] - sc, s["x"] + sc, s["y"] + sc)) for s in SCOPES]
    pw = PLATE_PANEL["w"] / 2
    out += [("plate", (p["x"] - pw, p["y"] - PLATE_PANEL["post"], p["x"] + pw, p["y"] + PLATE_PANEL["post"])) for p in PLATES]
    bw = BOLLARD["w"] / 2
    out += [("bollard", (x - bw, y - bw, x + bw, y + bw)) for x, y in BOLLARDS]
    for r, z0, z1 in BODIES:
        out.append(("terrace body", r))
    return out


def check_overlaps():
    print("\n1. nothing overlaps a column (with its brass ring) or the core")
    bad = []
    for n, r in features():
        for c in COLS:
            if rect_circle_overlap(r, c[0], c[1], COL_CLEAR):
                bad.append((n, r, "column", c))
        if overlaps(r, CORE) and not n.startswith("terrace body"):
            bad.append((n, r, "core", CORE))
    for p in PINE_LIST:
        for q in p["pads"]:
            for c in COLS:
                if math.hypot(q[0] - c[0], q[1] - c[1]) < q[3] + COL_CLEAR:
                    bad.append(("pine pad", q, "column", c))
            if rect_circle_overlap(CORE, q[0], q[1], q[3]):
                bad.append(("pine pad", q, "core", CORE))
    for m in MAPLE_LIST:
        if not canopy_clear(m["x"], m["y"], m["reach"]):
            bad.append(("maple canopy", (m["x"], m["y"]), "column or core", m["reach"]))
    for st in STONES:
        poly = stone_poly(st)
        for c in COLS:
            if min(seg_dist(c, poly[i], poly[(i + 1) % 4]) for i in range(4)) < COL_CLEAR:
                bad.append(("stone", st["c"], "column", c))
    for b in bad[:8]:
        print("    overlap:", b)
    ok = report(not bad, f"{len(features())} footprints, {len(PINE_LIST)} pines, {len(MAPLE_LIST)} maples clear")
    # walks and stairs keep off the stacked stone and the cheeks, and walks off each other's levels
    hard = [b[:4] for b in COURSES] + [c[:4] for c in CHEEKS]
    clash = [(n, r) for n, r, _, _ in WALKS if any(overlaps(r, h) for h in hard)]
    clash += [(s["name"], s["rect"]) for s in STAIRS if any(overlaps(s["rect"], h) for h in hard)]
    for n, r in clash[:6]:
        print(f"    on the stonework: {n} {r}")
    return ok & report(not clash, "no walk or stair stands on a retaining wall or a cheek")


def check_risers():
    print("\n2. one-stud risers")
    ok = all(abs(s["rect"][2] - s["rect"][0] if s["low"] in "EW" else s["rect"][3] - s["rect"][1]) - s["risers"] * TREAD
             < 1e-6 for s in STAIRS)
    ok = report(ok, f"every flight's run is its risers x {TREAD} ({len(STAIRS)} flights of {STAIRS[0]['risers']})")
    steps = [DECK_RISE, RIM_H, PLINTH_Z, MARU_Z - PLINTH_Z, TERRACE_RISE / 2]
    ok &= report(all(abs(s - RISER) < 1e-6 or abs(s % RISER) < 1e-6 for s in steps),
                 "the deck, rim, plinth, maru and every course rise in whole risers")
    return ok


# ---- grids (0.5 stud): walkable surfaces and their levels; every surface's height
G = 0.5
NG = int(PLATE / G) + 1
XS = np.arange(NG) * G
GX, GY = np.meshgrid(XS, XS, indexing="ij")


def in_rect(r):
    return (GX >= r[0] - 1e-9) & (GX <= r[2] + 1e-9) & (GY >= r[1] - 1e-9) & (GY <= r[3] + 1e-9)


def in_rect_open(r):
    return (GX > r[0] + 1e-9) & (GX < r[2] - 1e-9) & (GY > r[1] + 1e-9) & (GY < r[3] - 1e-9)


def stair_level(s):
    r = s["rect"]
    d = {"E": r[2] - GX, "W": GX - r[0], "N": r[3] - GY, "S": GY - r[1]}[s["low"]]
    return s["base"] + np.minimum(s["risers"], np.floor(d / TREAD + 1e-9) + 1) * RISER


def obstacles_mask():
    m = np.zeros((NG, NG), bool)
    for c in COLS:
        m |= np.hypot(GX - c[0], GY - c[1]) <= COL_CLEAR
    m |= in_rect_open(CORE)
    sc = SCOPE["base"] / 2
    for s in SCOPES:
        m |= in_rect((s["x"] - sc, s["y"] - sc, s["x"] + sc, s["y"] + sc))
    pw = PLATE_PANEL["w"] / 2
    for p in PLATES:
        m |= in_rect((p["x"] - pw, p["y"] - PLATE_PANEL["post"], p["x"] + pw, p["y"] + PLATE_PANEL["post"]))
    for b in BENCHES:
        m |= in_rect(b["rect"])
    bw = BOLLARD["w"] / 2
    for x, y in BOLLARDS:
        m |= in_rect((x - bw, y - bw, x + bw, y + bw))
    for x, y in posts():
        m |= np.hypot(GX - x, GY - y) <= POST_R
    # the railing's rails, grown by half a grid step: thinner than the step, they would fall between its points
    for b in railing_boxes():
        m |= in_rect((b[0] - G / 2, b[1] - G / 2, b[2] + G / 2, b[3] + G / 2))
    h = TEA["s"] / 2
    m |= in_rect((PAV[0] - h, PAV[1] - h, PAV[0] + h, PAV[1] + h))
    # the west floor cushion: it stands in the entry's line, so the walk to the maru meets it
    m |= in_rect(cushions()["W"])
    return m


def posts():
    o = MARU_HALF - POST_IN
    return [(PAV[0] + sx * o, PAV[1] + sy * o) for sx in (-1, 1) for sy in (-1, 1)]


def railing_runs():
    """The railing's centre line round the maru, open at the west entrance: one run of points."""
    e = MARU_HALF - POST_IN                # on the posts' centre line
    cx, cy = PAV
    g = RAILING["entry"] / 2
    return [[(cx - e, cy + g), (cx - e, cy + e), (cx + e, cy + e), (cx + e, cy - e), (cx - e, cy - e), (cx - e, cy - g)]]


def railing_boxes():
    """The railing's rails as plan rects: each run's centre line, its width across (the rails as the garden's plan lays them)."""
    out = []
    for seg in railing_runs():
        for a, b in zip(seg, seg[1:]):
            ox, oy = (RAILING["w"] / 2, 0) if a[0] == b[0] else (0, RAILING["w"] / 2)
            out.append((min(a[0], b[0]) - ox, min(a[1], b[1]) - oy, max(a[0], b[0]) + ox, max(a[1], b[1]) + oy))
    return out


def cushions():
    """The tea table's four floor cushions (the garden's plan lays them so): side -> rect, a gap off the table's edge."""
    off = TEA["s"] / 2 + CUSHION["gap"] + CUSHION["s"] / 2
    h = CUSHION["s"] / 2
    return {k: (PAV[0] + v[0] * off - h, PAV[1] + v[1] * off - h, PAV[0] + v[0] * off + h, PAV[1] + v[1] * off + h)
            for k, v in SIDES.items()}


def jeongja_route():
    """The tray server's way from the service door to the jeongja's tea table (decision 27): points
    dict(name, x, y, level, walk, face). walk is how the leg TO the point goes: True on the navmesh (over the walks and
    the deck the walkability check keeps reachable), False scripted point to point (the stepping stones onward: no
    walk crosses the water, and inside the railing the west cushion leaves the entry narrower than a body; as the B2B
    DJs' gap legs). face is the plan direction the body faces on that leg (absent: the way it goes)."""
    deck_x = DECK_X1 - WALK / 2            # the deck's east strip, a walk's half width in from its step
    walk_y = (GARDEN[1] + GARDEN[3]) / 2
    pts = [dict(name="service door", x=SERVICE_FRONT[0], y=SERVICE_FRONT[1], level=0, walk=True),
           dict(name="deck by the service door", x=deck_x, y=SERVICE_FRONT[1], level=DECK_RISE, walk=True),
           dict(name="deck at the garden walk", x=deck_x, y=walk_y, level=DECK_RISE, walk=True),
           dict(name="garden walk", x=DOOR_MID, y=walk_y, level=0, walk=True),
           dict(name="pool landing", x=DOOR_MID, y=(LANDING[1] + LANDING[3]) / 2, level=RIM_H, walk=True)]
    for k, st in enumerate(STONES):
        pts.append(dict(name=f"stone {k + 1}", x=st["c"][0], y=st["c"][1], level=RIM_H, walk=False))
    pts.append(dict(name="plinth", x=(PLINTH[0] + MARU[0]) / 2, y=PAV[1], level=PLINTH_Z, walk=False))
    # the entry: the lane between the west cushion and the entry's north end, at its narrowest (the cushion's west
    # face, just inside the railing's free end), sidestepping (facing north: a body's depth, not its width, across it)
    cu = cushions()
    rail_x = PAV[0] - (MARU_HALF - POST_IN)
    pts.append(dict(name="maru entry", x=cu["W"][0], y=(cu["W"][3] + PAV[1] + RAILING["entry"] / 2) / 2, level=MARU_Z,
                    walk=False, face=SIDES["N"]))
    # the stand: the middle of the clear square at the table's north-west corner, between the west and the north
    # cushions and the railing's inner faces, facing the table's centre
    x0, x1 = rail_x + RAILING["w"] / 2, cu["N"][0]
    y0, y1 = cu["W"][3], PAV[1] + (MARU_HALF - POST_IN) - RAILING["w"] / 2
    sx, sy = (x0 + x1) / 2, (y0 + y1) / 2
    d = math.hypot(PAV[0] - sx, PAV[1] - sy)
    pts.append(dict(name="tea table", x=sx, y=sy, level=MARU_Z, walk=False, face=((PAV[0] - sx) / d, (PAV[1] - sy) / d)))
    return pts


JEONGJA_ROUTE = jeongja_route()


def walk_grid():
    walk = np.zeros((NG, NG), bool)
    level = np.full((NG, NG), np.nan)
    need = np.zeros((NG, NG))
    for name, r, lv, kind in WALKS:
        m = in_rect(r)
        walk |= m
        level[m] = lv
        need[m] = np.maximum(need[m], MIN_WIDTH[kind] / 2)
    m = in_rect(DECK)
    walk |= m
    level[m] = DECK_RISE
    need[m] = MIN_WIDTH["walk"] / 2
    for s in STAIRS:
        m = in_rect(s["rect"])
        walk |= m
        level[m] = stair_level(s)[m]
        need[m] = MIN_WIDTH["stair"] / 2
    for r, lv in ((PLINTH, PLINTH_Z), (MARU, MARU_Z)):
        m = in_rect(r)
        walk |= m
        level[m] = lv
        need[m] = MIN_WIDTH["pavilion"] / 2
    # the plinth's own surface is its rim of stone round the maru
    blocked = ~walk | obstacles_mask()
    return walk, level, need, blocked


def clear_masks(blocked, radii):
    """For each radius r: points with no blocked point closer than r + G (the half-step of the grid),
    so a corridor exactly 2r wide passes and anything narrower fails."""
    out = {}
    for r in radii:
        reach = r + G
        k = int(math.ceil(reach / G))
        c = np.zeros_like(blocked)
        pad = np.pad(blocked, k, constant_values=True)
        for di in range(-k, k + 1):
            for dj in range(-k, k + 1):
                if math.hypot(di * G, dj * G) < reach - 1e-9:
                    c |= pad[k + di:k + di + NG, k + dj:k + dj + NG]
        out[r] = ~c
    return out


def idx(x, y):
    return int(round(x / G)), int(round(y / G))


def reached_in(seen, x, y, tol=1.5):
    """Whether the flood reached a grid point within tol of (x, y)."""
    i0, j0 = idx(x, y)
    k = int(tol / G)
    sub = seen[max(0, i0 - k):i0 + k + 1, max(0, j0 - k):j0 + k + 1]
    return bool(sub.any())


def check_walk():
    print("\n3. walkability (0.5-stud grid, exact clearance: walks 8, main stairs 12, the pavilion 4;"
          " steps of one riser only; stones checked as a chain)")
    walk, level, need, blocked = walk_grid()
    radii = sorted(set(MIN_WIDTH[k] / 2 for k in MIN_WIDTH))
    clear = clear_masks(blocked, radii)
    ok_cell = np.zeros_like(walk)
    for r in radii:
        ok_cell |= (need == r) & clear[r] & walk
    # the stones: each at least STONE_MIN across, consecutive ones at most STONE_GAP apart, the first
    # off the landing and the last against the plinth
    polys = [stone_poly(s) for s in STONES]
    gaps = [poly_dist(rect_poly(LANDING), polys[0])] + [poly_dist(polys[i], polys[i + 1]) for i in range(len(polys) - 1)]
    gaps += [poly_dist(polys[-1], rect_poly(PLINTH))]
    widths = [min(s["l"], s["w"]) for s in STONES]
    chain = [rect_poly(LANDING)] + polys + [rect_poly(PLINTH)]
    clash = [i for i in range(len(chain) - 1) if polys_overlap(chain[i], chain[i + 1])]
    for i in clash:
        print(f"    stones overlap: {i} and {i + 1} along the chain")
    ok = report(min(widths) >= STONE_MIN and max(gaps) <= STONE_GAP and not clash,
                f"{len(STONES)} stepping stones, narrowest {min(widths):.2f} (>= {STONE_MIN}), widest gap "
                f"{max(gaps):.2f} (<= {STONE_GAP}), none touching, landing to plinth")
    stones_ok = ok
    # flood fill
    seen = np.zeros_like(walk)
    door = (DOOR_MID, CORE[1])
    starts = [(i, j) for i in range(NG) for j in range(NG)
              if ok_cell[i, j] and math.hypot(i * G - door[0], j * G - door[1]) <= MIN_WIDTH["walk"] / 2 + 1]
    from collections import deque
    q = deque(starts)
    for s in starts:
        seen[s] = True
    land = in_rect(LANDING) & ok_cell
    plinth = in_rect(PLINTH) & ok_cell
    jumped = False
    while q:
        i, j = q.popleft()
        for di, dj in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            a, b = i + di, j + dj
            if 0 <= a < NG and 0 <= b < NG and ok_cell[a, b] and not seen[a, b] \
                    and abs(level[a, b] - level[i, j]) <= RISER + 1e-6:
                seen[a, b] = True
                q.append((a, b))
        if not q and not jumped and stones_ok and (seen & land).any():
            jumped = True
            for a, b in zip(*np.nonzero(plinth & ~seen)):
                seen[a, b] = True
                q.append((a, b))

    def reached(x, y, tol=1.5):
        return reached_in(seen, x, y, tol)
    # the jeongja at its entry on the plinth: inside the railing the west cushion leaves no 4-wide way (the route's
    # scripted legs go in: check 6)
    targets = [("jeongja entry (plinth)", MARU[0] - MIN_WIDTH["pavilion"] / 2, PAV[1])]
    targets += [("service door", *SERVICE_FRONT)]
    targets += [(f"jeongja route: {p['name']}", p["x"], p["y"]) for p in JEONGJA_ROUTE
                if p["walk"] and (p["x"], p["y"]) != SERVICE_FRONT]
    targets += [(f"telescope {k + 1}", s["x"] + SCOPE_SPOT, s["y"]) for k, s in enumerate(SCOPES)]
    for k, t in enumerate(TERRACES):
        for n, r, lv, kind in WALKS:
            if n.startswith(f"T{k + 1} ") and "landing" in n:
                targets.append((n, (r[0] + r[2]) / 2, (r[1] + r[3]) / 2))
    # a bench is reached when the walk's clearance comes within its half width of the bench's front
    near = MIN_WIDTH["walk"] / 2 + G
    targets += [(f"bench {k + 1}", b["rect"][0] if b["facing"] == "W" else (b["rect"][0] + b["rect"][2]) / 2,
                 (b["rect"][1] + b["rect"][3]) / 2 if b["facing"] == "W" else b["rect"][1], near)
                for k, b in enumerate(BENCHES)]
    bad = [t for t in targets if not reached(t[1], t[2], *(t[3:] or (1.5,)))]
    for t in bad:
        print(f"    UNREACHABLE {t[0]} at ({t[1]:.1f}, {t[2]:.1f})")
    ok &= report(not bad, f"from the lift lobby door: the jeongja's entry, the service door, the jeongja route's walked "
                          f"points, {len(SCOPES)} telescopes, every terrace top, {len(BENCHES)} benches "
                          f"({len(targets)} targets)")
    # the full perimeter walk, every 2 studs along its centre line (the deck's strip on the west)
    pts = []
    c0, c1 = GUARD + PERIM_W / 2, PLATE - GUARD - PERIM_W / 2
    for k in np.arange(DECK_X1, c1 + 1e-6, 2):
        pts += [(k, c0), (k, c1)]
    for k in np.arange(c0, c1 + 1e-6, 2):
        pts += [(c1, k), (GUARD + (COL_INSET - COL_CLEAR - GUARD) / 2, k)]
    miss = [p for p in pts if not reached(*p, tol=PERIM_W / 2)]
    for p in miss[:6]:
        print(f"    perimeter point not reached: ({p[0]:.1f}, {p[1]:.1f})")
    ok &= report(not miss, f"the full perimeter walk (and the deck's strip outside the west columns): {len(pts)} points")
    return ok, seen, ok_cell


def heightmap():
    """Every standing surface's level (NaN where there is none: the core, outside the plate)."""
    h = np.full((NG, NG), np.nan)
    inner = in_rect((GUARD, GUARD, PLATE - GUARD, PLATE - GUARD))
    for r, lv in BEDS:
        h[in_rect(r)] = lv
    for b in COURSES:
        m = in_rect(b[:4])
        h[m] = np.where(np.isnan(h[m]), b[5], np.maximum(h[m], b[5]))
    for c in CHEEKS:
        m = in_rect(c[:4])
        h[m] = np.where(np.isnan(h[m]), c[5], np.maximum(h[m], c[5]))
    for n, r, lv, kind in WALKS:
        h[in_rect(r)] = lv
    for s in STAIRS:
        m = in_rect(s["rect"])
        h[m] = stair_level(s)[m]
    h[in_rect(DECK)] = DECK_RISE
    h[in_rect(POOL)] = RIM_H
    h[in_rect(BASIN)] = 0
    h[in_rect(LANDING)] = RIM_H
    h[in_rect(PLINTH)] = PLINTH_Z
    h[in_rect(MARU)] = MARU_Z
    for r in COLLARS:
        h[in_rect(r)] = 0
    h[in_rect_open(CORE)] = np.nan
    for c in COLS:
        h[np.hypot(GX - c[0], GY - c[1]) < COL_CLEAR] = np.nan
    h[~inner] = np.nan
    return h


def check_drops():
    print("\n4. drops and guards")
    h = heightmap()
    worst = 0.0
    where = None
    for di, dj in ((1, 0), (0, 1)):
        a = h[:NG - di, :NG - dj]
        b = h[di:, dj:]
        d = np.abs(a - b)
        d = np.where(np.isnan(d), 0, d)
        k = np.unravel_index(np.argmax(d), d.shape)
        if d[k] > worst:
            worst, where = float(d[k]), (k[0] * G, k[1] * G)
    ok = report(worst < 2 * RISER - 1e-6, f"inside the guard no drop reaches {2 * RISER:g} (largest {worst:g}"
                                          + (f" at {where}" if worst >= 2 else "") + "): no inner guards needed")
    # every point inside the guard has a finished surface over the junction's bare deck (FT below the floor), but the
    # core and the columns (their round, and the collar strips' slivers within a strip's width of it)
    hole = np.isnan(h) & in_rect((GUARD, GUARD, PLATE - GUARD, PLATE - GUARD)) & ~in_rect_open(CORE)
    for c in COLS:
        hole &= np.hypot(GX - c[0], GY - c[1]) > COL_CLEAR + COLLAR_STEP
    ok &= report(not hole.any(), f"every point inside the guard has a finished surface ({int(hole.sum())} uncovered)")
    edge = np.concatenate([h[int(GUARD / G), :], h[-1 - int(GUARD / G), :], h[:, int(GUARD / G)], h[:, -1 - int(GUARD / G)]])
    top = np.nanmax(edge)
    ok &= report(GUARD_TOP - top >= GUARD_H - 1e-6,
                 f"the edge guard's rail stands {GUARD_TOP - top:g} over the highest surface beside it (>= {GUARD_H:g}),"
                 f" {GUARD_TOP:g} over the floor")
    return ok


def check_misc():
    print("\n5. counts and fits")
    ok = report(len(PLATES) == len(SCOPES) == N_SCOPES,
                f"{len(SCOPES)} telescopes facing the sunset corridor (bearing {SUN_BEARING:.0f}, up {SUN_ELEV:.1f});"
                f" {len(PLATES)} plates: " + ", ".join(f"{p['tower']} {p['bearing']}" for p in PLATES))
    roof_top = MARU_Z + POST_H + BEAMS["h"] + BEAMS["h2"] + sum(ROOF_RUN[k] * PAV_EAVE_HALF * ROOF_PITCH[k]
                                                                   for k in range(len(ROOF_RUN)))
    tallest = max(max(p["trunk"][-1][2], max(q[2] for q in p["pads"])) for p in PINE_LIST)
    tallest = max(tallest, max(c["base"] + c["h"] for c in CULMS))
    ok &= report(max(roof_top, tallest) < CEIL - Z,
                 f"the pavilion's roof top ({roof_top:.1f}) and the tallest plant ({tallest:.1f}) stay under the deck "
                 f"above ({CEIL - Z:.1f})")
    reach = TEA["s"] / 2 + CUSHION["gap"] + CUSHION["s"]
    rail_in = MARU_HALF - POST_IN - RAILING["w"] / 2
    ok &= report(reach < rail_in, f"the floor cushions reach {reach:g} from the jeongja's centre, inside the railing "
                                  f"({rail_in:g})")
    lights = len(BOLLARDS) + len(STAIRS) + 4 + len(UPLIGHTS)
    ok &= report(lights <= 32, f"{lights} lights: {len(BOLLARDS)} bollards, {len(STAIRS)} step lights, 4 lanterns, "
                               f"{len(UPLIGHTS)} uplights")
    c = PAD_CLEARED
    ok &= report(len(MAPLE_LIST) + c["maples"] == N_MAPLES and len(CULMS) + c["culms"] == BAMBOO["culms"]
                 and len(AZALEAS) + c["azaleas"] == AZALEA["n"] and len(ROCKS) + c["rocks"] == ROCK["n"],
                 f"planting placed: {len(PINE_LIST)} pines, {len(MAPLE_LIST)} maples "
                 f"({sum(m['red'] for m in MAPLE_LIST)} red), {len(CULMS)} culms, {len(AZALEAS)} azaleas, {len(ROCKS)} rocks"
                 " (the service pad cleared " + (", ".join(f"{v} {k}" for k, v in c.items() if v) or "none") + ")")
    return ok


def check_route(seen):
    print("\n6. the jeongja route (decision 27): navmesh legs on reached walks, scripted legs off the jeongja's furniture")
    r = JEONGJA_ROUTE
    ok = report(r[0]["walk"] and (r[0]["x"], r[0]["y"]) == SERVICE_FRONT and r[-1]["name"] == "tea table",
                f"{len(r)} points from the service door to the tea table: "
                f"{sum(p['walk'] for p in r) - 1} navmesh legs, {sum(not p['walk'] for p in r)} scripted")
    first = next(i for i, p in enumerate(r) if not p["walk"])
    ok &= report(all(not p["walk"] for p in r[first:]) and r[first]["name"] == "stone 1",
                 "navmesh to the pool landing, scripted from the first stepping stone on")
    miss = [p["name"] for p in r if p["walk"] and not reached_in(seen, p["x"], p["y"])]
    ok &= report(not miss, "every navmesh point on a reached walk" + (f" (not: {', '.join(miss)})" if miss else ""))
    # the scripted legs on the stones: each point on its own stone, the landing's point and the plinth's on theirs
    on = [point_in_poly((p["x"], p["y"]), stone_poly(st)) for p, st in zip(r[first:], STONES)]
    on.append(PLINTH[0] < r[first + len(STONES)]["x"] < MARU[0] and in_box(r[first - 1], LANDING))
    ok &= report(all(on), f"the {len(STONES)} stones' points on their stones, the landing's and the plinth's on theirs")
    # inside the pavilion: every scripted leg from the plinth on keeps its centre line off the railing, the posts,
    # the tea table and the cushions; how near it comes
    box = (PAV[0] - TEA["s"] / 2, PAV[1] - TEA["s"] / 2, PAV[0] + TEA["s"] / 2, PAV[1] + TEA["s"] / 2)
    things = [("railing", b) for b in railing_boxes()] + [("tea table", box)]
    things += [(f"{k} cushion", c) for k, c in cushions().items()]
    legs = []
    for a, b in zip(r[first + len(STONES):], r[first + len(STONES) + 1:]):
        seg = [(a["x"], a["y"]), (b["x"], b["y"])]
        near = [(0.0 if polys_overlap(seg, rect_poly(q)) else poly_dist(seg, rect_poly(q)), n) for n, q in things]
        near += [(max(0.0, min(seg_dist(c, *seg), seg_dist(c, seg[1], seg[0])) - POST_R), "post") for c in posts()]
        legs.append((b["name"], min(near)))
    for n, (d, what) in legs:
        print(f"    leg to {n}: {d:.2f} from the {what}")
    ok &= report(all(d > 0 for _, (d, _w) in legs), "the scripted legs inside the pavilion cross no railing, post, "
                                                    "table or cushion")
    st = r[-1]
    clear = min((math.hypot(max(q[0] - st["x"], 0, st["x"] - q[2]), max(q[1] - st["y"], 0, st["y"] - q[3])), n)
                for n, q in things)
    ok &= report(clear[0] > 0 and math.hypot(*st["face"]) > 0,
                 f"the stand at the tea table ({st['x']:.2f}, {st['y']:.2f}) clear of the cushions and the railing, "
                 f"{clear[0]:.2f} from the {clear[1]} at its nearest, facing the table's centre")
    return ok


def point_in_poly(p, poly):
    return polys_overlap([p], poly)


def in_box(p, r):
    return r[0] < p["x"] < r[2] and r[1] < p["y"] < r[3]


PAV_EAVE_HALF = MARU_HALF - POST_IN + POST_R + EAVE


def roof_rings():
    a = PAV_EAVE_HALF
    z = MARU_Z + POST_H + BEAMS["h"] + BEAMS["gap"] + BEAMS["h2"]
    rings = [[r2(a), r2(z)]]
    for run, pitch in zip(ROOF_RUN, ROOF_PITCH):
        d = run * PAV_EAVE_HALF
        a -= d
        z += d * pitch
        rings.append([r2(a), r2(z)])
    return rings


ROOF_RINGS = roof_rings()


# ======================================================================================
# drawing
SC = 4
MARGIN = 40


def X(x):
    return MARGIN + x * SC


def Y(y):
    return MARGIN + (PLATE - y) * SC


def R(r, **a):
    attrs = " ".join(f'{k.replace("_", "-")}="{v}"' for k, v in a.items())
    return (f'<rect x="{X(r[0]):.1f}" y="{Y(r[3]):.1f}" width="{(r[2] - r[0]) * SC:.1f}" '
            f'height="{(r[3] - r[1]) * SC:.1f}" {attrs}/>')


def T(x, y, s, size=11, **a):
    attrs = " ".join(f'{k.replace("_", "-")}="{v}"' for k, v in a.items())
    return f'<text x="{X(x):.1f}" y="{Y(y):.1f}" font-size="{size}" font-family="Helvetica" {attrs}>{s}</text>'


def svg(seen, ok_cell):
    W = PLATE * SC + 2 * MARGIN + 380
    H = PLATE * SC + 2 * MARGIN
    o = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}">',
         f'<rect width="{W}" height="{H}" fill="#f4f1ea"/>']
    o.append(R((0, 0, PLATE, PLATE), fill="#bdb6aa"))
    for r, lv in BEDS:
        shade = {0: "#7f9a62", 2: "#748f58", 4: "#69844f", 6: "#5e7946"}.get(lv, "#7f9a62")
        o.append(R(r, fill=shade))
    for r in COLLARS:
        o.append(R(r, fill="#7f9a62"))
    for b in COURSES:
        o.append(R(b[:4], fill="#b9ad98" if b[4] % 2 == 0 else "#cfc4ae", stroke="#8c8270", stroke_width="0.3"))
    for c in CHEEKS:
        o.append(R(c[:4], fill="#9d9a92"))
    for n, r, lv, kind in WALKS:
        o.append(R(r, fill="#ddd5c4", stroke="#a59c8a", stroke_width="0.5"))
    for s in STAIRS:
        r = s["rect"]
        o.append(R(r, fill="#cfcac0", stroke="#6f6a60", stroke_width="0.6"))
        for i in range(1, s["risers"]):
            if s["low"] == "E":
                x = r[2] - i * TREAD
                o.append(f'<line x1="{X(x)}" y1="{Y(r[1])}" x2="{X(x)}" y2="{Y(r[3])}" stroke="#6f6a60"/>')
            else:
                y = r[3] - i * TREAD
                o.append(f'<line x1="{X(r[0])}" y1="{Y(y)}" x2="{X(r[2])}" y2="{Y(y)}" stroke="#6f6a60"/>')
    for r in DECK_BOARDS:
        o.append(R(r, fill="#c9a77c"))
    o.append(R(POOL, fill="#3b3836"))
    o.append(R(BASIN, fill="#2c3a44"))
    o.append(R(LANDING, fill="#d8d0bf", stroke="#6f6a60", stroke_width="0.5"))
    o.append(R(PLINTH, fill="#d6cebd", stroke="#6f6a60"))
    o.append(R(MARU, fill="#b48c5e"))
    a = ROOF_RINGS[0][0]
    o.append(R((PAV[0] - a, PAV[1] - a, PAV[0] + a, PAV[1] + a), fill="none", stroke="#3a3632", stroke_width="1.2",
               stroke_dasharray="4,3"))
    for st in STONES:
        pts = " ".join(f"{X(p[0]):.1f},{Y(p[1]):.1f}" for p in stone_poly(st))
        o.append(f'<polygon points="{pts}" fill="#cbc3b2" stroke="#6f6a60" stroke-width="0.5"/>')
    o.append(R(CORE, fill="#8d8981"))
    o.append(T((CORE[0] + CORE[2]) / 2, (CORE[1] + CORE[3]) / 2, "CORE 181 lobby", 12, text_anchor="middle", fill="#fff"))
    for c in COLS:
        o.append(f'<circle cx="{X(c[0])}" cy="{Y(c[1])}" r="{COL_CLEAR * SC}" fill="#9a958c" stroke="#b5925a" stroke-width="1.2"/>')
    for c in CULMS:
        o.append(f'<circle cx="{X(c["x"]):.1f}" cy="{Y(c["y"]):.1f}" r="{max(1.2, c["r"] * SC)}" fill="#7e9a3c"/>')
    for z in AZALEAS:
        o.append(f'<circle cx="{X(z[0]):.1f}" cy="{Y(z[1]):.1f}" r="{z[3] * SC:.1f}" fill="#4d6b3a" opacity="0.9"/>')
    for k in ROCKS:
        o.append(f'<rect x="{X(k[0] - k[3] / 2):.1f}" y="{Y(k[1] + k[4] / 2):.1f}" width="{k[3] * SC:.1f}" height="{k[4] * SC:.1f}" '
                 f'transform="rotate({-k[6]} {X(k[0]):.1f} {Y(k[1]):.1f})" fill="#6c6a66"/>')
    for m in MAPLE_LIST:
        col = "#a3402a" if m["red"] else "#6f9a48"
        for c in m["clusters"]:
            o.append(f'<circle cx="{X(c[0]):.1f}" cy="{Y(c[1]):.1f}" r="{c[3] * SC * 0.55:.1f}" fill="{col}" opacity="0.55"/>')
        o.append(f'<circle cx="{X(m["x"]):.1f}" cy="{Y(m["y"]):.1f}" r="3" fill="#4b3d33"/>')
    for p in PINE_LIST:
        for q in p["pads"]:
            o.append(f'<circle cx="{X(q[0]):.1f}" cy="{Y(q[1]):.1f}" r="{q[3] * SC:.1f}" fill="#3f5a33" opacity="0.5" '
                     f'stroke="#2c4024" stroke-width="0.6"/>')
        o.append(f'<circle cx="{X(p["x"]):.1f}" cy="{Y(p["y"]):.1f}" r="4" fill="#4b3d33"/>')
    for b in BENCHES:
        o.append(R(b["rect"], fill="#a07c50", stroke="#4b3d33", stroke_width="0.6"))
    for s in SCOPES:
        o.append(f'<circle cx="{X(s["x"])}" cy="{Y(s["y"])}" r="{SCOPE["base"] * SC / 2}" fill="#b5925a"/>')
        e = (s["x"] + AIM[0] * 10, s["y"] + AIM[1] * 10)
        o.append(f'<line x1="{X(s["x"])}" y1="{Y(s["y"])}" x2="{X(e[0]):.1f}" y2="{Y(e[1]):.1f}" stroke="#b5925a" stroke-width="2"/>')
    for p in PLATES:
        o.append(T(p["x"] + 1.5, p["y"] - 0.6, f'{p["en"]} {p["bearing"]}', 8, fill="#222"))
    lit = [(x, y) for x, y in BOLLARDS] + [(u[0], u[1]) for u in UPLIGHTS]
    for x, y in lit:
        o.append(f'<circle cx="{X(x):.1f}" cy="{Y(y):.1f}" r="3" fill="#f2c060" stroke="#7a5a20"/>')
    for x, y in posts():
        o.append(f'<circle cx="{X(x):.1f}" cy="{Y(y):.1f}" r="{POST_R * SC:.1f}" fill="#4b3d33"/>')
    # the jeongja route: navmesh legs solid, scripted legs dashed
    for a, b in zip(JEONGJA_ROUTE, JEONGJA_ROUTE[1:]):
        o.append(f'<line x1="{X(a["x"]):.1f}" y1="{Y(a["y"]):.1f}" x2="{X(b["x"]):.1f}" y2="{Y(b["y"]):.1f}" stroke="#c03070" '
                 f'stroke-width="1.5"' + ('' if b["walk"] else ' stroke-dasharray="3,2"') + '/>')
    # guard
    o.append(f'<rect x="{X(0) + 1}" y="{Y(PLATE) + 1}" width="{PLATE * SC - 2}" height="{PLATE * SC - 2}" fill="none" '
             f'stroke="#b5925a" stroke-width="2.5"/>')
    # unreached walk cells (should be none on the paths)
    miss = ok_cell & ~seen
    ii, jj = np.nonzero(miss[::4, ::4])
    for i, j in zip(ii, jj):
        o.append(f'<circle cx="{X(i * 4 * G):.1f}" cy="{Y(j * 4 * G):.1f}" r="1.5" fill="#d02020"/>')
    # labels
    for t_, (x, y) in [("observation deck +1", (DECK[0] + 3, 110)), ("reflecting pool", (60, 40)),
                       ("jeongja", (PAV[0] - 6, PAV[1] - 2)), ("T1 +2", (160, 120)), ("T2 +4", (136, 126)),
                       ("T3 +6", (104, 132)), ("bamboo grove", (130, 220)), ("garden walk", (150, 87)),
                       ("axis", (64, 104))]:
        o.append(T(x, y, t_, 11, fill="#111", font_weight="bold"))
    lx = PLATE * SC + 2 * MARGIN
    lines = ["SKY GARDEN 181 (JunctionAbove)", f"floor plan z {Z:g} (slab {SLAB:g}); deck above {CEIL:g}",
             "levels over the floor: deck +1, rim and stones +1,", "plinth +1, maru +2, terraces +2 +4 +6",
             f"walks {WALK}, stairs {STAIR_W}, stones {STONE_MIN} (gap <= {STONE_GAP})",
             f"guard: glass, brass rail {GUARD_TOP:g} over the floor",
             f"{len(SCOPES)} telescopes toward bearing {SUN_BEARING:.0f}",
             f"{len(PINE_LIST)} pines, {len(MAPLE_LIST)} maples, {len(CULMS)} bamboo culms,",
             f"{len(AZALEAS)} azaleas, {len(ROCKS)} rocks",
             f"lights: {len(BOLLARDS)} bollards, {len(STAIRS)} step, 4 lanterns, {len(UPLIGHTS)} uplights",
             "red dots: walk cells not reached (none expected", "off the 8-wide clearance)",
             "magenta: the jeongja route from the service door", "(solid navmesh, dashed scripted)"]
    for k, s in enumerate(lines):
        s = s.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")
        o.append(f'<text x="{lx}" y="{MARGIN + 20 + k * 20}" font-size="14" font-family="Helvetica">{s}</text>')
    o.append("</svg>")
    return "\n".join(o)


# ======================================================================================
# export
def lua(v, ind=1):
    if isinstance(v, dict):
        pad = "\t" * (ind + 1)

        def key(k):
            return k if re.fullmatch(r"[A-Za-z_][A-Za-z0-9_]*", k) else f'["{k}"]'
        return "{\n" + "".join(f"{pad}{key(k)} = {lua(x, ind + 1)},\n" for k, x in v.items()) + "\t" * ind + "}"
    if isinstance(v, (list, tuple)):
        return "{" + ", ".join(lua(x, ind) for x in v) + "}"
    if isinstance(v, float):
        v = round(v, 4)
        return repr(int(v)) if v == int(v) else repr(v)
    if isinstance(v, (bool, np.bool_)):
        return "true" if v else "false"
    return CP["lua"](v, ind)


def export_luau(path_out):
    data = dict(
        Z=Z, SLAB=SLAB, CEIL=CEIL, FT=FT, RISER=RISER, TREAD=TREAD, SEED=SEED, CHUNK=CHUNK,
        CORE181=dict(service=SVC_DOOR, fire=FIRE_DOOR, seed=SEED + 4),
        GUARD=dict(rect=[0, 0, PLATE, PLATE], shoe=GUARD, glass=GUARD_GLASS, rail=GUARD_RAIL, rail_h=GUARD_RAIL_H,
                   top=GUARD_TOP, shoe_top=DECK_RISE),
        DECK=dict(rect=rr(DECK), rise=DECK_RISE, board_t=DECK_BOARD_T, nosing=DECK_NOSING,
                  frames=[rr(r) for r in deck_pieces()], boards=[rr(r) for r in DECK_BOARDS]),
        PAVING=dict(grid=PAVE_GRID, pieces=pave_pieces()),
        STAIRS=[dict(name=s["name"], rect=rr(s["rect"]), low=s["low"], base=s["base"], risers=s["risers"]) for s in STAIRS],
        STEP_LIGHT=STEP_LIGHT,
        BODIES=[dict(rect=rr(r), z0=r2(z0), z1=r2(z1)) for r, z0, z1 in BODIES],
        COURSES=[rr(b[:6]) + [b[6]] for b in COURSES],
        CHEEKS=[rr(c) for c in CHEEKS],
        BEDS=[rr(r) + [lv] for r, lv in BEDS] + [rr(r) + [0] for r in COLLARS],
        POOL=dict(rect=rr(POOL), rim=RIM, rim_h=RIM_H, rim_run=[rr(p) for p in RIM_RUN], basin=rr(BASIN),
                  water=[rr(r) for r in WATER_RECTS], water_z=WATER, landing=rr(LANDING)),
        STONES=[dict(c=rr(s["c"]), l=r2(s["l"]), w=r2(s["w"]), yaw=r2(s["yaw"])) for s in STONES],
        PAVILION=dict(c=list(PAV), plinth=rr(PLINTH), plinth_z=PLINTH_Z, maru=rr(MARU), maru_z=MARU_Z,
                      maru_board=MARU_BOARD, posts=[rr(p) for p in posts()], post_r=POST_R, post_h=POST_H,
                      beams=BEAMS, roof=ROOF, rings=ROOF_RINGS, railing=RAILING,
                      rail_run=[rr(p) for p in railing_runs()[0]], lantern=LANTERN, cushion=CUSHION, tea=TEA,
                      plinth_tile=PAVING / 2, sides={k: list(v) for k, v in SIDES.items()}, tablet=TABLET),
        JEONGJA_ROUTE=[{k: (r2(v) if isinstance(v, float) else rr(v) if isinstance(v, tuple) else v)
                        for k, v in p.items()} for p in JEONGJA_ROUTE],
        SCOPE=SCOPE, AIM=[r2(a) for a in AIM], SCOPES=[rr((s["x"], s["y"])) for s in SCOPES],
        PLATE_PANEL=PLATE_PANEL, PLATES=[dict(x=r2(p["x"]), y=r2(p["y"]), ko=p["ko"], en=p["en"]) for p in PLATES],
        BENCH=BENCH, BENCHES=[dict(rect=rr(b["rect"]), facing=b["facing"], level=b["level"]) for b in BENCHES],
        BOLLARD=BOLLARD, BOLLARDS=[rr(b) for b in BOLLARDS], UPLIGHT=UPLIGHT, UPLIGHTS=[rr(u) for u in UPLIGHTS],
        TONE=TONE,
        PINES=[dict(trunk=p["trunk"], r=p["r"], pads=p["pads"], branches=p["branches"]) for p in PINE_LIST],
        PINE=dict(pad_h=PINE["pad_h"], pad_top=PINE["pad_top"], pad_mid=PINE["pad_mid"], branch_r=PINE["branch_r"]),
        BAMBOO=dict(lean=BAMBOO["lean"], leaf_h=BAMBOO["leaf_h"], leaf_drop=BAMBOO["leaf_drop"], node=BAMBOO["node"], node_r=BAMBOO["node_r"],
                    node_h=BAMBOO["node_h"]),
        MAPLES=[MP["export"](m) for m in MAPLE_LIST],
        CULMS=[[c["x"], c["y"], c["base"], c["h"], c["r"], c["lean"][0], c["lean"][1]] + c.get("leaf", [0, 0])
               for c in sorted(CULMS, key=lambda c: (c["x"] + c["y"]))],
        AZALEA=dict(top=AZALEA["top"]), AZALEAS=AZALEAS,
        ROCKS=[k[:7] + [bool(k[7])] for k in ROCKS],
    )
    lines = ["-- Generated by studio/context/skygarden_plan.py (the source of truth for the Sky Garden on",
             "-- JunctionAbove, floor 181; it prints the checks and draws the plan). Do not edit; change the",
             "-- script and re-export. Units: studs. Plan frame: x east, y north on Dalbit's plate; every height",
             "-- below Z is a level above the garden's finished floor (plan z = Z + level). Rects are",
             "-- {x0, y0, x1, y1}. COURSES rows: x0, y0, x1, y1, z0, z1, tone; CHEEKS rows: x0, y0, x1, y1, z0, z1;",
             "-- BEDS rows: x0, y0, x1, y1, level; CULMS rows: x, y, base, height, radius, lean x, lean y, leaf size",
             "-- (0: none), leaf yaw; AZALEAS rows: x, y, base, radius, height; ROCKS rows: x, y,",
             "-- base, sx, sy, height, yaw, wedge. A stair's `low` is the side of its low end. JEONGJA_ROUTE: the tray",
             "-- server's points from the service door to the tea table (JeongjaRoute.luau); walk: the leg to the point",
             "-- goes on the navmesh (true) or scripted (false); face: the plan direction faced on that leg.",
             "return {"]
    lines += [f"\t{k} = {lua(v)}," for k, v in data.items()]
    lines.append("}")
    Path(path_out).write_text("\n".join(lines) + "\n", encoding="utf-8")
    return Path(path_out).stat().st_size


def estimate():
    pav = 4 * 6 + 4 * len(ROOF_RINGS) * 3 + 4 * 30 + 80 + 40
    return {"paving and beds": len(BEDS) + len(COLLARS) + 1000, "deck": len(DECK_BOARDS) + len(deck_pieces()) + 1,
            "stairs and cheeks": len(STAIRS) * 2 + len(CHEEKS), "stacked stone": len(COURSES),
            "pool and stones": len(STONES) + 30, "pavilion": pav,
            "observatory": len(SCOPES) * 8 + len(PLATES) * 2 + len(BENCHES) * 8,
            "pines": sum(3 + 3 * len(p["pads"]) + len(p["branches"]) for p in PINE_LIST),
            "maples": sum(2 + len(m["leaves"]) + len(m["branches"]) for m in MAPLE_LIST),
            "bamboo": sum(1 + int((c["h"] - 1e-9) // BAMBOO["node"]) for c in CULMS) + len(LEAVES),
            "azaleas and rocks": 2 * len(AZALEAS) + len(ROCKS),
            "lights": 3 * len(BOLLARDS) + len(STAIRS) + len(UPLIGHTS)}


def main():
    print(f"sky garden plan: floor z {Z:g} (slab {SLAB:g} + finish {FT:g}), deck above at {CEIL:g} "
          f"({CEIL - Z:g} clear); plate {PLATE:g}; deck x {DECK[0]:g}-{DECK[2]:g} at +{DECK_RISE:g}; "
          f"perimeter walk {PERIM_W:g}")
    print("terraces: " + "; ".join(f"T{k + 1} +{t['level']:g} X {t['X']} Y {t['Y']} Ys {t['Ys']:g} W {t['W']:g}"
                                   for k, t in enumerate(TERRACES)))
    ok = True
    ok &= check_overlaps()
    ok &= check_risers()
    good, seen, ok_cell = check_walk()
    ok &= good
    ok &= check_drops()
    ok &= check_misc()
    ok &= check_route(seen)
    est = estimate()
    print("\nparts (method: plan item counts x per-item costs; the offline build count is the real one):")
    for k, v in est.items():
        print(f"    {k:22} {v:6d}")
    print(f"    {'total':22} {sum(est.values()):6d}   (budget about 10,000)")
    print("\nchecks", "PASS" if ok else "FAIL")
    for arg in sys.argv[1:]:
        if arg.endswith(".svg"):
            Path(arg).write_text(svg(seen, ok_cell), encoding="utf-8")
        elif arg.endswith(".luau"):
            print(f"wrote {arg} ({export_luau(arg)} bytes)")
    return ok


if __name__ == "__main__":
    sys.exit(0 if main() else 1)
