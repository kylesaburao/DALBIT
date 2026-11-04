#!/usr/bin/env python3
"""The towers' sky floors' values (brief 42, s4): the sources, house values, decisions and names of
seoul_towers_sky.py (its header says what they build); seoul_towers_sky re-exports every one, so SKY.<NAME> reads them.
FRAME (seoul_towers_frame) and SG (skygarden_plan) are run once here and only read.
The suite: python3 studio/context/tests/seoul_towers_sky_test.py
"""
import re
import runpy
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(HERE.parent / "gates"))
import seoul_rows as SR  # noqa: E402
import seoul_towers as ST  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402
from kit_source import kit_text  # noqa: E402
import seoul_towers_layout as LY  # noqa: E402
import seoul_towers_sky_view as SV  # noqa: E402

FRAME = runpy.run_path(str(HERE / "seoul_towers_frame.py"), run_name="notmain")
SG = runpy.run_path(str(HERE / "skygarden_plan.py"), run_name="notmain")   # the Sky Garden's guard, scopes, benches
RP = LY.RP                                                           # Moonlight's plan values
CP = ST.CP
_KIT = kit_text()


def _kit_line(pattern, what):
    m = re.search(pattern, _KIT, re.M)
    if m is None:
        raise ValueError("seoul_towers_sky: Kit has no %s" % what)
    return m.group(1)


# ---------------------------------------------------------------------------------------------------- house values
FLOOR, LOBBY_TOP = ST.FLOOR, ST.LOBBY_TOP
GLASS_IN, GLASS_T = ST.TIER["glass_in"], ST.KIT_GLASS_T   # the facade's glass: its plane in from the outline, its t
SET = ST.SET
SLAB_T = ST.ROOF_SLAB_T                     # the towers' slab (the galleries' roof, the lobby's ceiling)
MULLION_W, MULLION_D, MULLION_PITCH = ST.MULLION_W, ST.MULLION_D, ST.MULLION_PITCH
BRASS_LINE, BRASS_LINE_D = ST.BRASS_LINE, ST.BRASS_LINE_D
GLOW_W, DIFFUSER_T = ST.GLOW_W, ST.DIFFUSER_T
CLEAR_PRIMARY, CLEAR_AISLE, AVATAR_H = RP["CLEAR_PRIMARY"], RP["CLEAR_AISLE"], RP["AVATAR_H"]
COUNTER_Z, BAR_SEAT_Z, FOOTREST_Z = RP["COUNTER_Z"], RP["BAR_SEAT_Z"], RP["FOOTREST_Z"]
BAR_DEPTH, BACK_BAR_D, BAR_STOOL_SET = RP["BAR_DEPTH"], RP["BACK_BAR_D"], RP["BAR_STOOL_SET"]
STOOL_HALF, STOOL_PITCH, DOOR_H = RP["STOOL_HALF"], RP["STOOL_PITCH"], RP["DOOR_H"]
SEAT_Z, SEAT_PITCH = RP["SEAT_Z"], RP["SEAT_PITCH"]
CHAIR_W, CHAIR_DEPTH, CHAIR_GAP = RP["CHAIR_W"], RP["CHAIR_DEPTH"], RP["CHAIR_GAP"]
TABLE_HALF, TABLE_H = LY.TABLE_HALF, LY.TABLE_H   # the lobby's lounge groups' low table
BACK_TOP_LOUNGE, BACK_T = LY.BACK_TOP, LY.BACK_T   # a lounge chair's back: the house's lounge sofas'
CORE_WALL = LY.CORE_WALL
AGENT_R = LY.AGENT_R
RECESS = ST.kit_scalar("RECESS")
SEAT_T = ST.kit_scalar("SEAT_T")
KICK_H, KICK_D = ST.kit_scalar("KICK_H"), ST.kit_scalar("KICK_D")
BAR_OVERHANG = ST.kit_scalar("BAR_OVERHANG")
SHELF_D, SHELF_T = ST.kit_scalar("WALL_SHELF_D"), ST.kit_scalar("WALL_SHELF_T")
SHELF_STEP = ST.kit_scalar("WALL_SHELF_STEP")
CUSHION_H = ST.kit_scalar("STOOL_CUSHION_H")
POST_FOOT_R = ST.kit_scalar("STOOL_POST_FOOT_R")
SWIVEL_R, SWIVEL_T = ST.kit_scalar("SWIVEL_R"), ST.kit_scalar("SWIVEL_T")
FOOTRING_IN, FOOTRING_R = ST.kit_scalar("FOOTRING_IN"), ST.kit_scalar("FOOTRING_R")
ROD = ST.kit_scalar("ROD")                                      # Kit.Detail.FOOT_RAIL = Kit.Detail.ROD
TABLET_INSET = float(_kit_line(r"^Kit\.Detail\.HOST_TABLET_W = ([\d.]+)", "Kit.Detail.HOST_TABLET_W"))

