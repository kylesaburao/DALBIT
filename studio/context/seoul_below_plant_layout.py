#!/usr/bin/env python3
"""The plant rooms' room planner (brief 42 answer 43; seoul_below_plant.py is the module's facade): the names, the
clearances and the shared detail sizes, and the door frame every piece is placed in. Python 3, stdlib only; not run by
Rojo (.py). It imports no other plant module (the door signs' words are seoul_below_signs'); seoul_below_plant_equipment
and seoul_below_plant import it.

API
    KINDS, KIND_LEVEL, LAYOUT_ROOMS, LEVEL, L1, ROLE_PREFIX, FIT_SUFFIX, DOOR_ROT, the flags (SOLID, DECOR, GLAZING,
    LIT); the clearances (AISLE, WALKWAY_LARGE, LARGE_ROOM_W, WALL_CLEAR, FIT_MODEL_CAP, RUN_DROP, EQUIP_CLEAR,
    COLLAR_T, COLLAR_LIP, TRENCH_W) and
    the shared detail (PROUD, SEAM, HANDLE, FACE_SET, LED, LED_T, PIPE_R, HEADER_R, VALVE, WHEEL, GAUGE, STEM, EPS,
    HANDLE_IN)
    Fit(w, kit, room, model, ids, depth)   one room's fit in its door frame (seoul_below_plant's header, "Layout"):
                                           its walkway and Bays (depth: the kind's deepest row piece), its fit models
                                           and pieces, and the drawing helpers every piece uses
    Bay, Piece; fill(fit, bay, make, length, limit); door_centre(room, door); frange(a0, a1, step); no_room(fit, what)

The suite: python3 studio/context/tests/seoul_below_plant_test.py
"""
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)
from seoul_rows import FLAG_NO_SHADOW  # noqa: E402
from seoul_below_locks import LIT, LOCKED, TRIM_LOCKED  # noqa: E402 (the flag sets)
from seoul_below_signs import room_sign  # noqa: E402 (the door signs' words)

# ---------------------------------------------------------------------------------------------------- names
LAYOUT_ROOMS = "Rooms"  # the layout's list of Room records (the contract's step A key)
LEVEL = "L2"  # why= the plant level (answer 43)
FIT_SUFFIX = "Fit"  # why= a room's fit models are named <room><FIT_SUFFIX><n>
ROLE_PREFIX = "plant."  # why= house ids: house.basement.plant.<kind>.<nnn>
# the flags (seoul_below_locks): every part locked but what gives light (LIT, the LEDs); SOLID is Fit's default
SOLID = LOCKED
DECOR = TRIM_LOCKED  # why= small surface details: no collision, no shadow
GLAZING = FLAG_NO_SHADOW + LOCKED  # why= the aisle containment's roof glass: solid, no shadow

DOOR_ROT = {"u-": 0.0, "u+": 180.0, "v-": 90.0, "v+": -90.0}  # why= the turn from the room frame so a runs in from it

# answer 43's rooms and their bilingual door signs (Korean over English): a kind seoul_below_signs' ROOM_SIGNS names reads
# its words there (one name per room, answer 135); the chiller plant's are its own
KINDS = {kind: room_sign(kind, own) for kind, own in (
    ("hv_switch", None), ("transformer", None), ("generator", None), ("chiller", ("냉동기", "CHILLER")),
    ("pump", None), ("water_tanks", None), ("data", None), ("substation", None), ("comms", None))}
assert all(v is not None for v in KINDS.values()), "seoul_below_plant_layout: every plant kind has its door sign"
L1 = "L1"  # why= the service level: the substation's and the comms room's (step A's gallery C rooms)
KIND_LEVEL = {  # why= each kind's level: the plant rooms on LEVEL, the L1 electrical and comms rooms on L1
    kind: (L1 if kind in ("substation", "comms") else LEVEL) for kind in KINDS
}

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

    def __init__(self, w, kit, room, model, ids, depth):
        self.w, self.kit, self.room, self.ids, self.depth = w, kit, room, ids, depth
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
        if depth >= FACE_SET + self.depth:  # a row each side
            return (-walk / 2, walk / 2), [Bay(-walk / 2, -1, depth, a0, a1), Bay(walk / 2, 1, depth, a0, a1)]
        side = 1 if self.door[1] <= 0 else -1  # the walkway along the wall nearer the door
        edge = -side * W / 2
        front = edge + side * walk
        return tuple(sorted((edge, front))), [Bay(front, side, W - walk - WALL_CLEAR, a0, a1)]

    def trench(self):
        """The walkway trench's ends (a0, a1) and line b, in the door frame."""
        return -self.L / 2 + AISLE, self.L / 2 - WALL_CLEAR, (self.walk[0] + self.walk[1]) / 2

    def walk_glow(self):
        """The shell's glow lines over the walkway (kit.walkway_lines), room-local: the room's length down its
        middle."""
        b = (self.walk[0] + self.walk[1]) / 2
        (u0, v0), (u1, v1) = self.to_room(-self.L / 2, b), self.to_room(self.L / 2, b)
        return self.kit.walkway_lines(u0, v0, u1, v1, self.walk[1] - self.walk[0])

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
    def box(self, p, a, b, z0, sa, sb, sz, fin, flags=SOLID, yaw=0.0):
        return self.f.box(self.w, a, b, z0, sa, sb, sz, finish=self.FIN[fin], model=self.model, flags=flags,
                          meta=p.meta, yaw=yaw)

    def hcyl(self, p, a, b, zc, length, dia, fin, flags=SOLID, yaw=0.0):
        """A horizontal cylinder centred (a, b, zc), its axis along a turned by yaw."""
        return self.f.cyl(self.w, a, b, zc - dia / 2, length, dia, dia, finish=self.FIN[fin], model=self.model,
                          flags=flags, meta=p.meta, yaw=yaw)

    def vcyl(self, p, a, b, z0, z1, dia, fin, flags=SOLID):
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
        self.hcyl(p, a + ca * d, b + sb * d, zc, LED_T, GAUGE[0] - 2 * LED_T, "led", LIT, face_yaw)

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
            self.box(p, ai, bay.b(inset - LED_T - LED_T / 2), zc - LED / 2, LED, LED_T, LED, "led", LIT)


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
    """A piece a room has no room for: on stderr as "seoul_below_plant: WARN ...", never silently dropped."""
    print("seoul_below_plant: WARN %s: no room for %s; left out" % (fit.room["name"], what), file=sys.stderr)
