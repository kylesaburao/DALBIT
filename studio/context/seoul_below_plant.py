#!/usr/bin/env python3
"""The plant level's rooms (brief 42 answer 43): the fit-out of every L2 plant room below the stadium, in the house's
back-of-house language (studio/Workspace.README.lua sections 6, 7, 9: Stainless plant, matte black Hood, Grate,
board-formed Concrete, brass only as trim). s5's fit-out contract binds it (seoul_below_kit.py, the row writer, the
layout records). Python 3, stdlib only; not run by Rojo (.py). It emits rows into the writer and returns nothing.

API
    KINDS                          the room kinds this module fits, each with its door sign (Korean over English)
    build(ctx, layout, w, kit)     every Room record in layout[LAYOUT_ROOMS] on LEVEL whose kind is in KINDS: fit_room
    fit_room(w, room, kit, ids=None) -> dict
        one room: its model, the shell (kit.room_shell: the Concrete plant floor, a floor cut for the trench, the
        HwaWalkDown light lines), the Grate trench down the walkway, the equipment in fit models under the room's (each
        at most about FIT_MODEL_CAP parts) and a bilingual plate over each door. Returns what the offline test checks:
            "frame"   (cx, cy, z, yaw): the door frame; its a runs in from the main door's wall, b to a's left
            "L", "W"  the room's clear length along a and width along b; "door" (a, b), the main door's centre
            "walk"    (b0, b1): the walkway's band
            "pieces"  [{"name", "service": ((a0, b0), (a1, b1)), "normal": (na, nb)}]: each piece's service face and
                      its outward normal, in the door frame
            "shell"   kit.room_shell's dict; "shell_parts", "fit_parts" (first, last) Parts indices, inclusive
            "signs"   the door plates' Parts indices (on the walls' corridor faces, outside the room)
            "runs"    (first, last) Parts index ranges of the overhead runs (trays, headers and their hanger rods)
            "models"  the Models indices: the room's, then its fit models
        ids is a {role: count} dict shared across rooms so house ids stay unique; build passes one.

Layout. The door frame turns the room so its main door (doors[0]) is on the a = -L/2 wall. An entry aisle WALL_CLEAR
wide runs along that wall; the walkway runs the room's length, 12 wide in a room at least LARGE_ROOM_W across (else an
aisle's 6), centred with a row each side when both take the kind's deepest piece (KIND_DEPTH), else along the side
nearer the door with one row. Each row (a Bay) stands WALL_CLEAR off its wall and off the far wall; pieces stand AISLE
apart along it, their bodies FACE_SET back from the walkway so doors, handles and LEDs stay off it, their service faces
on the walkway (or, for racks and racking set across a bay, on the aisles between them, which open onto the walkway).
Overhead runs (cable trays, insulated headers) hang RUN_DROP under the lining on the kit's hanger rods; risers and
trunking stop at a collar plate under the lining. Nothing is fixed to a wall. A piece that doesn't fit is left out with
a printed line naming the room and the piece.

The suite: python3 studio/context/tests/seoul_below_plant_test.py
"""
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)
from seoul_rows import FLAG_DECOR, FLAG_NO_SHADOW  # noqa: E402

# ---------------------------------------------------------------------------------------------------- names
LAYOUT_ROOMS = "rooms"  # why= the layout dict's list of Room records (step A's tables; to confirm with s5)
LEVEL = "L2"  # why= the plant level (answer 43)
FIT_SUFFIX = "Fit"  # why= a room's fit models are named <room><FIT_SUFFIX><n>
ROLE_PREFIX = "plant."  # why= house ids: house.basement.plant.<kind>.<nnn>
SIGN_ROLE = "door_sign"  # why= the door plates' component name
LIGHT_KIND = "HwaWalkDown"  # why= the brief: HwaWalkDown light over the walkways
DECOR = FLAG_DECOR + FLAG_NO_SHADOW  # why= small surface details: no collision, no shadow

DOOR_ROT = {"u-": 0.0, "u+": 180.0, "v-": 90.0, "v+": -90.0}  # why= the turn from the room frame so a runs in from it
DOOR_OUT = {"u-": 180.0, "u+": 0.0, "v-": -90.0, "v+": 90.0}  # why= each wall's corridor side, a room-frame yaw

KINDS = {  # why= answer 43's rooms and the brief's bilingual door signs (Korean over English)
    "hv_switch": ("고압", "HV SWITCH"),
    "transformer": ("변압기", "TRANSFORMER"),
    "generator": ("발전기", "GENERATOR"),
    "chiller": ("냉동기", "CHILLER"),
    "pump": ("펌프실", "PUMP ROOM"),
    "water_tanks": ("물탱크", "WATER TANKS"),
    "data": ("데이터실", "DATA ROOM"),
    "deep_storage": ("지하 창고", "DEEP STORAGE"),
}
WARNING_SIGN = ("위험", "DANGER HIGH VOLTAGE")  # why= the transformer enclosures' warning plates

# ---------------------------------------------------------------------------------------------------- clearances
AISLE = 6.0  # why= the brief's service clearance: a body's width clear to every service face
WALKWAY_LARGE = 12.0  # why= the brief's walkway through the larger rooms
LARGE_ROOM_W = 36.0  # why= a 12 walkway plus a 6-deep row and its 6 stand-off each side
WALL_CLEAR = AISLE  # why= equipment stands a service clearance off every wall
FIT_MODEL_CAP = 900  # why= the contract's about 1,000 parts a model, less room for the last piece
RUN_DROP = 3.0  # why= overhead runs hang this far under the lining, clear of the ceiling services
EQUIP_CLEAR = 1.0  # why= the gap between the tallest equipment and the overhead runs' undersides
COLLAR_T = 0.2  # why= the plate a riser or trunking stops at under the lining
COLLAR_LIP = 0.4  # why= the collar's lip round its riser
TRENCH_W = 2.0  # why= the walkway trench's Grate cover, a third of an aisle

# ---------------------------------------------------------------------------------------------------- shared detail
PLINTH_H = 0.6  # why= concrete equipment plinths, a low step
KICK = 0.3  # why= the black kick under cabinets, set back from their faces
PROUD = 0.1  # why= a door, panel or flange stands this far proud of its body
SEAM = 0.1  # why= the gap between door panels (Kit.Detail.SEAM_W's size)
HANDLE = (0.2, 0.15, 1.0)  # why= a cabinet handle: across, proud, tall
FACE_SET = PROUD + HANDLE[1]  # why= bodies stand back from the walkway by their doors and handles
LED = 0.25  # why= a status LED's square face
LED_T = 0.05  # why= an LED's or a bezel's depth proud of its face
PIPE_R = 0.4  # why= process pipework
HEADER_R = 0.7  # why= insulated headers: the cladding's radius
VALVE = (1.0, 1.0)  # why= a valve body: length along the pipe, size across (over the pipe's 2 * PIPE_R)
WHEEL = (1.4, 0.15)  # why= a valve's handwheel: diameter, thickness
GAUGE = (0.6, 0.15)  # why= a pressure gauge's dial: diameter, depth
STEM = 0.1  # why= a gauge's or bracket's stem section
EPS = 1e-9  # why= float slack when a piece exactly fills its bay
HANDLE_IN = 0.6  # why= a door handle's centre in from the door's free edge