# The Sky Garden's observatory and edge (skygarden_plan.py), read, not retyped.
SHOE, SHOE_H = SG["GUARD"], SG["DECK_RISE"]          # the stone shoe: a riser wide and tall (the garden's shoe_top)
GUARD_GLASS, GUARD_RAIL, GUARD_RAIL_H = SG["GUARD_GLASS"], SG["GUARD_RAIL"], SG["GUARD_RAIL_H"]
GUARD_H = SG["GUARD_H"]                               # Plan.BALUSTRADE_H: the rail's top over the floor
BENCH = SG["BENCH"]
SCOPE, SCOPE_SPOT, PLATE_SET, PLATE_PANEL = SV.SCOPE, SV.SCOPE_SPOT, SV.PLATE_SET, SV.PLATE_PANEL   # the view's
SCOPE_GAP, NAME_JOIN = SV.SCOPE_GAP, SV.NAME_JOIN
# Moonlight's lounge sofa group (Plan LOUNGE_*), read, not retyped: a sofa's depth, its front to the low table and the
# table's side; a sofa's back top is BACK_TOP_LOUNGE (Plan.LOUNGE_SOFA_H)
SOFA_D = RP["LOUNGE_SOFA_X"][0][1] - RP["LOUNGE_SOFA_X"][0][0]
SOFA_GAP = RP["LOUNGE_TABLE_X"][0] - RP["LOUNGE_SOFA_X"][0][1]
SOFA_TABLE = RP["LOUNGE_TABLE_X"][1] - RP["LOUNGE_TABLE_X"][0]

# ---------------------------------------------------------------------------------------------------- decisions
LEVEL_M = dict(Needle=800.0, Gust=850.0, SkyGate=750.0)   # archive towers: answers 52, 10 (d2's settlement) and 53
DESIGN_LEVEL_M = dict(Needle=800.0, Gust=850.0, SkyGate=700.0)   # design towers: answers 52, 10 and 84
STOREYS = 2                 # the room's height in floors: floor-to-ceiling glass over two storeys, for the view
BAND_H = STOREYS * FLOOR    # the clear band's height (a single-storey room is STOREYS = 1)
FLOOR_IN = GLASS_IN + GLASS_T + SET         # the floor and ceiling stop the coplanar set inside the glass's inner face
GUARD_SET = SHOE            # floor between the glass and the guard's shoe: a shoe's width, so the guard stands free
BAR_STOOLS = 3              # a small bar (answer 27): its stools where the face has room for them and an aisle behind
MIN_STOOLS = 2              # a bar's fewest stools
BAR_END = STOOL_HALF        # the counter past the outer stools' centres, each end: a stool's half
BACK_D = BACK_BAR_D / 2     # the back bar: a slim cabinet, half the house's back bar deep (shelves above it)
STAFF_W = CLEAR_AISLE / 2   # the staff lane behind the counter where the face allows (one server; no staff runtime)
BACK_TOP = DOOR_H           # the back bar's panel and canopy top: a door's height (as Moonlight's back bars)
SHELVES = 2                 # oak shelves on the back bar's panel, SHELF_STEP apart from COUNTER_Z + SHELF_STEP
BENCHES = 2                 # garden benches per floor, facing the view
# Answer 79, the roomier design floors: a bar of DESIGN_STOOLS (fewest, most), SOFA_GROUPS lounge sofa groups (fewest,
# most) and DESIGN_BENCHES benches, each as many as fit
DESIGN_STOOLS = (6, 8)
SOFA_GROUPS = (2, 3)
DESIGN_BENCHES = 4
SOFA_SEATS = 2              # sitters per sofa: a two-seat sofa each side of the group's low table, one Seat each
SOFA_LEN = SOFA_SEATS * SEAT_PITCH
FLOAT_GAP = CLEAR_AISLE / 2  # floor round a floating group where no one needs to pass: half an aisle at least
PLACE_STEP = 0.5            # the furniture search's step along a face
POD_LEN_SET = SET           # the pod's ends stop the coplanar set inside the frame's box
POD_GLASS_IN = SET + MULLION_D / 2   # the pod's glass line: its mullions' outer faces the coplanar set in from the slab
CEIL_BOARD = SHELF_T        # the pod's oak ceiling board under its concrete roof slab
SKY_BUDGET = 1500           # the brief's parts per sky floor, about
BAR_KEY, LOUNGE_KEY = "SkyBar", "SkyLounge"   # d2's settlement: SkyBar keys per tower (+ the tower's key)
TOL = 0.05
STAND_Z = LY.STAND_Z

