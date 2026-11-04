#!/usr/bin/env python3
"""The corridor module's shared layer (brief 42 answers 23, 43 to 48; s5's fit-out contract; seoul_below_corridor.py
is the module the fit-out calls): the layout keys and archive roles, every named value with its why, the name tables
(wayfinding plates, keywords, element kinds, end states, flags), the sizes the corridors and risers build with (dims),
the plan geometry helpers, right_wedge and the wall-slot search. Pure Python 3, stdlib only; not run by Rojo (.py).
It imports no sibling module; seoul_below_corridor and seoul_below_corridor_risers import from it. Its warnings and
errors, and those of the modules that import it, carry the corridor module's name (WHO); warnings carry WARN.

API (seoul_below_corridor's header has the module's whole API)
    dims(ctx, kit) -> Dims                  the sizes the corridor module builds with
    right_wedge(w, r, a, b, z0, z1, *, finish, meta, flags, model)   a plan right triangle as a WedgePart

The suite: python3 studio/context/tests/seoul_below_corridor_test.py
"""
import collections
import math
import os
import re
import runpy
import sys

HERE = os.path.dirname(os.path.abspath(__file__))

WHO = "seoul_below_corridor"

# ---------------------------------------------------------------------------------------------------- layout keys
CORRIDORS = "Corridors"
RISERS = "Risers"
ROOMS = "Rooms"
STAIRS = "Stairs"
LIFTS = "Lifts"
DOCK = "Dock"
SIDE_L, SIDE_R, END_A, END_B = "L", "R", "A", "B"
OPENING_SIGN, SIGN_KO, SIGN_EN = "sign", "ko", "en"   # an opening's plate text {ko, en} (empty: the names choose)
ROOM_SIDES = ("u-", "u+", "v-", "v+")

# ---------------------------------------------------------------------------------------------------- archive roles
GROUP = "basement"
ROLE_WALL = "service_tunnel_wall"
ROLE_FLOOR = "service_tunnel_floor"
ROLE_CABLE = "buried_cable_route"
ROLE_SHAFT = "production_shaft"

# ---------------------------------------------------------------------------------------------------- named values
# Studs unless said; each says why it is the size it is.
MODEL_SEP = "/"                 # model names "<record>/<k>", so a model names its record (model_record)
SEGMENT_TILES = 6               # floor tiles per corridor model: 6 x LOWER_TILE = 96 studs, a few hundred parts a
                                # model (well under the contract's ~1,000), six light pitches
BAND_EVERY_TILES = 2            # a paving band in place of every second cross joint: one between each pair of pools
MITRE_MAX = 60.0                # degrees: chords turning more than this are a junction, not an arc
MITRE_TOL = 1e-6                # degrees: float noise in a turn the layout makes exactly MITRE_MAX
JOIN_TOL = 0.01                 # chord ends closer than this are one point
FILL_MIN = 1e-3                 # a mitre's outer triangle narrower than this (a straight continuation) needs no fill
DRAIN_W = 1.0                   # the grated channel's width (0.3 m, a slot drain's grate)
TRAY_INSET = 1.5                # the tray's centreline off the right wall face: half the kit's tray and its stand-off
TRAY_DROP = 1.0                 # the tray's underside under the lining: room to lay cables in from below
PIPE_DROP = 1.2                 # the pipes' axis under the lining: their hangers' drop
PIPE_RUNS = (                   # (inset of the axis off the left wall face, radius, FIN role)
    (1.0, 0.4, "steel"),        # the fire main (0.24 m), nearest the wall: the hose cabinets' feed
    (2.2, 0.3, "hood"),         # chilled water, insulated in matte black (0.18 m)
    (3.2, 0.25, "steel"),       # the drainage rising main (0.15 m)
)
SERVICES_DEPTH = 2.0            # every overhead service hangs within this under the lining; signs stay below it
OPENING_MARGIN = 1.5            # wall fixtures and segment cuts keep this far from an opening's jamb (a casing and a
                                # hand's room)