# ---------------------------------------------------------------------------------------------------- per room kind
CAB = (3.0, 3.5, 8.0)  # why= a switchgear cabinet: width along the lineup, depth, height
CAB_MAX = 14  # why= cabinets in one lineup
LINEUP_MIN = 3  # why= the shortest LV switchboard worth a lineup
PANELS_MAX = 3  # why= freestanding control panels filling a bay
PUMPS_MAX = 6  # why= pump sets in one bank
CAB_SPLIT = 0.45  # why= the instrument door's share of a cabinet's height
VENT_SLATS = 3  # why= vent slats on a cabinet's lower door and louvres on its busbar chamber
CHAMBER = (1.2, 0.4)  # why= the busbar chamber along a lineup's top: height, its set-back from the cabinets' faces
HINGE = (0.15, 0.1, 0.5, 0.5)  # why= a door hinge: across, proud, tall, in from its door's top and bottom
CAB_LEDS = (-0.3, 1.0, 3)  # why= a cabinet's LED window: off its centre, under its top, LEDs
CAB_METERS = (-0.6, 0.36, 2.0)  # why= a cabinet's two meters: their middle off its centre, half their pitch, drop
CAB_BUTTONS = (-0.81, 3.0)  # why= the first push button off a cabinet's centre, the row's drop under its top
CAB_KEY = (0.39, 1.5)  # why= the key switch off a cabinet's centre, its size against a button's
CAB_LABEL = (0.5, 1.5, 0.3)  # why= a cabinet's label: drop under its top, width, height
CAB_SLATS = (-0.5, 1.0, 0.6, 0.4)  # why= the lower door's slats: off centre, width, first over the plinth, pitch
LOUVRE = (1.8, 0.25, 0.1)  # why= the busbar chamber's louvres: width, pitch (and the first's rise), height
BUTTONS = 3  # why= push buttons on a cabinet's instrument door
BUTTON = (0.2, 0.1)  # why= a push button: diameter, proud
MAT = (2.5, 0.08)  # why= the rubber mat strip in front of a lineup: depth, thickness
BOARD = (6.0, 0.3, 4.0, 2.0)  # why= the single-line diagram board: width, thickness, height, its bottom's height
BOARD_POST = 0.3  # why= the board's two posts
BOARD_LINE = 0.12  # why= the diagram's lines
FEEDERS = 5  # why= feeders drawn on the diagram
BOARD_BUS = (0.75, 0.8)  # why= the diagram's busbar: its height and width as shares of the board's
BOARD_FEED = (0.7, 0.5)  # why= the feeders: their spread and their drop as shares of the board's width and height
BREAKER = 3 * BOARD_LINE  # why= a breaker's square on a feeder, three lines across
TX = (10.0, 8.0, 9.0)  # why= a transformer enclosure: along the bay, depth, height
TX_POST = 0.4  # why= the enclosure's corner posts and rails
MESH_PITCH = 0.8  # why= the enclosure's mesh bars
MESH_BAR = 0.12  # why= a mesh bar's section
COIL = (2.4, 5.0)  # why= a cast-resin coil: diameter, height
TX_BASE = 0.8  # why= the core's steel base under the bottom yoke
YOKE = 0.6  # why= the core's yokes' height
INSULATOR = (0.4, 0.8)  # why= an HV terminal's insulator: diameter, height
CORE = (3.4, 0.6, 1.2, 1.1)  # why= the core in coil diameters: span, yoke depth, base depth, coil pitch
FAN = (1.0, 0.6)  # why= a transformer's cooling fan: along the core, across and high
LV_BAR = (0.1, 0.4)  # why= an LV busbar up from the top yoke: thickness, width
TRUNK = (1.6, 0.8)  # why= busbar trunking's section
WARN_PLATE = (2.4, 1.6, 4.0, 0.75)  # why= the warning plate's backing: width, height, bottom, the sign's share up it
GEN = (18.0, 7.0)  # why= a generator set's plinth: length, depth
SKID = (0.6, 1.6, 1.0)  # why= the set's base rails: section, their offset from its axis, shorter than the plinth
RAD_SET = (0.5, 1.0)  # why= the radiator in from the plinth's end, the gap from it to the engine
ROCKER = (0.7, 1.1, 0.9, 0.6, 0.5)  # why= rocker covers: first in, pitch, length, share of the engine, height
TURBO = (0.6, 1.2)  # why= the turbo: out from the engine's side, its size (and its drop under the engine's top)
TERM_BOX = (2.0, 1.2)  # why= the alternator's terminal box: square, high
RAD_CORE = (0.5, 1.0, 1.5)  # why= the radiator's core: its bottom's rise, narrower by, shorter by
FAN_GUARD = (0.2, 0.4, 2.0)  # why= the fan guard: off the radiator, thick, narrower than it by
GEN_PANEL = (1.0, 0.7, 1.6, 1.4, 4.0, 3.4)  # why= the set's panel: in from its end, inset, width, depth, height, LEDs
GEN_LEDS = 3  # why= LEDs on the set's panel
EXHAUST_IN = 1.4  # why= the exhaust's riser in from the engine's alternator end
BELLOWS_H = 1.0  # why= the exhaust's bellows
INJECTOR = (0.8, 0.15, 0.4, 0.12)  # why= injector lines: out as a share of the half-width, rise, length share, dia
MANIFOLD = (0.5, 0.3, 0.6, 1.0, 0.6)  # why= exhaust manifold: off-centre, out, drop, shorter by, diameter
AIR_FILTER = (0.6, 0.6, 1.0)  # why= the turbo's air filter: out from the engine, half its height, diameter
OIL_FILTER = (1.5, 0.3, 0.8, 1.0, 0.6)  # why= oil filters: off centre, out, rise, height, diameter
BELT_GUARD = (0.6, 0.6, 0.6)  # why= the belt guard: rise, width and height as shares of the engine's
HOSE = (0.3, 0.3, 0.5, 0.4)  # why= coolant hoses: off the axis (share of the width), plus, drop, diameter
ENGINE = (8.0, 4.0, 4.0)  # why= the engine block
ROCKERS = 5  # why= rocker covers along the engine
ALT = (5.0, 4.0)  # why= the alternator: length, diameter
RADIATOR = (1.5, 6.0, 6.0)  # why= the radiator: thickness, width, height
EXHAUST = (1.5, 2.0)  # why= the exhaust's bellows and its lagging: diameters
LAG_BAND = (0.2, 2.0)  # why= the lagging's bands: height, pitch
BATTERY = (5.0, 1.6, 3.4)  # why= the battery rack: length, depth, height
BATTERY_SHELVES = (0.4, 1.9)  # why= its two shelves' heights
CELL_SIZE = (0.9, 1.2, 1.1, 0.1)  # why= a starter battery: along the shelf, across, high, the gap between
TERMINAL = (0.15, 0.1, 0.25)  # why= a battery terminal: diameter, height, off the battery's centre (share)
DAY_TANK = (4.0, 3.0, 3.5, 1.5)  # why= the fuel day tank: length, depth, height, its legs
BUND = (0.6, 0.2, 1.0)  # why= the day tank's bund walls: height, thickness, larger than the tank by
LEG = 0.3  # why= the day tank's legs' section
DAY_GAUGE = (0.6, 0.4, 0.25, 0.2, 0.3)  # why= its level gauge: in from the end, out, dia, brackets out, the low one up
FILL_CAP = (0.8, 0.3, 0.8)  # why= the fill cap: off centre, high, diameter
CHILLER = (16.0, 6.0)  # why= a chiller's plinth: length, depth
SHELL_D = (3.0, 2.6)  # why= the evaporator's and condenser's diameters
SHELL_B = (1.5, 1.6)  # why= the evaporator's and condenser's offsets from the chiller's axis, front and back
BOLTS = 8  # why= bolt heads round a water box's or flange's face
BOLT = (0.15, 0.1)  # why= a bolt head: diameter, proud
SADDLE = (0.6, 0.8, 1.0, 3)  # why= the shells' saddles: height, length, narrower than the plinth by, a third out
CH_RAIL = 0.5  # why= a chiller's frame rails' section
SHELL_SHORT = 4.0  # why= the shells are this much shorter than the plinth
COMPRESSOR = (1.5, 4.0, 2.4)  # why= the compressor on the evaporator: off centre, length, diameter
COMP_MOTOR = (-2.0, 3.0, 2.0)  # why= its motor beside it: off centre, length, diameter
REFRIG = (5.0, 2.0, 0.3)  # why= refrigerant lines: off centre, rise over the shells, diameter
CTRL_SET = (0.3, 0.8, 2)  # why= a chiller panel's inset, its LEDs' drop and count
RISER_VALVE = 2.0  # why= a chiller riser's valve over its water box
WATER_BOX = (0.8, 0.2)  # why= a water box: length, its rim over its shell's diameter
CTRL = (1.2, 1.4, 5.0)  # why= a chiller's control panel: width, depth, height
PUMP = (3.0, 7.0)  # why= a pump set's plinth: width along the bay, depth
MOTOR_FIN = 0.4  # why= cooling fins along a pump motor
PUMP_BASE = (0.4, 0.3)  # why= a pump set's steel base: height, in from the plinth's edges
PUMP_TBOX = (0.8, 0.6)  # why= the motor's terminal box: square, high
SUCTION = 0.6  # why= the suction stub out of the volute
BASE_BOLT_IN = 0.5  # why= holding-down bolts in from the plinth's corners
PUMP_VALVE = 1.6  # why= the discharge valve over the volute
RISER_FLANGE = 0.3  # why= the discharge flange over the volute
MOTOR = (2.0, 3.0)  # why= a pump motor: diameter, length
VOLUTE = (2.0, 1.0)  # why= a pump volute: diameter, width
GUARD = (1.2, 1.4)  # why= the coupling guard: across, height
SUMP = (6.0, 6.0, 0.4, 0.4)  # why= the sump pit's kerb: along the bay, depth, height, thickness
FLOAT_POST = (0.25, 2.0, 0.5)  # why= the float switch's post: in from the corner (kerb share), high, dia (share)
FLOAT_BOX = (0.6, 0.4, 0.4)  # why= the float switch's head
PANEL = (3.0, 2.0, 7.0)  # why= a control panel: width, depth, height
PANEL_LEDS = (-0.5, 1.0, 4)  # why= its LEDs: off centre, drop under its top, count
DISPLAY = (-0.4, 3.0, 1.2, 0.8)  # why= its display: off centre, drop, width, height
ISOLATOR = (0.6, 2.6, 0.2, 0.6)  # why= its isolator: off centre, drop, length, diameter
TANK = (12.0, 8.0, 9.0)  # why= a sectional water tank: along the bay, depth, height (capped by the room)
TANK_PANEL = 4.0  # why= a sectional tank's panel module
BOSS_EDGE = 0.4  # why= a pressed panel's boss stops this far in from its module's edges
BOSS_T = 0.05  # why= a boss's depth proud of the tank
BOSS_ROW_MIN = 3 * BOSS_EDGE  # why= a top row of panels shorter than this gets no bosses
TANK_BASE = 0.8  # why= the tank's steel bearers
BEARERS = (1.0, 0.6, 3)  # why= the bearers: first in from the tank's end, width, gaps between them
FLANGE = 0.2  # why= a tank flange's width
FLANGE_BOLT = 1.0  # why= bolts up a flange
TANK_GAUGE = (1.0, 0.4, 0.6, 0.3, 0.2)  # why= the level gauge: in from the end, out, ends in, dia, bracket height
MANHOLE = (1.5, 0.3, 2.0)  # why= the manhole: off centre, high, diameter
VENT = (-2.0, 1.2, 0.6)  # why= the vent: off centre, high, diameter
TANK_INLET = 4.0  # why= the inlet riser off the tank's centre
LADDER = (1.6, 0.8, 0.2, 2.0, 1.0)  # why= a tank ladder: width, stand-off, section, in from the end, over the top
RACK = (2.0, 3.5, 7.5)  # why= a server rack: width along its row, depth, height
RACKS_MAX = 8  # why= racks in one row
SERVERS = 10  # why= server units stacked in a rack
SERVER_STEEL = 3  # why= every third server is the Stainless kind
RACK_FACE = (0.25, 1.0 / 3, 0.3)  # why= server LED and vent off centre (share), vent width (share), handle in
CONTAIN_HEADER = (0.3, 0.6, 1.0)  # why= the cold aisle's header frame: in from the walkway, thick, high
RACK_SIDE = 0.1  # why= a rack's side, back panels' thickness
RACK_FOOT = 0.3  # why= a rack's plinth and top cap
CONTAIN_LAP = 1.0  # why= the cold aisle's glass roof laps onto the racks' tops
CYL = (1.2, 5.5, 0.3)  # why= a suppression cylinder: diameter, height, the gap between cylinders
CYL_N = 4  # why= cylinders in the bank
CYL_HEAD = (0.4, 0.6)  # why= a cylinder's valve head: diameter, height
CYL_RAIL = (0.3, 0.6)  # why= the bank's rail: thickness, its height as a share of a cylinder's
CYL_LABEL = (0.5, 0.8, 0.6)  # why= a cylinder's label: width share, height, height share up it
STORE_BAY = 6.0  # why= a pallet racking bay along its row
STORE_D = 3.5  # why= a racking row's depth
STORE_LEVELS = 3  # why= racking levels
STORE_FOOT = 0.4  # why= the lowest beam's height
UPRIGHT = 0.3  # why= racking uprights and beams
LABEL = (1.0, 0.2, 0.2)  # why= a beam label: width, height, its rise as a share of the beam's
LOADS = 2  # why= stored loads on a deck
CRATE = (0.55, 0.8, 0.45, 0.1, 0.4)  # why= crate pair: lower share, upper scale, strap rise and height, strap width
DRUM_LID = 0.9  # why= a drum lid's diameter as a share of its drum's
LOAD_GAP = 0.6  # why= a stored load's clearance inside its bay, each side
LOAD_H = (1.2, 2.4)  # why= a load's headroom under the next beam, its tallest


KIND_DEPTH = {  # why= each kind's deepest row piece: the room keeps a row each side only when both take it
    "hv_switch": CAB[1],
    "transformer": TX[1],
    "generator": GEN[1],
    "chiller": CHILLER[1],
    "pump": PUMP[1],
    "water_tanks": TANK[1],
    "data": RACKS_MAX * RACK[0],
    "deep_storage": 3 * STORE_BAY,
}


def frange(a0, a1, step):
    """Points from a0 by step while not past a1."""
    out, a = [], a0
    while a <= a1 + EPS:
        out.append(a)
        a += step
    return out


class Piece:
    """One placed object: its house id (Meta) and its service face in the door frame."""

    def __init__(self, name, meta):
        self.name, self.meta, self.service, self.normal = name, meta, None, None


