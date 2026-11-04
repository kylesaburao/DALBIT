#!/usr/bin/env python3
"""The plant rooms (brief 42 answer 43): the fit-out of every L2 plant room below the stadium and of the L1 substation
and comms room, in the house's back-of-house language (studio/Workspace.README.lua sections 6, 7, 9: Stainless plant,
matte black Hood, Grate, board-formed Concrete, brass only as trim). s5's fit-out contract binds it (seoul_below_kit.py,
the row writer, the layout records). Python 3, stdlib only; not run by Rojo (.py). It emits rows into the writer and
returns nothing.

Files. This file is the module's facade (the API below, the shell, the door plates and the walkway trays) over two
siblings, imported one way only (facade -> equipment -> planner): seoul_below_plant_layout (the room planner: names,
clearances, the door frame Fit with its Bays and drawing helpers) and seoul_below_plant_equipment (each kind's pieces
and fit, KIND_DEPTH).

API
    KINDS                          the room kinds this module fits, each with its door sign (Korean over English)
    build(ctx, layout, w, kit)     every Room record in layout[LAYOUT_ROOMS] whose kind is in KINDS, on that kind's
                                   level (KIND_LEVEL: the plant rooms on LEVEL, the substation and comms room on
                                   L1): fit_room
    fit_room(w, room, kit, ids=None) -> dict
        one room: its model, the shell (kit.room_shell: the Concrete plant floor, a floor cut for the trench, the
        HwaWalkDown light lines over the walkway, kit.walkway_lines), the Grate trench down the walkway, the equipment
        in fit models under the room's (each at most about FIT_MODEL_CAP parts) and a bilingual plate over each door.
        Returns what the offline test checks:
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
from seoul_below_corridor_base import SERVICES_DEPTH  # noqa: E402 (the plate band's top under the ceiling)
from seoul_below_plant_equipment import FITS, KIND_DEPTH  # noqa: E402
from seoul_below_plant_layout import (  # noqa: E402
    AISLE, FACE_SET, KIND_LEVEL, KINDS, LAYOUT_ROOMS, PROUD, ROLE_PREFIX, TRENCH_W, WALL_CLEAR, Fit, door_centre,
)
from seoul_below_signs import corridor_plated  # noqa: E402

LAYOUT_CORRIDORS = "Corridors"  # the layout's Corridor records (their openings carry the corridor's own plates)

__all__ = (  # the module's API (the header): its own, and the planner's names its callers read
    "AISLE", "FACE_SET", "KINDS", "KIND_LEVEL", "LAYOUT_ROOMS", "ROLE_PREFIX", "build", "fit_room",
)

# ---------------------------------------------------------------------------------------------------- names
SIGN_ROLE = "door_sign"  # why= the door plates' component name
LIGHT_KIND = "HwaWalkDown"  # why= the brief: HwaWalkDown light over the walkways
DOOR_OUT = {"u-": 180.0, "u+": 0.0, "v-": -90.0, "v+": 90.0}  # why= each wall's corridor side, a room-frame yaw


# ---------------------------------------------------------------------------------------------------- rooms
def door_signs(fit, plated=frozenset()):
    """A bilingual plate over each door on its wall's corridor face, its back FIT_OFF off the face; none for a room
    the corridor's own plate over the opening (`plated`, corridor_plated's names) already signs."""
    room, kit, H = fit.room, fit.kit, fit.house
    if room["name"] in plated:
        return []
    rf = kit.Frame.of(room)
    ko, en = KINDS[room["kind"]]
    p = fit.piece(SIGN_ROLE)
    first = fit.w.count() + 1
    line = H["SIGN_LINE"] * H["SIGN_LEADING"] + H["SIGN_MARGIN"]  # a plate row's height (kit.sign's)
    zc = H["DOOR_OPENING_H"] + H["CASING_W"] + H["SIGN_OVER_HEAD"] + line  # the pair's centre (kit.sign centres it)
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


def fit_room(w, room, kit, ids=None, plated=frozenset()):
    """One room's shell and fit (module header)."""
    ids = {} if ids is None else ids
    model = w.model(room["name"])
    fit = Fit(w, kit, room, model, ids, KIND_DEPTH[room["kind"]])
    first_shell = w.count() + 1
    shell = kit.room_shell(w, room, finishes={"floor": kit.FIN["floor_plant"]}, model=model, lights=LIGHT_KIND,
                           floor_cuts=(fit.trench_cut(),), glow=fit.walk_glow())
    last_shell = w.count()
    fit.model_start = w.count()
    first_fit = w.count() + 1
    p = fit.piece("trench")
    a0, a1, b = fit.trench()
    kit.drain_channel(w, fit.f, a0, b, a1, b, 0.0, TRENCH_W, model=fit.model, meta=p.meta)
    FITS[room["kind"]](fit)
    walk_trays(fit)
    signs = door_signs(fit, plated)
    return {
        "frame": fit.frame, "L": fit.L, "W": fit.W, "door": fit.door, "walk": fit.walk,
        "pieces": [{"name": q.name, "service": q.service, "normal": q.normal} for q in fit.pieces
                   if q.service is not None],
        "shell": shell, "shell_parts": (first_shell, last_shell), "fit_parts": (first_fit, w.count()),
        "signs": signs, "runs": list(fit.runs), "models": list(fit.models),
    }


def build(ctx, layout, w, kit):
    """Every plant room's shell and fit on its kind's level (module header)."""
    del ctx  # the rooms carry every position; the ctx isn't read
    ids = {}
    plated = corridor_plated(layout.get(LAYOUT_CORRIDORS, ()), SERVICES_DEPTH, kit.house())
    for room in layout[LAYOUT_ROOMS]:
        if room["kind"] in KINDS and room["level"] == KIND_LEVEL[room["kind"]]:
            fit_room(w, room, kit, ids, plated)