# ---------------------------------------------------------------------------------------------------- names
P = SR.FINISH_PALETTE
FIN_GLASS, FIN_STAINLESS, FIN_BRASS = P + "Glass", P + "Stainless", P + "Brass"
FIN_STONE, FIN_BLACKSTONE, FIN_CONCRETE, FIN_OAK = P + "Stone", P + "BlackStone", P + "Concrete", P + "Oak"
FIN_WALNUT, FIN_GLOW, FIN_INVISIBLE = P + "Walnut", P + "Glow", P + "Invisible"
FIN_LINEN, FIN_LEATHER = P + "OatmealLinen", P + "CognacLeather"
LIGHT_BACK_BAR = SR.LIGHT_KIT + "BackBar"
LIGHT_LED = SR.LIGHT_KIT + "Led"
FACE_BOTTOM = "Bottom"
M_SKY = LY.FLOOR_SKY                  # the model's name is the Lifts floor key: SkyFloor
M_SHELL, M_GLAZING = LY.M_SHELL, LY.M_GLAZING
M_CORE, M_DECK, M_BAR, M_LOUNGE = LY.M_CORE, "Deck", "Bar", "Lounge"
N_COUNTER_TOP = "CounterTop"                # Moonlight's bars' top (Build's lowerBar finds it by this name)
N = dict(floor="SkyFloorSlab", ceiling="SkyCeiling", inlay="SkyInlay", shoe="GuardShoe", guard="GuardGlass",
         rail="GuardRail", bench_leg="BenchLeg", bench_slat="BenchSlat", seat="Seat", back_bar="BackBar",
         shelf="BackBarShelf", canopy="BackBarCanopy", front="BarFront", kick="BarKick", edge="BarEdge",
         under="BarUnderGlow", rail_bar="FootRail", rail_post="FootRailPost", stool="Stool", table="LoungeTable",
         chair="LoungeChair", sofa="LoungeSofa", pod_wall="PodGlass", mullion="PodMullion",
         fascia="PodFascia", landing="PodLanding", door_head="PodDoorHead")
KIND_ENVELOPE, KIND_POD, KIND_ROOM = "envelope", "pod", "room"
# A design tower's floor (answers 82, 10, 84): NEEDLE's in its crown's clear-glass room (seoul_towers_crown.needle_room),
# GUST's in its loft (clear band), SKY GATE's in the crown's glass pod on the opening's deck (seoul_towers_crown.
# sky_gate_pod) with its lift lobby in the crown's body, through the far face's door (sky_gate_door)
DESIGN_KIND = dict(Needle=KIND_ROOM, Gust=KIND_ENVELOPE, SkyGate=KIND_POD)
DESIGN_BUILT = (KIND_ROOM, KIND_ENVELOPE, KIND_POD)   # the design kinds built here
SKIP_NOTE = "NOTE %s: %s's design %s floor is not built (its kind isn't in DESIGN_BUILT)"
# a design pod's walls by name: each wall's inward normal (the wall on the pod's north side faces south, and so on)
WALL_NORMALS = dict(north=(0.0, -1.0), south=(0.0, 1.0), east=(-1.0, 0.0), west=(1.0, 0.0))
KEY_CLEAR, KEY_LIFTS, KEY_FLOORS, KEY_ANCHORS = ST.CLEAR_BANDS, LY.KEY_LIFTS, "SkyFloors", "BarAnchors"
GROUP = TR.GROUP
ROLE = dict(shell="sky_shell", glazing="sky_glazing", core="sky_core", guard="sky_guard", cove="sky_cove",
            scope="sky_telescope", plate="sky_plate", bench="sky_bench", bar="sky_bar", stool="sky_stool",
            lounge="sky_lounge", pod="sky_pod")
S, D, DN, SEAT = SR.FLAG_STRUCTURAL, SR.FLAG_DECOR, SR.FLAG_DECOR + SR.FLAG_NO_SHADOW, SR.FLAG_SEAT
EPS = 1e-6