class Bay:
    """A row's band: front (the walkway edge, b), side (+1 or -1 toward its wall), depth (front to the wall's
    clearance) and its range along a. b(inset) is measured from the bodies' line, FACE_SET in from the front."""

    def __init__(self, front, side, depth, a0, a1):
        self.front, self.side, self.depth, self.a0, self.a1 = front, side, depth, a0, a1
        self.cursor = a0

    def start(self):
        """Where the next piece along the bay may start."""
        return self.cursor if self.cursor == self.a0 else self.cursor + AISLE

    def take(self, length, depth):
        """The centre along a of the next piece `length` long and `depth` deep, AISLE after the last, or None when it
        doesn't fit."""
        start = self.start()
        if start + length > self.a1 + EPS or FACE_SET + depth > self.depth + EPS:
            return None
        self.cursor = start + length
        return start + length / 2

    def room_left(self):
        return self.a1 - self.start()

    def b(self, inset):
        return self.front + self.side * (FACE_SET + inset)


class Fit:
    """One room's fit-out in its door frame (module header)."""

    def __init__(self, w, kit, room, model, ids):
        self.w, self.kit, self.room, self.ids = w, kit, room, ids
        self.house, self.FIN = kit.house(), kit.FIN
        door = room["doors"][0]
        self.rot = DOOR_ROT[door["side"]]
        self.frame = (room["cx"], room["cy"], room["z"], room["yaw"] + self.rot)
        self.f = kit.Frame(*self.frame)
        turned = self.rot in (90.0, -90.0)
        self.L, self.W = (room["d"], room["w"]) if turned else (room["w"], room["d"])
        self.door = self.to_door(*door_centre(room, door))
        self.h = room["h"]
        self.run_z = self.h - RUN_DROP
        self.top = self.run_z - HEADER_R - EQUIP_CLEAR
        self.room_model, self.models, self.model, self.model_start = model, [model], model, w.count()
        self.pieces, self.runs = [], []
        self.walk, self.bays = self.plan()

    def to_door(self, u, v):
        c, s = math.cos(math.radians(self.rot)), math.sin(math.radians(self.rot))
        return (u * c + v * s, -u * s + v * c)

    def to_room(self, a, b):
        c, s = math.cos(math.radians(self.rot)), math.sin(math.radians(self.rot))
        return (a * c - b * s, a * s + b * c)

    def plan(self):
        """The walkway's band and the bays (module header "Layout")."""
        L, W = self.L, self.W
        walk = WALKWAY_LARGE if W >= LARGE_ROOM_W else AISLE
        a0, a1 = -L / 2 + WALL_CLEAR, L / 2 - WALL_CLEAR
        depth = W / 2 - walk / 2 - WALL_CLEAR
        if depth >= FACE_SET + KIND_DEPTH[self.room["kind"]]:  # a row each side
            return (-walk / 2, walk / 2), [Bay(-walk / 2, -1, depth, a0, a1), Bay(walk / 2, 1, depth, a0, a1)]
        side = 1 if self.door[1] <= 0 else -1  # the walkway along the wall nearer the door
        edge = -side * W / 2
        front = edge + side * walk
        return tuple(sorted((edge, front))), [Bay(front, side, W - walk - WALL_CLEAR, a0, a1)]

    def trench(self):
        """The walkway trench's ends (a0, a1) and line b, in the door frame."""
        return -self.L / 2 + AISLE, self.L / 2 - WALL_CLEAR, (self.walk[0] + self.walk[1]) / 2

    def trench_cut(self):
        """The trench's rect in the room frame, for room_shell's floor_cuts."""
        a0, a1, b = self.trench()
        pts = [self.to_room(a, b + k * TRENCH_W / 2) for a in (a0, a1) for k in (-1, 1)]
        us, vs = [p[0] for p in pts], [p[1] for p in pts]
        return (min(us), min(vs), max(us), max(vs))

    # Models and pieces
    def roll(self):
        if self.model == self.room_model or self.w.count() - self.model_start >= FIT_MODEL_CAP:
            name = "%s%s%d" % (self.room["name"], FIT_SUFFIX, len(self.models))
            self.model = self.w.model(name, parent=self.room_model)
            self.models.append(self.model)
            self.model_start = self.w.count()

    def piece(self, component):
        self.roll()
        role = ROLE_PREFIX + self.room["kind"]
        n = self.ids.get(role, 0) + 1
        self.ids[role] = n
        p = Piece(component, self.kit.meta(self.w, role, n, component, self.room["name"]))
        self.pieces.append(p)
        return p

    def serve(self, p, a0, b0, a1, b1, na, nb):
        p.service, p.normal = ((a0, b0), (a1, b1)), (na, nb)

    # Parts, in the door frame (heights above the finished floor)
    def box(self, p, a, b, z0, sa, sb, sz, fin, flags="", yaw=0.0):
        return self.f.box(self.w, a, b, z0, sa, sb, sz, finish=self.FIN[fin], model=self.model, flags=flags,
                          meta=p.meta, yaw=yaw)

    def hcyl(self, p, a, b, zc, length, dia, fin, flags="", yaw=0.0):
        """A horizontal cylinder centred (a, b, zc), its axis along a turned by yaw."""
        return self.f.cyl(self.w, a, b, zc - dia / 2, length, dia, dia, finish=self.FIN[fin], model=self.model,
                          flags=flags, meta=p.meta, yaw=yaw)

    def vcyl(self, p, a, b, z0, z1, dia, fin, flags=""):
        return self.f.vcyl(self.w, a, b, z0, z1, dia, finish=self.FIN[fin], model=self.model, flags=flags,
                           meta=p.meta)

    # Overhead runs, on the kit's hanger rods to the lining
    def tray(self, p, a0, b0, a1, b1):
        first = self.w.count() + 1
        self.kit.cable_tray(self.w, self.f, a0, b0, a1, b1, self.run_z, model=self.model, ceiling=self.h,
                            meta=p.meta)
        self.runs.append((first, self.w.count()))

    def header(self, p, a0, b0, a1, b1):
        first = self.w.count() + 1
        self.kit.pipe_run(self.w, self.f, a0, b0, a1, b1, self.run_z, HEADER_R, model=self.model,
                          finish=self.FIN["steel"], ceiling=self.h, meta=p.meta)
        self.runs.append((first, self.w.count()))

    def collar(self, p, a, b, sa, sb):
        self.box(p, a, b, self.h - COLLAR_T, sa + 2 * COLLAR_LIP, sb + 2 * COLLAR_LIP, COLLAR_T, "steel")

    def riser(self, p, a, b, z0, z1=None, valve_at=None, gauge_yaw=None):
        """A vertical pipe from z0 to z1 (or to a collar under the lining), split round a valve at valve_at (its
        handwheel on the valve's a side) with a gauge above it facing gauge_yaw."""
        top = (self.h - COLLAR_T) if z1 is None else z1
        cuts = [z0]
        if valve_at is not None:
            cuts += [valve_at - VALVE[0] / 2, valve_at + VALVE[0] / 2]
        cuts.append(top)
        for lo, hi in zip(cuts[0::2], cuts[1::2]):
            self.vcyl(p, a, b, lo, hi, 2 * PIPE_R, "steel")
        if valve_at is not None:
            self.box(p, a, b, valve_at - VALVE[0] / 2, VALVE[1], VALVE[1], VALVE[0], "hood")
            self.hcyl(p, a + VALVE[1] / 2 + WHEEL[1] / 2, b, valve_at, WHEEL[1], WHEEL[0], "steel")
            if gauge_yaw is not None:
                self.gauge(p, a, b, valve_at + VALVE[0], gauge_yaw)
        if z1 is None:
            self.collar(p, a, b, 2 * PIPE_R, 2 * PIPE_R)

    def gauge(self, p, a, b, zc, face_yaw):
        """A dial gauge on a stem out of a pipe's surface at (a, b), its face toward face_yaw (frame yaw)."""
        ca, sb = math.cos(math.radians(face_yaw)), math.sin(math.radians(face_yaw))
        stem = PIPE_R + GAUGE[0] / 2
        self.hcyl(p, a + ca * stem / 2, b + sb * stem / 2, zc, stem, STEM, "steel", DECOR, face_yaw)
        d = stem + GAUGE[1] / 2
        self.hcyl(p, a + ca * d, b + sb * d, zc, GAUGE[1], GAUGE[0], "hood", DECOR, face_yaw)
        d = stem + GAUGE[1] + LED_T / 2
        self.hcyl(p, a + ca * d, b + sb * d, zc, LED_T, GAUGE[0] - 2 * LED_T, "led", DECOR, face_yaw)

    # Fronts (switchgear, panels): a door proud of a body's face, a handle; LEDs in a bezel
    def front_door(self, p, a, bay, z0, width, height, inset=0.0):
        """A door panel proud of a body's face `inset` from the bay's body line, its handle on the right."""
        self.box(p, a, bay.b(inset - PROUD / 2), z0, width - SEAM, PROUD, height - SEAM, "steel")
        self.box(p, a + width / 2 - HANDLE_IN, bay.b(inset - PROUD - HANDLE[1] / 2),
                 z0 + height / 2 - HANDLE[2] / 2, HANDLE[0], HANDLE[1], HANDLE[2], "hood", DECOR)

    def leds(self, p, a, bay, inset, zc, n):
        """n status LEDs in a black bezel on a face `inset` from the bay's body line, pitch 2 * LED."""
        pitch = 2 * LED
        span = n * pitch
        self.box(p, a, bay.b(inset - LED_T / 2), zc - LED, span, LED_T, 2 * LED, "black", DECOR)
        for i in range(n):
            ai = a - span / 2 + pitch * (i + 0.5)
            self.box(p, ai, bay.b(inset - LED_T - LED_T / 2), zc - LED / 2, LED, LED_T, LED, "led", DECOR)


def fill(fit, bay, make, length, limit):
    """make(fit, bay, n) for n = 1, 2, ... while a piece `length` long still fits the bay, up to limit. Returns n."""
    n = 0
    while n < limit and bay.room_left() >= length:
        before = bay.cursor
        make(fit, bay, n + 1)
        if bay.cursor == before:
            break
        n += 1
    return n


def door_centre(room, door):
    """A door's centre on its wall in the room frame (u, v): s along +v on the u walls, +u on the v walls."""
    side, s = door["side"], door["s"]
    if side in ("u-", "u+"):
        return (-room["w"] / 2 if side == "u-" else room["w"] / 2), s
    return s, (-room["d"] / 2 if side == "v-" else room["d"] / 2)


def no_room(fit, what):
    print("seoul_below_plant: %s: no room for %s; left out" % (fit.room["name"], what))