END_MARGIN = 2.0                # and this far from a corridor's end or mitre
FIRE_STEP = 0.5                 # the step a wall fixture's slot search moves by
# fire hose cabinet: a surface-mounted steel box, glazed door, the reel inside
CAB_W, CAB_H, CAB_D = 2.6, 2.6, 0.7     # 0.78 m square, 0.21 m deep: a hose-reel cabinet
CAB_Z = 2.8                     # its bottom over the floor (0.84 m): the reel at a standing hand's height
CAB_SKIN = 0.1                  # its sheet steel (back, sides, top and bottom)
CAB_FRAME = 0.15                # its door frame's face width
CAB_DOOR_T = 0.1                # its door's thickness, proud of the body
REEL_R, REEL_T = 1.0, 0.4       # the hose reel inside it: radius and width
HANDLE = 0.15                   # a handle's section (cabinets' leaves)
HANDLE_L = 0.8                  # and its length
HOSE_EVERY_M = 45.0             # metres between hose cabinets: a 30 m hose reaches 22.5 m either way with slack
# extinguisher: on a wall bracket, one beside each cabinet and one midway between
EXT_R, EXT_H = 0.3, 1.8         # body radius and height (a 6 kg extinguisher, 0.18 x 0.54 m)
EXT_HEAD = 0.35                 # its valve head's height, part of EXT_H
EXT_Z = 1.2                     # its foot over the floor, on its bracket
EXT_STANDOFF = 0.15             # the bracket's plate and arm between the wall's fit-out line and the body
EXT_BESIDE = 2.0                # its axis past the cabinet's edge when it stands beside one
# blade sign: a fin projecting from the wall at a junction, a plate on each face
BLADE_T = 0.2                   # the fin's thickness
BLADE_JAMB = 1.0                # its face off the opening's upstream jamb, past the door casing
SIGN_OVER = 1.0                 # a fixture's sign: its pair's centre this far over the fixture's top

FIN_ROLES = ("wall", "slab", "wall_dark", "floor", "ceiling", "skirting", "trim", "steel", "grate", "hood", "glass",
             "black")
FLAG_STRUCT, FLAG_DECOR, FLAG_JOINT = "s", "d", "dn"

WAYFINDING = {                  # destination key -> (Korean, English): one plate, Korean over English
    "STAGE": ("무대", "STAGE"),
    "NEEDLE": ("바늘", "NEEDLE"),
    "GUST": ("바람", "GUST"),
    "SKY_GATE": ("하늘문", "SKY GATE"),
    "DOCK": ("하역장", "DOCK"),
    "PLANT": ("기계층", "PLANT"),
    "EXIT": ("출구", "EXIT"),
    "ENTRANCE": ("정문", "MAIN ENTRANCE"),
    "CONCOURSE": ("콘코스", "CONCOURSE"),
    "CONTROL": ("공연제어실", "SHOW CONTROL"),
    "STORES": ("창고", "STORES"),
    "WORKSHOP": ("작업장", "WORKSHOP"),
    "CREW": ("직원실", "CREW"),
    "GREEN": ("대기실", "GREEN ROOM"),
    "LIFT": ("승강기", "LIFT"),
    "STAIR": ("계단", "STAIRS"),
}
COMPOUND_KO, COMPOUND_EN = "%s 구역", "COMPOUND %s"
FIRE_HOSE = ("소화전", "FIRE HOSE")
EXTINGUISHER = ("소화기", "EXTINGUISHER")
# A `to` name's words -> its destination key, most specific first (a "ConcourseStair" signs the CONCOURSE).
KEYWORDS = (
    (("stage",), "STAGE"), (("needle",), "NEEDLE"), (("gust",), "GUST"), (("sky", "gate"), "SKY_GATE"),
    (("skygate",), "SKY_GATE"), (("dock",), "DOCK"), (("loading",), "DOCK"), (("plant",), "PLANT"),
    (("entrance",), "ENTRANCE"), (("concourse",), "CONCOURSE"), (("control",), "CONTROL"), (("store",), "STORES"),
    (("stores",), "STORES"), (("workshop",), "WORKSHOP"), (("crew",), "CREW"), (("staff",), "CREW"),
    (("green",), "GREEN"), (("exit",), "EXIT"), (("street",), "EXIT"), (("lift",), "LIFT"), (("stair",), "STAIR"),
    (("stairs",), "STAIR"),
)
COMPOUND_RE = re.compile(r"^t0[1-8]$")
KIND_CORRIDOR, KIND_ROOM, KIND_STAIR, KIND_LIFT, KIND_PIT, KIND_UNKNOWN = (
    "corridor", "room", "stair", "lift", "pit", "unknown")
JUNCTION_KINDS = (KIND_CORRIDOR, KIND_STAIR, KIND_PIT, KIND_LIFT)
END_OPEN, END_WALL, END_MITRE = "open", "wall", "mitre"
LIGHT_KIND = "HwaWalkDown"


def _warn(msg):
    """Something the corridors leave out or change: on stderr as "seoul_below_corridor: WARN <msg>"."""
    print("%s: WARN %s" % (WHO, msg), file=sys.stderr)


# ---------------------------------------------------------------------------------------------------- dims
Dims = collections.namedtuple("Dims", (
    "t slab_t roof_t lining_t door_h door_open_h door_single finish_t skirting_h skirting_d fit_off casing_w "
    "casing_d tile joint set band_w tray_w glow_half ceiling_clear sign_w sign_ph sign_margin segment_len light_every "
    "hose_every wall_zone studs fin"))


def _archive_section(ctx, role, field):
    objs = ctx.role(role)
    if len(objs) == 0:
        raise ValueError("%s: the archive has no %s, whose section the corridors use" % (WHO, role))
    return ctx.studs(objs[0]["geometry"][field])


