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

FRAME = runpy.run_path(str(HERE / "seoul_towers_frame.py"), run_name="notmain")
SG = runpy.run_path(str(HERE / "skygarden_plan.py"), run_name="notmain")   # the Sky Garden's guard and bench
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
DOOR_H = RP["DOOR_H"]
SEAT_Z, SEAT_PITCH = RP["SEAT_Z"], RP["SEAT_PITCH"]
CORE_WALL = LY.CORE_WALL
AGENT_R = LY.AGENT_R
RECESS = ST.kit_scalar("RECESS")
SEAT_T = ST.kit_scalar("SEAT_T")
SHELF_T = ST.kit_scalar("WALL_SHELF_T")

# The Sky Garden's edge and bench (skygarden_plan.py), read, not retyped.
SHOE, SHOE_H = SG["GUARD"], SG["DECK_RISE"]          # the stone shoe: a riser wide and tall (the garden's shoe_top)
GUARD_GLASS, GUARD_RAIL, GUARD_RAIL_H = SG["GUARD_GLASS"], SG["GUARD_RAIL"], SG["GUARD_RAIL_H"]
GUARD_H = SG["GUARD_H"]                               # Plan.BALUSTRADE_H: the rail's top over the floor
BENCH = SG["BENCH"]

# ---------------------------------------------------------------------------------------------------- decisions
LEVEL_M = dict(Needle=800.0, Gust=850.0, SkyGate=750.0)   # archive towers: answers 52, 10 (d2's settlement) and 53
DESIGN_LEVEL_M = dict(Needle=800.0, Gust=850.0, SkyGate=700.0)   # design towers: answers 52, 10 and 84
STOREYS = 2                 # the room's height in floors: floor-to-ceiling glass over two storeys, for the view
BAND_H = STOREYS * FLOOR    # the clear band's height (a single-storey room is STOREYS = 1)
FLOOR_IN = GLASS_IN + GLASS_T + SET         # the floor and ceiling stop the coplanar set inside the glass's inner face
GUARD_SET = SHOE            # floor between the glass and the guard's shoe: a shoe's width, so the guard stands free
FLOAT_GAP = CLEAR_AISLE / 2  # floor round a floating piece where no one needs to pass: half an aisle at least
POD_LEN_SET = SET           # the pod's ends stop the coplanar set inside the frame's box
POD_GLASS_IN = SET + MULLION_D / 2   # the pod's glass line: its mullions' outer faces the coplanar set in from the slab
CEIL_BOARD = SHELF_T        # the pod's oak ceiling board under its concrete roof slab (a wall shelf's thickness)
SKY_BUDGET = 1500           # the brief's parts per sky floor, about
TOL = 0.05
STAND_Z = LY.STAND_Z

# ---------------------------------------------------------------------------------------------------- names
P = SR.FINISH_PALETTE
FIN_GLASS, FIN_STAINLESS, FIN_BRASS = P + "Glass", P + "Stainless", P + "Brass"
FIN_STONE, FIN_BLACKSTONE, FIN_CONCRETE, FIN_OAK = P + "Stone", P + "BlackStone", P + "Concrete", P + "Oak"
FIN_GLOW, FIN_INVISIBLE = P + "Glow", P + "Invisible"
M_SKY = LY.FLOOR_SKY                  # the model's name is the Lifts floor key: SkyFloor
M_SHELL, M_GLAZING = LY.M_SHELL, LY.M_GLAZING
M_CORE = LY.M_CORE
SHELL_MODELS = (M_SHELL, M_GLAZING, M_CORE)   # the SkyFloor model's own models (its LiftLobby is the lift's)
N = dict(floor="SkyFloorSlab", ceiling="SkyCeiling", inlay="SkyInlay", shoe="GuardShoe", guard="GuardGlass",
         rail="GuardRail", bench_leg="BenchLeg", bench_slat="BenchSlat", seat="Seat", pod_wall="PodGlass",
         mullion="PodMullion", fascia="PodFascia", landing="PodLanding", door_head="PodDoorHead")
KIND_ENVELOPE, KIND_POD, KIND_ROOM = "envelope", "pod", "room"
# A design tower's floor (answers 82, 10, 84): NEEDLE's in its crown's clear-glass room (seoul_towers_crown.needle_room),
# GUST's in its loft (clear band), SKY GATE's in the crown's glass pod on the opening's deck (seoul_towers_crown.
# sky_gate_pod) with its lift lobby in the crown's body, through the far face's door (sky_gate_door)
DESIGN_KIND = dict(Needle=KIND_ROOM, Gust=KIND_ENVELOPE, SkyGate=KIND_POD)
DESIGN_BUILT = (KIND_ROOM, KIND_ENVELOPE, KIND_POD)   # the design kinds built here
SKIP_NOTE = "NOTE %s: %s's design %s floor is not built (its kind isn't in DESIGN_BUILT)"
# a design pod's walls by name: each wall's inward normal (the wall on the pod's north side faces south, and so on)
WALL_NORMALS = dict(north=(0.0, -1.0), south=(0.0, 1.0), east=(-1.0, 0.0), west=(1.0, 0.0))
KEY_CLEAR, KEY_LIFTS, KEY_FLOORS = ST.CLEAR_BANDS, LY.KEY_LIFTS, "SkyFloors"
GROUP = TR.GROUP
ROLE = dict(shell="sky_shell", glazing="sky_glazing", core="sky_core", guard="sky_guard", cove="sky_cove",
            pod="sky_pod")
S, D, DN, SEAT = SR.FLAG_STRUCTURAL, SR.FLAG_DECOR, SR.FLAG_DECOR + SR.FLAG_NO_SHADOW, SR.FLAG_SEAT
EPS = 1e-6