# ---------------------------------------------------------------------------------------------------- switch room
def switch_lineup(fit, bay, count):
    """A lineup of tall switchgear cabinets on a black plinth: bodies, two doors each with handles, an LED window, a
    meter and vent slats; the rubber mat in front; a cable tray over it."""
    length = count * CAB[0]
    a = bay.take(length, CAB[1])
    if a is None:
        return no_room(fit, "the switchgear lineup")
    p = fit.piece("switchgear")
    h = min(CAB[2], fit.top)
    body = h - CHAMBER[0]
    fit.box(p, a, bay.b(CAB[1] / 2 + KICK / 2), 0, length, CAB[1] - KICK, PLINTH_H, "black")
    fit.box(p, a, bay.b(CAB[1] / 2 + CHAMBER[1] / 2), body, length, CAB[1] - CHAMBER[1], CHAMBER[0], "steel")
    for i in range(count):
        cabinet(fit, p, bay, a - length / 2 + CAB[0] * (i + 0.5), body)
    fit.box(p, a, bay.front - bay.side * MAT[0] / 2, 0, length, MAT[0], MAT[1], "black")
    fit.serve(p, a - length / 2, bay.front, a + length / 2, bay.front, 0, -bay.side)
    fit.tray(p, a - length / 2, bay.b(CAB[1] / 2), a + length / 2, bay.b(CAB[1] / 2))


def cabinet(fit, p, bay, a, top):
    """One switchgear cabinet up to `top`: body, instrument and breaker doors with hinges and handles, an LED window,
    two meters, push buttons and a key switch, a label, vent slats, and louvres on the busbar chamber over it."""
    fit.box(p, a, bay.b(CAB[1] / 2), PLINTH_H, CAB[0], CAB[1], top - PLINTH_H, "steel")
    split = PLINTH_H + (top - PLINTH_H) * (1 - CAB_SPLIT)
    for z0, z1 in ((PLINTH_H, split), (split, top)):
        fit.front_door(p, a, bay, z0, CAB[0], z1 - z0)
        for zh in (z0 + HINGE[3], z1 - HINGE[3] - HINGE[2]):
            fit.box(p, a - CAB[0] / 2 + HINGE[0], bay.b(-PROUD - HINGE[1] / 2), zh, HINGE[0], HINGE[1], HINGE[2],
                    "hood", DECOR)
    fit.leds(p, a + CAB_LEDS[0], bay, -PROUD, top - CAB_LEDS[1], CAB_LEDS[2])
    zm = top - CAB_METERS[2]
    for ak in (a + CAB_METERS[0] - CAB_METERS[1], a + CAB_METERS[0] + CAB_METERS[1]):
        fit.hcyl(p, ak, bay.b(-PROUD - GAUGE[1] / 2), zm, GAUGE[1], GAUGE[0], "hood", DECOR, yaw=90.0)
        fit.hcyl(p, ak, bay.b(-PROUD - GAUGE[1] - LED_T / 2), zm, LED_T, GAUGE[0] - 2 * LED_T, "led", DECOR,
                 yaw=90.0)
    zb, face = top - CAB_BUTTONS[1], bay.b(-PROUD - BUTTON[1] / 2)
    for k in range(BUTTONS):
        fit.hcyl(p, a + CAB_BUTTONS[0] + k * 2 * BUTTON[0], face, zb, BUTTON[1], BUTTON[0], "black" if k else "steel",
                 DECOR, yaw=90.0)
    fit.hcyl(p, a + CAB_KEY[0], face, zb, BUTTON[1], CAB_KEY[1] * BUTTON[0], "hood", DECOR, yaw=90.0)
    fit.box(p, a, bay.b(-PROUD - LED_T / 2), top - CAB_LABEL[0], CAB_LABEL[1], LED_T, CAB_LABEL[2], "steel", DECOR)
    for k in range(VENT_SLATS):
        fit.box(p, a + CAB_SLATS[0], bay.b(-PROUD - LED_T / 2), PLINTH_H + CAB_SLATS[2] + CAB_SLATS[3] * k,
                CAB_SLATS[1], LED_T, HANDLE[0], "grate", DECOR)
    for k in range(VENT_SLATS):
        fit.box(p, a, bay.b(CHAMBER[1] - LED_T / 2), top + LOUVRE[1] + LOUVRE[1] * k, LOUVRE[0], LED_T, LOUVRE[2],
                "grate", DECOR)


def diagram_board(fit, bay):
    """The single-line diagram on a freestanding Hood board on two posts: an LED busbar, its feeders and their
    breakers."""
    a = bay.take(BOARD[0], BOARD[1] + BOARD_POST)
    if a is None:
        return no_room(fit, "the diagram board")
    p = fit.piece("diagram_board")
    for k in (-1, 1):
        fit.box(p, a + k * (BOARD[0] / 2 - BOARD_POST / 2), bay.b(BOARD[1] + BOARD_POST / 2), 0, BOARD_POST,
                BOARD_POST, BOARD[3] + BOARD[2], "steel")
    fit.box(p, a, bay.b(BOARD[1] / 2), BOARD[3], BOARD[0], BOARD[1], BOARD[2], "hood")
    line = bay.b(-BOARD_LINE / 2)
    top = BOARD[3] + BOARD[2] * BOARD_BUS[0]
    drop = BOARD[2] * BOARD_FEED[1]
    fit.box(p, a, line, top, BOARD[0] * BOARD_BUS[1], BOARD_LINE, BOARD_LINE, "led", DECOR)
    spread = BOARD[0] * BOARD_FEED[0]
    for i in range(FEEDERS):
        ai = a - spread / 2 + spread * i / (FEEDERS - 1)
        fit.box(p, ai, line, top - drop, BOARD_LINE, BOARD_LINE, drop, "led", DECOR)
        fit.box(p, ai, bay.b(-BOARD_LINE - BOARD_LINE / 2), top - drop / 2, BREAKER, BOARD_LINE, BREAKER, "steel",
                DECOR)
    fit.serve(p, a - BOARD[0] / 2, bay.front, a + BOARD[0] / 2, bay.front, 0, -bay.side)