def dims(ctx, kit):
    """The sizes this module builds with (module docstring)."""
    h = kit.house()
    district = runpy.run_path(os.path.join(HERE, "district_plan.py"), run_name="notmain")
    for role in FIN_ROLES:
        if role not in kit.FIN:
            raise ValueError("%s: kit.FIN has no %r role" % (WHO, role))
    slab_t = _archive_section(ctx, ROLE_FLOOR, "section_height_m")
    tile = h["LOWER_TILE"]
    fit = h["FIT_OFF"]
    return Dims(
        t=_archive_section(ctx, ROLE_WALL, "section_width_m"), slab_t=slab_t,
        roof_t=slab_t,               # the buried roof as thick as the floor slab the archive gives
        lining_t=h["FINISH_T"],      # the ceiling lining: a finish layer, as the kit's room lining
        door_h=h["DOOR_H"], door_open_h=h["DOOR_OPENING_H"], door_single=h["DOOR_W_SINGLE"],
        finish_t=h["FINISH_T"], skirting_h=h["SKIRTING_H"], skirting_d=h["SKIRTING_D"],
        fit_off=fit, casing_w=h["CASING_W"], casing_d=h["CASING_D"], tile=tile, joint=h["JOINT"],
        set=h["COPLANAR_SET"], band_w=district["DETAIL_PLACES"]["band_w"], tray_w=h["TRAY_W"],
        glow_half=h["GLOW_W"] / 2 + h["DOWNLIGHT_RING"],  # kit.glow_line's channel: the strip and a lip each side
        ceiling_clear=h["HWA_CEILING_CLEAR"], sign_w=h["SIGN_W"],
        sign_ph=h["SIGN_LINE"] * h["SIGN_LEADING"] + h["SIGN_MARGIN"],  # one row's plate, as kit.sign makes it
        sign_margin=h["SIGN_MARGIN"],
        segment_len=SEGMENT_TILES * tile,
        light_every=tile,            # HwaWalkDown's 60 deg cone from a ceiling about 14 up lights a pool about 16
                                     # across, so a light every tile makes the pools meet along the walk
        hose_every=ctx.studs(HOSE_EVERY_M),
        wall_zone=fit + max(CAB_D + CAB_DOOR_T + HANDLE, EXT_STANDOFF + 2 * EXT_R),
        studs=ctx.studs, fin=kit.FIN)


# ---------------------------------------------------------------------------------------------------- plan geometry
def _sub(p, q):
    return (p[0] - q[0], p[1] - q[1])


def _add(p, q, k=1.0):
    return (p[0] + k * q[0], p[1] + k * q[1])


def _len(p):
    return math.hypot(p[0], p[1])


def _rot(p, deg):
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    return (p[0] * c - p[1] * s, p[0] * s + p[1] * c)


def _cross(p, q):
    return p[0] * q[1] - p[1] * q[0]


def _turn(d1, d2):
    """The signed angle (degrees, CCW positive) from direction d1 to d2."""
    return math.degrees(math.atan2(_cross(d1, d2), d1[0] * d2[0] + d1[1] * d2[1]))


def right_wedge(w, r, a, b, z0, z1, *, finish, meta, flags, model):
    """A WedgePart filling the plan right triangle r, a, b (r the right angle) from z0 to z1. Pitch 90 stands the
    wedge's extrusion axis up, so its right-triangle section lies in plan: by rows.md's transform its local Y then
    reads plan -x and local Z plan -y before yaw, the right angle at local (-Y, +Z)."""
    la, lb = _len(_sub(a, r)), _len(_sub(b, r))
    ea, eb = _sub(a, r), _sub(b, r)
    ea, eb = (ea[0] / la, ea[1] / la), (eb[0] / lb, eb[1] / lb)
    if _cross(ea, eb) > 0:  # the local-Y leg must turn clockwise to the local-Z leg
        ea, eb, la, lb = eb, ea, lb, la
    yaw = math.degrees(math.atan2(-ea[1], -ea[0]))
    c = _add(_add(r, ea, la / 2), eb, lb / 2)
    return w.wedge(c[0], c[1], (z0 + z1) / 2, z1 - z0, lb, la, yaw, 90.0, 0.0, finish=finish, meta=meta,
                   flags=flags, model=model)

# ---------------------------------------------------------------------------------------------------- slot search
def _blocked(ch, side, margin):
    return [(o["s"] - o["width"] / 2 - margin, o["s"] + o["width"] / 2 + margin) for o in ch.side_openings(side)]


def _nearest_free(target, blocked, lo, hi, half):
    """The point nearest target within lo..hi whose span target +/- half misses every blocked interval, or None."""
    for i in range(int((hi - lo) / FIRE_STEP) + 2):
        for x in (target + i * FIRE_STEP, target - i * FIRE_STEP):
            if lo + half <= x <= hi - half and all(x + half <= b0 or x - half >= b1 for b0, b1 in blocked):
                return x
    return None