def fit_hv_switch(fit):
    for i, bay in enumerate(fit.bays):
        spare = BOARD[0] + AISLE if i == len(fit.bays) - 1 else 0.0
        count = min(CAB_MAX, int((bay.room_left() - spare) // CAB[0]))
        if count > 0:
            switch_lineup(fit, bay, count)
    diagram_board(fit, fit.bays[-1])


# ---------------------------------------------------------------------------------------------------- transformers
def transformer(fit, bay, n):
    """A cast-resin transformer in a mesh enclosure (posts, rails, mesh bars, roof), its core inside, a warning plate
    on the front, busbar trunking from the roof up to a collar under the lining."""
    a = bay.take(TX[0], TX[1])
    if a is None:
        return no_room(fit, "transformer %d" % n)
    p = fit.piece("transformer")
    h = min(TX[2], fit.top)
    bc = bay.b(TX[1] / 2)
    ha, hb = TX[0] / 2, TX[1] / 2
    for ka in (-1, 1):
        for kb in (-1, 1):
            fit.box(p, a + ka * (ha - TX_POST / 2), bc + kb * (hb - TX_POST / 2), 0, TX_POST, TX_POST, h, "hood")
    for zr in (0.0, h - TX_POST):
        for kb in (-1, 1):
            fit.box(p, a, bc + kb * (hb - TX_POST / 2), zr, TX[0] - 2 * TX_POST, TX_POST, TX_POST, "hood")
        for ka in (-1, 1):
            fit.box(p, a + ka * (ha - TX_POST / 2), bc, zr, TX_POST, TX[1] - 2 * TX_POST, TX_POST, "hood")
    fit.box(p, a, bc, h, TX[0], TX[1], PROUD, "grate")
    mesh_faces(fit, p, a, bc, h)
    tx_core(fit, p, a, bc, h)
    bar_face = TX_POST / 2 - MESH_BAR / 2  # the front bars' outer face, in from the body line
    fit.box(p, a, bay.b(bar_face - PROUD / 2), WARN_PLATE[2], WARN_PLATE[0], PROUD, WARN_PLATE[1], "steel")
    fu, fv = bay.b(bar_face - PROUD), WARN_PLATE[2] + WARN_PLATE[1] * WARN_PLATE[3]
    fit.kit.sign(fit.w, fit.f, a, fu, fv, -90.0 * bay.side, WARNING_SIGN[0], WARNING_SIGN[1], model=fit.model,
                 meta=p.meta)
    tb = bay.b(TX[1] - TX_POST - TRUNK[1] / 2)
    fit.box(p, a, tb, h + PROUD, TRUNK[0], TRUNK[1], fit.h - COLLAR_T - h - PROUD, "steel")
    fit.collar(p, a, tb, TRUNK[0], TRUNK[1])
    fit.serve(p, a - ha, bay.front, a + ha, bay.front, 0, -bay.side)


def mesh_faces(fit, p, a, bc, h):
    """Vertical mesh bars on the enclosure's four faces, between the posts and the rails."""
    ha, hb = TX[0] / 2, TX[1] / 2
    bar_h = h - 2 * TX_POST
    for kb in (-1, 1):
        b = bc + kb * (hb - TX_POST / 2)
        for ai in frange(a - ha + TX_POST + MESH_PITCH / 2, a + ha - TX_POST - MESH_PITCH / 2, MESH_PITCH):
            fit.box(p, ai, b, TX_POST, MESH_BAR, MESH_BAR, bar_h, "grate")
    for ka in (-1, 1):
        ae = a + ka * (ha - TX_POST / 2)
        for bi in frange(bc - hb + TX_POST + MESH_PITCH / 2, bc + hb - TX_POST - MESH_PITCH / 2, MESH_PITCH):
            fit.box(p, ae, bi, TX_POST, MESH_BAR, MESH_BAR, bar_h, "grate")
    rails = frange(TX_POST + MESH_PITCH / 2, h - TX_POST - MESH_PITCH / 2, MESH_PITCH)
    for kb in (-1, 1):  # horizontal bars behind the vertical ones, a bar's depth in
        b = bc + kb * (hb - TX_POST / 2 - MESH_BAR)
        for zr in rails:
            fit.box(p, a, b, zr, TX[0] - 2 * TX_POST, MESH_BAR, MESH_BAR, "grate", DECOR)
    for ka in (-1, 1):
        ae = a + ka * (ha - TX_POST / 2 - MESH_BAR)
        for zr in rails:
            fit.box(p, ae, bc, zr, MESH_BAR, TX[1] - 2 * TX_POST - 2 * MESH_BAR, MESH_BAR, "grate", DECOR)


def tx_core(fit, p, a, bc, h):
    """Three cast-resin coils on a steel base between the bottom and top yokes, HV insulators on top."""
    span, deep, pitch = COIL[0] * CORE[0], COIL[0] * CORE[1], COIL[0] * CORE[3]
    fit.box(p, a, bc, 0, span, COIL[0] * CORE[2], TX_BASE, "steel")
    fit.box(p, a, bc, TX_BASE, span, deep, YOKE, "steel")
    coil_h = min(COIL[1], h - TX_POST - TX_BASE - 2 * YOKE - INSULATOR[1])
    z = TX_BASE + YOKE
    for k in (-1, 0, 1):
        ak = a + k * pitch
        fit.vcyl(p, ak, bc, z, z + coil_h, COIL[0], "black")
        fit.vcyl(p, ak, bc, z + coil_h + YOKE, z + coil_h + YOKE + INSULATOR[1], INSULATOR[0], "glass")
    fit.box(p, a, bc, z + coil_h, span, deep, YOKE, "steel")
    for k in (-1, 0, 1):
        ak = a + k * pitch
        for kb in (-1, 1):  # cooling fans on the base either side of the bottom yoke
            fit.box(p, ak, bc + kb * (deep / 2 + FAN[1] / 2), TX_BASE, FAN[0], FAN[1], FAN[1], "hood")
        fit.box(p, ak, bc + deep / 2 + LV_BAR[0] / 2, z + coil_h, LV_BAR[1], LV_BAR[0], h - z - coil_h, "steel",
                DECOR)


def fit_transformer(fit):
    for n in range(2):
        transformer(fit, fit.bays[n % len(fit.bays)], n + 1)
    for bay in fit.bays:  # the LV switchboards in what's left
        count = min(CAB_MAX, int(bay.room_left() // CAB[0]))
        if count >= LINEUP_MIN:
            switch_lineup(fit, bay, count)


# ---------------------------------------------------------------------------------------------------- generator
def generator(fit, bay):
    """A generator set on its plinth: base rails, the engine with rocker covers and a turbo, the alternator and its
    terminal box, the radiator with its core and fan guard, the control panel; the lagged exhaust to a collar."""
    a = bay.take(GEN[0], GEN[1])
    if a is None:
        return no_room(fit, "the generator set")
    p = fit.piece("generator_set")
    s, bc = bay.side, bay.b(GEN[1] / 2)
    fit.box(p, a, bc, 0, GEN[0], GEN[1], PLINTH_H, "wall")
    for kb in (-1, 1):
        fit.box(p, a, bc + kb * SKID[1], PLINTH_H, GEN[0] - SKID[2], SKID[0], SKID[0], "steel")
    z = PLINTH_H + SKID[0]
    a_rad = a - GEN[0] / 2 + RAD_SET[0] + RADIATOR[0] / 2
    a_eng = a_rad + RADIATOR[0] / 2 + RAD_SET[1] + ENGINE[0] / 2
    fit.box(p, a_eng, bc, z, ENGINE[0], ENGINE[1], ENGINE[2], "hood")
    for i in range(ROCKERS):
        fit.box(p, a_eng - ENGINE[0] / 2 + ROCKER[0] + i * ROCKER[1], bc, z + ENGINE[2], ROCKER[2],
                ENGINE[1] * ROCKER[3], ROCKER[4], "steel")
    fit.hcyl(p, a_eng, bc + s * (ENGINE[1] / 2 + TURBO[0]), z + ENGINE[2] - TURBO[1], TURBO[1], TURBO[1], "steel",
             yaw=90.0)
    a_alt = a_eng + ENGINE[0] / 2 + ALT[0] / 2
    fit.hcyl(p, a_alt, bc, z + ALT[1] / 2, ALT[0], ALT[1], "hood")
    fit.box(p, a_alt, bc, z + ALT[1], TERM_BOX[0], TERM_BOX[0], TERM_BOX[1], "steel")
    rad_h = min(RADIATOR[2], fit.top - z)
    fit.box(p, a_rad, bc, z, RADIATOR[0], RADIATOR[1], rad_h, "hood")
    fit.box(p, a_rad - RADIATOR[0] / 2 - PROUD / 2, bc, z + RAD_CORE[0], PROUD, RADIATOR[1] - RAD_CORE[1],
            rad_h - RAD_CORE[2], "grate")
    fit.hcyl(p, a_rad + RADIATOR[0] / 2 + FAN_GUARD[0], bc, z + rad_h / 2, FAN_GUARD[1], RADIATOR[1] - FAN_GUARD[2],
             "grate")
    panel_a = a + GEN[0] / 2 - GEN_PANEL[0]
    fit.box(p, panel_a, bay.b(GEN_PANEL[1]), z, GEN_PANEL[2], GEN_PANEL[3], GEN_PANEL[4], "steel")
    fit.leds(p, panel_a, bay, 0.0, z + GEN_PANEL[5], GEN_LEDS)
    engine_detail(fit, p, a_eng, bc, z, s, a_rad + RADIATOR[0] / 2)
    exhaust(fit, p, a_eng + ENGINE[0] / 2 - EXHAUST_IN, bc, z + ENGINE[2])
    fit.serve(p, a - GEN[0] / 2, bay.front, a + GEN[0] / 2, bay.front, 0, -s)


def engine_detail(fit, p, a, b, z, s, a_rad):
    """The engine's dressing: injector lines from each rocker cover, the exhaust manifold to the turbo and its air
    filter, oil filters on the walkway side, the belt guard and the coolant hoses from the radiator."""
    ha, hb, top = ENGINE[0] / 2, ENGINE[1] / 2, z + ENGINE[2]
    for i in range(ROCKERS):
        ai = a - ha + ROCKER[0] + i * ROCKER[1]
        fit.hcyl(p, ai, b - s * (hb * INJECTOR[0]), top + INJECTOR[1], hb * INJECTOR[2], INJECTOR[3], "steel", DECOR,
                 yaw=90.0)
    fit.hcyl(p, a - ha / 2 - MANIFOLD[0], b + s * (hb + MANIFOLD[1]), top - MANIFOLD[2], ha - MANIFOLD[3],
             MANIFOLD[4], "steel", DECOR)
    fit.vcyl(p, a, b + s * (hb + AIR_FILTER[0]), top - AIR_FILTER[1], top + AIR_FILTER[1], AIR_FILTER[2], "hood",
             DECOR)
    for k in (-1, 1):
        fit.vcyl(p, a + k * OIL_FILTER[0], b - s * (hb + OIL_FILTER[1]), z + OIL_FILTER[2],
                 z + OIL_FILTER[2] + OIL_FILTER[3], OIL_FILTER[4], "steel", DECOR)
    gap = a - ha - a_rad
    fit.box(p, a - ha - gap / 4, b, z + BELT_GUARD[0], gap / 2, ENGINE[1] * BELT_GUARD[1], ENGINE[2] * BELT_GUARD[2],
            "hood")
    for k in (-1, 1):
        fit.hcyl(p, a - ha - gap / 2, b + k * (ENGINE[1] * HOSE[0] + HOSE[1]), top - HOSE[2], gap, HOSE[3], "black",
                 DECOR)


def battery_rack(fit, bay):
    """The starter battery rack: four posts, two shelves, batteries with their terminals."""
    a = bay.take(BATTERY[0], BATTERY[1])
    if a is None:
        return no_room(fit, "the battery rack")
    p = fit.piece("battery_rack")
    bc = bay.b(BATTERY[1] / 2)
    post = UPRIGHT
    for ka in (-1, 1):
        for kb in (-1, 1):
            fit.box(p, a + ka * (BATTERY[0] / 2 - post / 2), bc + kb * (BATTERY[1] / 2 - post / 2), 0, post, post,
                    BATTERY[2], "steel")
    for zs in BATTERY_SHELVES:
        fit.box(p, a, bc, zs, BATTERY[0] - 2 * post, BATTERY[1], PROUD, "steel")
        cells = int((BATTERY[0] - 2 * post) // CELL_SIZE[0])
        for i in range(cells):
            ai = a - (cells - 1) * CELL_SIZE[0] / 2 + i * CELL_SIZE[0]
            fit.box(p, ai, bc, zs + PROUD, CELL_SIZE[0] - CELL_SIZE[3], CELL_SIZE[1], CELL_SIZE[2], "black")
            zt = zs + PROUD + CELL_SIZE[2]
            for k in (-1, 1):
                fit.vcyl(p, ai + k * CELL_SIZE[0] * TERMINAL[2], bc, zt, zt + TERMINAL[1], TERMINAL[0],
                         "trim" if k > 0 else "steel", DECOR)
    fit.serve(p, a - BATTERY[0] / 2, bay.front, a + BATTERY[0] / 2, bay.front, 0, -bay.side)


def exhaust(fit, p, a, b, z0):
    """The exhaust: a bellows off the manifold, the pipe in its lagging with bands, up to a collar under the lining."""
    fit.vcyl(p, a, b, z0, z0 + BELLOWS_H, EXHAUST[0], "steel")
    zl, top = z0 + BELLOWS_H, fit.h - COLLAR_T
    fit.vcyl(p, a, b, zl, top, EXHAUST[1], "steel")
    for zb in frange(zl + LAG_BAND[1] - LAG_BAND[0] / 2, top - LAG_BAND[1] / 2, LAG_BAND[1]):
        fit.vcyl(p, a, b, zb, zb + LAG_BAND[0], EXHAUST[1] + LAG_BAND[0], "black", DECOR)
    fit.collar(p, a, b, EXHAUST[1], EXHAUST[1])


def day_tank(fit, bay):
    """The fuel day tank on legs in its bund, a level gauge on brackets and a fill cap."""
    length, depth = DAY_TANK[0] + BUND[2], DAY_TANK[1] + BUND[2]
    a = bay.take(length, depth)
    if a is None:
        return no_room(fit, "the day tank")
    p = fit.piece("day_tank")
    s, bc = bay.side, bay.b(depth / 2)
    fit.box(p, a, bc, 0, length, depth, PROUD, "steel")
    for kb in (-1, 1):
        fit.box(p, a, bc + kb * (depth / 2 - BUND[1] / 2), PROUD, length, BUND[1], BUND[0], "steel")
    for ka in (-1, 1):
        fit.box(p, a + ka * (length / 2 - BUND[1] / 2), bc, PROUD, BUND[1], depth - 2 * BUND[1], BUND[0], "steel")
        for kb in (-1, 1):
            fit.box(p, a + ka * (DAY_TANK[0] / 2 - LEG), bc + kb * (DAY_TANK[1] / 2 - LEG), PROUD, LEG, LEG,
                    DAY_TANK[3] - PROUD, "hood")
    z = DAY_TANK[3]
    fit.box(p, a, bc, z, DAY_TANK[0], DAY_TANK[1], DAY_TANK[2], "steel")
    face = bay.b(depth / 2 - DAY_TANK[1] / 2)
    g_in, g_out, g_d, g_br, g_lo = DAY_GAUGE
    ga, gb = a + DAY_TANK[0] / 2 - g_in, face - s * g_out
    fit.vcyl(p, ga, gb, z + g_out, z + DAY_TANK[2] - g_out, g_d, "glass", DECOR)
    for zg in (z + g_lo, z + DAY_TANK[2] - g_out):
        fit.box(p, ga, face - s * g_br, zg - STEM / 2, STEM, g_out, STEM, "steel", DECOR)
    top = z + DAY_TANK[2]
    fit.vcyl(p, a - FILL_CAP[0], bc, top, top + FILL_CAP[1], FILL_CAP[2], "black")
    fit.serve(p, a - length / 2, bay.front, a + length / 2, bay.front, 0, -s)


def fit_generator(fit):
    generator(fit, fit.bays[0])
    day_tank(fit, fit.bays[-1])
    battery_rack(fit, fit.bays[-1])
    for bay in fit.bays:
        fill(fit, bay, lambda f, b, n: control_panel(f, b, "transfer_panel"), PANEL[0], PANELS_MAX)


# ---------------------------------------------------------------------------------------------------- chillers
def chiller(fit, bay):
    """A chiller: plinth, frame and saddles, evaporator and condenser shells with water boxes, the compressor and its
    motor on the evaporator, a control panel; flow and return risers with valves and gauges to the headers."""
    a = bay.take(CHILLER[0], CHILLER[1])
    if a is None:
        return no_room(fit, "a chiller")
    p = fit.piece("chiller")
    s, bc = bay.side, bay.b(CHILLER[1] / 2)
    fit.box(p, a, bc, 0, CHILLER[0], CHILLER[1], PLINTH_H, "wall")
    for kb in (-1, 1):
        fit.box(p, a, bc + kb * (CHILLER[1] / 2 - CH_RAIL), PLINTH_H, CHILLER[0] - 2 * CTRL[0], CH_RAIL, CH_RAIL,
                "steel")
    z = PLINTH_H + CH_RAIL
    shell_l = CHILLER[0] - SHELL_SHORT
    for ka in (-1, 1):
        fit.box(p, a + ka * shell_l / SADDLE[3], bc, z, SADDLE[1], CHILLER[1] - SADDLE[2], SADDLE[0], "hood")
    zs = z + SADDLE[0]
    be, bk = bc - s * SHELL_B[0], bc + s * SHELL_B[1]
    fit.hcyl(p, a, be, zs + SHELL_D[0] / 2, shell_l, SHELL_D[0], "hood")
    fit.hcyl(p, a, bk, zs + SHELL_D[1] / 2, shell_l, SHELL_D[1], "steel")
    ends = (a - shell_l / 2 - WATER_BOX[0] / 2, a + shell_l / 2 + WATER_BOX[0] / 2)
    for ka, ae in zip((-1, 1), ends):
        for bb, d in ((be, SHELL_D[0]), (bk, SHELL_D[1])):
            fit.hcyl(p, ae, bb, zs + d / 2, WATER_BOX[0], d + WATER_BOX[1], "steel")
            r = (d + WATER_BOX[1]) / 2 - BOLT[0]
            bolt_ring(fit, p, ae + ka * (WATER_BOX[0] / 2 + BOLT[1] / 2), bb, zs + d / 2, r)
    half = LAG_BAND[1] / 2
    for ai in frange(a - shell_l / 2 + half, a + shell_l / 2 - half, LAG_BAND[1]):
        fit.hcyl(p, ai, be, zs + SHELL_D[0] / 2, LAG_BAND[0], SHELL_D[0] + LAG_BAND[0], "black", DECOR)
    zt = zs + SHELL_D[0]
    for (ao, length, d), fin in ((COMPRESSOR, "hood"), (COMP_MOTOR, "steel")):
        fit.hcyl(p, a + ao, be, zt + d / 2, length, d, fin)
    inset, led_drop, leds = CTRL_SET
    for ka in (-1, 1):  # the control panel and the starter at the ends
        ac = a + ka * (CHILLER[0] / 2 - CTRL[0] / 2)
        fit.box(p, ac, bay.b(CTRL[1] / 2 + inset), PLINTH_H, CTRL[0], CTRL[1], CTRL[2], "steel")
        fit.front_door(p, ac, bay, PLINTH_H, CTRL[0], CTRL[2], inset=inset)
        fit.leds(p, ac, bay, inset - PROUD, PLINTH_H + CTRL[2] - led_drop, leds)
    zr = zt + REFRIG[1]
    for ka in (-1, 1):  # refrigerant lines from the compressor over to the condenser
        ar = a + ka * REFRIG[0]
        fit.hcyl(p, ar, (be + bk) / 2, zr, abs(bk - be), REFRIG[2], "steel", DECOR, yaw=90.0)
        fit.vcyl(p, ar, bk, zs + SHELL_D[1], zr + REFRIG[2] / 2, REFRIG[2], "steel", DECOR)
        fit.vcyl(p, ar, be, zt, zr + REFRIG[2] / 2, REFRIG[2], "steel", DECOR)
    for ae, bb, top in ((ends[0], be, zs + (SHELL_D[0] + WATER_BOX[1]) / 2 + SHELL_D[0] / 2),
                        (ends[1], bk, zs + (SHELL_D[1] + WATER_BOX[1]) / 2 + SHELL_D[1] / 2)):
        fit.riser(p, ae, bb, top, fit.run_z - HEADER_R, valve_at=top + RISER_VALVE, gauge_yaw=-90.0 * s)
    fit.serve(p, a - CHILLER[0] / 2, bay.front, a + CHILLER[0] / 2, bay.front, 0, -s)


def bolt_ring(fit, p, a, b, zc, r, yaw=0.0):
    """BOLTS bolt heads on a ring of radius r round (a, b, zc), on a face whose normal runs along yaw (0: along a,
    90: along b)."""
    across = 90.0 if yaw == 0.0 else 0.0
    ca, cb = math.cos(math.radians(across)), math.sin(math.radians(across))
    for k in range(BOLTS):
        ang = 2 * math.pi * k / BOLTS
        o = r * math.cos(ang)
        fit.hcyl(p, a + ca * o, b + cb * o, zc + r * math.sin(ang), BOLT[1], BOLT[0], "steel", DECOR, yaw=yaw)


def fit_chiller(fit):
    for n in range(2):
        chiller(fit, fit.bays[n % len(fit.bays)])
    for bay in fit.bays:
        if bay.cursor > bay.a0:
            p = fit.piece("headers")
            bc = bay.b(CHILLER[1] / 2)
            for b in (bc - bay.side * SHELL_B[0], bc + bay.side * SHELL_B[1]):
                fit.header(p, bay.a0, b, bay.cursor, b)
    for bay in fit.bays:  # the chilled water pumps in what's left
        pump_bank(fit, bay, PUMPS_MAX)


# ---------------------------------------------------------------------------------------------------- pumps
def pump_line(bay):
    """b of a pump set's volute and discharge riser."""
    return bay.b(PUMP[1] - PUMP_BASE[1] - MOTOR[1] - GUARD[0] - VOLUTE[1] / 2)


def pump_set(fit, bay, n):
    """A pump set on its plinth: base, motor with cooling rings and cowl, terminal box, coupling guard, volute and the
    discharge riser with its valve and gauge to the header."""
    a = bay.take(PUMP[0], PUMP[1])
    if a is None:
        return no_room(fit, "pump set %d" % n)
    p = fit.piece("pump_set")
    s = bay.side
    fit.box(p, a, bay.b(PUMP[1] / 2), 0, PUMP[0], PUMP[1], PLINTH_H, "wall")
    fit.box(p, a, bay.b(PUMP[1] / 2), PLINTH_H, PUMP[0] - 2 * PUMP_BASE[1], PUMP[1] - 2 * PUMP_BASE[1], PUMP_BASE[0],
            "steel")
    z = PLINTH_H + PUMP_BASE[0]
    bm = bay.b(PUMP[1] - PUMP_BASE[1] - MOTOR[1] / 2)
    fit.hcyl(p, a, bm, z + MOTOR[0] / 2, MOTOR[1], MOTOR[0], "hood", yaw=90.0)
    for bk in frange(bm - MOTOR[1] / 2 + MOTOR_FIN, bm + MOTOR[1] / 2 - MOTOR_FIN, MOTOR_FIN):
        fit.hcyl(p, a, bk, z + MOTOR[0] / 2, LAG_BAND[0], MOTOR[0] + LAG_BAND[0], "black", DECOR, yaw=90.0)
    fit.box(p, a, bm, z + MOTOR[0], PUMP_TBOX[0], PUMP_TBOX[0], PUMP_TBOX[1], "steel")
    bg = bm - s * (MOTOR[1] / 2 + GUARD[0] / 2)
    fit.box(p, a, bg, z, GUARD[0], GUARD[0], GUARD[1], "steel")
    bv = pump_line(bay)
    fit.hcyl(p, a, bv, z + VOLUTE[0] / 2, VOLUTE[1], VOLUTE[0], "hood", yaw=90.0)
    zc = z + VOLUTE[0] / 2
    fit.hcyl(p, a, bv - s * (VOLUTE[1] / 2 + SUCTION / 2), zc, SUCTION, 2 * PIPE_R, "steel", DECOR, yaw=90.0)
    bolt_ring(fit, p, a, bv - s * (VOLUTE[1] / 2 + SUCTION), zc, PIPE_R + BOLT[0], yaw=90.0)
    pc = bay.b(PUMP[1] / 2)
    for ka in (-1, 1):
        for kb in (-1, 1):
            fit.vcyl(p, a + ka * (PUMP[0] / 2 - BASE_BOLT_IN), pc + kb * (PUMP[1] / 2 - BASE_BOLT_IN), z, z + BOLT[1],
                     BOLT[0] * 2, "grate", DECOR)
    zr = z + VOLUTE[0]
    fit.riser(p, a, bv, zr, fit.run_z - HEADER_R, valve_at=zr + PUMP_VALVE, gauge_yaw=-90.0 * s)
    zf = zr + RISER_FLANGE
    fit.vcyl(p, a, bv, zf, zf + BOLT[1] * 2, 2 * PIPE_R + 2 * BOLT[0], "steel", DECOR)
    fit.serve(p, a - PUMP[0] / 2, bay.front, a + PUMP[0] / 2, bay.front, 0, -s)


def sump(fit, bay):
    """The sump pit: a kerb ring, its dark bottom, the Grate cover on the kerb, the float switch on its post."""
    a = bay.take(SUMP[0], SUMP[1])
    if a is None:
        return no_room(fit, "the sump")
    p = fit.piece("sump")
    s, bc = bay.side, bay.b(SUMP[1] / 2)
    k = SUMP[3]
    fit.box(p, a, bc, 0, SUMP[0] - 2 * k, SUMP[1] - 2 * k, PROUD, "black")
    for kb in (-1, 1):
        fit.box(p, a, bc + kb * (SUMP[1] / 2 - k / 2), 0, SUMP[0], k, SUMP[2], "wall")
    for ka in (-1, 1):
        fit.box(p, a + ka * (SUMP[0] / 2 - k / 2), bc, 0, k, SUMP[1] - 2 * k, SUMP[2], "wall")
    fit.box(p, a, bc, SUMP[2], SUMP[0] - k, SUMP[1] - k, PROUD, "grate")
    pa, pb = a + SUMP[0] / 2 - k * FLOAT_POST[0], bc + s * (SUMP[1] / 2 - k * FLOAT_POST[0])
    fit.vcyl(p, pa, pb, SUMP[2], SUMP[2] + FLOAT_POST[1], k * FLOAT_POST[2], "steel")
    fit.box(p, pa, pb, SUMP[2] + FLOAT_POST[1], FLOAT_BOX[0], FLOAT_BOX[1], FLOAT_BOX[2], "hood")
    fit.serve(p, a - SUMP[0] / 2, bay.front, a + SUMP[0] / 2, bay.front, 0, -s)


def control_panel(fit, bay, name):
    """A freestanding control panel on a black plinth: body, door, handle, LEDs, a display and an isolator."""
    a = bay.take(PANEL[0], PANEL[1])
    if a is None:
        return no_room(fit, "the " + name)
    p = fit.piece(name)
    h = min(PANEL[2], fit.top)
    fit.box(p, a, bay.b(PANEL[1] / 2 + KICK / 2), 0, PANEL[0], PANEL[1] - KICK, PLINTH_H, "black")
    fit.box(p, a, bay.b(PANEL[1] / 2), PLINTH_H, PANEL[0], PANEL[1], h - PLINTH_H, "steel")
    fit.front_door(p, a, bay, PLINTH_H, PANEL[0], h - PLINTH_H)
    fit.leds(p, a + PANEL_LEDS[0], bay, -PROUD, h - PANEL_LEDS[1], PANEL_LEDS[2])
    fit.box(p, a + DISPLAY[0], bay.b(-PROUD - LED_T / 2), h - DISPLAY[1], DISPLAY[2], LED_T, DISPLAY[3], "led", DECOR)
    fit.hcyl(p, a + ISOLATOR[0], bay.b(-PROUD - ISOLATOR[2] / 2), h - ISOLATOR[1], ISOLATOR[2], ISOLATOR[3], "hood",
             DECOR, yaw=90.0)
    fit.serve(p, a - PANEL[0] / 2, bay.front, a + PANEL[0] / 2, bay.front, 0, -bay.side)


def pump_bank(fit, bay, limit):
    """Pump sets along a bay from where it stands, as many as fit up to limit, and their header over them."""
    start = bay.start() if bay.cursor > bay.a0 else bay.a0
    n = fill(fit, bay, pump_set, PUMP[0], limit)
    if n > 0:
        p = fit.piece("pump_header")
        fit.header(p, start, pump_line(bay), bay.cursor, pump_line(bay))
    return n


def fit_pump(fit):
    other = fit.bays[-1]
    control_panel(fit, other, "pump_panel")
    sump(fit, other)
    for bay in fit.bays:
        pump_bank(fit, bay, PUMPS_MAX)


# ---------------------------------------------------------------------------------------------------- water tanks
def water_tank(fit, bay, n):
    """A sectional panel tank on steel bearers: body, panel flanges, a ladder on its face, a level gauge, a manhole,
    a vent and its inlet riser to a collar."""
    a = bay.take(TANK[0], TANK[1])
    if a is None:
        return no_room(fit, "tank %d" % n)
    p = fit.piece("water_tank")
    s = bay.side
    h = min(TANK[2], fit.top - TANK_BASE)
    lead = LADDER[1] + 2 * PROUD  # the ladder and the flanges stand in front of the body
    body_d = TANK[1] - lead
    bc = bay.b(lead + body_d / 2)
    first = a - TANK[0] / 2 + BEARERS[0]
    for ai in frange(first, a + TANK[0] / 2 - BEARERS[0], (TANK[0] - 2 * BEARERS[0]) / BEARERS[2]):
        fit.box(p, ai, bc, 0, BEARERS[1], body_d, TANK_BASE, "hood")
    z = TANK_BASE
    fit.box(p, a, bc, z, TANK[0], body_d, h, "steel")
    for ai in frange(a - TANK[0] / 2 + TANK_PANEL, a + TANK[0] / 2 - TANK_PANEL / 2, TANK_PANEL):
        fit.box(p, ai, bay.b(lead - PROUD / 2), z, FLANGE, PROUD, h, "steel", DECOR)
    for zi in frange(z + TANK_PANEL, z + h - TANK_PANEL / 2, TANK_PANEL):
        fit.box(p, a, bay.b(lead - PROUD), zi - FLANGE / 2, TANK[0], 2 * PROUD, FLANGE, "steel", DECOR)
    tank_panels(fit, p, bay, a, bc, lead, body_d, z, h)
    tank_ladder(fit, p, bay, a - TANK[0] / 2 + LADDER[3], lead, z + h)
    g_in, g_out, g_end, g_d, g_br = TANK_GAUGE
    ga, face = a + TANK[0] / 2 - g_in, lead - 2 * PROUD
    fit.vcyl(p, ga, bay.b(face - g_out), z + g_end, z + h - g_end, g_d, "glass", DECOR)
    for zg in (z + g_out, z + h - g_end):
        fit.box(p, ga, bay.b(face - g_out / 2), zg, STEM, g_out, g_br, "steel", DECOR)
    top = z + h
    fit.vcyl(p, a + MANHOLE[0], bc, top, top + MANHOLE[1], MANHOLE[2], "steel")
    fit.vcyl(p, a + VENT[0], bc, top, top + VENT[1], VENT[2], "steel")
    fit.riser(p, a + TANK_INLET, bc, top)
    fit.serve(p, a - TANK[0] / 2, bay.front, a + TANK[0] / 2, bay.front, 0, -s)


def tank_panels(fit, p, bay, a, bc, lead, body_d, z, h):
    """A sectional tank's pressed panels: a boss in each module on its front, ends and top, and bolts up its front
    flanges."""
    m = TANK_PANEL - 2 * BOSS_EDGE
    rows = [(zi, min(zi + TANK_PANEL, z + h)) for zi in frange(z, z + h - BOSS_ROW_MIN, TANK_PANEL)]
    cols = frange(a - TANK[0] / 2 + TANK_PANEL / 2, a + TANK[0] / 2, TANK_PANEL)
    for z0, z1 in rows:
        for ai in cols:
            fit.box(p, ai, bay.b(lead - BOSS_T / 2), z0 + BOSS_EDGE, m, BOSS_T, z1 - z0 - 2 * BOSS_EDGE, "steel",
                    DECOR)
        for ka in (-1, 1):
            for bi in frange(bc - body_d / 2 + TANK_PANEL / 2, bc + body_d / 2, TANK_PANEL):
                fit.box(p, a + ka * (TANK[0] / 2 + BOSS_T / 2), bi, z0 + BOSS_EDGE, BOSS_T,
                        min(m, body_d - 2 * BOSS_EDGE), z1 - z0 - 2 * BOSS_EDGE, "steel", DECOR)
    for ai in cols:
        for bi in frange(bc - body_d / 2 + TANK_PANEL / 2, bc + body_d / 2, TANK_PANEL):
            if abs(ai - (a + MANHOLE[0])) > TANK_PANEL / 2 and abs(ai - (a + TANK_INLET)) > TANK_PANEL / 2:
                fit.box(p, ai, bi, z + h, m, min(m, body_d - 2 * BOSS_EDGE), BOSS_T, "steel", DECOR)
    for ai in frange(a - TANK[0] / 2 + TANK_PANEL, a + TANK[0] / 2 - TANK_PANEL / 2, TANK_PANEL):
        for zb in frange(z + FLANGE_BOLT / 2, z + h - FLANGE_BOLT / 2, FLANGE_BOLT):
            fit.box(p, ai, bay.b(lead - PROUD - BOLT[1] / 2), zb, BOLT[0], BOLT[1], BOLT[0], "grate", DECOR)


def tank_ladder(fit, p, bay, a, lead, top):
    """A ladder up a tank's face: two rails, rungs at STAIR_RISER's pitch and stand-off brackets at its head."""
    t = LADDER[2]
    b = bay.b(t / 2)
    for k in (-1, 1):
        fit.box(p, a + k * (LADDER[0] / 2 - t / 2), b, 0, t, t, top + LADDER[4], "steel")
    rise = fit.house["STAIR_RISER"]
    for zr in frange(rise, top, rise):
        fit.box(p, a, b, zr, LADDER[0] - 2 * t, t, t, "steel")
    for k in (-1, 1):
        fit.box(p, a + k * (LADDER[0] / 2 - t / 2), bay.b(t + (lead - 2 * PROUD - t) / 2), top - 2 * t, t,
                lead - 2 * PROUD - t, t, "steel")


def fit_water_tanks(fit):
    for n in range(2):
        water_tank(fit, fit.bays[n % len(fit.bays)], n + 1)
    for bay in fit.bays:  # the booster pumps in what's left
        pump_bank(fit, bay, PUMPS_MAX)


# ---------------------------------------------------------------------------------------------------- data room
def suppression_bank(fit, bay):
    """The fire suppression cylinder bank: cylinders with valve heads, a rail behind them, a manifold over them and
    its riser to a collar."""
    pitch = CYL[0] + CYL[2]
    length = CYL_N * pitch
    a = bay.take(length, CYL[0] + CYL_RAIL[0])
    if a is None:
        return no_room(fit, "the suppression bank")
    p = fit.piece("suppression_bank")
    s, bc = bay.side, bay.b(CYL[0] / 2)
    for i in range(CYL_N):
        ai = a - length / 2 + pitch * (i + 0.5)
        fit.vcyl(p, ai, bc, 0, CYL[1], CYL[0], "hood")
        fit.vcyl(p, ai, bc, CYL[1], CYL[1] + CYL_HEAD[1], CYL_HEAD[0], "steel")
        fit.box(p, ai, bc - s * (CYL[0] / 2 + LED_T / 2), CYL[1] * CYL_LABEL[2], CYL[0] * CYL_LABEL[0], LED_T,
                CYL_LABEL[1], "steel", DECOR)
    fit.box(p, a, bc + s * (CYL[0] / 2 + CYL_RAIL[0] / 2), 0, length, CYL_RAIL[0], CYL[1] * CYL_RAIL[1], "steel")
    zm = CYL[1] + CYL_HEAD[1]
    fit.hcyl(p, a, bc, zm + PIPE_R, length, 2 * PIPE_R, "steel")
    fit.riser(p, a + length / 2 - PIPE_R, bc, zm + 2 * PIPE_R)
    fit.serve(p, a - length / 2, bay.front, a + length / 2, bay.front, 0, -s)


def rack(fit, p, bay, a_face, facing, bi, h):
    """One server rack, its front at a = a_face: back, side panels, top and plinth; servers stacked between the sides,
    each with its LED and ears; a glass door with a handle in front."""
    s, back = bay.side, a_face - facing * RACK[1]
    inner = RACK[0] - 2 * RACK_SIDE
    fit.box(p, back + facing * RACK_SIDE / 2, bi, 0, RACK_SIDE, inner, h, "black")
    for k in (-1, 1):
        fit.box(p, a_face - facing * RACK[1] / 2, bi + k * (RACK[0] / 2 - RACK_SIDE / 2), 0, RACK[1], RACK_SIDE, h,
                "black")
    deep = RACK[1] - RACK_SIDE
    am = a_face - facing * deep / 2
    fit.box(p, am, bi, 0, deep, inner, RACK_FOOT, "black")
    fit.box(p, am, bi, h - RACK_FOOT, deep, inner, RACK_FOOT, "black")
    unit = (h - 2 * RACK_FOOT) / SERVERS
    for k in range(SERVERS):
        zk = RACK_FOOT + k * unit
        fit.box(p, am, bi, zk, deep, inner, unit, "hood" if k % SERVER_STEEL else "steel")
        off = inner * RACK_FACE[0]
        fit.box(p, a_face + facing * LED_T / 2, bi - s * off, zk + unit / 2 - LED / 2, LED_T, LED, LED, "led", DECOR)
        fit.box(p, a_face + facing * LED_T / 2, bi + s * off, zk + unit / 2 - LED / 4, LED_T, inner * RACK_FACE[1],
                LED / 2, "grate", DECOR)
    fit.box(p, a_face + facing * (2 * LED_T + PROUD / 2), bi, RACK_FOOT, PROUD, RACK[0] - SEAM, h - 2 * RACK_FOOT,
            "glass", DECOR)
    fit.box(p, a_face + facing * (2 * LED_T + PROUD + HANDLE[1] / 2), bi + s * (RACK[0] / 2 - RACK_FACE[2]),
            h / 2 - HANDLE[2] / 2, HANDLE[1], HANDLE[0], HANDLE[2], "steel", DECOR)


def rack_row(fit, bay, a_face, facing, count):
    """A row of server racks set across a bay, their fronts at a = a_face facing +a or -a. Returns its piece and its
    far b."""
    p = fit.piece("rack_row")
    h = min(RACK[2], fit.top)
    for i in range(count):
        rack(fit, p, bay, a_face, facing, bay.b(RACK[0] * (i + 0.5)), h)
    far = bay.b(RACK[0] * count)
    fit.serve(p, a_face, bay.b(0), a_face, far, facing, 0)
    return p, far


def data_racks(fit, bay):
    """Rack rows across a bay in pairs facing a cold aisle (a glass roof lapping the racks' tops, a header frame at the
    walkway end), hot aisles between pairs, a cable tray over each row."""
    count = min(RACKS_MAX, int((bay.depth - FACE_SET) // RACK[0]))
    if count < 1:
        return no_room(fit, "rack rows")
    gap = AISLE + 2 * FACE_SET
    pair = 2 * RACK[1] + gap
    h = min(RACK[2], fit.top)
    while bay.room_left() >= pair:
        a = bay.take(pair, RACK[0] * count)
        lo, hi = a - pair / 2, a + pair / 2
        p1, far = rack_row(fit, bay, lo + RACK[1], 1, count)
        p2, _ = rack_row(fit, bay, hi - RACK[1], -1, count)
        fit.box(p1, a, (bay.b(0) + far) / 2, h, gap + 2 * CONTAIN_LAP, abs(far - bay.b(0)), PROUD, "glass",
                FLAG_NO_SHADOW)
        fit.box(p1, a, bay.b(CONTAIN_HEADER[0]), h - CONTAIN_HEADER[2], gap, CONTAIN_HEADER[1], CONTAIN_HEADER[2],
                "hood")
        for ar in (lo + RACK[1] / 2, hi - RACK[1] / 2):
            fit.tray(p2, ar, bay.b(0), ar, far)


def fit_data(fit):
    for bay in fit.bays:
        data_racks(fit, bay)
    suppression_bank(fit, fit.bays[-1])


# ---------------------------------------------------------------------------------------------------- deep storage
def store_row(fit, bay, a_back, facing, length):
    """A row of pallet racking set across a bay, its back at a_back and its front facing +a or -a: upright frames with
    foot plates and ties, front and back beams a level, Grate decks, beam labels and stored loads."""
    p = fit.piece("racking")
    a_front = a_back + facing * STORE_D
    ac = (a_back + a_front) / 2
    bays_n = max(1, int(length // STORE_BAY))
    level_h = (fit.top - STORE_FOOT) / STORE_LEVELS
    post_h = STORE_FOOT + (STORE_LEVELS - 1) * level_h + UPRIGHT + PROUD
    for i in range(bays_n + 1):
        bi = bay.b(min(i * STORE_BAY + UPRIGHT / 2, length - UPRIGHT / 2))
        for k in (-1, 1):
            ak = ac + k * (STORE_D / 2 - UPRIGHT / 2)
            fit.box(p, ak, bi, 0, UPRIGHT, UPRIGHT, post_h, "steel")
            fit.box(p, ak, bi, 0, 2 * UPRIGHT, 2 * UPRIGHT, LED_T, "hood", DECOR)
        for zt in frange(STORE_FOOT + level_h / 2, post_h - level_h / 2, level_h):
            fit.box(p, ac, bi, zt, STORE_D - 2 * UPRIGHT, UPRIGHT / 2, UPRIGHT / 2, "steel", DECOR)
    for i in range(bays_n):
        b0, b1 = i * STORE_BAY + UPRIGHT, min((i + 1) * STORE_BAY, length - UPRIGHT)
        bm, span = bay.b((b0 + b1) / 2), b1 - b0
        for lv in range(STORE_LEVELS):
            zl = STORE_FOOT + lv * level_h
            for k in (-1, 1):
                fit.box(p, ac + k * (STORE_D / 2 - UPRIGHT / 2), bm, zl, UPRIGHT, span, UPRIGHT, "steel")
            fit.box(p, ac, bm, zl + UPRIGHT, STORE_D, span, PROUD, "grate")
            fit.box(p, a_front + facing * LED_T / 2, bm, zl + UPRIGHT * LABEL[2], LED_T, LABEL[0], LABEL[1], "steel",
                    DECOR)
            if lv < STORE_LEVELS - 1 or level_h - UPRIGHT - PROUD > LOAD_H[0]:
                loads(fit, p, ac, bm, zl + UPRIGHT + PROUD, span, min(level_h - LOAD_H[0], LOAD_H[1]), i + lv)
    fit.serve(p, a_front, bay.b(0), a_front, bay.b(length), facing, 0)


def loads(fit, p, a, b, z0, span, h, k):
    """Two stored loads on a deck, alternating: a pair of stacked crates, or two drums with their lids."""
    w = (span - (LOADS + 1) * LOAD_GAP) / LOADS
    deep = STORE_D - 2 * LOAD_GAP
    low_share, upper, strap_z, strap_h, strap_w = CRATE
    for j in (-1, 1):
        bj = b + j * (w / 2 + LOAD_GAP / 2)
        if (k + j) % 2 == 0:
            low = h * low_share
            fit.box(p, a, bj, z0, deep, w, low, "oak")
            fit.box(p, a, bj, z0 + low, deep * upper, w * upper, h - low, "oak")
            fit.box(p, a, bj, z0 + low * strap_z, deep + LED_T * 2, w * strap_w, low * strap_h, "black", DECOR)
        else:
            d = min(w, deep / 2)
            for e in (-1, 1):  # two drums, each centred in its half of the depth
                fit.vcyl(p, a + e * deep / 4, bj, z0, z0 + h, d, "hood")
                fit.vcyl(p, a + e * deep / 4, bj, z0 + h, z0 + h + LED_T, d * DRUM_LID, "steel", DECOR)


def storage(fit, bay):
    """Back-to-back racking rows across a bay, AISLE between them, as the stores'."""
    pair = 2 * STORE_D
    while bay.room_left() >= pair:
        a = bay.take(pair, bay.depth - FACE_SET)
        store_row(fit, bay, a, -1, bay.depth - FACE_SET)
        store_row(fit, bay, a, 1, bay.depth - FACE_SET)


def fit_deep_storage(fit):
    for bay in fit.bays:
        storage(fit, bay)


FITS = {
    "hv_switch": fit_hv_switch,
    "transformer": fit_transformer,
    "generator": fit_generator,
    "chiller": fit_chiller,
    "pump": fit_pump,
    "water_tanks": fit_water_tanks,
    "data": fit_data,
    "deep_storage": fit_deep_storage,
}
assert set(FITS) == set(KINDS), "seoul_below_plant: every kind has a fit"


# ---------------------------------------------------------------------------------------------------- rooms
def door_signs(fit):
    """A bilingual plate over each door on its wall's corridor face, its back FIT_OFF off the face."""
    room, kit, H = fit.room, fit.kit, fit.house
    rf = kit.Frame.of(room)
    ko, en = KINDS[room["kind"]]
    p = fit.piece(SIGN_ROLE)
    first = fit.w.count() + 1
    line = H["SIGN_LINE"] * H["SIGN_LEADING"] + H["SIGN_MARGIN"]  # a plate row's height (kit.sign's)
    zc = H["DOOR_OPENING_H"] + H["CASING_W"] + H["SIGN_OVER_HEAD"] + line + line / 2  # the upper plate's centre
    for door in room["doors"]:
        u, v = door_centre(room, door)
        out = DOOR_OUT[door["side"]]
        t = H["WALL_T"]
        ou, ov = math.cos(math.radians(out)), math.sin(math.radians(out))
        kit.sign(fit.w, rf, u + ou * t, v + ov * t, zc, out, ko, en, model=fit.model, off=H["FIT_OFF"],
                 meta=p.meta)
    return list(range(first, fit.w.count() + 1))


def walk_trays(fit):
    """A cable tray over each bay's walkway edge, the room's length from the entry aisle to the far wall's clearance."""
    p = fit.piece("walkway_trays")
    off = fit.house["TRAY_W"] / 2 + PROUD
    for bay in fit.bays:
        b = bay.front - bay.side * off
        fit.tray(p, -fit.L / 2 + AISLE / 2, b, fit.L / 2 - WALL_CLEAR / 2, b)


def fit_room(w, room, kit, ids=None):
    """One room's shell and fit (module header)."""
    ids = {} if ids is None else ids
    model = w.model(room["name"])
    fit = Fit(w, kit, room, model, ids)
    first_shell = w.count() + 1
    shell = kit.room_shell(w, room, finishes={"floor": kit.FIN["floor_plant"]}, model=model, lights=LIGHT_KIND,
                           floor_cuts=(fit.trench_cut(),))
    last_shell = w.count()
    fit.model_start = w.count()
    first_fit = w.count() + 1
    p = fit.piece("trench")
    a0, a1, b = fit.trench()
    kit.drain_channel(w, fit.f, a0, b, a1, b, 0.0, TRENCH_W, model=fit.model, meta=p.meta)
    FITS[room["kind"]](fit)
    walk_trays(fit)
    signs = door_signs(fit)
    return {
        "frame": fit.frame, "L": fit.L, "W": fit.W, "door": fit.door, "walk": fit.walk,
        "pieces": [{"name": q.name, "service": q.service, "normal": q.normal} for q in fit.pieces
                   if q.service is not None],
        "shell": shell, "shell_parts": (first_shell, last_shell), "fit_parts": (first_fit, w.count()),
        "signs": signs, "runs": list(fit.runs), "models": list(fit.models),
    }


def build(ctx, layout, w, kit):
    """Every L2 plant room's shell and fit (module header)."""
    del ctx  # the rooms carry every position; the ctx isn't read
    ids = {}
    for room in layout[LAYOUT_ROOMS]:
        if room["level"] == LEVEL and room["kind"] in KINDS:
            fit_room(w, room, kit, ids)
