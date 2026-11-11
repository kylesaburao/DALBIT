#!/usr/bin/env python3
"""Phase 5o ground district plan: streets, blocks, buildings, layered levels, traffic and walkers.

Usage: district_plan.py [OUT.svg] [DistrictPlan.luau] [--car-samples]
Source of truth for the ground district at the foot of the towers (draft for b1's review).
It prints the checks (PASS or FAIL lines, like plans/render_plan.py), writes a plan drawing
and exports the generated Luau table DistrictPlan.luau.

Frames: plan x east, plan y north (as context_plan.py). Heights here are studs above the
street (z_local); world Y = GROUND_Z + z_local, world X = plan x, world Z = -plan y.
Tower data (slots, design extents, GROUND_Z, the floor module) come read-only from
context_plan.py; the own tower's core and lift lobby from studio/build/Plan.luau.
"""
import bisect
import functools
import html
import math
import random
import re
import runpy
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "gates"))
from kit_source import kit_text  # noqa: E402
sys.path.insert(0, str(HERE))
import district_cull as cull  # noqa: E402
CP = runpy.run_path(str(HERE / "context_plan.py"), run_name="notmain")
GROUND_Z = CP["GROUND_Z"]
FLOOR = CP["OWN_TOWER_FLOOR"]            # the building floor module (Plan Z_MAIN - Z_LOWER)
PLATE = CP["PLATE"]
PLAN_TEXT = (HERE.parent / "build" / "Plan.luau").read_text()


def plan_table(name):
    m = re.search(r"^\t" + name + r" = \{([^}]*)\},$", PLAN_TEXT, re.M)
    return [float(v) for v in m.group(1).split(",")]


CORE = plan_table("CORE")                # x0, y0, x1, y1 of the lift core (both lift banks)
CORE_DOOR = plan_table("CORE_DOOR")      # x0, x1 of the core's south lobby door
LOBBY_AXIS = (CORE_DOOR[0] + CORE_DOOR[1]) / 2

SEED = 20261030
M_PER_STUD = CP["M_PER_STUD"]

# --- towers -------------------------------------------------------------------------
# Ground footprint = the slot rect joined with every design extent that is not a sky bridge
# (NE-a's bridge rect is at altitude). Near towers get a street lobby at `lobby` (face, along).
OWN = dict(name="Dalbit", rect=(0.0, 0.0, PLATE, PLATE))
LOBBY_FACE = dict(NW="S", **{"NE-a": "S", "NE-b": "S"}, E="W", SE="N", SW="N")


def ground_rect(t):
    rs = [CP["rect"](t)] + CP["extents"](t)[:1 if "bridge" in t else None]
    return (min(r[0] for r in rs), min(r[1] for r in rs), max(r[2] for r in rs), max(r[3] for r in rs))


TOWERS = {t["name"]: dict(name=t["name"], tier=t["tier"], design=t["design"], rect=ground_rect(t), c=t["c"])
          for t in CP["TOWERS"]}
NEAR = [n for n, t in TOWERS.items() if t["tier"] == "near"]

# --- scale and levels (studs) -------------------------------------------------------
LANE = 11                 # 3.3 m: a Korean urban lane is 3.0-3.5 m
FILLET = 24               # curb corner radius at every street corner (7 m, a bus corner)
APRON = 2                 # a flush, mountable paving band inside each fillet (a truck apron) for rear off-tracking
SETBACK = 30              # a tower's plaza: at least this far from any curb
BUS_H = 11                # 3.3 m city bus, the tallest vehicle
CLEAR_MARGIN = 6          # over the bus: 17 studs (5.1 m) clear, above Korea's 4.5 m road standard
SIGN_ZONE = 3             # signal heads and street signs hang in this band under a deck
DECK_DEPTH = 4            # deck slab plus beams
DECK_Z = BUS_H + CLEAR_MARGIN + SIGN_ZONE + DECK_DEPTH   # walking surface of the deck and bridges
SUNKEN_Z = -14            # the sunken market floor (14 one-stud risers, README section 2)
TREAD = 2                 # stair tread; risers are one stud (README section 2)
GROUND_STOREY = DECK_Z    # shophouse ground floors are as tall as the deck, so it meets their second floors
LEVELS = dict(sunken=SUNKEN_Z, street=0, deck=DECK_Z)
MIN_WIDTH = dict(sidewalk=8, alley=12, plaza=8, crosswalk=8, sunken=8, deck=12, bridge=12, stair=12)

# --- streets ------------------------------------------------------------------------
# Korean names, all original (no real streets). EW streets: c = plan y; NS streets: c = plan x.
# span = the centrelines of the cross streets at the two ends. lanes per direction; median
# width; sidewalks (south/west side, north/east side).
STREETS = [
    dict(id="BV", name="Dalbit-daero", kr="달빛대로", axis="EW", c=-200, span=(-412, 965), lanes=3, median=10, sw=(16, 16),
         note="the boulevard: Dalbit's plaza to the north, SW and SE to the south"),
    dict(id="NS", name="Byeolbit-ro", kr="별빛로", axis="EW", c=430, span=(-412, 965), lanes=2, median=0, sw=(12, 12),
         note="north of Dalbit; the north towers' lobbies face it"),
    dict(id="NE", name="Gureum-gil", kr="구름길", axis="EW", c=792, span=(-412, 965), lanes=1, median=0, sw=(8, 8),
         note="north edge"),
    dict(id="SE", name="Noeul-gil", kr="노을길", axis="EW", c=-684, span=(-412, 740), lanes=2, median=0, sw=(8, 8),
         note="south edge"),
    dict(id="WE", name="Baram-gil", kr="바람길", axis="NS", c=-412, span=(-684, 792), lanes=1, median=0, sw=(8, 8),
         note="west edge"),
    dict(id="WS", name="Namu-gil", kr="나무길", axis="NS", c=-50, span=(-684, 792), lanes=1, median=0, sw=(8, 8),
         note="west of Dalbit"),
    dict(id="SS", name="Dol-gil", kr="돌길", axis="NS", c=120, span=(-684, -200), lanes=1, median=0, sw=(8, 8),
         note="between SW and SE"),
    dict(id="AV", name="Haneul-ro", kr="하늘로", axis="NS", c=312, span=(-200, 792), lanes=2, median=0, sw=(14, 14),
         note="the avenue: Dalbit to the west, NE-a to the east; ends on the boulevard facing SE"),
    dict(id="JG", name="Ok-gil", kr="옥길", axis="NS", c=600, span=(-200, 430), lanes=1, median=0, sw=(8, 8),
         note="west of the Jade Pagoda (E)"),
    dict(id="YG", name="Yong-gil", kr="용길", axis="NS", c=740, span=(-684, -200), lanes=1, median=0, sw=(8, 8),
         note="east of the Dragon Garden (SE)"),
    dict(id="EE", name="Saebyeok-gil", kr="새벽길", axis="NS", c=965, span=(-200, 792), lanes=1, median=0, sw=(8, 8),
         note="east edge"),
]
ST = {s["id"]: s for s in STREETS}


def street_half(s):
    s["half"] = s["median"] / 2 + s["lanes"] * LANE
    s["width"] = 2 * s["half"]


for s in STREETS:
    street_half(s)

# --- the Seoul site (brief 42, answers 17, 39 and 62 as revised: route A2) ---------------------------------------
# Dalbit-daero runs on east of Saebyeok-gil to a dead end at the stadium's entry plaza (BVxEE a T with an east leg),
# and the stadium's service road leaves it at a signalled T east of the Bamboo Prism, one lane each way with
# sidewalks as Saebyeok-gil's: south, east and north to a dead end at the loading yard, its two bends unsignalled L
# corners. The places come from seoul_site.py through seoul_plan.district_interface (SITE), loaded once here while
# STREETS is built; seoul_plan reads this module back only at its own run, never at its top level.
DEAD_END = "dead"         # a street's `ends` entry: its roadway stops at that end of its span (no cross street)
NO_ENDS = (None, None)    # a cross street at both ends (the default)
SITE_PROFILE = dict(setback=SETBACK, half=ST["EE"]["half"], sidewalk=ST["EE"]["sw"][1])   # the service road's section
_SITE = {}
SEOUL = runpy.run_path(str(HERE / "seoul_plan.py"), run_name="notmain")   # the Seoul plan core (its top level only)


def seoul_site():
    """The site's district-facing values (seoul_site.py's district block, PlateOpenings, Footprints), loaded once."""
    if not _SITE:
        _SITE.update(SEOUL["district_interface"](SITE_PROFILE))
    return _SITE


SITE = seoul_site()
SERVICE = ("HG", "HE", "HY")   # the service road's legs from the boulevard, in order (seoul_site's ServiceRoad legs)
SERVICE_NAME = dict(name="Hanmadang-gil", kr="한마당길",
                    note="the stadium's service road (한마당 CONVERGENCE): Dalbit-daero to the loading yard")
_BV = ST["BV"]
_BV["core"] = _BV["span"]                                        # the district's own length, west of the extension
_BV["span"] = (_BV["span"][0], SITE["Boulevard"]["endX"] - _BV["sw"][1])   # an end sidewalk as deep as its own
_BV["ends"] = (None, DEAD_END)


def service_streets():
    """The service road's legs as streets, from seoul_site's centre line: each leg's ends are the next and previous
    legs (the boulevard at the first), its last a dead end at the yard."""
    pts = [(q["x"], q["y"]) for q in SITE["ServiceRoad"]["legs"]]
    out = []
    for i, (sid, a, b) in enumerate(zip(SERVICE, pts, pts[1:])):
        axis = "NS" if a[0] == b[0] else "EW"
        c, start, stop = (a[0], a[1], b[1]) if axis == "NS" else (a[1], a[0], b[0])
        ends = NO_ENDS if i < len(SERVICE) - 1 else ((None, DEAD_END) if stop > start else (DEAD_END, None))
        out.append(dict(id=sid, axis=axis, c=c, span=(min(start, stop), max(start, stop)), ends=ends,
                        lanes=ST["EE"]["lanes"],
                        median=ST["EE"]["median"], sw=ST["EE"]["sw"], service=True, **SERVICE_NAME))
    return out


for s in service_streets():
    street_half(s)
    STREETS.append(s)
    ST[s["id"]] = s


def street_rect(s, span, ends=NO_ENDS):
    """A street's roadway over span: x0, y0, x1, y1 between its end streets' far curbs, or to a dead end's line."""
    cross = "NS" if s["axis"] == "EW" else "EW"

    def reach(v, end):
        if end == DEAD_END:
            return 0
        at = [o for o in STREETS if o["axis"] == cross and o["c"] == v]
        if not at:
            raise ValueError(f"district_plan: street {s['id']} has no cross street at {v} and no dead end there")
        return at[0]["half"]
    a, b = span
    a0, b1 = a - reach(a, ends[0]), b + reach(b, ends[1])
    if s["axis"] == "EW":
        return (a0, s["c"] - s["half"], b1, s["c"] + s["half"])
    return (s["c"] - s["half"], a0, s["c"] + s["half"], b1)


def street_at(s, k):
    """Bounds of a street's roadway: x0, y0, x1, y1 between its end streets' far curbs (a dead end: its span's end)."""
    return street_rect(s, s["span"], s.get("ends", NO_ENDS))


def core_roadway(s):
    """A district street's roadway within the district itself (the boulevard short of its extension); None for the
    service road. The ground plates' tiling is laid from these."""
    if s.get("service"):
        return None
    return street_rect(s, s["core"]) if "core" in s else street_at(s, 0)


def core_export(s):
    """A street run on east past the district (one with a core, the boulevard): its roadway within the district
    (core) and the rest of it (extension), for DistrictPlan.STREETS; nothing for any other street."""
    if "core" not in s:
        return {}
    if s["axis"] != "EW" or s["core"][0] != s["span"][0]:
        raise ValueError(f"district_plan: street {s['id']}'s extension is not an east one")
    core, full = core_roadway(s), street_at(s, 0)
    return dict(core=rr(core), extension=rr((core[2], full[1], full[2], full[3])))


# --- intersections ------------------------------------------------------------------
CW, STOP_GAP = 10, 2          # crosswalk: gap past the box, width; stop line before it
CW_GAP = FILLET // 2                     # the crosswalk starts where the curb fillet has nearly straightened
APPROACH = CW_GAP + CW + STOP_GAP        # stop line distance past the box edge
NODES = {}
for e in STREETS:
    if e["axis"] != "EW":
        continue
    for n in STREETS:
        if n["axis"] != "NS":
            continue
        if not (e["span"][0] <= n["c"] <= e["span"][1] and n["span"][0] <= e["c"] <= n["span"][1]):
            continue
        legs = []
        if n["span"][1] > e["c"]:
            legs.append("N")
        if n["span"][0] < e["c"]:
            legs.append("S")
        if e["span"][1] > n["c"]:
            legs.append("E")
        if e["span"][0] < n["c"]:
            legs.append("W")
        nid = f'{e["id"]}x{n["id"]}'
        # corners too: two loops turn at each; the service road's own bends (both legs its) are unsignalled
        signal = not (e.get("service") and n.get("service"))
        NODES[nid] = dict(id=nid, ew=e["id"], ns=n["id"], x=n["c"], y=e["c"], hx=n["half"], hy=e["half"],
                          legs=legs, signal=signal, offset=0)
# the service road's nodes after the district's own, so every list laid from NODES keeps the district's order first
NODES = dict(sorted(NODES.items(), key=lambda kv: bool(ST[kv[1]["ew"]].get("service") or ST[kv[1]["ns"]].get("service"))))
for nd in NODES.values():
    nd["box"] = (nd["x"] - nd["hx"], nd["y"] - nd["hy"], nd["x"] + nd["hx"], nd["y"] + nd["hy"])


def crosswalks(nd):
    """Crosswalk rects on a signalled node's legs: (leg, rect, length across the roadway)."""
    x0, y0, x1, y1 = nd["box"]
    out = []
    if not nd["signal"]:
        return out
    for leg in nd["legs"]:
        if leg == "N":
            out.append((leg, (x0 - 1, y1 + CW_GAP, x1 + 1, y1 + CW_GAP + CW), x1 - x0))
        if leg == "S":
            out.append((leg, (x0 - 1, y0 - CW_GAP - CW, x1 + 1, y0 - CW_GAP), x1 - x0))
        if leg == "E":
            out.append((leg, (x1 + CW_GAP, y0 - 1, x1 + CW_GAP + CW, y1 + 1), y1 - y0))
        if leg == "W":
            out.append((leg, (x0 - CW_GAP - CW, y0 - 1, x0 - CW_GAP, y1 + 1), y1 - y0))
    return out


# --- signals ------------------------------------------------------------------------
# One cycle for every signalised node (offsets all 0: the simplest schedule that reads right).
# A = the east-west approaches, B = the north-south approaches, P = an exclusive pedestrian
# phase: every crosswalk, plus the diagonals (Seoul's scramble crossings), walks together, so
# turning cars never meet walkers and nothing needs a yield rule.
CYCLE = 60
PHASES = [  # name, green, amber, all-red (s), in order
    ("A", 16, 3, 1),
    ("B", 16, 3, 1),
    ("P", 12, 6, 2),     # P: walk, the green walker flashing (Seoul), all-red
]
AMBER_ENTRY = 1.0        # a car may still cross the stop line this long into amber
REACTION = 1.0           # a stopped leader moves this long after its green starts
PH = {}
_t = 0
for _n, _g, _a, _r in PHASES:
    PH[_n] = dict(start=_t, green_end=_t + _g, amber_end=_t + _g + _a, end=_t + _g + _a + _r)
    _t += _g + _a + _r
assert _t == CYCLE


def phase_window(phase, t, off=0):
    """Green start at or before t's cycle (absolute), for the given phase."""
    k = math.floor((t - off - PH[phase]["start"]) / CYCLE)
    return off + PH[phase]["start"] + k * CYCLE


# --- cars ---------------------------------------------------------------------------
# Lengths (studs; 1 stud ~0.3 m, the avatar-adjusted scale of README section 2), each a
# 2100 EV of the user's list (Q7: original designs, no brands).
CAR_TYPES = dict(
    two_seater=dict(len=14, wid=6.5, h=5.5, why="4.2 m: two R15s side by side and a 5-wide door; a city microcar"),
    pod=dict(len=15, wid=7, h=7, why="4.5 m: a boxy autonomous pod, facing benches for four"),
    sedan=dict(len=18, wid=7, h=5, why="5.4 m: a long-wheelbase lounge sedan (2100's 'futuristic Tesla')"),
    robotaxi=dict(len=20, wid=7.5, h=7, why="6 m: a lounge cabin with an 8-wide sliding door, like 6a's party size"),
    van=dict(len=24, wid=8, h=9, why="7.2 m: a delivery van with a rear box"),
    bus=dict(len=30, wid=8.5, h=BUS_H, why="9 m: a Seoul maeul (neighbourhood) bus, short enough for the corners"),
)
CAR_SLOTS = 40            # the user's Q4: 40 cars and 24 walkers; brief 14 §5 item 8: the NPCs 1.3 times as many
WALKERS = 32              # 1.3 times the user's 24, rounded to a whole number of walkers on each of the 8 routes
CRUISE = 40               # 12 m/s, 43 km/h: a city street
BUS_CRUISE = 30
ACCEL, DECEL = 8, 10      # 2.4 and 3 m/s2
A_LAT = 10                # turn speed: sqrt(A_LAT * radius), 3 m/s2 sideways
REST_GAP = 7              # bumper to bumper in a queue
FOLLOW_LAG = 1.0          # each car in a platoon starts this long after the one ahead (queue discharge)
MIN_GAP = 6               # check: bumper gap in a lane
OVERHANG = (0.18, 0.22)   # front and rear overhang past the axles, shares of the length (a bus: 7 and 9)
MIN_SIDE = 1.5            # check: body to body between cars of different loops (adjacent lanes)
PAIR_REACH = 50           # check: cars of different loops nearer than this both ways have their bodies measured
TURN_LEG = dict(right=20, left=24)
RIGHT_SWING = 3           # right turns bow this far out from the inner corner at their apex x 2
ALLOWED_CYCLES = (2, 3, 4, 6, 8)   # preferred laps in whole cycles: the schedule repeats every CYCLE x 24
UTURN_R = (ST["BV"]["median"] + LANE) / 2     # inner lane to inner lane across the median
UTURN_GAP = UTURN_R + 6   # a U-turn's median gap reaches this far either side of its centre
BUS_DWELL = 15

# arrow: a right-turn arrow moves a loop's turn at a node into another phase (the bus turning
# right off Byeolbit-ro beside the through lane would swing its tail into it).
# Loops: corners in travel order (node ids, or ("U", x) for a U-turn on the boulevard) and the
# lane index of each leg (0 = curb). Clockwise loops only turn right; RING runs the edge streets
# anticlockwise (its left turns are at the unsignalised corners, where nothing crosses).
# platoons x members: every platoon is one leader's profile shifted by whole cycles.
LOOPS = [
    dict(id="BUS", corners=["NSxWS", "NSxAV", "BVxAV", "BVxWS"], lanes=[0, 0, 0, 0], cruise=BUS_CRUISE,
         platoons=[["bus"], ["bus"]], stop=True, colour="#b5651d", arrow={"NSxAV": "B"}, swing=7,
         note="Dalbit's block, curb lanes; stops at the transit stop in front of Dalbit's plaza"),
    dict(id="DAERO_W", corners=["NSxWE", "NSxEE", "BVxEE", "BVxWE"], lanes=[1, 0, 1, 0], cruise=CRUISE,
         platoons=[["sedan", "robotaxi", "van", "two_seater"], ["robotaxi", "sedan", "pod"],
                   ["van", "sedan", "two_seater"]], colour="#c0392b",
         note="westbound boulevard through traffic (middle lane); back east on Byeolbit-ro"),
    dict(id="DAERO_E", corners=["BVxWE", "BVxYG", "SExYG", "SExWE"], lanes=[1, 0, 1, 0], cruise=CRUISE,
         platoons=[["robotaxi", "sedan", "van"], ["sedan", "pod", "robotaxi"], ["two_seater", "sedan", "van"]],
         colour="#2e86c1", note="eastbound boulevard through traffic (middle lane); back west on Noeul-gil"),
    dict(id="RING", corners=["NExEE", "NExWE", "SExWE", "SExYG", "BVxYG", "BVxEE"], lanes=[0, 0, 0, 0, 0, 0],
         cruise=CRUISE, platoons=[["van", "sedan"], ["robotaxi", "two_seater"], ["sedan", "van"], ["pod", "sedan"]],
         colour="#7d3c98", note="the edge streets, anticlockwise (outer lanes)"),
    dict(id="SHUTTLE", corners=[("U", -372), ("U", 926)], lanes=[2, 2], cruise=CRUISE,
         platoons=[["pod", "pod"], ["two_seater", "pod"]], colour="#148f77",
         note="boulevard inner lanes, U-turns at both ends through the median gaps"),
    dict(id="JADE", corners=["NSxAV", "NSxJG", "BVxJG", "BVxAV"], lanes=[0, 0, 0, 0], cruise=CRUISE,
         platoons=[["sedan", "two_seater"]], colour="#d4ac0d", note="the Avenue-east block, curb lanes"),
    dict(id="TWINS", corners=["NExAV", "NExEE", "NSxEE", "NSxAV"], lanes=[0, 0, 0, 0], cruise=CRUISE,
         platoons=[["robotaxi"], ["van"]], colour="#a04000", note="round the twins' block"),
    dict(id="NMID", corners=["NExWS", "NExAV", "NSxAV", "NSxWS"], lanes=[0, 0, 0, 0], cruise=CRUISE,
         platoons=[["pod"]], colour="#5d6d7e", note="round the north-middle block"),
    dict(id="NW", corners=["NExWE", "NExWS", "NSxWS", "NSxWE"], lanes=[0, 0, 0, 0], cruise=CRUISE,
         platoons=[["sedan"]], colour="#239b56", note="round the Hanji Lantern's block"),
    dict(id="SMID", corners=["BVxWS", "BVxSS", "SExSS", "SExWS"], lanes=[0, 0, 0, 0], cruise=CRUISE,
         platoons=[["two_seater"]], colour="#ca6f1e", note="round the south-middle block, curb lanes"),
]

# --- traffic kit (step C: the cars' build and their client model; Traffic.luau, CarModel.luau) ----------
# Body colours: Context.Finish names (the user's Q12). The fleet (robotaxis and buses) is TaxiBody with
# a brass line like the air taxis; the private cars take the five colours in turn, in CARS order.
CAR_COLOURS = ["TaxiBody", "CarGraphite", "CarSilver", "CarChampagne", "CarMidnight"]
FLEET_TYPES = ("robotaxi", "bus")
# Shared car detailing (studs). Seam widths, the brass line's height and its proud depth are
# Kit.Detail's SEAM_W, BRASS_LINE and BRASS_LINE_D, read by Traffic.luau.
CAR_KIT = dict(
    arch_gap=0.3,      # tyre to wheel arch, round the tread and inside the tyre: a hand's width at car scale
    tyre_in=0.2,       # a tyre's outer face this far in from the body side, so the arch frames it
    hub=0.55,          # hub radius as a share of the wheel's: a 2100 aero disc with a thin tyre wall
    proud=0.05,        # hub and spoke faces stand this far off the tyre's, so no two faces are shared
    spoke=0.3,         # the spoke bar across each hub (the part the client turns): reads at street distance
    glass_in=0.4,      # the canopy stands this far in from the body side: the belt's shoulder
    glass_t=0.45,      # canopy transparency over Kit's dark Water glass: tinted, the seats read through it
    roof=0.4,          # roof slab over the canopy
    light_h=0.3,       # light bar height; the bars stand light_d proud of the nose and tail faces
    light_d=0.1,
    light_in=0.5,      # light bars stop this far in from the sides, so the corner reads
    tail_dim=0.5,      # the tail bar: Kit's warm Glow at this transparency (no red Neon exists in Kit)
    inset=0.1,         # seats, dash and the bus board stand this far off the glass, so no face is shared
    seat_d=1.8,        # seat depth (0.54 m)
    seat_t=0.6,        # cushion thickness
    seat_drop=0.4,     # cushion top this far under the belt: the backs show above the sill line
    back_h=1.6,        # back height above the cushion
    back_t=0.4,
    aisle=1.6,         # the bus's aisle between its seat pairs
    dash_d=0.8,        # dashboard depth and height above the belt
    dash_h=0.6,
    cam_l=0.6,         # camera pods on the shoulder at the windscreen's foot (2100 mirrors)
    cam_h=0.4,
    sensor_r=0.6,      # the fleet's roof sensor dome (robotaxi and van)
    sensor_h=0.5,
    mull_w=0.4,        # the bus's window mullions
    board_h=1.2,       # the bus's destination board, behind the windscreen's top (an unlit painted panel)
    board_d=0.3,
)
# Per type (studs; x from the body's centre, + toward the nose): r and tw the wheel radius and tyre
# width; clear the body's underside above the road; belt the top of the opaque body; nose and tail
# the sloped wedges' lengths (0: a square end); glass the canopy's x0, x1; ws and rs the windscreen's
# and rear glass's run (rs 0: an opaque box behind the canopy, to the tail); rows (x, facing +1
# forward or -1 back); seams the door seams' x (side +1: the curb side only); dash, sensor, roof_full
# (the roof spans the full width, meeting a box or mullions); mullions per side; board; pairs (two
# seats a row across an aisle, else a bench).
CAR_SHAPES = dict(
    two_seater=dict(r=1.1, tw=0.9, clear=0.5, belt=3.0, nose=2.5, tail=1.5, glass=(-2.5, 1.0), ws=3.5, rs=2.0,
                    rows=[(-0.8, 1)], seams=[1.0, -2.5], side=0, dash=True, sensor=False, roof_full=False,
                    mullions=0, board=False, pairs=False,
                    why="a microcar: one bench for two under a long bubble canopy, one door a side"),
    pod=dict(r=1.2, tw=1.0, clear=0.6, belt=3.4, nose=1.5, tail=1.5, glass=(-4.0, 4.0), ws=2.0, rs=2.0,
             rows=[(2.6, -1), (-2.6, 1)], seams=[1.5, -1.5], side=0, dash=False, sensor=False, roof_full=False,
             mullions=0, board=False, pairs=False,
             why="a symmetric glass box: facing benches for four, a sliding door in the middle, no dash"),
    sedan=dict(r=1.1, tw=1.0, clear=0.5, belt=3.1, nose=4.0, tail=2.0, glass=(-3.5, 1.5), ws=3.5, rs=3.5,
               rows=[(-0.4, 1), (-2.5, 1)], seams=[1.5, -1.0, -3.5], side=0, dash=True, sensor=False,
               roof_full=False, mullions=0, board=False, pairs=False,
               why="long and low: a long nose, a fastback, two rows and four doors"),
    robotaxi=dict(r=1.3, tw=1.1, clear=0.6, belt=3.6, nose=2.5, tail=1.5, glass=(-6.5, 5.0), ws=2.5, rs=2.0,
                  rows=[(2.8, -1), (-4.0, 1)], seams=[4.4, -3.6], side=0, dash=True, sensor=True, roof_full=False,
                  mullions=0, board=False, pairs=False,
                  why="a tall lounge cabin, facing rows, the 8-wide sliding door (seams 8 apart), a roof sensor"),
    van=dict(r=1.5, tw=1.2, clear=0.7, belt=4.2, nose=3.0, tail=0, glass=(3.5, 6.5), ws=2.5, rs=0,
             rows=[(4.5, 1)], seams=[5.5, 3.5, -1.0], side=0, dash=True, sensor=True, roof_full=True,
             mullions=0, board=False, pairs=False,
             why="a short glazed cab and a square cargo box to the tail"),
    bus=dict(r=1.7, tw=1.4, clear=0.7, belt=4.6, nose=0.6, tail=0, glass=(-14.0, 13.6), ws=0.8, rs=0,
             rows=[(10.5, 1), (6.0, 1), (-3.5, 1), (-7.5, 1), (-11.5, 1)], seams=[14.2, 11.8, 1.0, -2.0], side=1,
             dash=True, sensor=False, roof_full=True, mullions=6, board=True, pairs=True,
             why="a maeul bus: a glass band between mullions, paired seats, two curb-side doors, the board"),
)
CAR_RANGE = 700     # cars move within this of the camera: past it the haze leaves a car a faint ghost
                    # (docs/context-notes.md: a facade is a faint ghost at 680 studs), so a car held still there reads as none
SIGNAL_RANGE = 400  # lamps change within this: a 1-stud lamp past it is under two pixels at 1080p
CAR_CHUNK = 20      # cars per build chunk: about 800 parts, under Kit.chunk's 1,000
LAMP_TAG = "DalbitSignalLamp"   # CollectionService tag of the signal lamps (District builds them, CarMotion lights them)
FLASH_HZ = 1        # the green walker's flash in the P phase's flash window: once a second, as Seoul's

# --- blocks -------------------------------------------------------------------------
def curb(sid, side):
    s = ST[sid]
    return s["c"] + (s["half"] if side > 0 else -s["half"])


def sidewalk(sid, side):
    return ST[sid]["sw"][1 if side > 0 else 0]


# A block lies between four streets (west, south, east, north); None = the district edge.
BLOCKS = [
    dict(id="SW", w="WE", s="SE", e="WS", n="BV", tower="SW", density=1),
    dict(id="SMID", w="WS", s="SE", e="SS", n="BV", tower=None, density=1),
    dict(id="SE", w="SS", s="SE", e="YG", n="BV", tower="SE", density=1),
    dict(id="YONG", w="YG", s=None, e=None, n="BV", tower=None, density=0, edge=(-662, 900)),
    dict(id="W", w="WE", s="BV", e="WS", n="NS", tower=None, density=1),
    dict(id="DALBIT", w="WS", s="BV", e="AV", n="NS", tower="Dalbit", density=2),
    dict(id="JADEW", w="AV", s="BV", e="JG", n="NS", tower=None, density=2),
    dict(id="E", w="JG", s="BV", e="EE", n="NS", tower="E", density=1),
    dict(id="NW", w="WE", s="NS", e="WS", n="NE", tower="NW", density=1),
    dict(id="NMID", w="WS", s="NS", e="AV", n="NE", tower=None, density=2),
    dict(id="TWINS", w="AV", s="NS", e="EE", n="NE", tower=["NE-a", "NE-b"], density=1),
]
for b in BLOCKS:
    x0 = curb(b["w"], +1)
    y1 = curb(b["n"], -1)
    if b["id"] == "YONG":
        y0, x1 = b["edge"]
    else:
        y0, x1 = curb(b["s"], +1), curb(b["e"], -1)
    b["rect"] = (x0, y0, x1, y1)
    b["sw"] = dict(W=sidewalk(b["w"], +1) if b["w"] else 0, S=sidewalk(b["s"], +1) if b["s"] else 0,
                   E=sidewalk(b["e"], -1) if b["e"] else 0, N=sidewalk(b["n"], -1) if b["n"] else 0)
BL = {b["id"]: b for b in BLOCKS}

# Outer frontage across the edge streets, so the edges don't end in a void (lower detail).
EDGE_DEPTH = 32
EDGE_SIDEWALK = 8


# The Seoul site's walks: sidewalk-only blocks (site=True: no lots, no back buildings) along the boulevard's extension
# and the service road, each region (its id, one streaming model Block_<id>) a union of rects laid out so its outline
# has a curb exactly where it meets a roadway. A sidewalk is as wide as its street's; at each node corner its curb
# turns on a pad FILLET square, so the corner's fillet lies on its slab; the boulevard's end is a sidewalk across it,
# as deep as the boulevard's. The service road's last leg runs on into s5's truck ramp with no kerb across its end
# (seoul_site), its east walk stopping at the loading yard, whose whole frontage is a driveway. The boulevard's south
# walk starts at BVxEE's box (the T's far kerb runs across it); its north walk at the east edge frontage row's back
# (the edge row carries it from Saebyeok-gil). Each of the boulevard's two walks ends where it would come within
# SETBACK of a Seoul footprint (bv_walk_ends: the towers' corners beside the boulevard's last stretch); the Seoul
# site's forecourt paves on from there to the entry plaza (seoul_landscape.forecourt). The regions (a
# block-sized model each) meet only at the middles of the service road's straight runs, never at a fillet's end, so
# each region's curb runs on past its fillets. Rows: (region, rect, sidewalks by side, streets by side).
def setback_end(r):
    """The x a walk rect r (x0, y0, x1, y1) running east ends at: x1 when r keeps SETBACK off every Seoul footprint,
    else the last whole stud east of x0 where it does (the gap only shrinks as the walk runs on east)."""
    geom, fps = SEOUL["GEOM"], [f[SEOUL["FP_POINTS"]] for f in SITE[SEOUL["FOOTPRINTS_KEY"]]]

    def clear(x1):
        return all(geom["dist_poly_poly"](f, geom["box_poly"]((r[0], r[1], x1, r[3]))) >= SETBACK for f in fps)
    if clear(r[2]):
        return r[2]
    lo, hi = math.floor(r[0]), math.floor(r[2])   # clear(lo): the walk's own start; not clear(hi)
    if not clear(lo):
        raise ValueError(f"district_plan: the walk {r} comes within {SETBACK} of a Seoul footprint at its start")
    while hi - lo > 1:
        mid = (lo + hi) // 2
        lo, hi = (mid, hi) if clear(mid) else (lo, mid)
    return float(lo)


def bv_walk_ends():
    """(south, north): the x where the boulevard's south walk (east of the T) and north walk end, each at its paving's
    end or short of it to keep SETBACK off the Seoul footprints (setback_end); the site's forecourt runs on east of
    each."""
    bv, hg = street_at(ST["BV"], 0), street_at(ST[SERVICE[0]], 0)
    nb, sb = ST["BV"]["sw"][1], ST["BV"]["sw"][0]
    end = SITE["Boulevard"]["endX"]
    x_row = street_at(ST["EE"], 0)[2] + EDGE_SIDEWALK + EDGE_DEPTH
    return (setback_end((hg[2] + FILLET, bv[1] - sb, end, bv[1])), setback_end((x_row, bv[3], end, bv[3] + nb)))


def site_walks():
    bv, hg, he, hy = (street_at(ST[k], 0) for k in ("BV",) + SERVICE)
    nb, sb = ST["BV"]["sw"][1], ST["BV"]["sw"][0]
    w, F = ST[SERVICE[0]]["sw"][0], FILLET
    end = SITE["Boulevard"]["endX"]
    end_s, end_n = bv_walk_ends()
    x_ee = NODES["BVx" + ST["EE"]["id"]]["box"][0]
    x_row = street_at(ST["EE"], 0)[2] + EDGE_SIDEWALK + EDGE_DEPTH
    mid = (hg[0] + hy[2]) / 2            # the regions' seams: half way along the east leg,
    mid_y = (bv[1] + he[1]) / 2          # and half way down the south leg

    def row(region, r, **sides):
        sw = dict(W=0, S=0, E=0, N=0)
        streets = dict(w=None, s=None, e=None, n=None)
        for side, sid in sides.items():
            depth = (r[3] - r[1]) if side in "SN" else (r[2] - r[0])
            sw[side], streets[side.lower()] = depth, sid
        return (region, r, sw, streets)
    return [
        row("BVX_S", (x_ee, bv[1] - sb, hg[0] - F, bv[1]), N="BV"),
        row("BVX_S", (hg[0] - F, bv[1] - F, hg[0], bv[1]), N="BV", E="HG"),
        row("BVX_S", (hg[0] - w, mid_y, hg[0], bv[1] - F), E="HG"),
        row("BVX_N", (x_row, bv[3], end_n, bv[3] + nb), S="BV"),
        row("BVX_N", (bv[2], bv[1], end, bv[3]), W="BV"),
        row("BVX_N", (hg[2] + F, bv[1] - sb, end_s, bv[1]), N="BV"),
        row("BVX_N", (hg[2], bv[1] - F, hg[2] + F, bv[1]), N="BV", W="HG"),
        row("BVX_N", (hg[2], mid_y, hg[2] + w, bv[1] - F), W="HG"),
        row("HG_W", (hg[0] - w, he[1], hg[0], mid_y), E="HG"),
        row("HG_W", (hg[0] - w, he[1] - w, hg[0], he[1])),
        row("HG_W", (hg[0], he[1] - w, mid, he[1]), N="HE"),
        row("HE_S", (mid, he[1] - w, hy[2], he[1]), N="HE"),
        row("HE_S", (hy[2], he[1] - w, hy[2] + w, he[1])),
        row("HE_S", (hy[2], he[1], hy[2] + w, SITE["Yard"]["y0"]), W="HY"),   # to the yard's driveway
        row("HG_E", (hg[2], he[3] + F, hg[2] + w, mid_y), W="HG"),
        row("HG_E", (hg[2], he[3], hg[2] + F, he[3] + F), W="HG", S="HE"),
        row("HG_E", (hg[2] + F, he[3], mid, he[3] + w), S="HE"),
        row("HE_N", (mid, he[3], hy[0] - F, he[3] + w), S="HE"),
        row("HE_N", (hy[0] - F, he[3], hy[0], he[3] + F), S="HE", E="HY"),
        row("HE_N", (hy[0] - w, he[3] + F, hy[0], hy[3]), E="HY"),
    ]


SITE_BLOCKS = [dict(id=region, rect=r, sw=sw, tower=None, density=None, site=True, **streets)
               for region, r, sw, streets in site_walks()]
BLOCKS += SITE_BLOCKS
BV_WALK_ENDS = bv_walk_ends()   # (south, north): read by the Seoul site (seoul_site.landscape_district)
CORE_BLOCKS = [b for b in BLOCKS if not b.get("site")]


def site_walk_rects():
    """The Seoul site's walks (SITE_BLOCKS' rects), in order."""
    return [b["rect"] for b in SITE_BLOCKS]

# --- rect helpers -------------------------------------------------------------------
def area(r):
    return max(0, r[2] - r[0]) * max(0, r[3] - r[1])


def inter(a, b):
    return (max(a[0], b[0]), max(a[1], b[1]), min(a[2], b[2]), min(a[3], b[3]))


def overlaps(a, b, eps=1e-6):
    i = inter(a, b)
    return i[2] - i[0] > eps and i[3] - i[1] > eps


def grow(r, d):
    return (r[0] - d, r[1] - d, r[2] + d, r[3] + d)


def subtract(r, cuts):
    out = [r]
    for c in cuts:
        nxt = []
        for p in out:
            if not overlaps(p, c):
                nxt.append(p)
                continue
            i = inter(p, c)
            if p[1] < i[1]:
                nxt.append((p[0], p[1], p[2], i[1]))
            if i[3] < p[3]:
                nxt.append((p[0], i[3], p[2], p[3]))
            if p[0] < i[0]:
                nxt.append((p[0], i[1], i[0], i[3]))
            if i[2] < p[2]:
                nxt.append((i[2], i[1], p[2], i[3]))
        out = nxt
    return out


def subtract_max(r, cuts):
    """Like subtract, but each remainder is a maximal rect (they may overlap), so a walk
    narrowed on one side by an obstacle keeps its full width beside it."""
    out = [r]
    for c in cuts:
        nxt = []
        for p in out:
            if not overlaps(p, c):
                nxt.append(p)
                continue
            for q in ((p[0], p[1], c[0], p[3]), (c[2], p[1], p[2], p[3]),
                      (p[0], p[1], p[2], c[1]), (p[0], c[3], p[2], p[3])):
                if q[2] - q[0] > 1e-6 and q[3] - q[1] > 1e-6:
                    nxt.append(q)
        out = [q for i, q in enumerate(nxt)
               if not any(j != i and o[0] <= q[0] and o[1] <= q[1] and o[2] >= q[2] and o[3] >= q[3]
                          and (o != q or j < i) for j, o in enumerate(nxt))]
    return out


def narrow(r):
    return min(r[2] - r[0], r[3] - r[1])


def rect_point_dist(r, x, y):
    return math.hypot(max(r[0] - x, 0, x - r[2]), max(r[1] - y, 0, y - r[3]))


def rounded_dist(r, x, y, rad):
    """Distance from a point to a rect whose corners are rounded with radius rad."""
    rad = min(rad, (r[2] - r[0]) / 2, (r[3] - r[1]) / 2)
    return max(0.0, rect_point_dist(grow(r, -rad), x, y) - rad)


def rounded_sdf(r, x, y, rad):
    """Signed distance to a rect with rounded corners (negative inside)."""
    rad = min(rad, (r[2] - r[0]) / 2, (r[3] - r[1]) / 2)
    cx, cy = (r[0] + r[2]) / 2, (r[1] + r[3]) / 2
    qx = abs(x - cx) - ((r[2] - r[0]) / 2 - rad)
    qy = abs(y - cy) - ((r[3] - r[1]) / 2 - rad)
    return math.hypot(max(qx, 0), max(qy, 0)) + min(max(qx, qy), 0) - rad


def contains(r, x, y, eps=1e-6):
    return r[0] - eps <= x <= r[2] + eps and r[1] - eps <= y <= r[3] + eps


# --- places: Dalbit's plaza, the sunken market, the deck --------------------------------
DB = BL["DALBIT"]["rect"]                 # (-39, -162, 290, 408)
BVN = curb("BV", +1) + ST["BV"]["sw"][1]  # back of the boulevard's north sidewalk (-146)
LOBBY_HALL = (24.0, 3.0, 112.0, CORE[1])  # the G lobby hall: double height, both banks (b1's, Q7)
LOBBY_DOORS = (LOBBY_AXIS - 12, LOBBY_AXIS + 12)
G_HALL_DOOR = (LOBBY_AXIS, LOBBY_HALL[1])  # the G hall door's centre, in the hall's glass front on the lobby axis
LOBBY_H = CP["OWN"]["lobby_floors"] * FLOOR   # double height: the own tower's podium storeys (context_plan.py)
CANOPY = (LOBBY_HALL[0] - 4, -24.0, LOBBY_HALL[2] + 4, 0.0)
CANOPY_Z = GROUND_STOREY + 4
STONE_N = (DB[0] + 8, -40.0, DB[2] - 14, 0.0)            # stone plaza across the tower's south face
FORECOURT = (LOBBY_AXIS - 28, BVN, LOBBY_AXIS + 36, -40.0)  # lobby axis to the transit stop
POOL = (-10.0, -124.0, 30.0, -56.0)       # reflecting pool, west of the axis, trees around it
SUNKEN = (FORECOURT[2], -134.0, 236.0, -40.0)              # the sunken market outline (floor at SUNKEN_Z)
PLAZA_S = (FORECOURT[2], BVN, 276.0, -134.0)               # grade strip between the market and the sidewalk
PLAZA_E = (258.0, BVN, 276.0, -40.0)      # under the deck hub, east of the market
PLAZA_W = [(DB[0] + 8, BVN, FORECOURT[0], POOL[1]), (DB[0] + 8, POOL[3], FORECOURT[0], -40.0),
           (DB[0] + 8, POOL[1], POOL[0], POOL[3]), (POOL[2], POOL[1], FORECOURT[0], POOL[3])]
BUS_STOP_FRONT = FORECOURT[0] - 24        # the westbound bus's front stops here, its doors by the lobby axis
MARKET_UNITS = []                          # shops in the retaining walls, under the grade plaza
for i in range(3):
    MARKET_UNITS.append((FORECOURT[2] - 24, -132 + i * 30, FORECOURT[2], -102 + i * 30))
    MARKET_UNITS.append((236.0, -132 + i * 30, 258.0, -102 + i * 30))
STALLS = [(120 + i * 22, -122, 136 + i * 22, -114) for i in range(4)]   # a row of market stalls
SHELTER = (BUS_STOP_FRONT + 4, -152.0, FORECOURT[0] + 16, BVN)         # transit stop shelter, west of the axis

def TF(name, side):
    """A tower footprint's face coordinate (N/S: y, E/W: x)."""
    r = TOWERS[name]["rect"]
    return dict(W=r[0], S=r[1], E=r[2], N=r[3])[side]


assert DECK_Z - DECK_DEPTH == FLOOR   # the deck's underside is at the towers' first floor line (deck_face)


def deck_half(name, side):
    """A near tower's slab-line half side at the deck, across its face `side`: Context.stack's floor plate in
    the band from one floor to two, shaped at its middle."""
    t = [q for q in CP["TOWERS"] if q["name"] == name][0]
    D = CP["DESIGNS"][t["design"]]
    hx, hy = t["s"][0] / 2, t["s"][1] / 2
    s = min(hx, hy)
    zm = FLOOR + FLOOR / 2                      # the band's middle above the ground
    if t["design"] == "hanji_lantern":
        zl = t["top"] - D["lantern"]["h"] - D["lantern"]["cap"] - GROUND_Z
        z1 = math.floor(D["profile"][1][0] * zl / FLOOR + 1 / 2) * FLOOR   # the first fold, on the floor grid
        return s * (D["profile"][0][2] + (D["profile"][1][1] - D["profile"][0][2]) * zm / z1)
    if t["design"] == "dancheong_frame":
        return hx * D["box"]
    if t["design"] == "jade_pagoda":
        return (hx if side in "EW" else hy) * D["base"]
    if t["design"] == "dragon_garden":
        return s * (D["side"] + (D["side_top"] - D["side"]) * zm / (t["top"] - D["crown"]["h"] - GROUND_Z))
    if t["design"] == "lotus_star":
        return s * D["side"] * D["scales"][0]   # the unturned square's face, between the star points
    raise KeyError(t["design"])


def deck_face(name, side):
    """Where the deck meets a near tower's face on `side` (N/S: a y, E/W: an x): (walk, beam). The beams hang from
    the walking slab down to the towers' first floor line, so they stop on the outer face of the slab-edge band
    there (slab_out past the slab line, deck_half); the walking slab and its guards run on to the outermost line
    above that band: the glass with its lit panels and people standing person_d off it (on the jade podium, its
    mullions; its fins notched out of the slab: deck_fins)."""
    t = [q for q in CP["TOWERS"] if q["name"] == name][0]
    T, L = CP["TIER"], CP["DETAIL"]["floor"]
    h = deck_half(name, side)
    off = max(L["person_d"], T["fin2_d"]) if t["design"] == "jade_pagoda" else L["person_d"]
    walk, beam = h - T["glass_in"] + off, h + T["slab_out"]
    (cx, cy), sg = t["c"], (1 if side in "NE" else -1)
    c = cy if side in "NS" else cx
    return c + sg * walk, c + sg * beam


def deck_fins(name, side):
    """The jade podium's fins on a face (Context's louvres: every fin_step, corners excluded, as finPositions
    spaces them; fin_w wide, from the slab line fin_d in) as plan rects."""
    t = _tower(name)
    if t["design"] != "jade_pagoda":
        return []
    D, T = CP["DESIGNS"][t["design"]], CP["TIER"]
    (cx, cy), hx, hy = t["c"], t["s"][0] / 2 * D["base"], t["s"][1] / 2 * D["base"]
    h, o = (hy, hx) if side in "EW" else (hx, hy)          # the face's half length, its distance out
    n = math.floor(2 * h / T["fin_step"] + 1 / 2)
    sg = 1 if side in "NE" else -1
    out = []
    for i in range(1, n):
        a = -h + i * 2 * h / n
        d0, d1 = sorted((sg * o, sg * (o - T["fin_d"])))
        if side in "NS":
            out.append((cx + a - T["fin_w"] / 2, cy + d0, cx + a + T["fin_w"] / 2, cy + d1))
        else:
            out.append((cx + d0, cy + a - T["fin_w"] / 2, cx + d1, cy + a + T["fin_w"] / 2))
    return out


def deck_links(r):
    """The near towers' faces a deck rect ends on: (tower, side), its end on the tower's walk line."""
    out = []
    for t in NEAR:
        for side in "NSEW":
            e = dict(N=r[1], S=r[3], E=r[0], W=r[2])[side]       # the rect's end facing that face
            if abs(e - DW(t, side)) < 1e-6 and overlaps(grow(r, 0.01), TOWERS[t]["rect"]):
                out.append((t, side))
    return out


def deck_struct(r):
    """A deck rect's structure (edge beams, columns, cross beams): its ends on towers pulled back from the walk
    line to the beam line (deck_face)."""
    q = list(r)
    for t, side in deck_links(r):
        q[dict(N=1, S=3, E=0, W=2)[side]] = deck_face(t, side)[1]
    return tuple(q)


def DW(name, side):
    """The deck's walk line on a near tower's face (deck_face)."""
    return deck_face(name, side)[0]


def _tower(name):
    return [q for q in CP["TOWERS"] if q["name"] == name][0]


SPAN = 16                 # a bridge or deck link's width (4.8 m)
STAIR_W = 14              # a street-to-deck stair's width (4.2 m)
RUN = DECK_Z * TREAD      # a street-to-deck stair's run
_GI = CP["TIER"]["glass_in"]
# where the four base links land, each on a flat stretch of its tower's glass at the deck:
S_JADE_TOP = BVN - TREAD + RUN    # S-JADE's head: its foot a tread into the boulevard's north sidewalk
# SE's square plate, from its west corner
BR_SE_X = math.ceil(_tower("SE")["c"][0] - (deck_half("SE", "N") - _GI))
# E's podium west face, from its south corner
JADE_Y = math.ceil(_tower("E")["c"][1] - (deck_half("E", "N") - _GI))
# NW's east face, from where its south chamfer starts
GUREUM_Y = math.ceil(_tower("NW")["c"][1] - (deck_half("NW", "E") * (1 - CP["DESIGNS"]["hanji_lantern"]["chamfer"]) - _GI))
# SW's unturned square's north face, to its east corner (the turned square's star point and the face's mullion
# lie west of the bridge)
BR_SW_X = math.floor(_tower("SW")["c"][0] + deck_half("SW", "N") - _GI)

# Deck network at DECK_Z: (id, rect, kind). Base links end on a tower face (deck_face's walk line).
DECK = [
    ("H1", (244, -140, 276, -60), "hub"),
    ("SPINE", (246, -60, 260, 396), "deck"),
    ("BR-daero", (244, -270, 258, -140), "bridge"),
    ("H2", (244, -302, BR_SE_X + SPAN, -270), "hub"),
    ("BR-SE", (BR_SE_X, DW("SE", "N"), BR_SE_X + SPAN, -302), "bridge"),
    ("SOUTH", (-152, -286, 244, -270), "deck"),
    ("H6", (BR_SW_X - SPAN, -302, -104, -286), "hub"),
    ("BR-SW", (BR_SW_X - SPAN, DW("SW", "N"), BR_SW_X, -302), "bridge"),
    ("JADE", (276, JADE_Y, DW("E", "W"), JADE_Y + SPAN), "deck"),
    # a landing from the Jade deck's south edge down to S-JADE's head, so the stair's foot stays on the sidewalk
    ("JADE-S", (362, S_JADE_TOP, 376, JADE_Y), "deck"),
    ("BR-north", (246, 396, 260, 466), "bridge"),
    ("H5", (242, 466, 288, GUREUM_Y + SPAN), "hub"),
    ("GUREUM", (DW("NW", "E"), GUREUM_Y, 242, GUREUM_Y + SPAN), "deck"),
    ("BR-NEa", (288, 540, DW("NE-a", "W"), 556), "bridge"),
    ("BR-twins", (DW("NE-a", "E"), 592, DW("NE-b", "W"), 608), "bridge"),
    ("BR-E-NEb", (768, DW("E", "N"), 784, DW("NE-b", "S")), "bridge"),
]
# Stairs: (id, rect, high-end side, from level, to level). The run is the rise times TREAD.
STAIRS = [
    ("S-H1", (262, -60, 276, -12), "S", "street", "deck"),
    # on H2's south edge, west of SE's footprint
    ("S-H2", (math.floor(TF("SE", "W")) - STAIR_W, -302 - RUN, math.floor(TF("SE", "W")), -302), "N", "street", "deck"),
    # on H6's south edge, a stair's width east of BR-SW
    ("S-H6", (BR_SW_X + STAIR_W, -302 - RUN, BR_SW_X + 2 * STAIR_W, -302), "N", "street", "deck"),
    ("S-JADE", (362, S_JADE_TOP - RUN, 376, S_JADE_TOP), "N", "street", "deck"),
    ("S-E", (636, JADE_Y + SPAN, 650, JADE_Y + SPAN + RUN), "S", "street", "deck"),
    ("S-H5", (194, 466, 242, 480), "E", "street", "deck"),
    ("S-GUREUM", (-30, GUREUM_Y - RUN, -16, GUREUM_Y), "N", "street", "deck"),
    ("S-TWINS", (620, 544, 634, 592), "N", "street", "deck"),
    ("S-ENEb", (784, 300, 832, 314), "W", "street", "deck"),
    ("S-grand", (140, -68, 200, -40), "N", "sunken", "street"),
    ("S-market", (210, -134, 226, -106), "S", "sunken", "street"),
]
ESCALATORS = ["S-H1", "S-H2", "S-JADE", "S-H5"]   # an escalator beside these (data for the kit)

# Pedestrian alleys at street level (12-16 wide), lined with small shops.
ALLEYS = [
    ("Ok alley (under the Jade deck)", (334, JADE_Y, 589, JADE_Y + SPAN)),
    ("Dalbit back alley", (-31, 300, 276, 314)),
    ("Market alley W", (-393, 100, -69, 114)),
    ("Market alley N-S", (-240, -146, -226, 396)),
    ("Dol alley", (28, -646, 42, -254)),
    ("SE west alley", (180, -646, 194, -254)),
    ("E north alley", (611, 280, 946, 294)),
    ("Byeol alley", (60, 464, 74, 773)),
    ("Byeol cross alley", (-31, 660, 276, 674)),
    ("Twins court", (TF("NE-a", "E"), 464, TF("NE-b", "W"), 773)),
    ("Yong alley", (751, -450, 900, -436)),
    ("SW east alley", (-90, -646, -76, -254)),
]
POCKET_PARK = (130, 464, 226, 530)        # north-middle block, at the foot of the H5 stair

# Enterable shops (Q8): kind, a point the shop should sit near, its level (None: any level). The generator
# picks the nearest lot that fits, trims it to SHOP_SIZE and records the door. The MOONLIGHT boutique (6c-design
# decision 27) is the glazed shopfront nearest the G hall door on any level, picked last so the others keep theirs.
SHOP_SIZE = dict(w=(30, 40), d=(20, 30))
ENTERABLE = [
    ("tea shop", (92, -117), "sunken"),
    ("convenience store", (420, -146), "street"),
    ("noodle bar", (470, -78), "street"),
    ("flower shop", (200, -254), "street"),
    ("bookshop", (100, 464), "street"),
    ("phone repair", (-233, 200), "street"),
    ("boutique", G_HALL_DOOR, None),
]
SIGN_LIT_SHARE = 0.25     # Q5: about one shop in four has a warm backlit light box

# Shophouse rows: depth by the street they face; lot widths; storeys by distance to Dalbit.
ROW_DEPTH = dict(BV=36, AV=36, NS=32, default=28, alley=22)
LOT_W = (24, 44)
INTERIOR_FILL = True      # back buildings fill each block's interior behind the street and alley rows
SERVICE_LANE = 6          # gap round back buildings (service lanes, not on the walk network)
STOREYS = {2: (4, 6), 1: (3, 5), 0: (3, 4), "edge": (3, 4)}

# --- 5g places: the plaza and the moon pool, the market, the deck, the tower bases (District.luau,
# Context.stack) ---------------------------------------------------------------------------------
# The walkers' clearance (5g, shared): a leg of WALK.routes is walked straight (MoveTo, no pathfinding), so
# every solid footprint keeps this clear of each leg and of the G hall door's exit line: the walkers' path
# agent radius, Kit.House.AgentRadius.
WALK_CLEAR = float(re.search(r"^\tAgentRadius = (-?[\d.]+),", kit_text(), re.M).group(1))
# The room a solid street piece (street furniture, trees, shop-front pieces) aims to keep off a walker's leg: a
# standing body's clearance box, Kit.ClubLife.StandRoom across, is centred on the line the walker is set back onto,
# so half of it adds to the agent radius. A piece that can't reach it within its paving keeps WALK_CLEAR.
STAND_ROOM = float(re.search(r"^\tStandRoom = (-?[\d.]+),", kit_text(), re.M).group(1))
WALK_ROOM = WALK_CLEAR + STAND_ROOM / 2


def walk_legs():
    """Every straight leg the walkers walk, as (a, b, level): consecutive WALK.routes waypoints on one level
    (a route is a closed loop), and the exit line from the G hall door's centre to the nearest route's first
    point at street level."""
    legs = []
    routes = ped_routes()
    for _, pts in routes:
        for p, q in zip(pts, pts[1:] + pts[:1]):
            if p[2] == q[2]:
                legs.append(((p[0], p[1]), (q[0], q[1]), p[2]))
    door = G_HALL_DOOR
    first = min((pts[0] for _, pts in routes if pts[0][2] == "street"), key=lambda p: math.dist(door, p[:2]))
    legs.append((door, (first[0], first[1]), "street"))
    return leg_index(legs)


def leg_index(legs):
    """Legs (a, b, level) by level, for walk_dist's cull (district_cull.ByLevel)."""
    return cull.ByLevel(legs, lambda leg: leg[2], lambda leg: cull.seg_box(leg[0], leg[1]))


def walk_dist(fp, legs):
    """How far footprint fp (a plan rect (x0, y0, x1, y1) or a circle (x, y, r), either with an optional level last:
    "street", "sunken", "deck"; default street) stands from the nearest walkers' leg on its level (legs: walk_legs()),
    or None where its level has none."""
    lv = fp[-1] if isinstance(fp[-1], str) else "street"
    q = [v for v in fp if not isinstance(v, str)]
    legs = legs if isinstance(legs, cull.ByLevel) else leg_index(legs)
    if lv not in legs.levels:
        return None
    idx = legs.levels[lv]

    def measure(i):
        a, b, _ = legs[idx[i]]
        return seg_dist(q[:2], a, b) - q[2] if len(q) == 3 else seg_rect_dist(a, b, q)
    return min(d for _, d in cull.least(legs.shapes[lv].lower_shape(q), measure))


def check_walk_clear(footprints, label, room=WALK_CLEAR):
    """Every footprint keeps `room` (default WALK_CLEAR) off every walkers' leg on its level (footprints as in
    walk_dist). Prints and returns the check."""
    bad = []
    legs = walk_legs()
    for fp in footprints:
        d = walk_dist(fp, legs)
        if d is not None and d < room - 1e-6:
            bad.append((fp, round(d, 2)))
    return report(not bad, f"{label}: {len(footprints)} solid footprints at least {room:g} off every walkers' "
                  f"leg and the G hall door's exit line" + ("" if not bad else f": {bad[:3]}"))


def seg_rect_dist(a, b, r):
    """The least distance between plan segment a-b and rect r (0 where they meet)."""
    if contains(r, *a) or contains(r, *b):
        return 0.0
    corners = [(r[0], r[1]), (r[2], r[1]), (r[2], r[3]), (r[0], r[3])]
    for c, e in zip(corners, corners[1:] + corners[:1]):
        if segs_cross(a, b, c, e):
            return 0.0
    return min([seg_dist(c, a, b) for c in corners] + [rect_point_dist(r, *a), rect_point_dist(r, *b)])


def _side(p, q, r):
    return (q[0] - p[0]) * (r[1] - p[1]) - (q[1] - p[1]) * (r[0] - p[0])


def segs_cross(a, b, c, d):
    s = (_side(a, b, c), _side(a, b, d), _side(c, d, a), _side(c, d, b))
    if all(abs(v) < 1e-9 for v in s):         # collinear: they meet where their extents overlap
        return all(min(p[k], q[k]) <= max(u[k], v[k]) + 1e-9 and min(u[k], v[k]) <= max(p[k], q[k]) + 1e-9
                   for k in (0, 1) for p, q, u, v in [(a, b, c, d)])
    return s[0] * s[1] <= 0 and s[2] * s[3] <= 0


# --- the room walkers keep: goals and legs ---------------------------------------------------------------------
# Every route goal (waypoint) and every leg keeps WALK_ROOM off the buildings, the tower faces and the solid
# footprints (walk_obstacles). A leg that runs between two of them and has the width (2 x WALK_ROOM) is shifted
# sideways to the least offset that gives both sides WALK_ROOM (centre_routes); the shifts are reported.
_WALK = {}               # the routes: ped_routes' cache
_PIECES = {}             # the walkable pieces (walk_graph), for centre_routes
SHIFT_STEP = 0.1         # centre_routes tries sideways offsets this far apart, nearest first
SIDE_REACH = 4 * WALK_ROOM   # an obstacle further than this from a leg doesn't count as its neighbour


def street_tower_rect(name):
    """A tower's footprint at street level: its rect with the lobby face on the line its lobby meets the tower at
    (lobby_point; the rect holds the whole design's extents, so it stands off that line)."""
    r = list(tower_rects()[name])
    if name in LOBBY_FACE:
        x, y = lobby_point(name)
        r[dict(W=0, S=1, E=2, N=3)[LOBBY_FACE[name]]] = x if LOBBY_FACE[name] in "EW" else y
    return tuple(r)


def walk_obstacles(bld, g):
    """What walkers keep room from: (geometry, level, label), geometry a plan rect or a circle (x, y, r). The
    district's buildings, the towers' faces (at street level; on the deck, the deck's walk line, DW), the transit
    shelter and the places' solid footprints (places_solids: the pool, benches, market tents and tables, deck posts
    and deck columns)."""
    obs = [(tuple(b["rect"]), b["level"], "building") for b in bld]
    obs += [(street_tower_rect(n), "street", "tower " + n) for n in tower_rects()]
    obs += [((DW(n, "W"), DW(n, "S"), DW(n, "E"), DW(n, "N")), "deck", "tower " + n + " (deck)") for n in NEAR]
    obs.append((tuple(SHELTER), "street", "shelter"))
    for fp in places_solids(g):
        lv = fp[-1] if isinstance(fp[-1], str) else "street"
        q = tuple(v for v in fp if not isinstance(v, str))
        obs.append((q, lv, "column" if len(q) == 3 and q[2] == G["col_r"] else "place solid"))
    return obstacle_index(obs)


def obstacle_index(obs):
    """Obstacles (geometry, level, label) by level, for the leg searches' cull (district_cull.ByLevel)."""
    return cull.ByLevel(obs, lambda o: o[1], lambda o: o[0])


def obstacle_dist(a, b, geom):
    """The least distance from plan segment a-b to an obstacle's geometry (0 where they meet)."""
    return seg_dist(geom[:2], a, b) - geom[2] if len(geom) == 3 else seg_rect_dist(a, b, geom)


def obstacle_centre(geom):
    return geom[:2] if len(geom) == 3 else ((geom[0] + geom[2]) / 2, (geom[1] + geom[3]) / 2)


def leg_clearance(a, b, lv, obs, reach=None):
    """(distance, label) from plan leg a-b to the nearest obstacle on its level; None where there is none (within
    `reach` of it, when given)."""
    obs = obs if isinstance(obs, cull.ByLevel) else obstacle_index(obs)
    if lv not in obs.levels:
        return None
    idx, shapes = obs.levels[lv], obs.shapes[lv]
    keep = list(range(len(idx)))
    if reach is not None:            # only the obstacles whose rect (a circle's square) meets the leg's box grown by reach
        x0, x1 = min(a[0], b[0]) - reach, max(a[0], b[0]) + reach
        y0, y1 = min(a[1], b[1]) - reach, max(a[1], b[1]) + reach
        keep = [k for k, far in enumerate(shapes.apart(x0, y0, x1, y1).tolist()) if not far]
    lower = shapes.lower_seg(a, b)[keep]
    best = None
    for k, d in cull.least(lower, lambda i: obstacle_dist(a, b, obs[idx[keep[i]]][0])):
        if best is None or d < best[0]:
            best = (d, obs[idx[keep[k]]][2])
    return best


def leg_sides(a, b, lv, obs):
    """An axis-aligned leg's nearest obstacle on each side, {-1: (distance, label) or None, +1: ...} (-1: lower
    coordinate across the leg), within SIDE_REACH. None for a leg that is not axis-aligned."""
    k = 1 if abs(a[1] - b[1]) < 1e-9 else 0 if abs(a[0] - b[0]) < 1e-9 else None
    if k is None:
        return None
    c = a[k]
    out = {-1: None, 1: None}
    obs = obs if isinstance(obs, cull.ByLevel) else obstacle_index(obs)
    idx = obs.levels.get(lv, [])
    near = cull.under(obs.shapes[lv].lower_seg(a, b), SIDE_REACH) if idx else []
    for geom, _, label in (obs[idx[i]] for i in near):
        d = obstacle_dist(a, b, geom)
        if d > SIDE_REACH:
            continue
        sgn = 1 if obstacle_centre(geom)[k] > c else -1
        if out[sgn] is None or d < out[sgn][0]:
            out[sgn] = (d, label)
    return out


def walkable_leg(a, b, lv, pieces):
    """Every point of leg a-b (check_peds' sampling) stands on a walkable piece of its level or a stair."""
    a, b = a[:2], b[:2]
    steps = max(1, int(math.dist(a, b) / 2))
    return all(any(p["lv"] == lv and contains(p["r"], a[0] + (b[0] - a[0]) * q / steps, a[1] + (b[1] - a[1]) * q / steps, 0.6)
                   for p in pieces) or
               any(contains(st[1], a[0] + (b[0] - a[0]) * q / steps, a[1] + (b[1] - a[1]) * q / steps, 0.6) for st in STAIRS)
               for q in range(steps + 1))


def centre_routes(routes, obs, pieces):
    """Shift each axis-aligned leg of `routes` sideways, to the least offset (within WALK_ROOM, SHIFT_STEP apart)
    that gives it WALK_ROOM off every obstacle, where one exists and the leg is not yet clear: it is then between
    obstacles (one on each side) with the width (2 x WALK_ROOM) to centre in. Its joints move with it (every
    waypoint of the route at either end, so a leg walked out and back moves whole); the legs they join keep their
    routes only if each is perpendicular, on its level and off the roadways, and the shift keeps those and the
    leg on walkable pieces and no nearer an obstacle than they were (or than WALK_ROOM). Returns (routes, moved):
    moved lists (route, level, leg before, leg after, sides before, sides after)."""
    routes = [(n, [list(p) for p in pts]) for n, pts in routes]
    road = list(roadways().values())
    moved = []

    def axis(a, b):
        return 1 if abs(a[1] - b[1]) < 1e-9 else 0 if abs(a[0] - b[0]) < 1e-9 else None

    def clear(a, b, lv):
        c = leg_clearance(a[:2], b[:2], lv, obs, 3 * WALK_ROOM)
        return math.inf if c is None else c[0]

    def moves(pts, S, k, d):
        return [[v + d if (m in S and c == k) else v for c, v in enumerate(p[:2])] + [p[2]] for m, p in enumerate(pts)]

    for name, pts in routes:
        n = len(pts)
        for i in range(n):
            j = (i + 1) % n
            a, b = pts[i], pts[j]
            lv = a[2]
            k = axis(a, b)
            if k is None or a[2] != b[2] or math.dist(a[:2], b[:2]) < 1e-9:
                continue
            if clear(a, b, lv) >= WALK_ROOM - 1e-6:
                continue
            before = leg_sides(a[:2], b[:2], lv, obs)
            if None in before.values():
                continue                          # along one obstacle only: not between two
            S = {m for m, p in enumerate(pts) if p == a or p == b}
            # the legs the shifted joints leave: each perpendicular to the shift, level and off the roadways
            outer = [(m, (m + 1) % n) for m in range(n) if ((m in S) != ((m + 1) % n in S))]
            if not all(pts[u][2] == lv == pts[v][2] and axis(pts[u], pts[v]) == 1 - k and
                       not any(contains(r, (pts[u][0] + pts[v][0]) / 2, (pts[u][1] + pts[v][1]) / 2) for r in road)
                       for u, v in outer):
                continue
            old = [clear(pts[u], pts[v], lv) for u, v in outer]
            for m in range(1, round(WALK_ROOM / SHIFT_STEP) + 1):
                found = None
                for sgn in (-1, 1):
                    d = sgn * m * SHIFT_STEP
                    q = moves(pts, S, k, d)
                    if clear(q[i], q[j], lv) < WALK_ROOM - 1e-6:
                        continue
                    if any(clear(moves(pts, S, k, sgn * t * SHIFT_STEP)[i], moves(pts, S, k, sgn * t * SHIFT_STEP)[j], lv) <= 0
                           for t in range(1, m)):
                        continue                  # the swept way passes through an obstacle
                    new = [clear(q[u], q[v], lv) for u, v in outer]
                    if any(x < min(o, WALK_ROOM) - 1e-6 for x, o in zip(new, old)):
                        continue
                    if not all(walkable_leg(q[u], q[v], lv, pieces) for u, v in outer + [(i, j)]):
                        continue
                    found = q
                    break
                if found:
                    q = found
                    moved.append((name, lv, (tuple(a[:2]), tuple(b[:2])), (tuple(q[i][:2]), tuple(q[j][:2])), before,
                                  leg_sides(q[i][:2], q[j][:2], lv, obs)))
                    pts[:] = q
                    break
    return [(nm, [tuple(p) for p in pts]) for nm, pts in routes], moved


def walk_room_goals(routes, obs):
    """Every route goal (waypoint) closer than WALK_ROOM to an obstacle on its level: [(route, goal, distance, label)]."""
    bad = []
    for name, pts in routes:
        for p in pts:
            c = leg_clearance(p[:2], p[:2], p[2], obs, WALK_ROOM)
            if c is not None and c[0] < WALK_ROOM - 1e-6:
                bad.append((name, tuple(round(v, 2) if not isinstance(v, str) else v for v in p), round(c[0], 2), c[1]))
    return bad


def _fmt_sides(s):
    return "/".join("-" if s[k] is None else f"{s[k][0]:.2f} {s[k][1]}" for k in (-1, 1))


def check_walk_room(bld):
    """Every route goal keeps WALK_ROOM off every building, tower face and solid footprint, and every leg between
    obstacles that has the width to does too (centre_routes shifted those that did not; listed here)."""
    print("\n3c. the walkers' room (goals and legs keep WALK_ROOM off buildings, tower faces, solid footprints)")
    g = g_all(bld)
    obs = walk_obstacles(bld, g)
    routes = ped_routes()
    for name, lv, was, now, sb, sa in _WALK["moved"]:
        print(f"    leg moved ({name}, {lv}): {was[0]} - {was[1]} to {now[0]} - {now[1]}; clearance -/+ side "
              f"{_fmt_sides(sb)} to {_fmt_sides(sa)}")
    ok = True
    goals = walk_room_goals(routes, obs)
    ok &= report(not goals, f"{sum(len(p) for _, p in routes)} route goals at least {WALK_ROOM:g} off every obstacle"
                 + ("" if not goals else f": {goals}"))
    tight, narrow_legs, lone = [], 0, 0
    for name, pts in routes:
        for a, b in zip(pts, pts[1:] + pts[:1]):
            if a[2] != b[2]:
                continue
            c = leg_clearance(a[:2], b[:2], a[2], obs)
            s = leg_sides(a[:2], b[:2], a[2], obs)
            if c is None or c[0] >= WALK_ROOM - 1e-6:
                continue
            if s is None or None in s.values():
                lone += 1                         # along one obstacle (or diagonal): not between two
            elif s[-1][0] + s[1][0] < 2 * WALK_ROOM - 1e-6:
                narrow_legs += 1                  # no room to give both sides WALK_ROOM
            else:
                tight.append((name, a[:2], b[:2], round(c[0], 2), c[1]))
    ok &= report(not tight, f"every leg between obstacles with the width ({2 * WALK_ROOM:g}) is at least {WALK_ROOM:g} "
                 f"off each ({len(_WALK['moved'])} legs moved; {narrow_legs} legs narrower than that and {lone} along "
                 f"one obstacle or diagonal stay as routed)" + ("" if not tight else f": {tight[:4]}"))
    return ok



def walk_solids(bld):
    """Every solid footprint by the walkers' legs and the floor each level's legs walk on, for walk_free:
    {level: (solids, floor)}, a solid a rect (x0, y0, x1, y1) or a circle (x, y, r), floor the rects a leg's room
    ends at the edge of (None: the street's, open but for its solids). On every level what walk_obstacles keeps
    walkers off; besides, on the street, the stairs, the escalators (neither is floor beside it) and the pit, and on
    every level the street pieces' footprints; in the pit, its stairs; on the deck, its guards (each run a guard's
    footprint wide). The pit's floor is the pit; the deck's, its slabs."""
    g = g_all(bld)
    gw = max(G["shoe"]["w"], G["rail"]["w"], G["glass_t"])     # a guard's footprint
    out = {lv: [] for lv in LEVELS}
    for geom, lv, _ in walk_obstacles(bld, g):
        out[lv].append(geom)
    out["street"] += [tuple(r) for r, _ in (g["esc"] or {}).values()] + [PIT]
    for st in STAIRS:
        for lv in {st[3], st[4]} - {"deck"}:
            out[lv].append(tuple(st[1]))
    for _, r, lv in street_footprints(street_plan(g, bld)):
        out[lv].append(tuple(r[:4]))
    for run in g["deck"]["guards"]:
        pts = run["pts"] + (run["pts"][:1] if run.get("closed") else [])
        for a, b in zip(pts, pts[1:]):
            out["deck"].append((min(a[0], b[0]) - gw / 2, min(a[1], b[1]) - gw / 2,
                                max(a[0], b[0]) + gw / 2, max(a[1], b[1]) + gw / 2))
    floors = dict(street=None, sunken=[PIT], deck=[tuple(r) for r in g["deck"]["slabs"]])
    return {lv: (out[lv], floors[lv]) for lv in LEVELS}


def _ray_in(sh, p, u):
    """How far a ray from p along unit u goes before it meets solid sh (a rect or a circle; 0 inside), or None."""
    if len(sh) == 3:
        fx, fy = p[0] - sh[0], p[1] - sh[1]
        b, c = fx * u[0] + fy * u[1], fx * fx + fy * fy - sh[2] * sh[2]
        if c <= 0:
            return 0.0
        disc = b * b - c
        return None if b > 0 or disc < 0 else -b - math.sqrt(disc)
    lo, hi = 0.0, math.inf
    for k in (0, 1):
        if abs(u[k]) < 1e-12:
            if not sh[k] <= p[k] <= sh[k + 2]:
                return None
            continue
        t0, t1 = (sh[k] - p[k]) / u[k], (sh[k + 2] - p[k]) / u[k]
        lo, hi = max(lo, min(t0, t1)), min(hi, max(t0, t1))
    return lo if lo <= hi else None


def _ray_out(rects, p, u):
    """How far a ray from p along unit u stays on the union of rects (0 when p is on none)."""
    t, moved = 0.0, True
    while moved:
        moved = False
        q = (p[0] + u[0] * t, p[1] + u[1] * t)
        for r in rects:
            if contains(r, *q):
                end = min(((r[k + 2] if u[k] > 0 else r[k]) - p[k]) / u[k] for k in (0, 1) if abs(u[k]) > 1e-12)
                if end > t + 1e-9:
                    t, moved = end, True
    return t


def walk_free(bld):
    """Each route's legs' free width (WALK.routes[].free, leg k from point k to the next): the least, along the leg, of
    the room either side of it square to it, each side out to its first solid or the edge of its level's floor
    (walk_solids) and at most a deck's width (SPAN: more than any walker's test needs). 0 for a leg between levels (a
    stair). The least is at a leg's end or where the square through a solid's or a floor rect's corner (a circle's
    centre) meets it, so those are the points measured, just either side of each."""
    S = walk_solids(bld)
    shapes = {lv: cull.Shapes(solids) for lv, (solids, _) in S.items()}
    eps = 1e-6
    out = {}
    for name, pts in ped_routes():
        free = []
        for a, b in zip(pts, pts[1:] + pts[:1]):
            L = math.dist(a[:2], b[:2])
            if a[2] != b[2] or L == 0:
                free.append(0.0)
                continue
            lv = a[2]
            solids, floor = S[lv]
            a, b = a[:2], b[:2]
            u = ((b[0] - a[0]) / L, (b[1] - a[1]) / L)
            sides = ((-u[1], u[0]), (u[1], -u[0]))
            near = [sh for sh in (solids[i] for i in cull.under(shapes[lv].lower_seg(a, b), SPAN))
                    if (seg_dist(sh[:2], a, b) - sh[2] if len(sh) == 3 else seg_rect_dist(a, b, sh)) <= SPAN]
            ts = {0.0, L}
            for sh in near + (floor or []):
                cs = [sh[:2]] if len(sh) == 3 else [(sh[0], sh[1]), (sh[2], sh[1]), (sh[0], sh[3]), (sh[2], sh[3])]
                for c in cs:
                    t = (c[0] - a[0]) * u[0] + (c[1] - a[1]) * u[1]
                    ts.update(min(L, max(0.0, t + d)) for d in (-eps, eps))
            least = math.inf
            for t in ts:
                p = (a[0] + u[0] * t, a[1] + u[1] * t)
                w = 0.0
                for n in sides:
                    room = SPAN if floor is None else _ray_out(floor, p, n)
                    for sh in near:
                        d = _ray_in(sh, p, n)
                        if d is not None:
                            room = min(room, d)
                    w += min(room, SPAN)
                least = min(least, w)
            free.append(r1(least))
        out[name] = free
    return out


# The places' values (exported as PLACES.D). Studs; heights above the street unless said.
_POOL_C = ((POOL[0] + POOL[2]) / 2, (POOL[1] + POOL[3]) / 2)
DETAIL_PLACES = dict(
    # the plaza's paving: joints on the house's tile grid from the lobby axis and the tower's south face
    joint_w=0.1,              # a paving joint, as the house's 0.1 joints between 8 x 8 tiles (README section 7)
    joint_step=8,             # the house's 8-stud tile grid
    band_every=2,             # every second grid line (the 16 grid) is a band instead of a joint
    band_w=1,                 # a band of the darker paving (Paving on the plaza's Stone): one stud
    origin=(LOBBY_AXIS, 0.0),   # the grid's lines run through the lobby axis and the tower's south face
    # the wordmark inlay on the axis, upright to people walking to the doors, under the canopy's south edge
    inlay=(LOBBY_AXIS - 10, CANOPY[1] - 10, LOBBY_AXIS + 10, CANOPY[1] - 2),   # 20 x 8: "달빛 MOONLIGHT" at a stride's read
    inlay_text=0.5,           # the lettering's height as a share of the inlay's depth
    inlay_pps=25,             # its SurfaceGui's pixels per stud: Roblox's text stops at 100 px, so letters this tall
                              # take fewer than the wordmark's
    # long dark-stone benches (Fitout.bench, a Seat per seat pitch), facing the pool and the axis: rects and facing
    benches=[((POOL[0], POOL[1] - 13, POOL[0] + 16, POOL[1] - 10), "N"),        # south of the pool, either side of
             ((POOL[2] - 16, POOL[1] - 13, POOL[2], POOL[1] - 10), "N"),        # its view line (x = the pool's centre)
             ((DB[0] + 12, -112.0, DB[0] + 15, -96.0), "E"),                  # the pool's west walk, facing it
             ((DB[0] + 12, -84.0, DB[0] + 15, -68.0), "E"),
             ((FORECOURT[0] + 1, -120.0, FORECOURT[0] + 4, -104.0), "E"),     # the forecourt's west edge, facing
             ((FORECOURT[0] + 1, -90.0, FORECOURT[0] + 4, -74.0), "E")],      # the axis
    # the wayfinding totem by the transit stop, facing the boulevard: footprint, height
    totem=dict(c=(FORECOURT[0] + 10, BVN + 6), w=2.4, d=0.8, h=7, base=0.6, cap=0.3,
               why="a 2.1 m dark-stone stele on a base, a brass cap; brass lettering on its south face"),
    totem_lines=[["달빛 광장", "MOONLIGHT PLAZA"], ["달빛 로비", "MOONLIGHT LOBBY"], ["포장마차 골목", "MARKET ALLEY"],
                 ["보행 데크", "SKY DECK"], ["달빛 정류장", "MOONLIGHT STOP"]],
    # the moon pool: the ring stands in the water on the pool's own north-south centre line, facing the boulevard
    ring=dict(x=_POOL_C[0], y=-80.0, d=18, r=0.5, seg=1, glow_r=0.15,
              why="18 across (5.4 m), its reflection read whole from the south benches (eye at a seat, the pool's "
                  "south edge); a 0.3 m brass tube in segments about 0.3 m long, a glow line on its inner face"),
    plinth=dict(w=10, d=3, h=1.5, why="the ring's dark-stone plinth on the water, wider than half the ring"),
    basin=1,                  # the basin's floor this far under the mirrored ring's lowest point
    stones=dict(y=-66.0, w=3, d=4, pitch=4,
                why="stepping stones across the pool behind the ring, a stride apart (1-stud gaps)"),
    lanterns=[(POOL[0] - 3.5, -80.0), (POOL[2] + 3.5, -80.0)],   # two seokdeung on the walks beside the ring
    lotus=dict(clusters=[(POOL[0] + 4, POOL[1] + 6), (POOL[2] - 4, POOL[1] + 8), (POOL[0] + 5, POOL[3] - 4),
                         (POOL[2] - 6, POOL[3] - 5)], pads=7, spread=3,
               why="four clusters in the pool's corners, off the ring's reflection; pads within spread of each centre"),
    # the market: pojangmacha tents (more along the north wall), tables and stools, strings of bulbs
    stalls=[(110.0, -52.0, 122.0, -44.0), (124.0, -52.0, 136.0, -44.0), (204.0, -52.0, 216.0, -44.0),
            (218.0, -52.0, 230.0, -44.0)],   # north wall: clear of S-grand's foot and the units' fronts by 6
    tent=dict(rise=2, flap=4, valance=0.8, cloth=0.1, post=0.3, ridge=0.3,
              why="a canvas ridge 2 over the eaves, side and back flaps 4 down, a 0.8 valance at the front"),
    # the tent's canvas and dressing (5g fix: the pojangmacha read): the roof's slopes in lapped panels of the stall's
    # two cloths in turn, a ridge cap, eave rails between the posts, a valance with a scalloped edge on the open sides,
    # one side flap rolled up under its valance (the other down, in turn), a bulb on a cord under the ridge, and behind
    # the counter a stack of plastic stools, crates and a strip of menu tags on the back flap
    canvas=dict(panel=2, cap=0.6, scallop=1, drop=0.4, roll=0.3,
                why="0.6 m canvas widths; a ridge cap 0.18 m each side of the ridge; scallops 0.3 m wide, 0.12 m deep, "
                    "every other one; a rolled flap 0.18 m across"),
    bulb=dict(cord=2, why="the bulb 0.6 m under the ridge, over the cook's head and clear of a body's height"),
    stack=dict(n=6, h=0.6, r=0.7, why="six plastic stools nested, each 0.18 m more, 0.42 m across"),
    crate=dict(w=1.8, d=1.2, h=1, n=2, band=0.2,
               why="two 0.54 x 0.36 m bottle crates stacked, 0.3 m each, a 6 cm hand-hold band in the darker wood"),
    menu=dict(w=2.4, h=1.2, t=0.1, gap=0.4, pps=40, text=0.38,
              why="menu tags 0.72 x 0.36 m with 0.12 m between, hung on the back flap under the eaves"),
    menu_items=[["소주", "SOJU"], ["맥주", "BEER"], ["어묵탕", "ODENG SOUP"], ["닭발", "CHICKEN FEET"],
                ["골뱅이", "SEA SNAILS"], ["계란말이", "EGG ROLL"], ["우동", "UDON"], ["파전", "PAJEON"]],
    stall_names=[["떡볶이", "TTEOKBOKKI"], ["어묵", "FISH CAKE"], ["순대", "SUNDAE"], ["호떡", "HOTTEOK"],
                 ["튀김", "TWIGIM"], ["김밥", "GIMBAP"], ["전", "JEON"], ["꼬치", "SKEWERS"]],
    board=dict(w=4, h=1.2, t=0.15, pps=40, text=0.38),   # a stall's painted menu board under its valance
    table=dict(side=3, gap=0.5, aisle=WALK_CLEAR, step=1,
               why="a 0.9 m table, stools half a stud off it; groups a walker's clearance apart, stool to stool, and a "
                   "stool's depth and that clearance off fronts, tents and stairs; packed in rows a stud at a time"),
    strings=dict(y0=-52.0, y1=-120.0, n=9, lights=3,
                 why="east-west strings over the pit from guard to guard, clear of a body's height over both "
                     "stairs (S-grand under -50, S-market over -120); three lights a string"),
    # the deck
    deck_band=dict(step=16, w=1),     # paving bands across the walk every 16
    post=dict(step=16, w=0.45, why="guard posts every 16, between the glass's and the shoe's widths"),
    strip=dict(lip=0.2, drop=0.3, shelter=2,
               why="glow strips between dark lips this wide and deep; two along the transit stop's roof"),
    sign=dict(l=10, h=2.4, t=0.3, pps=40, text=0.32, gap=2,
              why="a 3 m dark-stone sign in the 3-stud sign band, 2 from a stair's side"),
    mat=dict(d=4, why="a stair head's mat, a stride and a half deep"),
    deck_names={"H1": ["달빛 광장", "MOONLIGHT PLAZA"], "SPINE": ["달빛 데크", "MOONLIGHT DECK"],
                "H2": ["남쪽 데크", "SOUTH DECK"], "SOUTH": ["남쪽 데크", "SOUTH DECK"], "H6": ["남쪽 데크", "SOUTH DECK"],
                "JADE": ["옥탑 데크", "JADE DECK"], "JADE-S": ["옥탑 데크", "JADE DECK"],
                "H5": ["북쪽 데크", "NORTH DECK"], "GUREUM": ["구름 데크", "GUREUM DECK"]},
    # the near towers' base course (Context.stack): between the glass line and the slab-edge line
    base=dict(kick=0.6, h1=3.6, h2=6.6, cap=0.6, set=0.3, panel=4, joint=0.1,
              why="a 2 m plinth: a dark kick, two courses of 1.2 m dark-stone panels (the upper staggered) with a "
                  "recessed brass line between, a slab-edge cap; the panels 0.3 back from the cap"),
)


def places_lines(fields, holes, step, origin, skip=()):
    """Grid lines over the union of `fields` minus `holes`: (x0, y0, x1, y1, axis) centre segments, axis "x" for a
    line along x (at a grid y) and "y" for one along y (at a grid x), each where the union covers both sides of it
    (no line on the union's edge), every `step` from `origin`, none at a coordinate in skip ((axis, c) pairs)."""
    eps = 1e-6

    def spans(c, axis, sign):
        out = []
        for r in fields:
            lo, hi = (r[1], r[3]) if axis == "x" else (r[0], r[2])
            a0, a1 = (r[0], r[2]) if axis == "x" else (r[1], r[3])
            if lo < c + sign * eps < hi:
                out.append((a0, a1))
        return merge(out)

    def merge(iv):
        iv = sorted(iv)
        out = []
        for a, b in iv:
            if out and a <= out[-1][1] + eps:
                out[-1] = (out[-1][0], max(out[-1][1], b))
            else:
                out.append((a, b))
        return out

    def meet(A, B):
        return [(max(a0, b0), min(a1, b1)) for a0, a1 in A for b0, b1 in B if min(a1, b1) - max(a0, b0) > eps]

    def cut(iv, c, axis):
        for h in holes:
            lo, hi = (h[1], h[3]) if axis == "x" else (h[0], h[2])
            if lo - eps <= c <= hi + eps:
                a0, a1 = (h[0], h[2]) if axis == "x" else (h[1], h[3])
                nxt = []
                for a, b in iv:
                    if a < a0:
                        nxt.append((a, min(b, a0)))
                    if b > a1:
                        nxt.append((max(a, a1), b))
                iv = [q for q in nxt if q[1] - q[0] > eps]
        return iv

    out = []
    for axis, o in (("x", origin[1]), ("y", origin[0])):
        lo = min(r[1] if axis == "x" else r[0] for r in fields)
        hi = max(r[3] if axis == "x" else r[2] for r in fields)
        k = math.ceil((lo - o) / step)
        while o + k * step <= hi:
            c = o + k * step
            k += 1
            if (axis, c) in skip:
                continue
            for a, b in cut(meet(spans(c, axis, 1), spans(c, axis, -1)), c, axis):
                out.append([a, c, b, c, axis] if axis == "x" else [c, a, c, b, axis])
    return out


def places_plaza():
    """The plaza's paving lines (joints and bands), the brass axis line and the market floor's joints."""
    D = DETAIL_PLACES
    gw = max(G["shoe"]["w"], G["rail"]["w"], G["glass_t"])
    fields = [STONE_N, FORECOURT, PLAZA_S, PLAZA_E] + PLAZA_W
    holes = [POOL, grow(SUNKEN, gw)] + [st[1] for st in STAIRS if st[3] == "street"]
    step = D["joint_step"]
    lines = places_lines(fields, holes, step, D["origin"], skip={("y", LOBBY_AXIS)})

    def kind(q):
        c = q[1] if q[4] == "x" else q[0]
        o = D["origin"][1] if q[4] == "x" else D["origin"][0]
        return "band" if round((c - o) / step) % D["band_every"] == 0 else "joint"
    joints = [q + [kind(q)] for q in lines]
    # the axis line from the boulevard's sidewalk to the tower's face, broken by the wordmark inlay
    i = D["inlay"]
    axis = [[LOBBY_AXIS, BVN, LOBBY_AXIS, i[1]], [LOBBY_AXIS, i[3], LOBBY_AXIS, STONE_N[3]]]
    # the pit floor's joints, inside its retaining walls, none under a tent or its counter stools
    stools = 2 * plan_scalar("STOOL_HALF")
    tents = [grow(r, stools) for r in list(STALLS) + D["stalls"]]
    pit = [q + ["joint"] for q in places_lines([grow(SUNKEN, -G["market"]["wall"])], tents, step,
                                               (SUNKEN[0], SUNKEN[1]))]
    return dict(joints=joints, axis=axis, pit=pit)


def places_market():
    """The market's tables (centres) packed in rows over the pit floor, clear of the tents, the units' fronts, the
    stairs and their feet, the walls, WALK_ROOM off the walkers' legs, and a walker's clearance apart; the strings' y lines.
    Rows are tried a step apart from the pit's south side, each filled west to east with the first free groups."""
    D = DETAIL_PLACES
    T = D["table"]
    half = T["side"] / 2 + T["gap"] + 2 * plan_scalar("STOOL_HALF")      # a group: table, gap, a stool's depth
    pitch = 2 * half + T["aisle"]                                        # group centres, a walker's way between
    clear = 2 * plan_scalar("STOOL_HALF") + T["aisle"]                   # a counter stool's depth and a walker's way
    stalls = [list(r) for r in STALLS] + [list(r) for r in D["stalls"]]
    keep = [grow(r, clear) for r in stalls]
    keep += [grow(st[1], clear) for st in STAIRS if st[3] == "sunken"]
    inner = grow(SUNKEN, -(G["market"]["wall"] + clear))    # off the walls, and the units' fronts on the sides
    tables = []
    legs = [l for l in walk_legs() if l[2] == "sunken"]
    leg_boxes = cull.Shapes.segments([l[:2] for l in legs])
    keep_table = cull.rect_table(keep)
    eps = 1e-9
    y = inner[1] + half
    while y <= inner[3] - half + eps:
        x = inner[0] + half
        while x <= inner[2] - half + eps:
            g = (x - half, y - half, x + half, y + half)
            if not cull.overlap_any(keep_table, g) and \
                    all(seg_rect_dist(legs[i][0], legs[i][1], g) >= WALK_ROOM
                        for i in cull.under(leg_boxes.lower(*g), WALK_ROOM)) and \
                    all(abs(x - p[0]) >= pitch - eps or abs(y - p[1]) >= pitch - eps for p in tables):
                tables.append([x, y])
                x += pitch
            else:
                x += T["step"]
        y += T["step"]
    S = D["strings"]
    ys = [S["y0"] + (S["y1"] - S["y0"]) * k / (S["n"] - 1) for k in range(S["n"])]
    gw = max(G["shoe"]["w"], G["rail"]["w"], G["glass_t"])
    mid = (SUNKEN[1] + SUNKEN[3]) / 2           # each stall's counter faces the pit: north of the middle faces south
    return dict(stalls=[rr(r) for r in stalls], faces=["S" if (r[1] + r[3]) / 2 > mid else "N" for r in stalls],
                tables=tables, strings=[r1(y) for y in ys],
                span=[SUNKEN[0] - gw / 2, SUNKEN[2] + gw / 2], group=half)


def places_deck(g):
    """The deck's paving bands, guard posts, soffit glow strips (over the sidewalks), edge-beam brass lines,
    signs at stair heads and bridge ends, and stair-head mats, from the deck's built geometry (g_all)."""
    D, K = DETAIL_PLACES, g["deck"]
    bw = G["beam_w"]
    gw = max(G["shoe"]["w"], G["rail"]["w"], G["glass_t"])
    recess = kit_scalar("RECESS")
    # bands across each span every step, from guard to guard
    bands = []
    for _, r, _ in DECK:
        along_x = r[2] - r[0] >= r[3] - r[1]
        a0, a1 = (r[0], r[2]) if along_x else (r[1], r[3])
        n = math.floor((a1 - a0) / D["deck_band"]["step"])
        for k in range(1, n + 1):
            a = a0 + (a1 - a0) * k / (n + 1)
            h = D["deck_band"]["w"] / 2
            bands.append(rr((a - h, r[1] + gw, a + h, r[3] - gw) if along_x else (r[0] + gw, a - h, r[2] - gw, a + h)))
    # posts along every guard run every step, none within a step's half of a run's end or a corner
    posts = []
    for run in K["guards"]:
        pts = run["pts"] + (run["pts"][:1] if run.get("closed") else [])
        for p, q in zip(pts, pts[1:]):
            L = math.dist(p, q)
            n = math.floor(L / D["post"]["step"])
            for k in range(1, n + 1):
                t = L * k / (n + 1) / L
                posts.append([round(p[0] + (q[0] - p[0]) * t, 3), round(p[1] + (q[1] - p[1]) * t, 3),
                              "x" if abs(q[0] - p[0]) > abs(q[1] - p[1]) else "y"])
    # the edge beams' brass lines: each loop RECESS inside its outer face, as wide as the beam less that
    brass = []
    for lp in K["beams"]:
        n = len(lp)
        brass.append([[round(p[0] + (g_inward(lp[i - 1], p)[0] + g_inward(p, lp[(i + 1) % n])[0]) * recess / 2, 3),
                       round(p[1] + (g_inward(lp[i - 1], p)[1] + g_inward(p, lp[(i + 1) % n])[1]) * recess / 2, 3)]
                      for i, p in enumerate(lp)])
    # soffit glow strips across each span where it shades a sidewalk, every joint step along the shade (at least
    # one, at its middle), from edge beam to edge beam, none on a cross beam
    walks = [r for _, r in sidewalk_rects()] + list(edge_strips().values())
    lip = D["strip"]["lip"] + kit_scalar("GLOW_W") / 2
    strips = []
    for _, r, _ in DECK:
        along_x = r[2] - r[0] >= r[3] - r[1]
        rs = deck_struct(r)
        lo, hi = (rs[1] + bw, rs[3] - bw) if along_x else (rs[0] + bw, rs[2] - bw)
        for w in walks:
            I = inter(r, w)
            if I[2] - I[0] <= 0 or I[3] - I[1] <= 0:
                continue
            i0, i1 = (I[0], I[2]) if along_x else (I[1], I[3])
            n = max(1, math.floor((i1 - i0) / DETAIL_PLACES["joint_step"]))
            for k in range(n):
                m = i0 + (i1 - i0) * (k + 0.5) / n
                q = (m - lip, lo, m + lip, hi) if along_x else (lo, m - lip, hi, m + lip)
                if not any(overlaps(q, c) for c in K["cross"]):
                    strips.append([r1(m), r1(lo), r1(hi), "y" if along_x else "x"])
    # signs: beside each deck stair's head and at each bridge end on both sides, under an edge beam
    S = D["sign"]
    names = D["deck_names"]
    towers = DETAIL_BUILDINGS["towers"]
    # none over a node (its signal heads hang in the band) or a street lobby pavilion (its name plate rises into it)
    boxes = [nd["box"] for nd in NODES.values()] + g_pavilions()
    signs = []

    def place(x0, y0, x1, y1, face, text):
        if not any(overlaps((x0, y0, x1, y1), b) for b in boxes):
            signs.append([r1(x0), r1(y0), r1(x1), r1(y1), face, text[0], text[1]])
    for st in STAIRS:
        if st[4] != "deck":
            continue
        r, hi = st[1], st[2]
        e = dict(N=r[3], S=r[1], E=r[2], W=r[0])[hi]          # the deck edge it arrives on
        sg = 1 if hi in "NE" else -1                           # into the deck
        c = e + sg * bw / 2                                    # the edge beam's centre line
        dest = next((n for n, q, _ in DECK if contains(grow(q, 0.01), *(((r[0] + r[2]) / 2, e) if hi in "NS"
                                                                          else (e, (r[1] + r[3]) / 2)))), None)
        text = names.get(dest, names["SPINE"])
        face = dict(N="S", S="N", E="W", W="E")[hi]           # facing the stair's foot
        for side in (-1, 1):
            a = (r[2] + S["gap"] if side > 0 else r[0] - S["gap"] - S["l"]) if hi in "NS" else \
                (r[3] + S["gap"] if side > 0 else r[1] - S["gap"] - S["l"])
            q = (a, c - S["t"] / 2, a + S["l"], c + S["t"] / 2) if hi in "NS" else (c - S["t"] / 2, a, c + S["t"] / 2, a + S["l"])
            on_beam = any(seg_rect_dist(p0, p1, q) == 0 and (abs(p0[1] - p1[1]) < 1e-6 if hi in "NS" else abs(p0[0] - p1[0]) < 1e-6)
                          and abs((p0[1] if hi in "NS" else p0[0]) - c) < 1e-3
                          and min(p0[0 if hi in "NS" else 1], p1[0 if hi in "NS" else 1]) <= q[0 if hi in "NS" else 1]
                          and max(p0[0 if hi in "NS" else 1], p1[0 if hi in "NS" else 1]) >= q[2 if hi in "NS" else 3]
                          for lp in K["beams"] for p0, p1 in zip(lp, lp[1:] + lp[:1]))
            if on_beam:
                place(*q, face, text)
                break
    for n, r, kind in DECK:
        if kind != "bridge":
            continue
        along_y = r[3] - r[1] > r[2] - r[0]
        rs = deck_struct(r)                                   # its beams' ends (on a tower, the beam line)
        for end in (0, 1):
            e = (r[1], r[3])[end] if along_y else (r[0], r[2])[end]
            probe = ((r[0] + r[2]) / 2, e) if along_y else (e, (r[1] + r[3]) / 2)
            tw = [t for t, side in deck_links(r) if abs(DW(t, side) - e) < 1e-6]
            e = (rs[1], rs[3])[end] if along_y else (rs[0], rs[2])[end]
            other = [m for m, q, _ in DECK if m != n and contains(grow(q, 0.01), *probe)]
            text = towers[tw[0]] if tw else names.get(other[0]) if other else None
            if not text:
                continue
            a = e + S["gap"] if end == 0 else e - S["gap"] - S["l"]
            for sd in (0, 1):
                c = ((r[0] + bw / 2, r[2] - bw / 2) if along_y else (r[1] + bw / 2, r[3] - bw / 2))[sd]
                face = ("W", "E")[sd] if along_y else ("S", "N")[sd]
                q = (c - S["t"] / 2, a, c + S["t"] / 2, a + S["l"]) if along_y else (a, c - S["t"] / 2, a + S["l"], c + S["t"] / 2)
                place(*q, face, text)
    # mats at each deck stair's head, across its width inside its guards
    mats = []
    for st in STAIRS:
        if st[4] != "deck":
            continue
        r, hi = st[1], st[2]
        d = D["mat"]["d"]
        mats.append(rr(dict(N=(r[0] + gw, r[3], r[2] - gw, r[3] + d), S=(r[0] + gw, r[1] - d, r[2] - gw, r[1]),
                            E=(r[2], r[1] + gw, r[2] + d, r[3] - gw), W=(r[0] - d, r[1] + gw, r[0], r[3] - gw))[hi]))
    return dict(bands=bands, posts=posts, brass=brass, strips=strips, signs=signs, mats=mats)


def pool_bed():
    """The moon pool basin's floor top: the mirrored plinth and ring (each height over the water mirrored under
    the water's underside, ROAD_Z) and `basin` more."""
    D = DETAIL_PLACES
    return ROAD_Z - (D["plinth"]["h"] + D["ring"]["d"]) - D["basin"]


def places_export(g):
    return dict(D=DETAIL_PLACES, plaza=places_plaza(), market=places_market(), deck=places_deck(g),
                pool_bed=r1(pool_bed()))


def places_solids(g):
    """The places' solid footprints as walk_dist takes them (with their level): plaza benches, totem, lanterns, pool;
    market tents, tables and stools; deck posts; the deck columns (they stand in the street)."""
    D = DETAIL_PLACES
    fp = [tuple(r) for r, _ in D["benches"]]
    t = D["totem"]
    fp.append((t["c"][0] - t["w"] / 2, t["c"][1] - t["d"] / 2, t["c"][0] + t["w"] / 2, t["c"][1] + t["d"] / 2))
    eave = float(re.search(r"^Kit\.Detail\.SEOK_EAVE = (-?[\d.]+)", _KIT_TEXT, re.M).group(1))
    fp += [(x, y, eave * math.sqrt(2) / 2) for x, y in D["lanterns"]]     # a seokdeung's eave, corner to corner
    fp.append(POOL)
    m = places_market()
    for r in m["stalls"]:
        fp.append(tuple(r) + ("sunken",))
    h = m["group"]
    for x, y in m["tables"]:
        fp.append((x - h, y - h, x + h, y + h, "sunken"))
    h = DETAIL_PLACES["post"]["w"] / 2
    fp += [(q[0] - h, q[1] - h, q[0] + h, q[1] + h, "deck") for q in places_deck(g)["posts"]]
    fp += [(c[0], c[1], G["col_r"], "street") for c in g["deck"]["cols"]]
    return fp


def check_places(bld):
    """The places' solid footprints and the deck columns clear the walkers' legs."""
    print("\n6b. the places (5g: the plaza and the moon pool, the market, the deck)")
    return check_walk_clear(places_solids(g_all(bld)), "plaza benches, totem, lanterns, pool; market tents, "
                            "tables and stools; deck posts; deck columns")

# --- step B: the district's buildings (studio/context/Shophouse.luau) -------------------
# Shophouse rows, back buildings, edge frontage, the 6 enterable shops, the near towers' street
# lobbies and Dalbit's G lobby hall with the own tower's podium. Studs; heights above the street.
TRIM_BACK = False         # round 3 Q9 (the user: the full draft): True drops the edge frontage and the back buildings


def plan_scalar(name):
    """A plain number of studio/build/Plan.luau."""
    return float(re.search(r"^\t" + name + r" = (-?[\d.]+),$", PLAN_TEXT, re.M).group(1))


_DOOR_H = plan_scalar("DOOR_H")           # the house's door height
JUMP = 7.2                                # an R15's default jump height (JumpPower 50), studs
REACH = DECK_Z + plan_scalar("AVATAR_H") + JUMP   # a player's reach on a tower's base: on the deck, jumping, a body tall
_SEAT_PITCH = plan_scalar("SEAT_PITCH")   # one seat per this much bench
_SHOP_H = _DOOR_H + 4                     # shopfront head: the door plus a transom light
_FASCIA = GROUND_STOREY - DECK_DEPTH - _SHOP_H
_WIN = (6, 16)                            # an upper storey's window: sill and head above its floor
DETAIL_BUILDINGS = dict(
    seed=SEED,                 # the plan's seed; each building adds its row index
    chunk=800,                 # parts per chunk before it flushes (the brief: about 1,000 or fewer)
    # ground storey of a shophouse (GROUND_STOREY tall)
    stall=1,                   # stall riser under the shopfront glass (0.3 m)
    shop_h=_SHOP_H,            # shopfront glass head: the door plus a 4-stud transom light
    fascia=_FASCIA,            # the sign band over the shopfront, up to the first floor's slab band
    band=DECK_DEPTH,           # the first floor's slab band, as deep as the deck it meets
    reveal=1,                  # shopfront glass set back behind the piers and the fascia
    pier=2,                    # the piers at both ends of a frontage (0.6 m)
    interior=8,                # the lit interior read behind the glass (2.4 m: a front room)
    bay=8,                     # shopfront mullion pitch target (2.4 m panes)
    door_w=4,                  # a shop door (1.2 m)
    awning=dict(share=0.7, proj=5, drop=2, valance=1, t=0.2,
                why="fabric awning over the shopfront glass: 1.5 m out, falling 0.6 m, a 0.3 m valance"),
    canopy=dict(share=0.35, proj=3, t=0.8,
                why="a fixed bronze canopy under the slab band: the second layer of awnings (Q2)"),
    props=dict(shelf_d=1.5, shelf_h=7, counter_d=2, table=3, tables=2, goods=0.6,
               why="shelves 0.45 m deep and 2.1 m tall, a 0.6 m counter, 0.9 m tables, goods rows 0.18 m high"),
    # upper storeys (FLOOR each)
    win=_WIN,                  # sill 1.8 m, head 4.8 m above the storey's floor
    win_w=(4, 8),              # window width range (1.2 to 2.4 m), seeded per building
    win_gap=2,                 # the least pier between windows
    curtain=0.25,              # windows with drawn cream curtains, the rest dark glass
    win_reveal=1,              # windows set back behind the facade plane
    balcony=dict(share=0.2, proj=3, t=0.6, rail=3.5, post=0.3,
                 why="0.9 m deep balcony; its guard 1.05 m high"),
    ac=dict(share=0.4, w=3, d=2, h=2.5, why="an outdoor air-conditioning unit on a bracket under a window"),
    glass_share=0.12,          # buildings with a full glass upper facade (bronze mullions) instead of punched windows
    parapet=3.5,               # roof parapet (1.05 m guard)
    parapet_t=0.6,
    tank=dict(r=2.5, h=5, stand=2, why="a rooftop water tank on its stand (Seoul rooftops)"),
    plant=dict(w=6, d=4, h=3, why="a rooftop condenser box"),
    hut=dict(share=0.4, w=8, d=6, h=8, why="the stair head on the roof"),
    vent=dict(r=0.5, h=3, why="two vent stacks by the condenser"),
    mast=dict(r=0.15, h=10, why="a slender aerial mast at a roof corner"),
    finishes=["Concrete", "Stone", "Paving", "Charcoal", "Fin", "BlackStone"],   # Kit finishes (SlabEdge is the copings')
    well=SERVICE_LANE / 2,     # a back building's face nearer another building than this is a light well: no window band
    tones=[-10, -5, 0, 5, 10],  # RGB steps on a facade's finish, as the house tones its concrete bands (brick-like runs)
    interiors=["Oak", "Walnut", "Stone", "Charcoal", "Concrete"],   # the lit interior's back wall and floor
    # signs (Q5): mostly unlit; one in four a backlit light box (the plan's per-building `sign`)
    sign=dict(
        t=0.3,                 # a plate's thickness, proud of the fascia
        inset=1,               # the fascia plate stops this far from the piers and the band
        box_d=1,               # a light box's depth
        pps=20,                # SurfaceGui pixels per stud: crisp at street range (10 to 40 studs) on ~1,500 signs
        kr=0.58,               # the Korean line's share of a plate's height (the larger, on top)
        en=0.3,                # the English line's share, under it
        pad=0.06,              # margin round the text, a share of the plate
        font_painted="GothamBold",   # painted panels and banners: a heavier stroke reads as brush-painted from across the street
        blade=dict(share=0.5, w=3, h=(12, 30), t=0.6, arm=1,
                   why="vertical blade signs 0.9 m out from the facade, 3.6 to 9 m tall (Seoul's stacked blades)"),
        upper=dict(share=0.35, h=4, storeys=2, why="stacked signs under the windows of the first two upper floors (Q2)"),
        banner=dict(share=0.2, w=2.5, h=10, why="a vertical fabric banner on bronze arms beside the shopfront, over the first floor"),
        styles=["brass", "painted", "banner"],   # unlit styles, in turn by the building's seeded draw
    ),
    names=[  # original Korean-over-English shop names (no brands)
        ["골목 칼국수", "GOLMOK NOODLES"], ["소나무 약국", "PINE PHARMACY"], ["바다 횟집", "SEASIDE FISH"],
        ["별빛 제과", "STARLIGHT BAKERY"], ["하늘 세탁", "SKY LAUNDRY"], ["은행나무 안경", "GINKGO OPTICAL"],
        ["새벽 김밥", "DAWN GIMBAP"], ["구름 다방", "CLOUD CAFE"], ["노을 철물", "DUSK HARDWARE"],
        ["들꽃 미용실", "WILDFLOWER HAIR"], ["옥 반찬가게", "JADE SIDE DISHES"], ["바람 자전거", "WIND CYCLES"],
        ["달무리 문구", "HALO STATIONERY"], ["한옥 떡집", "HANOK RICE CAKES"], ["물결 수산", "WAVE FISHMONGER"],
        ["봄날 꽃차", "SPRING TEA"], ["대나무 한의원", "BAMBOO CLINIC"], ["돌담 순두부", "STONEWALL TOFU"],
        ["모래 신발", "SAND SHOES"], ["산들 정육", "BREEZE BUTCHER"], ["작은 시계방", "LITTLE WATCHES"],
        ["푸른 과일", "GREEN FRUIT"], ["오솔길 커피", "TRAIL COFFEE"], ["무지개 문방구", "RAINBOW PENS"],
        ["단풍 국밥", "MAPLE GUKBAP"], ["햇살 치과", "SUNNY DENTAL"], ["고요 서예", "QUIET CALLIGRAPHY"],
        ["새싹 반찬", "SPROUT DELI"], ["강변 만두", "RIVERSIDE DUMPLINGS"], ["밤하늘 사진관", "NIGHT SKY PHOTO"],
        ["은하 전자", "GALAXY REPAIRS"], ["솔바람 한복", "PINE WIND HANBOK"], ["누리 부동산", "NURI REALTY"],
        ["둥지 가구", "NEST FURNITURE"], ["빗방울 우산", "RAINDROP UMBRELLAS"], ["징검다리 학원", "STEPPING STONES ACADEMY"],
        ["호롱 등공방", "LAMP WORKSHOP"], ["매화 떡볶이", "PLUM TTEOKBOKKI"], ["바둑 기원", "GO CLUB"],
        ["시냇물 두부", "BROOK TOFU"], ["초록 채소", "GREEN GROCER"], ["달팽이 수선", "SNAIL TAILORS"],
        ["바위 등산", "ROCK OUTDOORS"], ["보름 호떡", "FULL MOON HOTTEOK"], ["다람쥐 장난감", "SQUIRREL TOYS"],
        ["연못 도자기", "POND CERAMICS"], ["산마루 차집", "RIDGE TEAROOM"], ["별자리 문고", "CONSTELLATION BOOKS"],
    ],
    shops={  # the enterable shops (Q8, and decision 27's boutique): sign names
        "convenience store": ["모퉁이 편의점", "CORNER MART"],
        "tea shop": ["차향 찻집", "CHAHYANG TEA HOUSE"],
        "noodle bar": ["골목 국수", "ALLEY NOODLE BAR"],
        "flower shop": ["들꽃 꽃집", "WILDFLOWER FLORIST"],
        "bookshop": ["달무리 서점", "HALO BOOKS"],
        "phone repair": ["빠른 수리", "QUICK FIX PHONES"],
        "boutique": ["달빛", "MOONLIGHT BOUTIQUE"],   # decision 27's sign: 달빛 over MOONLIGHT BOUTIQUE
    },
    shop=dict(
        ceil=_SHOP_H,          # an enterable shop's ceiling at the shopfront head: the fascia and band cover the plenum
        wall=1,                # its back wall (0.3 m); its side walls are the piers; Shops.luau builds the interior
    ),
    # the near towers' street lobbies: a glazed pavilion against the tower's lobby face
    lobby=dict(w=32, proj=12, h=_SHOP_H, canopy=4, t=1, bay=8, door=8, faces=LOBBY_FACE,
               why="32 x 12 pavilion (9.6 x 3.6 m), as tall as a shopfront, so its roof and name plate stay under the "
                   "deck's underside where a bridge passes over (NE-b); canopy 1.2 m beyond"),
    towers={  # the developers' designs (README section 16), Korean over English
        "NW": ["한지등 타워", "HANJI LANTERN"], "NE-a": ["단청 타워 동", "DANCHEONG TWINS EAST"],
        "NE-b": ["단청 타워 서", "DANCHEONG TWINS WEST"], "E": ["옥탑 타워", "JADE PAGODA"],
        "SE": ["용정원 타워", "DRAGON GARDEN"], "SW": ["연꽃별 타워", "LOTUS STAR"],
    },
    # Dalbit's G lobby hall (Q7) inside the own tower's base, and the podium round it
    hall=dict(
        wall=1,                # stone cladding on the hall's walls
        pilaster=2,            # dark-stone pilasters on the side walls
        pitch=16,              # their pitch
        border=2,              # the floor's dark-stone border
        runner=CORE_DOOR[1] - CORE_DOOR[0],   # the dark-stone runner on the axis, as wide as the core door
        beam=2,                # ceiling coffer beams: width
        beam_d=3,              # their depth below the ceiling
        coffers=(4, 5),        # coffers across (x) and along (y) the hall
        lit=(2, 3),            # coffers with a light, across and along (6 lights)
        front_bay=8,           # the glass front's mullion pitch either side of the doors
        leaves=2,              # glass leaves stacked open at each end of the one LOBBY_DOORS opening
        desk=(2 * plan_scalar("HOST_DESK_W"), plan_scalar("HOST_DESK_D")),   # the concierge desk: twice the host desk's width
        desk_off=14,           # the desk's west end east of the lobby axis
        desk_set=24,           # its front this far south of the core's south face
        bench=(4 * _SEAT_PITCH, 3),   # stone benches along the side walls: four seats each
        planter=6,             # square planters with a tree at the front corners
        canopy_t=1.5,          # the entrance canopy's slab
        rod=0.3,               # its two hanger rods' radius
        strips=2,              # glow strips (with lights) under the canopy, evenly across its depth
    ),
)

# --- step E: the six enterable shop interiors (studio/context/Shops.luau) ---------------
# Built inside the volume Shophouse.shop leaves: its walls' inside faces, the floor's top and the ceiling plane.
# Studs; heights above the shop's floor finish. Finishes by name: a Kit palette entry, a Kit finish or a Context
# finish. Seat, counter and table heights come from Plan (COUNTER_Z, BAR_SEAT_Z, SEAT_Z, SOBAN_Z, FLOOR_CUSHION).
_COUNTER_Z = plan_scalar("COUNTER_Z")
_COUNTER_D = 2              # a counter's depth (0.6 m), as the house's counters
_KEEPER_CLEAR = 2.5         # a shopkeeper NPC's spot stays this clear of every fitting (b1, for b4's keepers)
_STAFF = 2 * _KEEPER_CLEAR  # the staff's strip behind a counter (1.5 m): its keeper stands at its middle
_TILL = dict(len=8, w=1.2, d=0.9, base=0.3, screen=1, reader=0.4,
             why="a till 0.36 m wide on a 0.1 m base, its screen 0.3 m tall, a card reader beside it; counter 2.4 m long")
_SLATS = dict(pitch=0.8, w=0.4, t=0.2, z=3,
              why="vertical timber slats 0.12 m wide, 0.24 m apart, from a 0.9 m wainscot to the ceiling")
DETAIL_SHOPS = dict(
    seed=SEED,                 # the plan's seed; each shop adds its building's index
    aisle=6,                   # clear aisle (1.8 m: two R15s pass); the door's opening and parked leaves stay clear this deep
    skirting=dict(h=0.4, t=0.1, why="a 0.12 m skirting, 0.03 m proud of the linings, round the side and back walls"),
    down=2,                    # ShopDown downlights per shop; with the shop's case, lantern or lamp light, 3 lights a shop
    counter_d=_COUNTER_D,
    staff=_STAFF,
    keeper_clear=_KEEPER_CLEAR,
    shelf=dict(d=1.5, h=8, tiers=5, bay=4, why="wall shelving 0.45 m deep and 2.4 m tall, five shelves, 1.2 m bays"),
    fill=0.6,                  # goods stand this share of a shelf's clear height
    window_d=1.5,              # a window counter's depth along the shopfront glass (0.45 m)
    goods=["Kimchi", "Greens", "Oak", "Upholstery", "Walnut", "Brass", "Pork", "Ceramic", "Stainless", "Bark",
           "Charcoal"],        # goods colours in turn: colour from the goods (README section 7), as the shopfronts' reads
    lantern=dict(w=1.4, h=1.8, cap=0.2, inset=0.1, drop=3,
                 why="a square fabric lantern 0.42 m wide and 0.54 m tall on bronze caps, hung 0.9 m under the ceiling"),
    kinds={
        "convenience store": dict(
            floor="Paving", wall="Stone", ceiling="Stone", counter="Oak", window="Oak", stool=["CharcoalWool", "Fin"],
            fridge=dict(d=3, h=8, door=4, tiers=4, plinth=0.6, head=1, handle=2, finish="Fin",
                        why="the fridge wall across the back: 0.9 m deep, 2.4 m tall, 1.2 m glass doors, four shelves"),
            split=2,           # goods facings per bay or door on every shelf
            dispenser=dict(w=1.5, d=1.2, h=2, tray=0.4, tap=0.8,
                           why="the ramen station's hot-water dispenser, 0.45 x 0.36 x 0.6 m, its tap 0.24 m up"),
            ramen_shelves=[2.5, 4.5],   # cup-noodle shelves over the ramen counter, above its top (0.75 and 1.35 m)
            ramen_gap=1.6,     # the clear height a cup-noodle shelf's goods stand in
            till=_TILL,
            gondola=dict(n=2, d=3, h=5, tiers=3, bay=4,
                         why="two double-sided gondolas 0.9 m deep and 1.5 m tall (low, so the store reads open)"),
            sign=dict(w=6, h=1.2, drop=2, why="an aisle sign 1.8 x 0.36 m hung 0.6 m under the ceiling"),
            aisles=[["라면 과자", "NOODLES AND SNACKS"], ["생활 용품", "HOUSEHOLD GOODS"]],
        ),
        "noodle bar": dict(
            floor="BlackStone", wall="Charcoal", ceiling="Charcoal", counter="Oak", stool=["Walnut", "Fin"],
            kitchen=_COUNTER_D + _STAFF,   # the bar's kitchen face from the back wall: the range and the cook's strip
            pots=dict(n=4, r=0.9, h=1.4, broth=0.3, why="stock pots 0.54 m across and 0.42 m tall"),
            broth="Stew",      # the broth: the house's stew colour
            preps=4,           # prep stations on the range's right half: trays, a board and knife, a utensil crock
            toppings=["Greens", "Kimchi", "Pork", "Ceramic"],
            hood=dict(z=8, d=3, why="the hood over the range from 2.4 m up to the ceiling, 0.9 m deep"),
            ladles=dict(start=1, len=6, n=7, drop=0.5, handle=1.2, bowl=0.25,
                        why="a ladle rail 1.8 m long under the hood's front with seven ladles"),
            rack=dict(len=4, h=6, hanks=8, hank=0.3, drop=2.5,
                      why="a noodle drying rack 1.2 m long and 1.8 m tall, its hanks 0.75 m long"),
            noodles="Upholstery",
            ledge=dict(d=1, h=1, why="the raised pass on the bar's kitchen side, 0.3 m deep and 0.3 m high"),
            setting=1,         # a place setting this far in from the bar's front
            cup=1,             # the water cup beside the utensil box
            menu=dict(w=5, h=2.5, t=0.2, drop=1,
                      items=[["잔치국수", "BANQUET NOODLES"], ["비빔국수", "SPICY MIXED NOODLES"],
                             ["칼국수", "KNIFE-CUT NOODLES"], ["콩국수", "COLD SOY NOODLES"]],
                      why="painted menu boards 1.5 x 0.75 m hung 0.3 m under the ceiling over the pass"),
            menu_finish="Oak",
            slats=dict(_SLATS, pitch=0.6, why="walnut slats 0.12 m wide, 0.06 m apart: a closer rhythm in the small bar"),
            lanterns=3,        # lanterns over the bar: the shop's three lights
            noren=dict(panels=3, h=3, finish="CharcoalWool", why="a noren of three panels 0.9 m long at the kitchen's way in"),
            onggi=dict(n=3, r=0.9, h=2, why="onggi jars along the glass, 0.54 m across and 0.6 m tall, every other one small"),
        ),
        "tea shop": dict(
            floor="Oak", wall="Upholstery", ceiling="Oak", skirting="Walnut", counter="Walnut", stool=["Walnut", "Fin"],
            counter_len=10,    # the timber counter's length along the left wall (3 m)
            shelf=dict(d=1.5, h=7, tiers=4, bay=3.4, why="the tea wall: 0.45 m deep, 2.1 m tall, four shelves of jars"),
            jars=1,            # jars per bay on each shelf
            jar_finishes=["Onggi", "Ceramic", "Stone"],
            teaset=dict(tray=2, t=0.1, pot_r=0.35, pot_h=0.6, cups=3, cup_r=0.18, cup_h=0.3,
                        why="a walnut tray 0.6 m square, a pot 0.21 m across, small cups"),
            screen_h=7,        # the hanji screen's height (2.1 m)
            table=dict(w=5, d=3, gap=0.2, why="a soban 1.5 x 0.9 m; cushions 0.06 m off its long sides"),
            tables=2,
            cushion="CharcoalWool",
            garden=dict(d=1.5, moss=0.2, plants=5, stone=0.4, shrub=1.6, leaf=0.5,
                        why="a window garden 0.45 m deep behind the glass: moss, stones and shrubs 0.5 m tall"),
            slats=_SLATS,
        ),
        "flower shop": dict(
            floor="Concrete", wall="Stone", ceiling="Concrete", counter="Oak", stool=["Walnut", "Fin"],
            blooms=["MapleRed", "Kimchi", "Pork", "Ceramic", "Upholstery"],
            bloom_fallback="Beef",   # MapleRed's stand-in until Context.Finish carries it: the deep red food tone
            bucket=dict(h=1, r=0.45, stems=0.5, stem_h=1, bloom=0.4,
                        why="a florist's bucket 0.27 m across and 0.3 m tall, stems 0.3 m, bloom heads 0.12 m"),
            stand=dict(tiers=3, tread=1.5, rise=1, pitch=1.6,
                       why="a three-step stand on each side wall, 0.45 m treads, 0.3 m rises, a bucket every 0.48 m"),
            chiller=dict(len=9, d=3, h=8, door=3, tiers=3, plinth=0.6, head=1, handle=2, finish="Fin", split=1,
                         why="a flower chiller 2.7 m long with 0.9 m glass doors and three shelves of buckets"),
            till=_TILL,
            table=dict(w=6, d=4, leg=0.4, shelf=1, roll=0.4,
                       why="the work table 1.8 x 1.2 m at counter height, a shelf 0.3 m up, a paper roll on it"),
            bouquet=5,         # stems laid on the work table
            hanging=dict(n=4, drop=1, pot=1, trail=1.5,
                         why="hanging plants: 0.3 m pots 0.3 m under the ceiling, foliage trailing 0.45 m (over the door head)"),
        ),
        "bookshop": dict(
            floor="Walnut", wall="Stone", ceiling="Oak", counter="Walnut", shelves="Walnut", stool=["Walnut", "Fin"],
            shelf_h=10,        # tall shelves: 3 m, the ladder's reach
            shelf_d=1.5,       # 0.45 m deep
            bay=6,             # uprights about 1.8 m apart
            books=dict(w=(0.4, 1), h=(1, 1.7), n=4, gap=0.05,
                       why="book spines 0.12 to 0.3 m thick and 0.3 to 0.5 m tall, four a shelf"),
            counter_len=8,     # the counter on the right wall (2.4 m)
            till=_TILL,
            display=dict(w=6, d=3, inset=0.6, pitch=1.5, stack=2, t=(0.15, 0.3), book=(1, 1.4),
                         why="a display table 1.8 x 0.9 m of books laid flat in stacks of two"),
            nook=dict(set=1, table=1.5, why="the reading chair 0.3 m off the glass, a side table 0.45 m square"),
        ),
        "phone repair": dict(
            floor="Charcoal", wall="Concrete", ceiling="Concrete", counter="Walnut", stool=["CharcoalWool", "Fin"],
            bench=dict(start=3, len=12, mat=(4, 1.4), phone=(0.5, 1, 0.08), tools=5, tool=0.8, trays=3, tray=0.8,
                       why="the workbench 3.6 m long: a mat 1.2 x 0.42 m, an opened phone, tools and parts trays"),
            lamp=dict(base=0.4, h=3, head=0.6, why="a bench lamp 0.9 m tall reaching over the mat"),
            bins=dict(z=2.5, d=1, rows=4, cols=8, h=0.6, finishes=["Charcoal", "Stone", "Fin"],
                      why="parts bins over the bench, 0.18 m drawers in four rows"),
            case=dict(d=2.5, h=_COUNTER_Z, base=1.2, why="the glass counter 0.75 m deep at counter height on a 0.36 m base"),
            device=dict(pitch=1.2, rows=2, w=0.6, l=1.2, stand=0.15, t=0.08,
                        finishes=["Hood", "Fin", "Stainless", "Ceramic"],
                        why="phones on stands in two rows on both levels of the case"),
            cases=dict(board=0.3, t=0.2, w=0.9, h=1.6, z0=1, z1=9, pitch=1.2, row=2,
                       finishes=["Hood", "Fin", "Stone", "Oak", "Charcoal", "Ceramic", "Walnut"],
                       why="a wall of phone cases 0.27 x 0.48 m on a board, 0.6 m rows"),
            waiting=2,         # waiting stools by the left wall
        ),
    },
)
DETAIL_SHOPS["kinds"]["phone repair"]["cases"]["d"] = (DETAIL_SHOPS["kinds"]["phone repair"]["cases"]["board"]
                                                       + DETAIL_SHOPS["kinds"]["phone repair"]["cases"]["t"])  # the case wall's depth

# The MOONLIGHT boutique (6c-design decision 27; brief 25 item 6): a black-glass and brass interior with a lit vitrine
# for each equipped catalogue slot, try-on mirrors and the clerk's counter. The slots come from
# studio/build/Catalogue.luau: every slot but the Played ones and the Title has a vitrine, in Slots order; the table
# flair's (the PartSlots set at a house piece, `house`) lie in a row on one long, low display table down the middle,
# the wearables' stand as wall vitrines on the right and back walls. boutique_fit lays them out; check_boutique keeps an aisle round everything.
_CAT_TEXT = (HERE.parent / "build" / "Catalogue.luau").read_text()


def catalogue_field(name):
    """Catalogue.<name> in studio/build/Catalogue.luau: a list of strings ({ "A", "B" }) in order, a set's keys
    ({ A = true }) in order, or a string ("A")."""
    m = re.search(r"^Catalogue\." + name + r"\s*=\s*(\{.*?\}|\"[A-Z]+\")", _CAT_TEXT, re.M | re.S)
    body = m.group(1)
    if body.startswith('"'):
        return body.strip('"')
    return re.findall(r'"([A-Z]+)"', body) or re.findall(r"([A-Z]+) = true", body)


_SHOWN = [s for s in catalogue_field("Slots") if s not in catalogue_field("Played") and s != catalogue_field("Title")]
_FLAIR = set(re.findall(r"^\t([A-Z]+) = \{ house = ", _CAT_TEXT, re.M))   # Catalogue.PartSlots' table flair
_SOLD = {}                  # each slot's sold items (a price) in Catalogue.List: the boutique shows every one


def catalogue_rows():
    """Each item row of Catalogue.List's text, whatever its line breaks (StyLua wraps long rows): the top-level
    { ... } groups between `Catalogue.List = {` and its closing brace."""
    start = _CAT_TEXT.index("\nCatalogue.List = {") + len("\nCatalogue.List = {")
    rows, depth, begin = [], 1, 0
    for i in range(start, len(_CAT_TEXT)):
        ch = _CAT_TEXT[i]
        if ch == "{":
            if depth == 1:
                begin = i
            depth += 1
        elif ch == "}":
            depth -= 1
            if depth == 1:
                rows.append(_CAT_TEXT[begin:i + 1])
            elif depth == 0:
                break
    return rows


for _row in catalogue_rows():   # a sold item has a price; `boutique = false` keeps it out of the cases
    _m = re.search(r'\bslot = "([A-Z]+)"', _row)
    if _m and re.search(r"\bprice = \d", _row) and not re.search(r"\bboutique = false\b", _row):
        _SOLD[_m.group(1)] = _SOLD.get(_m.group(1), 0) + 1
# Each shown slot's anchors (the place's room): its sold items, this month's NEW IN SHOP items and spare anchors, so a
# later month's items take an empty anchor and no rebuild. The room is fixed here, never counted from the catalogue: a
# slot's sold items passing its room fails check_boutique (a rebuild with a larger room). A wall vitrine's room is whole
# levels (its case's height is checked under the cove and the wordmark), a table group's a grid whose cells stay at
# least the table's cell_min. HEAD and FACE, the corner's two cases, differ by an odd number of levels, so their shelf
# glows never meet at one height across the corner (the joints gate).
_ROOM = dict(CHOPSTICKS=7, CUP=8, TONGS=8, PLATE=7, PIN=10, NECK=9, HEAD=10, FACE=7, POCKET=4, HAND=6)
_HAND_PER_SHELF = 3         # the held items a level: the umbrella's width; a level is two ordinary levels tall
DETAIL_SHOPS["kinds"]["boutique"] = dict(
    # black glass and brass (the director, 6c1's captures): the house's black lacquer (Palette.Lacquer: SmoothPlastic, a
    # faint gloss) for the walls, the counter and the cases' bodies, as UMBRA's walls; Water's Glass material mirrors
    # the sky's cubemap indoors and read as light grey
    floor="PolishedBlack", wall="Lacquer", ceiling="Black", skirting="Brass", counter="Lacquer", stool=["Black", "Brass"],
    trim="Brass",              # the vitrines' and mirrors' frames, the reveals, the counter's line, the table's edge
    till=_TILL,
    counter_len=_TILL["len"],  # the clerk's counter on the left wall, at the back: one till's length
    margin=1,                  # a wall fitting stands this clear of a corner, the shopfront or the next fitting
    case=dict(d=1.5, len=4, plinth=2, level=1.5, per_shelf=2, glass="CaseGlass", light="Glow", back="Walnut",
              why="a wall vitrine 1.2 m long and 0.45 m deep: a black-glass plinth under a glass case in a fine brass "
                  "frame, its slot's sold items two to a level on levels 0.45 m apart (the plinth's top and black-glass "
                  "shelves, each with a lit strip under its front edge), a glow strip in the case's head. The "
                  "tallest case (the most levels) stands on a 0.6 m plinth; the others are as much shorter and stand "
                  "on taller plinths, every case centred on the tallest's middle (about eye height), so the items "
                  "stand at eye level and the small sets in small cases. The back panel is walnut (the house's warm "
                  "wood, the table's top): a mid-dark ground lit by the case, so a black item reads darker than it "
                  "and a white or brass one lighter, where against black glass a black item vanishes"),
    riser=dict(h=0.3, share=0.6, top="OatmealLinen",
               why="each item stands on a black-glass riser 0.09 m high, 0.6 of its place's width and depth: a "
                   "jeweller's block that lifts it off the shelf, topped in the house's oatmeal linen (the main "
                   "floor's upholstery), a light warm ground under the case light: black items stand out on it, and "
                   "brass, darker and more saturated, and the silks' colours still read"),
    items={sl: _ROOM[sl] for sl in _SHOWN},   # each shown slot's anchors (_ROOM): a vitrine's levels and a flair
                                              # group's rows hold every one, sold or spare
    wall_slots=[s for s in _SHOWN if s not in _FLAIR],   # the wearables: the right wall front to back, then the back
                                                         # wall right to left, half on each
    table_slots=["PLATE", "CUP", "TONGS", "CHOPSTICKS"],   # the table flair's groups in a row along the table from
                                                           # its left end seen from the door (brief 25 answers 5 and 6)
    table=dict(w=3, h=plan_scalar("SOBAN_Z"), top="Walnut", frame="Lacquer", pad="OatmealLinen", light="Glow",
               tray=0.1, inset=0.3, down=2, cell_min=0.5,   # the least side of an item's cell on a flair pad: the tightest group built now is 0.525
               why="one long, low display table 0.9 m wide at a soban's height across the room: a walnut top edged "
                   "in brass on a black-lacquer frame, the four flair groups in a row on it, each on a linen pad 0.03 m "
                   "thick in a brass rim, 0.09 m in from its share of the top, its items in a grid that gives each the "
                   "most room, the rows behind the front one on steps covered in the pad's linen, lit from under its "
                   "rim and by two ceiling downlights over it. The pads and steps are the risers' oatmeal linen, so the "
                   "black stoneware, the lacquer and titanium pieces and the smoked glass read on them as on a riser"),
    mirror=dict(n=2, w=3, t=0.3, h=8, z=0.5, frame=0.2, gap=2,
                why="full-length try-on mirrors 0.9 m wide and 2.4 m tall in brass frames 0.06 m wide, from 0.15 m "
                    "up, 0.6 m apart, on the left wall in front of the counter"),
    mirror_finish="Mirror",    # Kit.Profile.Display.Finish.Mirror: a smoked mirror, dark reflective glass
    panel=dict(pitch=4, why="the black-glass walls panelled about every 1.2 m by brass reveals proud of the lining, "
                            "skirting to ceiling, broken by the fittings and the wordmark"),
    sign=dict(w=7, h=2, z=8.75, t=0.2, why="a brass 달빛 MOONLIGHT BOUTIQUE wordmark 2.1 x 0.6 m on the back wall "
                                               "over the middle back vitrine, facing the shopfront, under the cove"),
    fascia=dict(drop=2, top=0.25, why="decision 27's lit sign 달빛 MOONLIGHT BOUTIQUE on the shopfront: a light box "
                                      "across the front between the unit's walls, on the unit ceiling's face and over "
                                      "the glazing's head, its foot 0.6 m under the ceiling (the English line about "
                                      "0.2 m tall) and its top 0.08 m under the plaza's edge; the blade stays"),
    cove_field="Brass",        # the ceiling inside the back wall's cove, wall to lip: the cove's light washes up onto
                               # it, where on the black ceiling a wash shows nothing, so the cove reads as a lit brass
                               # band along the back wall over the wordmark
)
_BOUTIQUE_CASE = DETAIL_SHOPS["kinds"]["boutique"]["case"]
# a slot whose items stand otherwise than per_shelf to a level case.level tall: its own per_shelf and level
_BOUTIQUE_CASE["slot_layout"] = {
    "HAND": dict(per_shelf=_HAND_PER_SHELF, level=2 * _BOUTIQUE_CASE["level"],
                 why="the held items side by side, three to a level, each level as tall as two ordinary ones: "
                     "the furled umbrella, about 0.55 m long, shows near life size, where a 0.45 m level would scale "
                     "it to half, small and spindly"),
}
_KIT_TEXT = kit_text()


def kit_scalar(name):
    """A plain number of Kit.Detail in Kit's text (kit_source.kit_text)."""
    return float(re.search(r"^\t" + name + r" = (-?[\d.]+),", _KIT_TEXT, re.M).group(1))


_FT = kit_scalar("FINISH_T")      # a floor finish and a wall lining's thickness
_GT = kit_scalar("GLASS_T")
_MD = 2 * _GT                     # Kit.Detail.MULLION_D: a mullion's depth, twice the glass


def shop_inner(s):
    """A shop's frame and the interior Shophouse.shop gives Shops.build (Shops.luau's terms): a along the street face
    (left to right seen from the street), d inward, pt(a, d) its plan point; the inside faces a0, a1, d0, d1; the
    linings' faces aL, aR, dB; the door opening; and the wall frames (u along a wall, v out from its face)."""
    x0, y0, x1, y1 = s["rect"]
    f = s["front"]
    W, Dp = (x1 - x0, y1 - y0) if f in ("S", "N") else (y1 - y0, x1 - x0)
    pt = {"S": lambda a, d: (x0 + a, y0 + d), "N": lambda a, d: (x1 - a, y1 - d),
          "W": lambda a, d: (x0 + d, y1 - a), "E": lambda a, d: (x1 - d, y0 + a)}[f]
    dx, dy = s["door"]
    da = {"S": dx - x0, "N": x1 - dx, "W": y1 - dy, "E": dy - y0}[f]
    B = DETAIL_BUILDINGS
    if s["level"] == "sunken":
        side, back, z0 = DETAIL_GROUND["market"]["unit_wall"], DETAIL_GROUND["market"]["wall"], SUNKEN_Z
    else:
        side, back, z0 = B["pier"], B["shop"]["wall"], 0
    a0, a1, d0, d1 = side, W - side, B["reveal"] + _GT / 2 + _MD / 2, Dp - back
    aL, aR, dB = a0 + _FT, a1 - _FT, d1 - _FT
    walls = dict(back=lambda u, v: (u, dB - v), front=lambda u, v: (u, d0 + v),
                 left=lambda u, v: (aL + v, u), right=lambda u, v: (aR - v, u))
    return dict(pt=pt, a0=a0, a1=a1, d0=d0, d1=d1, aL=aL, aR=aR, dB=dB, z=z0 + _FT,
                door=(da - B["door_w"], da + B["door_w"]), walls=walls)


def shop_counter(kind, I):
    """The keeper's counter Shops.luau builds (its source of truth): its wall, u0..u1 along it, v0..v1 out from it,
    and the staff's strip behind it (v range), where the keeper stands at the middle."""
    Q = DETAIL_SHOPS
    S = Q["kinds"][kind]
    cd, st, ai = Q["counter_d"], Q["staff"], Q["aisle"]
    if kind == "convenience store":   # the till on the right wall, in front of its goods wall
        u0, v0 = I["d0"] + ai, Q["shelf"]["d"] + st
        return dict(wall="right", u0=u0, u1=u0 + S["till"]["len"], v0=v0, v1=v0 + cd, strip=(Q["shelf"]["d"], v0))
    if kind == "tea shop":            # the timber counter on the left wall, in front of the tea wall, at the back
        v0 = S["shelf"]["d"] + st
        return dict(wall="left", u0=I["dB"] - S["counter_len"], u1=I["dB"], v0=v0, v1=v0 + cd,
                    strip=(S["shelf"]["d"], v0))
    if kind == "noodle bar":          # the bar facing the open kitchen; the cook between it and the range
        return dict(wall="back", u0=I["aL"] + st, u1=I["aR"], v0=S["kitchen"], v1=S["kitchen"] + cd,
                    strip=(cd, S["kitchen"]))
    if kind == "flower shop":         # on the back wall right of the chiller, between the side walls' stands
        edge = S["stand"]["tiers"] * S["stand"]["tread"]
        u0 = I["aL"] + edge + ai + S["chiller"]["len"] + ai / 2
        return dict(wall="back", u0=u0, u1=I["aR"] - edge - ai / 2, v0=st, v1=st + cd, strip=(0, st))
    if kind == "bookshop":            # on the right wall, an aisle short of the back shelves
        u1 = I["dB"] - S["shelf_d"] - ai
        return dict(wall="right", u0=u1 - S["counter_len"], u1=u1, v0=st, v1=st + cd, strip=(0, st))
    if kind == "boutique":            # the clerk's counter on the left wall at the back, the clerk between it and the wall;
        u1 = I["dB"] - S["case"]["d"]  # its end level with the back wall vitrines' fronts, so its front keeps an aisle
        return dict(wall="left", u0=u1 - S["counter_len"], u1=u1, v0=st, v1=st + cd, strip=(0, st))
    if kind == "phone repair":        # the glass counter across the shop, the strip between it and the bench's stool
        v0 = cd + st + plan_scalar("BAR_STOOL_SET")
        return dict(wall="back", u0=I["aL"] + st, u1=I["aR"] - S["cases"]["d"] - ai, v0=v0, v1=v0 + S["case"]["d"],
                    strip=(v0 - st, v0))
    raise KeyError(kind)


def shop_keepers(bld):
    """KEEPERS: per enterable shop (by kind) its keeper's spot behind the counter (plan x, y, at the strip's middle
    and the counter's middle), the point it faces (across the counter, half an aisle out), its level and floor
    height above the street, and the counter in its wall frame (Shops.luau builds the counter there)."""
    out = {}
    for b in bld:
        if not b.get("shop"):
            continue
        s = dict(b["shop"], front=b["front"], level=b["level"])
        I = shop_inner(s)
        c = shop_counter(s["kind"], I)
        w = I["walls"][c["wall"]]
        um = (c["u0"] + c["u1"]) / 2
        at = I["pt"](*w(um, sum(c["strip"]) / 2))
        faces = I["pt"](*w(um, c["v1"] + DETAIL_SHOPS["aisle"] / 2))
        out[s["kind"]] = dict(at=at, faces=faces, level=s["level"], z=I["z"],
                              counter={k: c[k] for k in ("wall", "u0", "u1", "v0", "v1")}, inner=I, c=c)
    return out


def check_keepers(bld):
    print("\nE. shop keepers (step E: Shops.luau; DistrictPlan.KEEPERS)")
    ok = True
    clear = DETAIL_SHOPS["keeper_clear"]
    for kind, k in shop_keepers(bld).items():
        I, c = k["inner"], k["c"]
        w = I["walls"][c["wall"]]
        um, vm = (c["u0"] + c["u1"]) / 2, sum(c["strip"]) / 2
        a, d = w(um, vm)
        inside = I["aL"] + clear <= a <= I["aR"] - clear and I["d0"] + clear <= d <= I["dB"] - clear
        # behind the counter, clear of it and of whatever bounds the strip on the other side (a wall, the shelving,
        # the range, the bench), and off the customers' way in (the door's opening, its leaves and an aisle in)
        strip = min(vm - c["strip"][0], c["strip"][1] - vm) >= clear - 1e-9 and c["u1"] - c["u0"] >= 2 * clear
        behind = vm < c["v0"]
        lo, hi = I["door"]
        leaf = (hi - lo) / 2
        door = lo - leaf <= a <= hi + leaf and d <= I["d0"] + DETAIL_SHOPS["aisle"]
        good = inside and strip and behind and not door
        ok &= report(good, f"{kind}: keeper at ({k['at'][0]:.1f}, {k['at'][1]:.1f}) behind the {c['wall']} counter, "
                           f"{clear} clear each side of its strip, off the way in")
    return ok


# --- 6c1: the MOONLIGHT boutique's fittings (decision 27; DistrictPlan.BOUTIQUE; Shops.luau builds them) ---------
_FIT_STEP = 0.05            # the boutique check's grid: fine enough that an aisle exactly CLEAR wide has grid points
                            # on its middle line (its fittings stand on hundredths of a stud)


def _spread(n, length, u0, u1):
    """n pieces of a length evenly spread from u0 to u1, the end ones at the ends (one alone centred): (start, end)."""
    if n == 1:
        return [((u0 + u1 - length) / 2, (u0 + u1 + length) / 2)]
    gap = (u1 - u0 - n * length) / (n - 1)
    return [(u0 + i * (length + gap), u0 + i * (length + gap) + length) for i in range(n)]


def boutique_fit(I):
    """The boutique's fittings in its frame (shop_inner's: a along the shopfront, d inward): a list of dict(name,
    rect=(a0, d0, a1, d1), face, slot) with face the way its open side looks ("a+", "a-", "d+" or "d-"; None for the
    clerk's strip and the table; a pair for a flair group, reached from either long side) and slot its catalogue slot;
    and the table and the sign. The counter and the
    clerk's strip are shop_counter's; the wall vitrines stand on the right wall (front to back) and the back wall
    (right to left, from the counter's front an end margin on); the mirrors on the left wall in front of the counter,
    a margin short of it; the table runs across the room (along a, the user's north-south: brief 25 answer 6) just
    inside the door's way in, from an aisle off the right wall's vitrines to an aisle off the counter and the mirrors
    (nearest to them at its left end), its flair groups in a row from its left end in equal lengths."""
    Q = DETAIL_SHOPS
    S = Q["kinds"]["boutique"]
    ai, m, cs, mr = Q["aisle"], S["margin"], S["case"], S["mirror"]
    c = shop_counter("boutique", I)
    counter_face, right_face, back_face = I["aL"] + c["v1"], I["aR"] - cs["d"], I["dB"] - cs["d"]
    out = [dict(name="counter", rect=(I["aL"] + c["v0"], c["u0"], counter_face, c["u1"]), face="a+"),
           dict(name="clerk strip", rect=(I["aL"], c["u0"], I["aL"] + c["v0"], c["u1"]), face=None)]
    ws = S["wall_slots"]
    half = len(ws) // 2
    assert 2 * half == len(ws), "boutique: the wall vitrines split evenly between the right and back walls"
    for (u0, u1), slot in zip(_spread(half, cs["len"], I["d0"] + m, back_face - m), ws[:half]):
        out.append(dict(name="vitrine", rect=(right_face, u0, I["aR"], u1), face="a-", slot=slot))
    for (u0, u1), slot in zip(reversed(_spread(half, cs["len"], counter_face + m, right_face - m)), ws[half:]):
        out.append(dict(name="vitrine", rect=(u0, back_face, u1, I["dB"]), face="d-", slot=slot))
    run = mr["n"] * mr["w"] + (mr["n"] - 1) * mr["gap"]
    lo = c["u0"] - m - run                 # by the counter, a margin short of its end
    assert lo >= I["d0"] + m, "boutique: the mirrors don't fit between the shopfront and the counter"
    for i in range(mr["n"]):
        u0 = lo + i * (mr["w"] + mr["gap"])
        out.append(dict(name="mirror", rect=(I["aL"], u0, I["aL"] + mr["t"], u0 + mr["w"]), face="a+"))
    d0 = I["d0"] + ai                      # the door's way in's inner edge
    d1 = d0 + S["table"]["w"]
    a0 = 0.0                               # its left end: the least a an aisle off everything on that side
    for f in out:
        if f["name"] in ("counter", "mirror"):
            r = f["rect"]
            dy = max(0.0, r[1] - d1, d0 - r[3])  # their gap along d
            if dy < ai:
                a0 = max(a0, r[2] + math.sqrt(ai * ai - dy * dy))
    table = (a0, d0, right_face - ai, d1)
    out.append(dict(name="table", rect=table, face=None))
    n = len(S["table_slots"])
    step = (table[2] - table[0]) / n
    for k, slot in enumerate(S["table_slots"]):
        out.append(dict(name="flair", rect=(table[0] + k * step, table[1], table[0] + (k + 1) * step, table[3]),
                        face=("d-", "d+"), slot=slot))
    mid = [f for f in out if f["name"] == "vitrine" and f["face"] == "d-"][half // 2]["rect"]
    sg = S["sign"]
    sign = ((mid[0] + mid[2] - sg["w"]) / 2, I["dB"] - sg["t"], (mid[0] + mid[2] + sg["w"]) / 2, I["dB"])
    return out, table, sign


def _face_point(r, face, off):
    """The point off out from the middle of a frame rect's open face."""
    a0, d0, a1, d1 = r
    return {"a+": (a1 + off, (d0 + d1) / 2), "a-": (a0 - off, (d0 + d1) / 2),
            "d+": ((a0 + a1) / 2, d1 + off), "d-": ((a0 + a1) / 2, d0 - off)}[face]


def _rect_gap(r, q):
    """The least distance between two rects (0 where they touch or overlap)."""
    return math.hypot(max(0.0, q[0] - r[2], r[0] - q[2]), max(0.0, q[1] - r[3], r[1] - q[3]))


def _faces(f):
    """A fitting's open faces as a tuple (none for the clerk's strip and the table)."""
    return () if not f["face"] else (f["face"],) if isinstance(f["face"], str) else tuple(f["face"])


def _boutique(bld):
    """(building, shop record with front and level, shop_inner) of the boutique."""
    b = [b for b in bld if b.get("shop", {}).get("kind") == "boutique"][0]
    s = dict(b["shop"], front=b["front"], level=b["level"])
    return b, s, shop_inner(s)


def _plan_rect(I, r):
    (x0, y0), (x1, y1) = I["pt"](r[0], r[1]), I["pt"](r[2], r[3])
    return (min(x0, x1), min(y0, y1), max(x0, x1), max(y0, y1))


def _plan_face(I, face):
    """A frame face ("a+" ...) as the plan side it looks to (N, E, S or W)."""
    da, dd = {"a+": (1, 0), "a-": (-1, 0), "d+": (0, 1), "d-": (0, -1)}[face]
    (x0, y0), (x1, y1) = I["pt"](0, 0), I["pt"](da, dd)
    dx, dy = x1 - x0, y1 - y0
    return ("E" if dx > 0 else "W") if abs(dx) > abs(dy) else ("N" if dy > 0 else "S")


def boutique_export(bld):
    """DistrictPlan.BOUTIQUE: its building, the fittings in its frame (Shops.luau's a, d) and on the plan (faces: the
    frame's open faces, sides: the same as plan sides), the table and the sign."""
    b, s, I = _boutique(bld)
    fits, table, sign = boutique_fit(I)
    rows = []
    for f in fits:
        row = dict(name=f["name"], frame=rr(f["rect"]), rect=rr(_plan_rect(I, f["rect"])))
        if _faces(f):
            row.update(faces=list(_faces(f)), sides=[_plan_face(I, q) for q in _faces(f)])
        if f.get("slot"):
            row["slot"] = f["slot"]
            row["items"] = DETAIL_SHOPS["kinds"]["boutique"]["items"].get(f["slot"], 0)
        rows.append(row)
    return dict(building=b["id"], fittings=rows, table=dict(frame=rr(table), rect=rr(_plan_rect(I, table))),
                sign=dict(frame=rr(sign), rect=rr(_plan_rect(I, sign)), text=DETAIL_BUILDINGS["shops"]["boutique"]))


def _kit_detail(name):
    """A plain number of Kit.Detail in Kit's text, set as `Name = n,` or `d.Name = n` (kit_scalar's other form)."""
    return float(re.search(r"^\t(?:d\.)?" + name + r" = (-?[\d.]+)", _KIT_TEXT, re.M).group(1))


def _flair_cell(n, w, d):
    """The side of an item's cell when n items stand on a pad w by d in the grid that gives each the most room
    (Shops.luau's flairGrid)."""
    return max(min(w / c, d / math.ceil(n / c)) for c in range(1, n + 1))


def check_boutique_room(fitsl, sign, I, b):
    """Every slot's room holds its sold items; a vitrine's case stays under the cove's ledge and a wordmark's plate it
    overlaps; a flair group's cells stay at least the table's cell_min (Shops.luau's caseLayout and vitrine)."""
    S = DETAIL_SHOPS["kinds"]["boutique"]
    cs, tb, sg = S["case"], S["table"], S["sign"]
    fw, dt, drop = _kit_detail("FRAME_W"), _kit_detail("DIFFUSER_T"), _kit_detail("COVE_DROP")
    ceil_abs = ROAD_Z - DETAIL_GROUND["ground_t"] if b["level"] == "sunken" else DETAIL_BUILDINGS["shop"]["ceil"]
    head = ceil_abs - _FT - I["z"]                   # the floor to the ceiling plane
    short = {sl: (_SOLD.get(sl, 0), n) for sl, n in S["items"].items() if _SOLD.get(sl, 0) > n}
    ok = report(not short, "every slot's room holds its sold items, the rest spare: " + ", ".join(
        f"{sl} {n} ({n - _SOLD.get(sl, 0)} spare)" for sl, n in S["items"].items()) +
        ("" if not short else "; over its room: " + ", ".join(f"{sl} {v[0]} > {v[1]}" for sl, v in short.items())))

    def levels(slot):
        own = cs["slot_layout"].get(slot, {})
        per, lv = own.get("per_shelf", cs["per_shelf"]), own.get("level", cs["level"])
        return lv, max(1, math.ceil(S["items"][slot] / per))
    vit = [f for f in fitsl if f["name"] == "vitrine"]
    most = max(lv * n for lv, n in map(levels, (f["slot"] for f in vit)))
    mid = cs["plinth"] + (most + fw + dt) / 2        # every case centred on the tallest's middle
    tops = {f["slot"]: mid + (levels(f["slot"])[0] * levels(f["slot"])[1] + fw + dt) / 2 for f in vit}
    s0, s1 = sign[0], sign[2]
    plate = sg["z"] - sg["h"] / 2
    over = [f["slot"] for f in vit if f["face"] == "d-" and f["rect"][0] < s1 + S["margin"] and s0 - S["margin"] < f["rect"][2] and tops[f["slot"]] > plate]
    high = [sl for sl, z in tops.items() if z > head - drop]
    ok &= report(not high and not over, f"every case under the cove's ledge ({head - drop:g} over the floor; the tallest "
                 f"{max(tops.values()):.2f}) and clear of the wordmark plate's foot ({plate:g})" +
                 ("" if not high and not over else ": " + ", ".join(high + over)))
    edge = _kit_detail("BRASS_LINE_D")
    cells = {f["slot"]: _flair_cell(S["items"][f["slot"]], f["rect"][2] - f["rect"][0] - 2 * (tb["inset"] + edge),
                                    f["rect"][3] - f["rect"][1] - 2 * (tb["inset"] + edge))
             for f in fitsl if f["name"] == "flair"}
    tight = [sl for sl, c in cells.items() if c < tb["cell_min"]]
    ok &= report(not tight, "every flair group's cells at least " + f"{tb['cell_min']:g} a side: " +
                 ", ".join(f"{sl} {c:.2f}" for sl, c in cells.items()) + ("" if not tight else "; too tight: " + ", ".join(tight)))
    return ok


def check_boutique(bld):
    """The boutique: the pick (the glazed shopfront nearest the G hall door), a vitrine per equipped slot, the door's
    way in clear, every fitting reached at the aisle from the door, and a loop round the table."""
    print("\nH. the MOONLIGHT boutique (6c-design decision 27; DistrictPlan.BOUTIQUE)")
    ok = True
    b, s, I = _boutique(bld)
    Q = DETAIL_SHOPS
    S = Q["kinds"]["boutique"]
    ai, h = Q["aisle"], Q["aisle"] / 2
    # the pick: its lot against every other glazed shopfront that fits a shop and is no other shop
    def fits(bd):
        r, hz = bd["rect"], bd["front"] in ("N", "S")
        return ((r[2] - r[0]) if hz else (r[3] - r[1])) >= SHOP_SIZE["w"][0] and \
            ((r[3] - r[1]) if hz else (r[2] - r[0])) >= SHOP_SIZE["d"][0]
    others = sorted((rect_point_dist(bd["rect"], *G_HALL_DOOR), bd["rect"], bd["level"]) for bd in bld
                    if bd is not b and not bd.get("shop") and bd["tag"] not in ("edge", "back") and fits(bd))
    mine = rect_point_dist(b["rect"], *G_HALL_DOOR)
    ok &= report(mine <= others[0][0], f"the {b['level']} unit {tuple(b['rect'])} (front {b['front']}, door "
                 f"{s['door']}) is the glazed shopfront nearest the G hall door {G_HALL_DOOR}: {mine:.1f} to its lot; "
                 f"the next free one {others[0][1]} ({others[0][2]}) {others[0][0]:.1f}")
    ok &= report(b["sign"] == "lit" and bool(S.get("fascia")),
                 f"its signs are lit: the blade, and the fascia's light box "
                 f"{' '.join(DETAIL_BUILDINGS['shops']['boutique'])}")
    fitsl, table, sign = boutique_fit(I)
    shown = [f["slot"] for f in fitsl if f.get("slot")]
    counts = {sl: S["items"].get(sl, 0) for sl in shown}
    ok &= report(all(v > 0 for v in counts.values()),
                 "every sold item on show, its slot's place sized to the count: " +
                 ", ".join(f"{sl} {v}" for sl, v in counts.items()))
    slots = [f["slot"] for f in fitsl if f.get("slot")]
    flair = [s_ for s_ in _SHOWN if s_ in _FLAIR]
    ok &= report(sorted(slots) == sorted(S["wall_slots"] + flair) and len(slots) == len(set(slots))
                 and sorted(S["table_slots"]) == sorted(flair),
                 f"one place per equipped slot: {len(S['wall_slots'])} wall vitrines ({', '.join(S['wall_slots'])}); "
                 f"{len(flair)} flair groups in a row on the table ({', '.join(S['table_slots'])})")
    # the clerk's strip is floor, too narrow for the aisle to enter
    rects = [f["rect"] for f in fitsl if f["name"] != "clerk strip"]
    inside = all(I["aL"] - 1e-9 <= r[0] and r[2] <= I["aR"] + 1e-9 and I["d0"] - 1e-9 <= r[1] and r[3] <= I["dB"] + 1e-9
                 for r in rects)
    ok &= report(inside, "every fitting inside the linings")
    lo, hi = I["door"]
    leaf = (hi - lo) / 2
    way = (lo - leaf, I["d0"], hi + leaf, I["d0"] + ai)
    blocked = [f["name"] for f in fitsl if overlaps(f["rect"], way)]
    ok &= report(not blocked, f"the door's opening and parked leaves (a {way[0]:g} to {way[2]:g}) clear an aisle ({ai}) "
                              f"deep" + ("" if not blocked else ": " + ", ".join(blocked)))

    def clear(a, d):
        g = min(a - I["aL"], I["aR"] - a, d - I["d0"], I["dB"] - d)
        return min([g] + [rect_point_dist(r, a, d) for r in rects])
    na, nd = int((I["aR"] - I["aL"]) / _FIT_STEP), int((I["dB"] - I["d0"]) / _FIT_STEP)
    pt = lambda i, j: (I["aL"] + i * _FIT_STEP, I["d0"] + j * _FIT_STEP)
    free = {q for q in cull.grid_at_least(I["aL"], I["d0"], _FIT_STEP, na, nd, (I["aL"], I["d0"], I["aR"], I["dB"]),
                                          rects, h - 1e-9, lambda i, j: clear(*pt(i, j)))}
    door = ((lo + hi) / 2, I["d0"] + h)
    start = min(free, key=lambda q: math.dist(pt(*q), door))
    seen, stack = {start}, [start]
    while stack:
        i, j = stack.pop()
        for q in ((i + 1, j), (i - 1, j), (i, j + 1), (i, j - 1)):
            if q in free and q not in seen:
                seen.add(q)
                stack.append(q)
    targets = [(f["name"] + (" " + f["slot"] if f.get("slot") else ""), [_face_point(f["rect"], q, h) for q in _faces(f)])
               for f in fitsl if _faces(f)]

    def reached(a, d):
        return any(math.dist(pt(*q), (a, d)) <= _FIT_STEP * 1.5 for q in seen
                   if abs(pt(*q)[0] - a) <= 1 and abs(pt(*q)[1] - d) <= 1)
    bad = [n for n, pts in targets if not any(reached(a, d) for a, d in pts)]
    ok &= report(not bad, f"from the door at the aisle ({ai}): {len(targets)} fittings reached (counter, "
                          f"{len(S['wall_slots'])} vitrines, {len(flair)} flair groups from either side of the table, "
                          f"{S['mirror']['n']} mirrors)" + ("" if not bad else ": " + ", ".join(bad)))
    # the loop: the ring an aisle's half round the table (its sides offset, its corners quarter circles), walkable at
    # the aisle all the way round
    a0, d0, a1, d1 = table
    sides = [((a0, d0 - h), (a1, d0 - h)), ((a1 + h, d0), (a1 + h, d1)), ((a1, d1 + h), (a0, d1 + h)),
             ((a0 - h, d1), (a0 - h, d0))]
    ring = [(p[0] + (q[0] - p[0]) * k / 100, p[1] + (q[1] - p[1]) * k / 100) for p, q in sides for k in range(101)]
    ring += [(ca + h * math.cos(math.radians(g)), cd + h * math.sin(math.radians(g)))
             for (ca, cd), g0 in (((a0, d0), 180), ((a1, d0), 270), ((a1, d1), 0), ((a0, d1), 90))
             for g in range(g0, g0 + 91)]
    worst = min(clear(a, d) for a, d in ring)
    def least(pick):
        return min(_rect_gap(table, f["rect"]) for f in fitsl if pick(f))
    # its ends (along a): the right wall's vitrines, the counter and the mirrors; its sides (along d): the shopfront
    # glass in front, the back wall's vitrines behind
    gaps = dict(right=least(lambda f: f["name"] == "vitrine" and f["face"] == "a-"),
                left=least(lambda f: f["name"] in ("counter", "mirror")),
                front=d0 - I["d0"],
                back=least(lambda f: f["name"] == "vitrine" and f["face"] == "d-"))
    ok &= report(worst >= h - 1e-9 and min(gaps.values()) >= ai - 1e-9,
                 f"a loop round the table ({a1 - a0:.2f} long, {d1 - d0:.2f} wide): aisles " +
                 ", ".join(f"{k} {v:.2f}" for k, v in gaps.items()) + f" (min {ai}); its ring {worst:.2f} clear (min {h})")
    ok &= check_boutique_room(fitsl, sign, I, b)
    k = shop_keepers(bld)["boutique"]
    print(f"    clerk at ({k['at'][0]:.1f}, {k['at'][1]:.1f}) facing ({k['faces'][0]:.1f}, {k['faces'][1]:.1f}); "
          f"sign {DETAIL_BUILDINGS['shops']['boutique']} on the fascia and over the back wall's middle vitrine at "
          f"{tuple(round(v, 2) for v in _plan_rect(I, sign))}")
    return ok


def boutique_svg(bld):
    """A plan of the boutique's interior (plan north up) with its fittings, the clerk, the aisle loop and the door."""
    b, s, I = _boutique(bld)
    fitsl, table, sign = boutique_fit(I)
    sc, pad = 28, 60
    x0, y0, x1, y1 = b["shop"]["rect"]
    W, H = (x1 - x0) * sc + 2 * pad + 260, (y1 - y0) * sc + 2 * pad + 40
    px = lambda x: pad + (x - x0) * sc
    py = lambda y: pad + 40 + (y1 - y) * sc
    def rect(r, **a):
        q = _plan_rect(I, r) if a.pop("frame", True) else r
        attrs = " ".join(f'{k.replace("_", "-")}="{v}"' for k, v in a.items())
        return (f'<rect x="{px(q[0]):.1f}" y="{py(q[3]):.1f}" width="{(q[2] - q[0]) * sc:.1f}" '
                f'height="{(q[3] - q[1]) * sc:.1f}" {attrs}/>')
    def text(x, y, t, size=13, **a):
        attrs = " ".join(f'{k.replace("_", "-")}="{v}"' for k, v in a.items())
        return (f'<text x="{px(x):.1f}" y="{py(y):.1f}" font-size="{size}" text-anchor="middle" '
                f'font-family="Helvetica" {attrs}>{html.escape(t)}</text>')
    o = [f'<rect width="{W}" height="{H}" fill="#f5f2ec"/>',
         f'<text x="16" y="30" font-size="20" font-weight="bold" font-family="Helvetica">'
         f'{html.escape(" ".join(DETAIL_BUILDINGS["shops"]["boutique"]))}: the {b["level"]} unit '
         f'{tuple(b["shop"]["rect"])}, plan north up, {sc} px per stud</text>']
    o.append(f'<rect x="{px(x0):.1f}" y="{py(y1):.1f}" width="{(x1 - x0) * sc:.1f}" height="{(y1 - y0) * sc:.1f}" '
             f'fill="#3a3836"/>')   # walls and piers
    o.append(rect((I["aL"], I["d0"], I["aR"], I["dB"]), fill="#24272b"))   # the floor (polished black)
    lo, hi = I["door"]
    o.append(rect((lo, 0, hi, I["d0"]), fill="#f3d27a"))                    # the door opening in the shopfront
    leaf = (hi - lo) / 2
    o.append(rect((lo - leaf, I["d0"], hi + leaf, I["d0"] + DETAIL_SHOPS["aisle"]), fill="none", stroke="#f3d27a",
                  stroke_dasharray="6 4", stroke_width=1.5))
    h = DETAIL_SHOPS["aisle"] / 2
    a0, d0, a1, d1 = table
    o.append(rect((a0 - h, d0 - h, a1 + h, d1 + h), fill="none", stroke="#7fb3e0", stroke_dasharray="8 5",
                  stroke_width=2))   # the loop's centre line
    o.append(rect(sign, fill="#b5925a"))   # under the fittings: it hangs over the middle back vitrine
    colour = {"counter": "#1c1d20", "clerk strip": "#3d3a35", "vitrine": "#e8d9a8", "table": "#1c1d20",
              "flair": "#e8d9a8", "mirror": "#9fb6c8"}
    for f in fitsl:
        o.append(rect(f["rect"], fill=colour[f["name"]], stroke="#b5925a", stroke_width=2))
        (cx, cy) = I["pt"]((f["rect"][0] + f["rect"][2]) / 2, (f["rect"][1] + f["rect"][3]) / 2)
        lab = f.get("slot") or ("" if f["name"] in ("clerk strip", "table") else f["name"])
        if f["name"] == "flair":
            o.append(text(cx, cy - 0.2, lab, size=11, font_weight="bold", fill="#222"))
        else:
            o.append(text(cx, cy - 0.2, lab, size=12, font_weight="bold",
                          fill="#f5f2ec" if f["name"] in ("counter", "clerk strip") else "#222"))
        for q in _faces(f):
            tx, ty = I["pt"](*_face_point(f["rect"], q, h))
            o.append(f'<circle cx="{px(tx):.1f}" cy="{py(ty):.1f}" r="3" fill="#7fb3e0"/>')
    k = shop_keepers(bld)["boutique"]
    o.append(f'<circle cx="{px(k["at"][0]):.1f}" cy="{py(k["at"][1]):.1f}" r="{2.5 * sc / 2:.1f}" fill="none" '
             f'stroke="#e07f7f" stroke-width="2"/>')
    o.append(text(k["at"][0], k["at"][1] - 0.3, "clerk", size=12, fill="#e07f7f", font_weight="bold"))
    dx, dy = s["door"]
    o.append(text(dx + 2.5, dy, "door", size=13, fill="#222", font_weight="bold"))
    lx = px(x1) + 30
    leg = [("#e8d9a8", "lit vitrine (slot); flair group on the table"), ("#1c1d20", "long display table, counter"), ("#9fb6c8", "try-on mirror"),
           ("#3d3a35", "clerk's strip"), ("#b5925a", "brass sign"), ("#7fb3e0", "loop centre line, approach dots"),
           ("#f3d27a", "door; its way in (dashed)")]
    for i, (c, lab) in enumerate(leg):
        o.append(f'<rect x="{lx}" y="{pad + 50 + i * 24}" width="18" height="14" fill="{c}" stroke="#333"/>'
                 f'<text x="{lx + 26}" y="{pad + 62 + i * 24}" font-size="13" font-family="Helvetica">{lab}</text>')
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{W:.0f}" height="{H:.0f}" '
            f'viewBox="0 0 {W:.0f} {H:.0f}">' + "".join(o) + "</svg>")


# --- step 5g SHOPS: the shopfronts, the six shops, the pavilions and the G lobby hall to HWA's finish --------
# (studio/context/Shophouse.luau and Shops.luau; brief 17 answers 3 and 5 and b1's calls). Studs; heights above
# the floor they stand on unless named. Finishes by name as step B's and step E's.
def plan_rects(name):
    """A table of rects in studio/build/Plan.luau (name = {{x0, y0, x1, y1}, ...})."""
    m = re.search(r"^\t" + name + r" = \{(.*)\},$", PLAN_TEXT, re.M)
    return [[float(v) for v in g.split(",")] for g in re.findall(r"\{([^{}]*)\}", m.group(1))]


_PITCH_HALL = DETAIL_BUILDINGS["hall"]["pitch"]
_HALL_IN = (LOBBY_HALL[0] + DETAIL_BUILDINGS["hall"]["wall"], LOBBY_HALL[1],
            LOBBY_HALL[2] - DETAIL_BUILDINGS["hall"]["wall"], LOBBY_HALL[3] - DETAIL_BUILDINGS["hall"]["wall"])
_STRIDE = 2               # a stride: the clear the hall's pieces keep from the aisle and from each other
_AISLE = (CORE_DOOR[1] - CORE_DOOR[0]) + 2 * _STRIDE   # the hall's clear way from the lift lobby to the doors: the
                                                       # runner and a stride either side (b4's guests walk it out)
_CH_X = [(r[0], r[2]) for r in plan_rects("CHANNELS")]   # the main hall's channels' x lines, so G's lie under them
_CH_Y = (14.0, 78.0)      # G's channels: clear of the front planters and short of the lounge trees' planters
_CUBE = 2.8               # a stepping cube's side, as the main hall's (Plan.CHANNEL_CUBES)
_CUBE_PITCH = plan_scalar("PAVING")   # cubes one paving module apart, as the main hall's
_COPING = dict(t=0.3, over=0.3, why="the channels' pale stone coping, 9 cm thick on the dark kerb and 9 cm proud of "
                                     "its outer face: the edge reads against the dark water and the walnut panelling")
_LOUNGE_C = [(49.0, 52.0), (87.0, 52.0)]   # the two lounge groups' centres, west and east of the aisle
_PLANTER = DETAIL_BUILDINGS["hall"]["planter"]
# the front corners' trees where step B stands them: a wall's width off the glass front's inside face
_FRONT_TREE_Y = LOBBY_HALL[1] + _GT / 2 + _MD / 2 + DETAIL_BUILDINGS["hall"]["wall"] + _PLANTER / 2
_LOUNGE_TX = plan_table("LOUNGE_TABLE_X")
_LOUNGE_HW = max(x for r in plan_rects("LOUNGE_SOFA_X") for x in r) - sum(_LOUNGE_TX) / 2   # a lounge group's half width
DETAIL_POLISH = dict(
    # B. the shopfronts' front rooms (Shophouse interiorRead; brief 17 answer 3) and their hardware (README I4, I9, I10)
    front=dict(
        ceiling="Charcoal",    # the front room's dark ceiling (brief 17 answer 3)
        ceil_t=0.2,            # its plate: a finish's thickness; the strip sits recessed in it
        strip_w=0.6,           # the one warm strip: twice the house's glow strip, so it reads through the glass at street range
        sill=dict(proj=0.4, t=0.3, why="a dark-stone sill cap on the stall riser, 0.12 m proud of the mullions, 0.09 m thick"),
        reveal=dict(h=0.6, why="a bronze shade pocket in the head reveal, under the fascia: the house's I10 at a shopfront"),
        # the front rooms' kinds in turn by the building's seeded draw (Q: about six, from Props and Furniture)
        kinds=["shelves", "counter", "tables", "cafe", "salon", "tailor"],
        market_kinds=["tables", "cafe"],   # the sunken market's fronts: small restaurants and food counters (brief 17 answer 7)
        cafe=dict(machine=(1.6, 1.2, 1.4), cups=3, tables=2,
                  why="an espresso machine 0.48 x 0.36 x 0.42 m on the back counter, cups, two standing tables"),
        salon=dict(mirror=(3, 4), z=3, chairs=2, bottles=3,
                   why="two mirrors 0.9 x 1.2 m on the back wall from 0.9 m up over a ledge of bottles, a chair at each"),
        tailor=dict(table=(5, 2.5), bolt=0.4, bolts=3, garments=6,
                    why="a cutting table 1.5 x 0.75 m with bolts of cloth, a rail of six garments on the back wall"),
    ),
    # C. the six enterable shops (Shops.luau)
    shop=dict(
        services=("sprinkler", "detector", "speaker", "diffuser"),   # I6 kinds in turn on each shop's grid
        service_pitch=plan_scalar("PAVING"),   # a service every paving module across a shop's ceiling: HWA's grid
                                               # (two modules) halved, the shops' ceilings being small
        service_lines=[0.25, 0.75],   # the services' rows across the depth: the quarter lines, clear of the downlights'
                                      # middle row
        tile=1,                # the wall tiles behind a counter: 0.3 m squares
        tile_h=7,              # tiled from the counter's top up 2.1 m
        mat=(4, 2.5),          # the door mat inside each shop: across the door's opening, a stride deep
        goods=dict(facings=2, low=0.75,
                   why="each shelf cell holds two packs side by side, every other one three quarters as tall"),
        cove_walls={"bookshop": "left",    # the lit cove's wall where not the front (the reading nook's lantern hangs there)
                    "boutique": "back"},   # the boutique's over the back vitrines and the wordmark, seen from the door
        hood="Hood",           # the noodle bar's hood: matte black (a large Metal face mirrors the sky indoors)
        backs={                # behind the keeper's counter, where its wall is free (the others have shelving there)
            "noodle bar": dict(wall="back", full=True, tiles="Ceramic", z1=["hood", "z"]),   # a splashback to the hood
            "flower shop": dict(wall="back", tiles="Ceramic"),
            "bookshop": dict(wall="right", slats=dict(_SLATS, finish="Walnut")),
        },
    ),
    # D. the near towers' street-lobby pavilions (b1's call: a bench, planters and a directory each)
    pavilion=dict(
        bench=(2 * plan_scalar("SEAT_PITCH"), 2.5),   # a lounge bench of two seats, 0.75 m deep, against a side glass
        directory=(4, 3, 3),   # a directory plate 1.2 x 0.9 m, its foot 0.9 m up on the back wall on the axis
        entries=["엘리베이터  LIFTS", "스카이 로비  SKY LOBBY", "주차  PARKING"],   # its lines under the tower's name
        planter=4,             # planters 1.2 m square either side of the doors inside (Fitout.planter)
    ),
    # E. Dalbit's G lobby hall: a busy concourse (brief 17 answer 5)
    hall=dict(
        aisle=_AISLE,
        channels=[(x0, _CH_Y[0], x1, _CH_Y[1]) for x0, x1 in _CH_X],
        coping=_COPING,
        rill=plan_scalar("SEAT_Z") - _COPING["t"],   # the kerb's top under the coping, the coping's top at a seat's
                                            # height: a stone edge people perch on, the water seen over it (the street
                                            # slab under the hall has no recess)
        cubes=[[(x0 + x1) / 2, y] for x0, x1 in _CH_X
               for y in [_CH_Y[0] + _CUBE_PITCH / 2 + k * _CUBE_PITCH
                         for k in range(int((_CH_Y[1] - _CH_Y[0]) // _CUBE_PITCH))]],
        cube=_CUBE,
        lanterns=[[(x0 + x1) / 2, y] for x0, x1 in _CH_X for y in (_CH_Y[0] + _CUBE_PITCH, _CH_Y[1] - _CUBE_PITCH)],
        lantern=1.6,           # a seokdeung's base, as the main hall's (Plan.CHANNEL_LANTERNS)
        lounges=_LOUNGE_C,
        planters=[[LOBBY_HALL[0] + 2 * DETAIL_BUILDINGS["hall"]["wall"] + _PLANTER / 2, _FRONT_TREE_Y],
                  [LOBBY_HALL[2] - 2 * DETAIL_BUILDINGS["hall"]["wall"] - _PLANTER / 2, _FRONT_TREE_Y]]
                 + [[(x0 + x1) / 2, _CH_Y[1] + _PLANTER / 2 + 2 * _STRIDE] for x0, x1 in _CH_X]
                 + [[x, y + plan_scalar("LOUNGE_SOFA_HALF") + _PLANTER / 2 + _STRIDE] for x, y in _LOUNGE_C],
        maples=[5, 6],         # the lounge trees are Korean maples (brief 17 answer 2: maples at the G hall)
        tile=2 * plan_scalar("PAVING"),   # the hall floor's stone slabs: 4.8 m, a grand hall's scale (joints on it)
        coffee=dict(back=(28.0, 113.0, 42.0, _HALL_IN[3]), front=(31.0, 106.5, 42.0, 109.0), stools=3,
                    menu=(10, 3), why="the coffee counter in the north-west alcove: a back counter on the wall with the "
                    "machine, a front counter 3.3 m long with three stools, a painted menu over the back"),
        news=dict(kiosk=(96.0, 106.5, 106.0, 109.0), rack=(94.0, 112.0, 110.0, _HALL_IN[3]), tiers=3, rise=1.2,
                  stand=(98.0, 98.0, 106.0, 101.0),
                  why="the newsstand in the north-east alcove: a kiosk counter, a three-tier magazine wall and a "
                      "free-standing stand of papers"),
        panel_h=plan_scalar("LOBBY_H"),   # walnut panelling up to the hall's brass line (the lift lobbies' ceiling)
        services=2,            # ceiling services per coffer, on its long axis (I6)
        mat=4,                 # the door mat's depth: one stride (Kit ENTRANCE_MAT_D's)
        moon_gap=2 * 2,        # the hanji field's top two board bands under the coffer beams, as the main floor's under its soffit
        props=4,               # the desk's props: a tray, a vase, a tablet and a bell
    ),
    lift=dict(plate=["거리", "STREET"]),   # the G lift lobby's floor plate (Kit.Lifts' G: 거리 STREET)
)
# the café and food names (Korean over English) that the fronts STREET spills café tables in front of take, in turn
DETAIL_POLISH["front"]["cafe_names"] = [n for n in DETAIL_BUILDINGS["names"] if any(
    w in n[1] for w in ("NOODLES", "BAKERY", "GIMBAP", "CAFE", "TOFU", "COFFEE", "GUKBAP", "DUMPLINGS", "TTEOKBOKKI",
                        "HOTTEOK", "TEA"))]


def polish_vista(bld, reach=60.0):
    """The vista faces (5g B, the survey's): a shophouse's or edge building's blank end wall (a face that is not its
    street front) that closes a walkway's long axis within `reach` (a block's depth), clear of every other building:
    [building id (DistrictPlan.BUILDINGS' id field), face]. Shophouse.luau dresses their upper storeys."""
    out = set()
    for _, r, lv, _ in walkways():
        w, h = r[2] - r[0], r[3] - r[1]
        if lv != "street" or max(w, h) < 2 * min(w, h):
            continue
        along = w > h
        for end in (0, 1):
            best = None
            for i, b in enumerate(bld):
                q = b["rect"]
                if along and q[1] < r[3] - 1 and q[3] > r[1] + 1:
                    d, face = (r[0] - q[2], "E") if end == 0 else (q[0] - r[2], "W")
                elif not along and q[0] < r[2] - 1 and q[2] > r[0] + 1:
                    d, face = (r[1] - q[3], "N") if end == 0 else (q[1] - r[3], "S")
                else:
                    continue
                if d >= 0 and (best is None or d < best[0]):
                    best = (d, i, face)
            if best and best[0] < reach:
                _, i, face = best
                b = bld[i]
                if b["tag"] in ("back", "market") or b["front"] == face or b.get("shop"):
                    continue
                q = b["rect"]
                strip = {"N": (q[0], q[3], q[2], q[3] + 1), "S": (q[0], q[1] - 1, q[2], q[1]),
                         "E": (q[2], q[1], q[2] + 1, q[3]), "W": (q[0] - 1, q[1], q[0], q[3])}[face]
                if not any(j != i and overlaps(o["rect"], strip) for j, o in enumerate(bld)):
                    out.add((b["id"], face))
    return [list(v) for v in sorted(out)]


_H = DETAIL_POLISH["hall"]
_ax = LOBBY_AXIS
assert _H["aisle"] >= MIN_WIDTH["plaza"], "5g hall: the aisle is narrower than a plaza's way"
_LH = plan_scalar("LOUNGE_SOFA_HALF")
for _r in ([(x - _LOUNGE_HW, y - _LH, x + _LOUNGE_HW, y + _LH) for x, y in _H["lounges"]] + _H["channels"]
           + [_H["coffee"]["back"], _H["coffee"]["front"], _H["news"]["kiosk"], _H["news"]["rack"], _H["news"]["stand"]]
           + [(x - _PLANTER / 2, y - _PLANTER / 2, x + _PLANTER / 2, y + _PLANTER / 2) for x, y in _H["planters"]]):
    assert _r[2] <= _ax - _H["aisle"] / 2 or _r[0] >= _ax + _H["aisle"] / 2, f"5g hall: {_r} stands in the aisle"
    assert _HALL_IN[0] <= _r[0] and _r[2] <= _HALL_IN[2] and _HALL_IN[1] <= _r[1] and _r[3] <= _HALL_IN[3], \
        f"5g hall: {_r} outside the hall"
# --- end step 5g SHOPS ---

# --- street furniture ---------------------------------------------------------------
FURNITURE_STEP = dict(tree=24, lamp=36, bench=72, bin=72, bollard=0)

# --- 5g street (StreetKit.luau; DistrictPlan GROUND.street) --------------------------------------------------------
# The street pieces' sizes in the house's vocabulary (HWA's fit-out: built pieces, two or three finishes, brass
# lines), where each stands (from the street furniture's points above and step A's lamp and bench slots), the
# accents (seokdeung lanterns, Korean maples), the street life, and the sidewalks' paving joints. Studs; heights
# above the floor a piece stands on. StreetKit reads the house's own sizes (seat height, glow and joint thickness,
# the seokdeung) from Kit and Plan.
MP = runpy.run_path(str(HERE / "maple_plan.py"), run_name="notmain")   # the house's maple (the Sky Garden's)
_JOINT = DETAIL_PLACES["joint_w"]         # a paving joint's width (the plaza's, the house's)
STREET = dict(
    seed=SEED + 5,             # the street pieces' draws (tree seeds, the maples, which fronts get what)
    lamp=dict(
        foot_r=0.6, foot_h=0.6,     # a dark stone footing a hand high under the pole
        collar_r=0.42, collar_h=0.25,   # a brass collar on the footing
        r=0.3,                  # the lower pole (a 9 cm bronze shaft)
        top_r=0.2,              # the upper pole, a step slimmer above the ring
        ring_r=0.36, ring_h=0.3,    # the brass ring at the step, at mid height
        head_l=4, head_w=0.8, head_t=0.3,   # the flush head: a bronze blade 1.2 m long, 24 cm wide, 9 cm thick
        tail=0.4,               # the blade runs this far back past the pole's axis
        bezel=0.15,             # the bezel round the recessed diffuser, its width; it hangs 2 DT under the blade
    ),
    lantern=dict(foot=2.4, foot_h=0.4, shaft=1, cap=2.1, cap_t=0.3, band=0.3),   # the seokdeung's pedestal: a dark
                               # stone footing, a stone shaft with a brass band under its cap; its height puts the fire
                               # at eye height (StreetKit: Plan.AVATAR_H)
    bench=dict(l=6, d=2, frame=0.3, arm_w=0.5, arm=0.9, back=2.2, slats=4, slat_gap=0.1, back_slats=3,
               back_t=0.15, seat_slat=2),   # 1.8 m: cast bronze end frames (front leg to the armrest, back upright,
                               # seat rail), oak seat slats (the seat_slat-th from the front the Seat) and back slats;
                               # arm and back tops above the seat
    bin=dict(r=0.6, h=3, band_h=0.3, band_z=2.2, lid_r=0.65, lid_h=0.25, foot_r=0.5, foot_h=0.2),   # a bronze
                               # drum on a dark foot, a brass band, a matte black lid
    bollard=dict(r=0.6, h=2.6, band_h=0.2, band_z=2, cap_r=0.45, cap_h=0.3),   # stone, a brass band, a dark cap
    planter=dict(l=8, w=3, shrubs=3, shrub=(1.6, 2.4), shrub_h=(1.2, 2)),   # Fitout.planter, shrubs on its soil
    grate=dict(w=4, frame=0.3),     # the tree grate (step A's tree grate) in a bronze frame proud by DT
    tree=dict(                 # the street tree (StreetKit.tree), a zelkova (Seoul's street tree): a clear trunk
                               # forking into a vase of limbs, each forking into twigs, the crown in many small leaf
                               # masses round the twigs' ends and over its outline, gaps showing the limbs; seeded
        trunk_r=0.45,          # the trunk's radius at the grate: a 27 cm stem
        trunk_segs=3,          # the trunk in this many straight lengths, each leaning up to kink
        clear=plan_scalar("AVATAR_H") + 3.5,   # the fork 2.7 m up, a metre over a standing head (walkers and
                               # players pass under); the trunk collides, everything above it doesn't
        kink=5,                # degrees: a trunk length's lean from upright, a limb length's turn
        taper=0.8,             # a length's radius over the one before it (trunk, limb, twig)
        limbs=(4, 6),          # limbs from the fork, drawn per tree
        limb_lean=(30, 50),    # degrees from upright: the vase
        limb_len=(3, 4.5),     # each of a limb's lengths
        limb_segs=2,           # a limb's lengths, each after the first rising by kink (toward the light)
        limb_r=0.7,            # a limb's radius at the fork over the trunk's top
        twigs=(2, 3),          # each limb's end forks into these
        twig_spread=35,        # degrees: a twig's turn each way off its limb's heading and lean
        twig_len=(2, 3.5),     # a twig's length
        leaf=(1.8, 3.2),       # a leaf mass's size, a block's side or a ball's diameter: 0.54 to 0.96 m
        leaf_flat=0.7,         # a block's height over its side (the masses lie flatter than they are wide)
        tip_leaves=(1, 2),     # leaf masses at each twig's end
        tip_jitter=0.5,        # a twig's leaf mass sits up to this share of its size off the twig's end
        fill=(10, 16),         # leaf masses over the crown's outline (a dome round the twigs' ends)
        fill_out=(0.75, 1),    # a fill mass's distance out along its bearing, a share of the dome's radius
        fill_low=-0.4,         # the dome's lowest fill bearing: this share of its half height under its middle
        dome=2,                # the dome's top over the highest twig end
        ball=0.4,              # a leaf mass's chance of being a ball rather than a turned block
        crown=11,              # a crown's reach from its trunk at most (a wider one is drawn in to it): 3.3 m
        hall=0.7,              # the G hall's four planted trees: the street tree at this scale under its ceiling
        hall_maple=0.7,        # the G hall's lounge pair: the house maple (maple_plan.py) at this scale
    ),
    trough=dict(w=6, d=6),     # a maple's trough (Fitout.planter) on the plaza and the forecourt
    plaza_troughs=6,           # cells across the plaza's west part for the maple troughs framing the pool
    forecourt_troughs=1,       # a maple trough each side of the G doors on the forecourt's bench row
    cafe=dict(top_r=1.2, top_t=0.15, rim_r=1.25, rim_t=0.1, col_r=0.15, foot_r=0.6, foot_t=0.15, z=2.4,
              seat=1.4, seat_t=0.2, leg=0.12, back_h=1.6, back_t=0.15, gap=0.4, out=0.6),   # a bistro table 72 cm
                               # round on a pedestal; two chairs facing across it (seat 42 cm square); `out` off the
                               # facade
    rack=dict(h=2.6, w=2.4, r=0.12),   # a Sheffield stand: an inverted U of bronze tube, one per parked bike
    bike=dict(wheel_r=1.15, wheel_t=0.15, base=3.4, frame=0.12, saddle=(0.8, 0.3, 0.15), bar=1.4, z=2.8),
                               # a city bike: 70 cm wheels, 1 m wheelbase, saddle and bars at 84 cm
    board=dict(w=1.8, h=3, t=0.12, splay=0.35, hinge_r=0.1, text=0.4),   # an A-frame menu board 54 cm wide,
                               # 90 cm tall, lettered over its panel's top `text` share
    crate=dict(w=1.8, d=1.2, h=1.1, heap=0.3, wall=0.15, n=3),   # produce crates in a row, each heaped a hand
                               # above its rim inside its boards
    pot=dict(r=0.9, h=1.6, rim=0.15, plant=(1.6, 2.4), plant_h=(1.4, 2.4)),   # a stone pot at a shop front, its
                               # brass rim, a shrub in it (sizes drawn)
    cart=dict(l=3.6, w=2, deck_z=1.2, deck_t=0.2, wheel_r=0.5, handle=3.4, grip_r=0.1, parcel=(1.4, 1.2, 1.1)),
                               # a delivery cart: a deck on two rollers, a handle at one end, two parcels on it
    cafe_step=2,               # one front in this many (of the wide streets' shop rows) is a cafe with two sets out
    board_step=1,              # one front in this many gets a menu board
    crate_step=3,              # one front in this many gets crates
    cart_step=5,               # one front in this many has a delivery cart
    pot_step=1,                # one front in this many (of those with nothing else on that side) has a potted plant
    rack_step=3,               # one wide-sidewalk bench or bin slot in this many holds a bike rack instead
    rack_bikes=2,              # bikes parked at a rack
    deck_items=20,             # benches and planters on the deck, each
    deck_pitch=16,             # the deck pieces' pitch along a span's edge (two paving cells)
    life_gap=0.5,              # street life stands this far off another piece, a door spot or a walk line's clearance
    maple_lane_clear=1,        # a median maple's leaves over a lane clear the tallest car in its inner lane by this
    maple_tries=400,           # draws of the house's maple before a median slot gives up (the check then fails)
)
S = STREET


HALF_DIAG = math.sqrt(2) / 2   # a turned square's reach from its centre, per unit of side


def st_face(side):
    """The outward unit vector of a block side or a building front."""
    return dict(N=(0, 1), S=(0, -1), E=(1, 0), W=(-1, 0))[side]


def st_rect(x, y, f, u, v):
    """The plan rect of a footprint u along the facade (across f) and v along f, centred on (x, y)."""
    return (x - u / 2, y - v / 2, x + u / 2, y + v / 2) if f[0] == 0 else (x - v / 2, y - u / 2, x + v / 2, y + u / 2)


def st_size(kind):
    """A piece's plan footprint (u along its front, v along its facing) as the walkers meet it: at the trees, the
    trunk up to a standing head (StreetKit.tree: every length leaning at most kink) leaning out."""
    L, T, Bk = S["lamp"], S["tree"], S["bike"]
    lean = T["trunk_r"] + plan_scalar("AVATAR_H") * math.tan(math.radians(T["kink"]))
    return dict(
        pole=(2 * L["foot_r"], 2 * L["foot_r"]), seokdeung=(S["lantern"]["foot"], S["lantern"]["foot"]),
        tree=(2 * lean, 2 * lean), grate=(S["grate"]["w"], S["grate"]["w"]),
        trough=(S["trough"]["w"], S["trough"]["d"]),
        bench=(S["bench"]["l"], S["bench"]["d"]), bin=(2 * S["bin"]["lid_r"], 2 * S["bin"]["lid_r"]),
        bollard=(2 * S["bollard"]["r"], 2 * S["bollard"]["r"]), planter=(S["planter"]["l"], S["planter"]["w"]),
        rack=(S["rack_bikes"] * (Bk["base"] + 2 * Bk["wheel_r"] + S["life_gap"]), Bk["bar"] + 2 * S["rack"]["r"]),
        cafe=(2 * S["cafe"]["top_r"] + 2 * (S["cafe"]["gap"] + S["cafe"]["seat"]), 2 * S["cafe"]["top_r"]),
        board=(S["board"]["w"], 2 * S["board"]["splay"] + S["board"]["t"]),
        crate=(S["crate"]["n"] * S["crate"]["w"], S["crate"]["d"]), cart=(S["cart"]["l"], S["cart"]["w"]),
        pot=(2 * (S["pot"]["r"] + S["pot"]["rim"]), 2 * (S["pot"]["r"] + S["pot"]["rim"])),
    )[kind]


def st_crown():
    """How far a street tree's crown reaches from its trunk (StreetKit.tree draws a wider one in to it), and its top
    (every length at its longest and most upright, the dome over the highest twig end, a leaf block's half diagonal)."""
    T = S["tree"]
    top = T["clear"] + T["limb_segs"] * T["limb_len"][1] + T["twig_len"][1] + T["dome"]
    return T["crown"], top + T["leaf"][1] * math.sqrt(3) / 2


def st_overhead(x, y, reach):
    """The deck spans and Dalbit's entrance canopy over a crown reaching `reach` round (x, y)."""
    over = [r for _, r, _ in DECK] + [CANOPY]
    return [r for r in over if overlaps(grow((x, y, x, y), reach), r)]


def st_settle(x, y, f, kind, legs, walks, base=None, kerb=False):
    """Where a piece facing f (from the curb into the walk) at (x, y) stands off the walkers' lines: the first spot
    toward the curb that keeps WALK_ROOM, moving a JOINT at a time while its base (a tree's grate; else the piece)
    stays on the paving (a sidewalk less the curb). Where the paving ends first, the first spot that keeps WALK_CLEAR
    (the kerb-most one with `kerb`, the farthest off the lines), or None where none does."""
    u, v = st_size(kind)
    bu, bv = st_size(base or kind)
    w = G["curb_w"]
    near = last = None
    while True:
        r = st_rect(x, y, f, u, v)
        q_ = st_rect(x, y, f, bu, bv)
        if not any(contains(grow(q, -w), q_[0], q_[1]) and contains(grow(q, -w), q_[2], q_[3]) for q in walks):
            if kerb and last and st_clear(st_rect(last[0], last[1], f, u, v), "street", legs, WALK_CLEAR):
                near = last
            return None if near is None else (round(near[0], 2), round(near[1], 2))
        if st_clear(r, "street", legs):
            return round(x, 2), round(y, 2)
        if near is None and st_clear(r, "street", legs, WALK_CLEAR):
            near = (x, y)
        last = (x, y)
        x, y = x - f[0] * _JOINT, y - f[1] * _JOINT


def st_clear(r, level, legs, room=WALK_ROOM):
    """True when footprint r on `level` keeps `room` (default WALK_ROOM) off every walkers' leg on that level (legs:
    walk_legs())."""
    for a, b, lv in legs:
        if lv != level:
            continue
        if min(a[0], b[0]) - room > r[2] or max(a[0], b[0]) + room < r[0]:
            continue
        if min(a[1], b[1]) - room > r[3] or max(a[1], b[1]) + room < r[1]:
            continue
        if seg_rect_dist(a, b, r) < room:
            return False
    return True


def st_sides():
    """Each sidewalk of the street furniture's model: (model, rect, curb side, width, corner cut at each end), the
    block sides between their fillets and the edge strips (g_bands' sidewalks). A site walk's side is cut only at a
    built fillet (g_curbed_corner), so it runs to a node's box corner where no fillet stands (BVxEE's south kerb, the
    service road's bends); a district block's at every node corner."""
    out = []
    for b in BLOCKS:
        r = b["rect"]
        for side, sw in b["sw"].items():
            if not sw or b[dict(W="w", S="s", E="e", N="n")[side]] is None:
                continue
            ends = []
            for k in (0, 1):
                if side in "SN":
                    cx, cy = (r[0] if k == 0 else r[2]), (r[1] if side == "S" else r[3])
                else:
                    cx, cy = (r[0] if side == "W" else r[2]), (r[1] if k == 0 else r[3])
                cut = g_curbed_corner(r, cx, cy) if b.get("site") else g_corner_kind(cx, cy)
                ends.append(FILLET if cut else 0)
            out.append(("Block_" + b["id"], r, side, sw, ends[0], ends[1]))
    for side, r in edge_strips().items():
        out.append(("Edge_" + side, r, dict(W="E", N="S", E="W", S="N")[side], EDGE_SIDEWALK, 0, 0))
    return out


def st_walk_zone(rect, side, sw, c0, c1):
    """A sidewalk's walking zone past its furniture band: along (a0, a1), across (j0, j1), and whether it runs along
    plan x."""
    horizontal = side in "SN"
    a0, a1 = ((rect[0], rect[2]) if horizontal else (rect[1], rect[3]))
    e = dict(S=rect[1], N=rect[3], W=rect[0], E=rect[2])[side]
    sg = 1 if side in "SW" else -1
    j0, j1 = sorted((e + sg * G["fz"], e + sg * sw))
    return a0 + c0, a1 - c1, j0, j1, horizontal


def st_joints(cuts):
    """The sidewalks' paving joints by model, laid as the plaza's (places_lines on DETAIL_PLACES' grid and origin, so
    the lines run on across the plaza's edge): each walking zone's lines, round `cuts` (grates, stairs, columns,
    pavilions, the shelter), as paving lines {x0, y0, x1, y1, axis, "joint"} (District's pavingLine)."""
    D = DETAIL_PLACES
    out = {}
    for model, rect, side, sw, c0, c1 in st_sides():
        a0, a1, j0, j1, horizontal = st_walk_zone(rect, side, sw, c0, c1)
        if a1 - a0 <= 0:
            continue
        zone = (a0, j0, a1, j1) if horizontal else (j0, a0, j1, a1)
        lines = places_lines([zone], [c for c in cuts if overlaps(c, zone)], D["joint_step"], D["origin"])
        out.setdefault(model, []).extend([[r1(v) for v in q[:4]] + [q[4], "joint"] for q in lines])
    return out


def st_maple(x, y, base, ok=lambda m: True):
    """A red maple from the house's generator at (x, y) on level base, redrawn until ok accepts it; from its own draws
    (seeded by the street's seed and its place), so the street's other draws don't depend on the maple's shape."""
    rng = random.Random(f"{S['seed']} {x:.3f} {y:.3f}")
    for _ in range(S["maple_tries"]):
        m = MP["maple"](rng, x, y, base, True)
        if ok(m):
            return m
    raise RuntimeError(f"no maple at {(x, y)} passes")


def st_hall_maples():
    """The G hall's lounge maples, one for each of DETAIL_POLISH hall's maples (its planters' numbers from one) in
    order: the house maple at the hall's scale on its planter's soil (level 0: Shophouse draws them at the soil), red,
    from their own draws."""
    H, rng = DETAIL_POLISH["hall"], random.Random(S["seed"])
    return [MP["export"](MP["maple"](rng, *H["planters"][i - 1], 0, True, S["tree"]["hall_maple"]))
            for i in H["maples"]]


def st_hall_crowns():
    """Each G hall planter's tree crown at most (StreetKit.tree's crown): the street crown at the hall's scale, or
    less where the planter stands nearer the hall's inner walls and front glass."""
    H, k = DETAIL_POLISH["hall"], S["tree"]["hall"]
    return [round(min(S["tree"]["crown"] * k, x - _HALL_IN[0], _HALL_IN[2] - x, y - _HALL_IN[1], _HALL_IN[3] - y), 3)
            for x, y in H["planters"]]


def street_plan(g, bld):
    """GROUND.street: every street piece's point, from the furniture's points, the plaza's rects and the walkers'
    lines (walk_legs), and the joints."""
    if "street" in _GROUND:
        return _GROUND["street"]
    F = g["furniture"]
    legs = walk_legs()
    rng = random.Random(S["seed"])
    L, Gr = S["lamp"], S["grate"]
    blk = {b["id"]: b for b in BLOCKS}
    pav = g_pavilions()
    cols = [(c[0] - G["col_r"], c[1] - G["col_r"], c[0] + G["col_r"], c[1] + G["col_r"]) for c in g["deck"]["cols"]]
    hard = ([grow(st[1], 2) for st in STAIRS] + [grow(e[0], 2) for e in g["esc"].values()] + [grow(r, 2) for r in pav]
            + [grow(SHELTER, 1)] + [grow(c, 1) for c in cols])
    for nd in g["nodes"].values():
        for p in nd["poles"]:
            hard.append(grow((p["at"][0], p["at"][1], p["at"][0], p["at"][1]), G["base"]["r"] + 1))
        if nd["cabinet"]:
            c = nd["cabinet"]
            hard.append(grow((c[0], c[1], c[0], c[1]), G["cabinet"]["w"]))
    cw = [grow(r, 2) for nd in NODES.values() for _, r, _ in crosswalks(nd)]

    def side_of(x, y):
        b = [q for q in BLOCKS if contains(q["rect"], x, y)]
        if not b:
            return None, None
        r = b[0]["rect"]
        side = min((abs(x - r[0]), "W"), (abs(x - r[2]), "E"), (abs(y - r[1]), "S"), (abs(y - r[3]), "N"))[1]
        return b[0], side

    # lamps: a seokdeung in every second slot of the boulevard's sidewalks; the slots on Dalbit's boulevard frontage
    # move onto its plaza and forecourt as seokdeung; the rest bronze poles. One light each: as many as the slots.
    poles, lanterns, plaza_slots = [], [], []
    by_side = {}
    for l in F["lamp"]:
        b, side = side_of(l[0], l[1])
        key = (b["id"], side) if b else None
        if b and b[dict(W="w", S="s", E="e", N="n")[side]] == "BV":
            if b["id"] == "DALBIT":
                plaza_slots.append(l)
                continue
            by_side.setdefault(key, []).append(l)
            continue
        poles.append(l)
    for key, ls in sorted(by_side.items()):
        for i, l in enumerate(sorted(ls, key=lambda q: (q[0], q[1]))):
            (lanterns if i % 2 == 0 else poles).append(l)
    walks = [q for _, q in sidewalk_rects()] + list(edge_strips().values()) + site_walk_rects()

    def settled(rows, kind, keep=False):
        """rows moved clear of the walkers' lines (st_settle); a row that can't be is kept where it is when `keep`
        (the lamps: one light per slot, at the kerb-most spot that keeps WALK_CLEAR; the check then names it), else
        dropped."""
        out = []
        for q in rows:
            at = st_settle(q[0], q[1], (q[2], q[3]), kind, legs, walks, kerb=keep)
            if at:
                out.append([at[0], at[1]] + list(q[2:]))
            elif keep:
                out.append(list(q))
        return out
    poles = settled(poles, "pole", True)
    lanterns = settled(lanterns, "seokdeung", True)
    lan = S["lantern"]
    # the plaza's and forecourt's seokdeung: a pair at the boulevard end of the G doors' line (the doors' jambs),
    # midway between the sidewalk and the pool's south edge, and a pair at the pool's east corners, midway between
    # the pool and the forecourt
    yb = (BVN + POOL[1]) / 2
    xe = (POOL[2] + FORECOURT[0]) / 2
    targets = [(LOBBY_DOORS[0], yb), (LOBBY_DOORS[1], yb), (xe, POOL[1]), (xe, POOL[3])]
    assert len(targets) == len(plaza_slots), (len(targets), len(plaza_slots))
    for x, y in targets:
        lanterns.append([x, y, 0, 1])
    lamp_rects = [st_rect(p[0], p[1], (0, 1), 2 * L["foot_r"], 2 * L["foot_r"]) for p in poles] + \
                 [st_rect(p[0], p[1], (0, 1), lan["foot"], lan["foot"]) for p in lanterns]

    # trees: the house tree in its grate on the walks; the plaza's trees give way to the maple troughs
    plaza = [r for r in PLAZA_W] + [STONE_N, FORECOURT]
    trees = []
    for t in F["tree"]:
        if any(contains(r, *t) for r in plaza):
            continue
        b, side = side_of(t[0], t[1])
        f = tuple(-v for v in st_face(side)) if b else (0, 1)
        at = st_settle(t[0], t[1], f, "tree", legs, walks, "grate")
        if at and not st_overhead(at[0], at[1], st_crown()[0]):     # no crown grows into a deck or the canopy
            trees.append([at[0], at[1], S["seed"] + len(trees)])   # each tree its own seed
    grates = [st_rect(t[0], t[1], (0, 1), Gr["w"], Gr["w"]) for t in trees]

    # maples: in every median tree slot of the boulevard (District's median planting: every median_tree-th shrub
    # slot), their leaves over a lane above the tallest car in the median's inner lanes
    inner = max(CAR_TYPES[t]["h"] for Lp in LOOPS for k, ln in enumerate(Lp["lanes"]) if ln == ST["BV"]["lanes"] - 1
                for pl in Lp["platoons"] for t in pl)
    medians_ = []
    for s in [tuple(rr(q[:4])) for q, _ in g["regions"]["Street_BV"]["slabs"]]:
        along = s[2] - s[0] >= s[3] - s[1]
        a0, a1 = (s[0], s[2]) if along else (s[1], s[3])
        c = (s[1] + s[3]) / 2 if along else (s[0] + s[2]) / 2
        n = math.floor((a1 - a0) / G["median_shrub"])
        for k in range(n):
            if k % G["median_tree"] != 1:
                continue
            a = a0 + (k + 0.5) * (a1 - a0) / n
            x, y = (a, c) if along else (c, a)

            def fits(m, s=s):
                for q in m["clusters"]:
                    h = q[3] * MP["MAPLE"]["cluster_h"] / 2
                    if q[2] - h < inner + S["maple_lane_clear"] and not contains(grow(s, -q[3] * HALF_DIAG), q[0], q[1]):
                        return False
                return True
            m = st_maple(x, y, 0, fits)
            if not st_overhead(x, y, m["reach"]):              # none grows into a deck span over the boulevard
                medians_.append(m)

    # maple troughs: rows framing the pool on its north and south, in even cells across the plaza's west part, each
    # row midway between the pool and the next edge (the stone plaza, the boulevard's sidewalk); the south row only
    # past the pool's span (the plaza's benches and its view line to the pool are there); one each side of the G
    # doors on the stone plaza's bench row
    T = S["trough"]
    troughs = []
    x0, x1 = PLAZA_W[0][0], PLAZA_W[0][2]
    n = S["plaza_troughs"]
    for yy, keep in (((POOL[3] + STONE_N[1]) / 2, None), ((BVN + POOL[1]) / 2, POOL)):
        for i in range(n):
            xx = x0 + (i + 0.5) * (x1 - x0) / n
            if keep and keep[0] - T["w"] / 2 < xx < keep[2] + T["w"] / 2:
                continue
            troughs.append((xx, yy))
    bench_y = [b[1] for b in F["bench"] if contains(STONE_N, b[0], b[1])][0]   # the stone plaza's bench row
    gap = (LOBBY_DOORS[1] - LOBBY_DOORS[0]) / 2 + T["w"]
    for k in range(S["forecourt_troughs"]):
        for sg in (-1, 1):
            troughs.append((LOBBY_AXIS + sg * (gap + k * 2 * T["w"]), bench_y))
    trough_rows = []
    for xx, yy in troughs:
        r = st_rect(xx, yy, (0, 1), T["w"], T["d"])
        m = st_maple(xx, yy, 0, lambda m: not st_overhead(xx, yy, m["reach"]))
        trough_rows.append(dict(rect=rr(r), maple=m))

    # benches, bins and bike racks in the wide sidewalks' bench and bin slots (every rack_step-th a rack); the
    # plazas' benches; bollards; planters; racks at the forecourts and the transit stop
    # (the district's slots first, benches then bins, then the Seoul site's, so the district's turns stay as they are)
    benches, bins, racks = [], [], []
    on_site = [any(contains(r, b[0], b[1]) for r in site_walk_rects()) for b in F["bench"] + F["bin"]]
    slots = [(b, i < len(F["bench"])) for i, b in enumerate(F["bench"] + F["bin"]) if not on_site[i]]
    slots += [(b, i < len(F["bench"])) for i, b in enumerate(F["bench"] + F["bin"]) if on_site[i]]
    for i, (b, is_bench) in enumerate(slots):
        if i % S["rack_step"] == S["rack_step"] - 1 and any(contains(w_, b[0], b[1]) for w_ in walks[:len(sidewalk_rects())]):
            racks.append(list(b))           # along the curb's furniture band, the bikes on the walk's side
            continue
        (benches if is_bench else bins).append(list(b))
    racks += [[r[0], r[1], r[2], r[3]] for r in F["rack"]]
    # the doors' forecourt between the two maple troughs stays open (the axis and the wordmark inlay)
    benches = [b for b in benches if not (contains(STONE_N, b[0], b[1]) and abs(b[0] - LOBBY_AXIS) < gap)]
    benches, bins, racks = settled(benches, "bench"), settled(bins, "bin"), settled(racks, "rack")
    # a bench square on the walk keeps its feet off the furniture band's ends (their faces would share a plane)
    ends = []
    for model, r, side, sw, c0, c1 in st_sides():
        e = dict(S=r[1], N=r[3], W=r[0], E=r[2])[side]
        sg = 1 if side in "SW" else -1
        f0, f1 = sorted((e + sg * G["curb_w"], e + sg * G["fz"]))
        for a in (((r[0] + c0, r[2] - c1)) if side in "SN" else ((r[1] + c0, r[3] - c1))):
            ends.append(grow((a, f0, a, f1) if side in "SN" else (f0, a, f1, a), _JOINT))
    benches = [b for b in benches if not any(overlaps(st_rect(b[0], b[1], (b[2], b[3]), *st_size("bench")), q) for q in ends)]
    planters = [list(p) for p in F["planter"] if st_clear(st_rect(p[0], p[1], (p[2], p[3]), *st_size("planter")), "street", legs, WALK_CLEAR)]
    bollards = [list(p) for p in F["bollard"] if st_clear(st_rect(p[0], p[1], (0, 1), *st_size("bollard")), "street", legs, WALK_CLEAR)]

    # the deck: benches and planters along the long edges of its hubs and wide decks, facing in, clear of the
    # stairs, the escalators and the walkers' lines, each side keeping the deck's least width clear
    gw = max(G["shoe"]["w"], G["rail"]["w"], G["glass_t"])
    deck_benches, deck_planters = [], []
    deck_cuts = [grow(st[1], STAIR_W) for st in STAIRS] + [grow(e[0], STAIR_W) for e in g["esc"].values()]
    cand = []
    for name, r, kind in DECK:
        if kind == "bridge":
            continue
        horizontal = r[2] - r[0] >= r[3] - r[1]
        width = (r[3] - r[1]) if horizontal else (r[2] - r[0])
        if width - 2 * gw - min(st_size("bench")[1], st_size("planter")[1]) < MIN_WIDTH["deck"]:
            continue
        a0, a1 = (r[0], r[2]) if horizontal else (r[1], r[3])
        for sg in (-1, 1):
            k = 0
            a = a0 + S["deck_pitch"] / 2
            while a <= a1 - S["deck_pitch"] / 2:
                cand.append((name, r, horizontal, sg, a, k))
                a += S["deck_pitch"]
                k += 1
    for name, r, horizontal, sg, a, k in cand:
        width = (r[3] - r[1]) if horizontal else (r[2] - r[0])
        kinds = [q for q in ("bench", "planter") if width - 2 * gw - st_size(q)[1] >= MIN_WIDTH["deck"]]
        # where the deck has room for one piece across, the sides take turns
        if width - 2 * gw - 2 * min(st_size(q)[1] for q in kinds) < MIN_WIDTH["deck"] and (k + (sg > 0)) % 2:
            continue
        kind = kinds[(k + (sg > 0)) % len(kinds)]
        ln, dep = st_size(kind)
        edge = (r[1] if sg < 0 else r[3]) if horizontal else (r[0] if sg < 0 else r[2])
        c = edge - sg * (gw + dep / 2 + S["life_gap"])
        x, y = (a, c) if horizontal else (c, a)
        f = (0, -sg) if horizontal else (-sg, 0)
        fp = st_rect(x, y, f, ln, dep)
        if not any(contains(s_, (fp[0] + fp[2]) / 2, (fp[1] + fp[3]) / 2) for s_ in [r]):
            continue
        if any(overlaps(fp, q) for q in deck_cuts) or not st_clear(fp, "deck", legs, WALK_CLEAR + S["life_gap"]):
            continue
        if not all(any(contains(sl, px, py) for sl in g["deck"]["slabs"]) for px in (fp[0], fp[2]) for py in (fp[1], fp[3])):
            continue
        lst = deck_benches if kind == "bench" else deck_planters
        if len(lst) < S["deck_items"]:
            lst.append([round(x, 2), round(y, 2), f[0], f[1]])

    # street life at the shop fronts of the street rows: each front's two gaps between its door spots (Shophouse:
    # the door at the middle or at either end) take a cafe set (cafe fronts: both gaps), a menu board, crates or a
    # delivery cart, each kept clear of the walkers' lines, the furniture and the crosswalks
    Bd = DETAIL_BUILDINGS
    dw, pr = Bd["door_w"], Bd["pier"]
    mw = kit_scalar("MULLION")
    cafe_u, cafe_v = st_size("cafe")
    life = dict(cafe=[], board=[], crate=[], cart=[], pot=[])
    cafes = []
    paving = walks + list(edge_strips().values()) + [a for _, a in ALLEYS]
    taken = lamp_rects + grates + [st_rect(b[0], b[1], (b[2], b[3]), *st_size(k)) for k, rows in
                                   (("bench", benches), ("bin", bins), ("rack", racks), ("planter", planters))
                                   for b in rows] + cw + hard
    for bd in bld:
        if bd["tag"] in ("edge", "back", "market") or bd.get("shop") or bd["level"] != "street":
            continue
        r = bd["rect"]
        f = st_face(bd["front"])
        horizontal = bd["front"] in "NS"
        W = (r[2] - r[0]) if horizontal else (r[3] - r[1])
        face = dict(N=r[3], S=r[1], E=r[2], W=r[0])[bd["front"]]
        lo = r[0] if horizontal else r[1]
        end_door = pr + 2 * mw + dw
        gap_w = (W - dw) / 2 - end_door
        if gap_w <= 0:
            continue
        gaps = [lo + end_door + gap_w / 2, lo + W - end_door - gap_w / 2]

        def spot(at, u, v):
            """The footprint of a piece u by v at `at` along the front, life_gap off the facade, or None where it
            would leave less than a walker's width (twice WALK_CLEAR) of the walk in front (`room`) beside it, meet a
            walker's line, another piece or a crosswalk, or stand off the paving."""
            if S["life_gap"] + v + 2 * WALK_CLEAR > room:
                return None
            dist = S["life_gap"] + v / 2
            x, y = (at, face + f[1] * dist) if horizontal else (face + f[0] * dist, at)
            fp = st_rect(x, y, f, u, v)
            if not st_clear(fp, "street", legs, WALK_CLEAR + S["life_gap"]) or any(overlaps(fp, q) for q in taken):
                return None
            if not any(contains(w_, fp[0], fp[1]) and contains(w_, fp[2], fp[3]) for w_ in paving):
                return None
            return x, y, fp

        def place(kind, at, u, v):
            q = spot(at, u, v)
            if q:
                taken.append(q[2])
                life[kind].append([round(q[0], 2), round(q[1], 2), f[0], f[1]])
            return q is not None

        sid = None
        b_ = blk.get(bd["tag"])
        if b_:
            sid = b_[dict(S="s", N="n", W="w", E="e")[bd["front"]]] if face == dict(
                S=b_["rect"][1] + b_["sw"]["S"], N=b_["rect"][3] - b_["sw"]["N"], W=b_["rect"][0] + b_["sw"]["W"],
                E=b_["rect"][2] - b_["sw"]["E"])[bd["front"]] else None
        wide = sid is not None and ST[sid]["sw"][0] >= 12
        # the walk in front: a street row's sidewalk past its furniture band, or its half of an alley (the row across
        # has the other half)
        if sid is not None:
            room = b_["sw"][bd["front"]] - G["fz"]
        else:
            mid = ((r[0] + r[2]) / 2 + f[0] * _JOINT, (r[1] + r[3]) / 2 + f[1] * _JOINT)
            al = [a for _, a in ALLEYS if contains(a, *mid)]
            room = ((al[0][3] - al[0][1]) if horizontal else (al[0][2] - al[0][0])) / 2 if al else 0
        roll = rng.random()
        if wide and gap_w >= cafe_u + 2 * S["life_gap"] and roll < 1 / S["cafe_step"]:
            if all(spot(at, cafe_u, cafe_v) for at in gaps):
                for at in gaps:
                    place("cafe", at, cafe_u, cafe_v)
                cafes.append(bd["id"])
                continue
        roll = rng.random()
        side = rng.randint(0, 1)
        if roll < 1 / S["board_step"]:
            place("board", gaps[side], *st_size("board"))
        if rng.random() < 1 / S["crate_step"]:
            place("crate", gaps[1 - side], *st_size("crate"))
        elif rng.random() < 1 / S["cart_step"]:
            place("cart", gaps[1 - side], *st_size("cart"))
        elif rng.random() < 1 / S["pot_step"]:
            place("pot", gaps[1 - side], *st_size("pot"))

    # the paving joints, round everything let into or standing square on the walk
    jcuts = [grow(q, _JOINT) for q in grates] + [grow(st[1], 0) for st in STAIRS] + [e[0] for e in g["esc"].values()] + \
        pav + [SHELTER] + [grow(c, _JOINT) for c in cols]
    _GROUND["street"] = dict(
        D=STREET, walk_clear=WALK_CLEAR,
        poles=poles, lanterns=lanterns, trees=trees, medians=[MP["export"](m) for m in medians_],
        troughs=[dict(rect=t["rect"], maple=MP["export"](t["maple"])) for t in trough_rows],
        hall_maples=st_hall_maples(), hall_crowns=st_hall_crowns(),
        benches=benches, bins=bins, bollards=bollards, planters=planters, racks=racks,
        deck_benches=deck_benches, deck_planters=deck_planters,
        cafes=cafes, cafe_sets=life["cafe"], boards=life["board"], crates=life["crate"], carts=life["cart"],
        pots=life["pot"],
        joints=st_joints(jcuts),
    )
    return _GROUND["street"]


def street_footprints(s):
    """Every street piece of GROUND.street `s` as (kind, plan rect, level)."""
    fps = [("tree", st_rect(t[0], t[1], (0, 1), *st_size("tree")), "street") for t in s["trees"]]
    fps += [("trough", tuple(t["rect"]), "street") for t in s["troughs"]]
    for k, rows, lv in (("pole", s["poles"], "street"), ("seokdeung", s["lanterns"], "street"),
                        ("bench", s["benches"], "street"), ("bench", s["deck_benches"], "deck"),
                        ("planter", s["planters"], "street"), ("planter", s["deck_planters"], "deck"),
                        ("bin", s["bins"], "street"), ("bollard", [b + [0, 1] for b in s["bollards"]], "street"),
                        ("rack", s["racks"], "street"), ("cafe", s["cafe_sets"], "street"), ("board", s["boards"], "street"),
                        ("crate", s["crates"], "street"), ("cart", s["carts"], "street"), ("pot", s["pots"], "street")):
        for p in rows:
            fps.append((k, st_rect(p[0], p[1], (p[2], p[3]), *st_size(k)), lv))
    return fps


def check_street(bld):
    """Step 5g's street: the lights stay as many as the lamp slots; every solid street piece clears the walkers'
    lines; the median maples' leaves clear the cars."""
    print("\nG. the street pieces (5g: StreetKit.luau)")
    g = g_all(bld)
    s = street_plan(g, bld)
    ok = True
    slots = len(g["furniture"]["lamp"])
    ok &= report(len(s["poles"]) + len(s["lanterns"]) == slots,
                 f"{len(s['poles'])} bronze poles + {len(s['lanterns'])} seokdeung = {slots} lamp slots (one light each)")
    fps = street_footprints(s)
    from collections import Counter
    counts = Counter(k for k, _, _ in fps)
    print("    " + ", ".join(f"{k} {n}" for k, n in sorted(counts.items())))
    # every piece keeps WALK_CLEAR off the legs and aims for WALK_ROOM: the ones that reach it, and the ones the
    # paving or the shop front leaves between the two, by kind
    legs = walk_legs()
    ok &= check_walk_clear([tuple(r) + (lv,) for _, r, lv in fps], "the street pieces", WALK_CLEAR)
    room, between = Counter(), Counter()
    for k, r, lv in fps:
        d = walk_dist(tuple(r) + (lv,), legs)
        if d is not None and d < WALK_ROOM - 1e-6:
            between[k] += 1
        else:
            room[k] += 1
    ok &= report(True, f"{sum(room.values())} pieces at WALK_ROOM {WALK_ROOM:g} or more off the legs; "
                 f"{sum(between.values())} between WALK_CLEAR {WALK_CLEAR:g} and WALK_ROOM")
    print("    at WALK_ROOM: " + ", ".join(f"{k} {n}" for k, n in sorted(room.items())))
    print("    short of it:  " + ", ".join(f"{k} {n}" for k, n in sorted(between.items())))
    # the deck's least width beside its pieces: across each span, past the guards and every piece level with it
    gw = max(G["shoe"]["w"], G["rail"]["w"], G["glass_t"])
    deck_fps = [r for k, r, lv in fps if lv == "deck"]
    narrow_ = []
    for r in deck_fps:
        span = [q for _, q, kind in DECK if contains(q, (r[0] + r[2]) / 2, (r[1] + r[3]) / 2)][0]
        horizontal = span[2] - span[0] >= span[3] - span[1]
        ax = 0 if horizontal else 1
        level = [q for q in deck_fps if q[ax] < r[ax + 2] and r[ax] < q[ax + 2] and contains(span, (q[0] + q[2]) / 2, (q[1] + q[3]) / 2)]
        taken_ = sum(q[3 - ax] - q[1 - ax] for q in level)
        if span[3 - ax] - span[1 - ax] - 2 * gw - taken_ < MIN_WIDTH["deck"] - 1e-6:
            narrow_.append([round(v, 1) for v in r])
    ok &= report(not narrow_, f"{len(deck_fps)} deck pieces leave the deck's least width {MIN_WIDTH['deck']} clear beside them"
                 + ("" if not narrow_ else f": {narrow_[:4]}"))
    # the median maples' leaves: over a lane only above the tallest car of the median's inner lanes, plus a margin
    inner = max(CAR_TYPES[t]["h"] for Lp in LOOPS for ln in Lp["lanes"] if ln == ST["BV"]["lanes"] - 1
                for pl in Lp["platoons"] for t in pl)
    slabs = [tuple(rr(q[:4])) for q, _ in g["regions"]["Street_BV"]["slabs"]]
    ext = MP["plate_extent"]
    low = [(m["x"], m["y"]) for m in s["medians"] for q in m["leaves"]
           if q[2] - ext(*q[3:])[1] < inner + S["maple_lane_clear"]
           and not any(contains(grow(sl, -ext(*q[3:])[0]), q[0], q[1]) for sl in slabs)]
    ok &= report(not low, f"{len(s['medians'])} median maples: leaves over a lane clear the inner lanes' tallest car "
                 f"({inner:g}) by {S['maple_lane_clear']}" + ("" if not low else f": {low[:4]}"))
    out_ = [(m["x"], m["y"]) for m in s["hall_maples"] if any(
        not contains(grow(_HALL_IN, -ext(*q[3:])[0]), q[0], q[1]) for q in m["leaves"])]
    ok &= report(not out_, f"the G hall's {len(s['hall_maples'])} maples and its trees' crowns "
                 f"({min(s['hall_crowns']):g} to {max(s['hall_crowns']):g}) stay inside its walls"
                 + ("" if not out_ else f": {out_}"))
    over = [("tree", t[:2]) for t in s["trees"] if st_overhead(t[0], t[1], st_crown()[0])]
    over += [("maple", (m["x"], m["y"])) for m in s["medians"] + [t["maple"] for t in s["troughs"]]
             if st_overhead(m["x"], m["y"], max(math.hypot(q[0] - m["x"], q[1] - m["y"]) + ext(*q[3:])[0]
                                                for q in m["leaves"]))]
    ok &= report(not over, f"no tree's crown ({st_crown()[0]:.1f} round, {st_crown()[1]:.1f} high) or maple's reaches "
                 f"under a deck span or the entrance canopy" + ("" if not over else f": {over[:4]}"))
    # the plaza's pieces against the places' own (PLACES' benches, seokdeung, totem, inlay, the axis strip)
    PD_ = DETAIL_PLACES
    theirs = [q for q, _ in PD_["benches"]] + [grow((x, y, x, y), PD_["totem"]["w"] / 2) for x, y in [PD_["totem"]["c"]]]
    theirs += [PD_["inlay"]] + [grow((LOBBY_AXIS, BVN, LOBBY_AXIS, STONE_N[3]), WALK_CLEAR)]
    plaza_ = [r for k, r, lv in fps if any(overlaps(r, q) for q in [STONE_N, FORECOURT] + PLAZA_W)]
    clash = [[round(v, 1) for v in r] for r in plaza_ if any(overlaps(r, q) for q in theirs)]
    ok &= report(not clash, f"{len(plaza_)} street pieces on the plaza clear of its benches, totem, inlay and axis"
                 + ("" if not clash else f": {clash[:4]}"))
    keepers = [k["at"] for k in shop_keepers(bld).values()]
    near = [k for k, r, lv in fps if any(contains(grow(r, WALK_CLEAR), *q) for q in keepers)]
    ok &= report(not near, "no street piece within the walker clearance of a shopkeeper's spot")
    nj = sum(len(v) for v in s["joints"].values())
    print(f"    paving joints: {nj} strips; cafes {len(s['cafes'])} fronts ({len(s['cafe_sets'])} sets), boards "
          f"{len(s['boards'])}, crates {len(s['crates'])}, carts {len(s['carts'])}, pots {len(s['pots'])}, racks "
          f"{len(s['racks'])}; deck benches {len(s['deck_benches'])}, deck planters {len(s['deck_planters'])}")
    return ok


# ======================================================================================
# geometry generation
# ======================================================================================
def roadways():
    """Roadway rects per street (whole length, nodes included)."""
    return {s["id"]: street_at(s, 0) for s in STREETS}


def medians():
    """Raised planted medians on the boulevard, cut at node approaches and U-turn gaps."""
    s = ST["BV"]
    if not s["median"]:
        return []
    m = s["median"] / 2
    cuts = [(NODES[f"BVx{n}"]["box"][0] - APPROACH, NODES[f"BVx{n}"]["box"][2] + APPROACH)
            for n in [nd["ns"] for nd in NODES.values() if nd["ew"] == "BV"]]
    for c in LOOPS:
        for k in c["corners"]:
            if isinstance(k, tuple):
                cuts.append((k[1] - UTURN_GAP, k[1] + UTURN_GAP))
    r = street_at(s, 0)
    if s.get("ends", NO_ENDS)[1] == DEAD_END:
        # the median's nose stands a U-turn's gap short of the dead end, so a car can turn there
        cuts.append((r[2] - 2 * UTURN_GAP, r[2]))
    segs = [(r[0], r[2])]
    for a, b in sorted(cuts):
        nxt = []
        for p, q in segs:
            if b <= p or a >= q:
                nxt.append((p, q))
                continue
            if p < a:
                nxt.append((p, a))
            if b < q:
                nxt.append((b, q))
        segs = nxt
    return [(p, s["c"] - m, q, s["c"] + m) for p, q in segs if q - p > 4]


def sidewalk_rects():
    """The district blocks' sidewalks (the site's walks are site_walk_rects)."""
    out = []
    for b in CORE_BLOCKS:
        x0, y0, x1, y1 = b["rect"]
        w = b["sw"]
        if w["S"]:
            out.append((b["id"] + " S", (x0, y0, x1, y0 + w["S"])))
        if w["N"]:
            out.append((b["id"] + " N", (x0, y1 - w["N"], x1, y1)))
        if w["W"]:
            out.append((b["id"] + " W", (x0, y0, x0 + w["W"], y1)))
        if w["E"]:
            out.append((b["id"] + " E", (x1 - w["E"], y0, x1, y1)))
    return out


# The east edge row's lots are laid from the boulevard's south curb, as before the boulevard ran on east of
# Saebyeok-gil (the row's own draws then stay as they were), and the lots on the boulevard's line (its roadway and
# sidewalks: BV_CORRIDOR) are cut back to its north sidewalk's back or dropped (answer 17's cut). The east edge strip's
# lamps and its street sound (sidewalk_spreads) keep that start's phase.
EDGE_E_ROW_Y0 = curb("BV", -1)
BV_CORRIDOR = (curb("BV", -1) - sidewalk("BV", -1), curb("BV", +1) + sidewalk("BV", +1))


def edge_strips():
    """The outer sides of the edge streets: sidewalk and frontage row rects (the east side from the boulevard's
    north curb)."""
    we, ne, ee, se = (street_at(ST[k], 0) for k in ("WE", "NE", "EE", "SE"))
    sw = EDGE_SIDEWALK
    out = dict(
        W=(we[0] - sw, se[1], we[0], ne[3]),
        N=(we[0] - sw, ne[3], ee[2] + sw, ne[3] + sw),
        E=(ee[2], street_at(ST["BV"], 0)[3], ee[2] + sw, ne[3]),
        S=(we[0] - sw, se[1] - sw, se[2], se[1]),
    )
    return out


def sidewalk_spreads():
    """The sidewalks whose street sound DistrictSound spreads over a longer extent than their own, keeping the points
    on the sidewalk: the east edge strip over its length from EDGE_E_ROW_Y0. Rows: the sidewalk's DistrictPlan.SIDEWALKS
    index (1-based), then the extent's x0, y0, x1, y1."""
    es = edge_strips()
    e = es["E"]
    return [[len(sidewalk_rects()) + list(es).index("E") + 1] + rr((e[0], EDGE_E_ROW_Y0, e[2], e[3]))]


def tower_rects():
    d = {n: TOWERS[n]["rect"] for n in TOWERS}
    d["Dalbit"] = OWN["rect"]
    return d


def street_face(name):
    """How far a near tower's outermost line at street level stands out from its centre on its lobby
    face, across the lobby pavilion's width: Context.luau's base storey for the tower's design. The
    footprint rect (ground_rect) holds the whole design's extents, so it stands off this line."""
    t = [q for q in CP["TOWERS"] if q["name"] == name][0]
    D, T = CP["DESIGNS"][t["design"]], CP["TIER"]
    face = LOBBY_FACE[name]
    hx, hy = t["s"][0] / 2, t["s"][1] / 2
    half = hx if face in "EW" else hy           # the slot's half side across the lobby face
    s = min(hx, hy)
    if t["design"] == "hanji_lantern":
        # a brass seam runs up each face's centre from the ground, seam wide, its inner face on the glass
        # (glass_in inside the first fold's slab line); the face leans in above, so its foot is the outermost
        return s * D["profile"][0][1] - T["glass_in"] + D["seam"]
    if t["design"] == "dancheong_frame":
        # the glass box (glass_in inside its slab line); the red columns stand at its corners, clear of the lobby
        return hx * D["box"] - T["glass_in"]
    if t["design"] == "jade_pagoda":
        # the podium's fins (every fin_step, fewer than the lobby is wide) reach out to its slab line, proud of
        # the glass and its mullions
        return half * D["base"]
    if t["design"] == "dragon_garden":
        # the glass of the first floor's plate (Context.stack shapes a band at its middle; the twist and the
        # corner spines start above the street), tapering from side toward side_top up to the crown
        zc = t["top"] - D["crown"]["h"]
        return s * (D["side"] + (D["side_top"] - D["side"]) * (FLOOR / 2) / (zc - GROUND_Z)) - T["glass_in"]
    if t["design"] == "lotus_star":
        # the square at yaws8's 45 degrees points a star corner along each face's axis; its stainless fin
        # (fin d deep, w thick) sets fin w in from that corner and is the outermost line on the axis
        h = s * D["side"] * D["scales"][0]
        assert 45 in D["yaws8"]
        return h * math.sqrt(2) + D["fin"]["d"] - D["fin"]["w"]
    raise KeyError(t["design"])


def lobby_cheek(name):
    """Where the glass behind a near tower's lobby pavilion falls away from its back on a slant, the pavilion's
    side walls run back to it as cheeks: (how far behind the back the glass is in the sides' outer plane, how
    much nearer it comes per stud inward). None where the face behind the back is parallel to it."""
    t = [q for q in CP["TOWERS"] if q["name"] == name][0]
    if t["design"] != "lotus_star":
        return None
    D, T = CP["DESIGNS"][t["design"]], CP["TIER"]
    h = min(t["s"]) / 2 * D["side"] * D["scales"][0]
    corner = (h - T["glass_in"]) * math.sqrt(2)     # the 45-degree square's glass corner on the face's axis
    # its two facets run at 45 degrees from that corner: the glass is the lobby's half width nearer the
    # centre at the sides, and comes one stud nearer the back per stud inward
    return (street_face(name) - (corner - DETAIL_BUILDINGS["lobby"]["w"] / 2), 1)


def lobby_point(name):
    """Where a tower's street lobby meets it: Dalbit's on its core's axis, a near tower's on its street
    face (street_face) at the centre of its lobby face."""
    if name == "Dalbit":
        return (LOBBY_AXIS, 0.0)
    (cx, cy), d = [q["c"] for q in CP["TOWERS"] if q["name"] == name][0], street_face(name)
    face = LOBBY_FACE[name]
    return dict(N=(cx, cy + d), S=(cx, cy - d), E=(cx + d, cy), W=(cx - d, cy))[face]


def forecourts():
    """A plaza strip from each near tower's lobby to the street, LOBBY_COURT wide. Its far end steps out
    from the footprint's face, as the plaza ring grows from it (SETBACK, a whole number of steps), so the
    two end together where the strip reaches the ring's edge."""
    out = []
    W = 40
    sws = [r for _, r in sidewalk_rects()]
    for n in NEAR:
        x, y = lobby_point(n)
        face = LOBBY_FACE[n]
        d = dict(N=(0, 1), S=(0, -1), E=(1, 0), W=(-1, 0))[face]
        f = TF(n, face)
        for L in range(2, 400, 2):
            ex, ey = (x, f + d[1] * L) if d[0] == 0 else (f + d[0] * L, y)
            if any(contains(r, ex, ey) for r in sws):
                break
        if d[0] == 0:
            r = (x - W / 2, min(y, ey), x + W / 2, max(y, ey))
        else:
            r = (min(x, ex), y - W / 2, max(x, ex), y + W / 2)
        out.append((n, r))
    return out


def plaza_rings():
    out = []
    for n in NEAR:
        r = TOWERS[n]["rect"]
        g = grow(r, SETBACK)
        out += [(n, p) for p in subtract(g, [r])]
    return out


def stair_landing(st, which):
    _, r, hi, _, _ = st
    d = 2
    lo_side = dict(N="S", S="N", E="W", W="E")[hi]
    side = hi if which == "high" else lo_side
    x0, y0, x1, y1 = r
    return dict(N=(x0, y1, x1, y1 + d), S=(x0, y0 - d, x1, y0), E=(x1, y0, x1 + d, y1), W=(x0 - d, y0, x0, y1))[side]


def stair_courts(walk_street):
    """A walkable court from each street-level landing out to the nearest street walkway."""
    out = []
    for st in STAIRS:
        if "street" not in (st[3],) or LEVELS[st[3]] != 0:
            continue
        land = stair_landing(st, "low")
        if any(overlaps(land, w) for w in walk_street):
            continue
        lo_side = dict(N="S", S="N", E="W", W="E")[st[2]]
        d = dict(N=(0, 1), S=(0, -1), E=(1, 0), W=(-1, 0))[lo_side]
        r = land
        for _ in range(200):
            r = (r[0] + min(d[0], 0) * 2, r[1] + min(d[1], 0) * 2, r[2] + max(d[0], 0) * 2, r[3] + max(d[1], 0) * 2)
            if any(overlaps(r, w) for w in walk_street):
                break
        out.append((st[0], r))
    return out


def walkways():
    """Every walkable rect: (name, rect, level, kind). Obstacles are cut out afterwards."""
    w = []
    for n, r in sidewalk_rects():
        w.append(("sidewalk " + n, r, "street", "sidewalk"))
    for k, r in edge_strips().items():
        w.append(("edge sidewalk " + k, r, "street", "sidewalk"))
    for nd in NODES.values():
        if nd["signal"]:
            for leg, r, _ in crosswalks(nd):
                w.append((f"crosswalk {nd['id']} {leg}", r, "street", "crosswalk"))
    for n, r in plaza_rings():
        w.append(("plaza " + n, r, "street", "plaza"))
    for n, r in forecourts():
        w.append(("forecourt " + n, r, "street", "plaza"))
    w.append(("Dalbit stone plaza", STONE_N, "street", "plaza"))
    w.append(("Dalbit forecourt", FORECOURT, "street", "plaza"))
    w.append(("Dalbit plaza south", PLAZA_S, "street", "plaza"))
    w.append(("Dalbit plaza east", PLAZA_E, "street", "plaza"))
    for i, r in enumerate(PLAZA_W):
        w.append((f"Dalbit pool walk {i}", r, "street", "plaza"))
    w.append(("Dalbit tower ring", (0, 240, 240, 270), "street", "plaza"))
    w.append(("pocket park", POCKET_PARK, "street", "plaza"))
    for n, r in ALLEYS:
        w.append(("alley " + n, r, "street", "alley"))
    w.append(("sunken market", SUNKEN, "sunken", "sunken"))
    for n, r, k in DECK:
        w.append(("deck " + n, r, "deck", "bridge" if k == "bridge" else "deck"))
    street = [r for _, r, lv, _ in w if lv == "street"]
    for n, r in stair_courts(street):
        w.append(("stair court " + n, r, "street", "plaza"))
    for i, b in enumerate(SITE_BLOCKS):      # last, so the district's own pieces keep their order
        w.append((f"site walk {b['id']} {i}", b["rect"], "street", "sidewalk"))
    return w


# --- buildings ----------------------------------------------------------------------
def building_exclusions():
    ex = [grow(r, SETBACK) for r in tower_rects().values()]
    ex += [r for _, r, lv, k in walkways() if lv == "street" and k not in ("sidewalk",)]
    ex += [r for _, r, _ in DECK]
    ex += [grow(st[1], 2) for st in STAIRS]
    ex += [STONE_N, FORECOURT, SUNKEN, PLAZA_S, PLAZA_E, POOL, POCKET_PARK, grow(OWN["rect"], 30)]
    ex += [r for _, r in ALLEYS]
    return ex


FILL_MIN_LEN = 16         # a lot is at least this long along its street


def fill_strip(rng, strip, front, depth_cap, density, placed, ex, tag):
    """Split a strip into lots along its length; front = the side facing the street."""
    out = []
    for piece in subtract(strip, ex + [b["rect"] for b in placed]):
        horizontal = front in ("N", "S")
        a0, a1 = (piece[0], piece[2]) if horizontal else (piece[1], piece[3])
        depth = (piece[3] - piece[1]) if horizontal else (piece[2] - piece[0])
        if a1 - a0 < FILL_MIN_LEN or depth < 14:
            continue
        a = round(a0, 1)
        while a1 - a > 0.05:
            w = round(rng.uniform(*LOT_W), 1)
            if a1 - (a + w) < 16:
                w = a1 - a
            if w < 16:
                break
            r = (a, piece[1], a + w, piece[3]) if horizontal else (piece[0], a, piece[2], a + w)
            if any(overlaps(r, b["rect"]) for b in placed + out):
                a += w
                continue
            lo, hi = STOREYS[density]
            out.append(dict(rect=tuple(round(v, 1) for v in r), front=front, storeys=rng.randint(lo, hi),
                            tag=tag, sign="lit" if rng.random() < SIGN_LIT_SHARE else "unlit", level="street"))
            a += w
    return out


def corridor_cut(placed, row):
    """placed with row's edge lots cleared off the boulevard's corridor (BV_CORRIDOR): a lot reaching into it from the
    north starts at its north back; one inside it, or left shorter than a lot may be, goes. Each lot keeps its id."""
    lo, hi = BV_CORRIDOR
    cut = {id(bd) for bd in row}
    out = []
    for bd in placed:
        r = bd["rect"]
        if id(bd) not in cut or r[3] <= lo or r[1] >= hi:
            out.append(bd)
        elif r[3] - hi >= FILL_MIN_LEN:
            out.append(dict(bd, rect=(r[0], hi, r[2], r[3])))
    return out


def lot_rng(*key):
    """Each strip of lots draws from its own stream, seeded by the plan's seed and the strip's name, so a change
    to one strip (a deck, a stair or an alley moving) leaves every other strip's lots as they were."""
    return random.Random(" ".join(str(k) for k in (SEED,) + key))


def buildings():
    placed = []
    ex = building_exclusions()
    for b in CORE_BLOCKS:
        x0, y0, x1, y1 = b["rect"]
        w = b["sw"]
        ix0, iy0, ix1, iy1 = x0 + w["W"], y0 + w["S"], x1 - w["E"], y1 - w["N"]
        sides = [("S", b["s"]), ("N", b["n"]), ("W", b["w"]), ("E", b["e"])]
        for front, sid in sides:
            if sid is None:
                continue
            d = ROW_DEPTH.get(sid, ROW_DEPTH["default"])
            strip = dict(S=(ix0, iy0, ix1, iy0 + d), N=(ix0, iy1 - d, ix1, iy1),
                         W=(ix0, iy0, ix0 + d, iy1), E=(ix1 - d, iy0, ix1, iy1))[front]
            placed += fill_strip(lot_rng(b["id"], front), strip, front, d, b["density"], placed, ex, b["id"])
        # rows along the block's alleys, both sides
        for name, ar in ALLEYS:
            if not overlaps(ar, b["rect"]) or name == "Twins court":
                continue
            d = ROW_DEPTH["alley"]
            if ar[2] - ar[0] > ar[3] - ar[1]:
                strips = [((ar[0], ar[3], ar[2], ar[3] + d), "S"), ((ar[0], ar[1] - d, ar[2], ar[1]), "N")]
            else:
                strips = [((ar[2], ar[1], ar[2] + d, ar[3]), "W"), ((ar[0] - d, ar[1], ar[0], ar[3]), "E")]
            for s, front in strips:
                s = inter(s, (ix0, iy0, ix1, iy1))
                if area(s) > 0:
                    placed += fill_strip(lot_rng(b["id"], name, front), s, front, d, b["density"], placed,
                                         [e for e in ex if e != ar], b["id"])
    # block interiors: back buildings behind the rows, with SERVICE_LANE gaps (not shopfronts)
    if INTERIOR_FILL and not TRIM_BACK:
        for b in CORE_BLOCKS:
            x0, y0, x1, y1 = b["rect"]
            w = b["sw"]
            inner = (x0 + w["W"], y0 + w["S"], x1 - w["E"], y1 - w["N"])
            rng = lot_rng(b["id"], "back")
            cuts = ex + [grow(q["rect"], SERVICE_LANE) for q in placed]
            for piece in subtract(inner, cuts):
                px, py = piece[2] - piece[0], piece[3] - piece[1]
                if px < 20 or py < 20:
                    continue
                nx = max(1, round(px / 38))
                ny = max(1, round(py / 38))
                cw_, ch_ = (px - SERVICE_LANE * (nx - 1)) / nx, (py - SERVICE_LANE * (ny - 1)) / ny
                if cw_ < 16 or ch_ < 16:
                    continue
                for i in range(nx):
                    for j in range(ny):
                        r = (piece[0] + i * (cw_ + SERVICE_LANE), piece[1] + j * (ch_ + SERVICE_LANE),
                             piece[0] + i * (cw_ + SERVICE_LANE) + cw_, piece[1] + j * (ch_ + SERVICE_LANE) + ch_)
                        lo, hi = STOREYS[b["density"]]
                        placed.append(dict(rect=tuple(round(v, 1) for v in r), front="-", storeys=rng.randint(lo, hi),
                                           tag="back", block=b["id"], sign="none", level="street"))
    # outer frontage
    es = edge_strips()
    rows = dict(W=((es["W"][0] - EDGE_DEPTH, es["W"][1], es["W"][0], es["W"][3]), "E"),
                N=((es["N"][0], es["N"][3], es["N"][2], es["N"][3] + EDGE_DEPTH), "S"),
                E=((es["E"][2], EDGE_E_ROW_Y0, es["E"][2] + EDGE_DEPTH, es["E"][3]), "W"),
                S=((es["S"][0], es["S"][1] - EDGE_DEPTH, es["S"][2], es["S"][1]), "N"))
    row_e = []
    for k, (r, front) in ([] if TRIM_BACK else rows.items()):
        lots = fill_strip(lot_rng("edge", k), r, front, EDGE_DEPTH, "edge", placed, [grow(t, SETBACK) for t in tower_rects().values()], "edge")
        placed += lots
        if k == "E":
            row_e = lots
    # the sunken market's units
    for i, r in enumerate(MARKET_UNITS):
        placed.append(dict(rect=r, front="E" if r[0] < 150 else "W", storeys=1, tag="market",
                           sign="lit" if i % 4 == 0 else "unlit", level="sunken"))
    # enterable shops: the nearest lot that fits, trimmed to SHOP_SIZE at its frontage
    for kind, (px, py), level in ENTERABLE:
        best = None
        for bd in placed:
            if bd.get("shop") or (level and bd["level"] != level) or bd["tag"] in ("edge", "back"):
                continue
            r = bd["rect"]
            horizontal = bd["front"] in ("N", "S")
            w = (r[2] - r[0]) if horizontal else (r[3] - r[1])
            d = (r[3] - r[1]) if horizontal else (r[2] - r[0])
            if w < SHOP_SIZE["w"][0] or d < SHOP_SIZE["d"][0]:
                continue
            dist = rect_point_dist(r, px, py)
            if best is None or dist < best[0]:
                best = (dist, bd)
        bd = best[1]
        r = bd["rect"]
        f = bd["front"]
        horizontal = f in ("N", "S")
        w = min((r[2] - r[0]) if horizontal else (r[3] - r[1]), SHOP_SIZE["w"][1])
        d = min((r[3] - r[1]) if horizontal else (r[2] - r[0]), SHOP_SIZE["d"][1])
        if horizontal:
            x0 = r[0]
            shop = (x0, r[3] - d, x0 + w, r[3]) if f == "N" else (x0, r[1], x0 + w, r[1] + d)
            door = ((shop[0] + shop[2]) / 2, shop[3] if f == "N" else shop[1])
        else:
            y0 = r[1]
            shop = (r[2] - d, y0, r[2], y0 + w) if f == "E" else (r[0], y0, r[0] + d, y0 + w)
            door = (shop[2] if f == "E" else shop[0], (shop[1] + shop[3]) / 2)
        bd["shop"] = dict(kind=kind, rect=tuple(round(v, 1) for v in shop), door=tuple(round(v, 1) for v in door))
    # each building's id is its place in the whole list with the east row uncut (its seed and every reference to it:
    # SHOPS, BOUTIQUE, the vista faces, the cafes), so a lot the corridor's cut drops or trims moves no other id
    for n, bd in enumerate(placed):
        bd["id"] = n + 1
    return corridor_cut(placed, row_e)


# --- street furniture ---------------------------------------------------------------
def furniture():
    """Trees and lamps in a 2-stud furniture zone at the curb of the wider sidewalks; benches
    and bins on the plazas; skips crosswalk ends, the transit stop and stair landings."""
    out = []
    avoid = [grow(r, 4) for nd in NODES.values() if nd["signal"] for _, r, _ in crosswalks(nd)]
    avoid += [grow(SHELTER, 4)] + [grow(st[1], 2) for st in STAIRS]
    avoid += [grow(r, 6) for _, r in forecourts()] + [grow(FORECOURT, -1)]
    for b in CORE_BLOCKS:
        out += kerb_trees(b, avoid)
    for x in frange(-25, 35, 12):
        out.append(("tree", (x, -134)))
        out.append(("tree", (x, -48)))
    for x in frange(STONE_N[0] + 10, STONE_N[2] - 10, 40):
        out.append(("bench", (x, -32)))
    for r in [POCKET_PARK]:
        for x in frange(r[0] + 10, r[2] - 10, 20):
            out.append(("tree", (x, r[3] - 8)))
            out.append(("bench", (x, r[1] + 10)))
    for nd in NODES.values():
        if not nd["signal"]:
            continue
        x0, y0, x1, y1 = nd["box"]
        for cx, cy in ((x0, y0), (x1, y0), (x0, y1), (x1, y1)):
            out.append(("bollard", (cx, cy)))
    for b in SITE_BLOCKS:      # last, so the district's own points keep their order
        out += kerb_trees(b, avoid)
    return out


def kerb_trees(b, avoid):
    """A block's trees and lamps along its wider sidewalks' curbs (every third slot a lamp), clear of avoid."""
    out = []
    x0, y0, x1, y1 = b["rect"]
    for side, w in b["sw"].items():
        if w < 12:
            continue
        if side in ("S", "N"):
            y = y0 + 3 if side == "S" else y1 - 3
            pts = [(x, y) for x in frange(x0 + 14, x1 - 14, FURNITURE_STEP["tree"])]
        else:
            x = x0 + 3 if side == "W" else x1 - 3
            pts = [(x, y) for y in frange(y0 + 14, y1 - 14, FURNITURE_STEP["tree"])]
        for i, (x, y) in enumerate(pts):
            if any(contains(a, x, y) for a in avoid):
                continue
            out.append(("tree" if i % 3 else "lamp", (round(x, 1), round(y, 1))))
    return out


def frange(a, b, step):
    x = a
    while x <= b + 1e-9:
        yield x
        x += step


# ======================================================================================
# traffic: paths, profiles, schedule
# ======================================================================================
def heading_vec(a, b):
    d = math.hypot(b[0] - a[0], b[1] - a[1])
    return ((b[0] - a[0]) / d, (b[1] - a[1]) / d)


def corner_point(c):
    if isinstance(c, tuple):
        return (c[1], ST["BV"]["c"])
    nd = NODES[c]
    return (nd["x"], nd["y"])


def leg_street(a, b):
    if a[1] == b[1]:
        return [s for s in STREETS if s["axis"] == "EW" and s["c"] == a[1]][0]
    return [s for s in STREETS if s["axis"] == "NS" and s["c"] == a[0]][0]


def lane_offset(s, lane):
    assert 0 <= lane < s["lanes"]
    return s["median"] / 2 + (s["lanes"] - 1 - lane) * LANE + LANE / 2


def right_of(h):
    return (h[1], -h[0])      # right-hand traffic: the lane sits on the driver's right


def bezier(p0, p1, p2, n=12):
    return [((1 - t) ** 2 * p0[0] + 2 * t * (1 - t) * p1[0] + t * t * p2[0],
             (1 - t) ** 2 * p0[1] + 2 * t * (1 - t) * p1[1] + t * t * p2[1]) for t in (i / n for i in range(n + 1))]


def loop_polyline(L):
    cs = [corner_point(c) for c in L["corners"]]
    n = len(cs)
    legs = []
    for i in range(n):
        a, b = cs[i], cs[(i + 1) % n]
        s = leg_street(a, b)
        h = heading_vec(a, b)
        o = lane_offset(s, L["lanes"][i])
        r = right_of(h)
        legs.append(dict(h=h, p=(a[0] + r[0] * o, a[1] + r[1] * o)))
    pts = []
    turns = []
    for i in range(n):
        lin, lout = legs[i - 1], legs[i]
        hi, ho = lin["h"], lout["h"]
        cross = hi[0] * ho[1] - hi[1] * ho[0]
        dot = hi[0] * ho[0] + hi[1] * ho[1]
        if dot < -0.5:      # U-turn: a semicircle round the median gap
            c = cs[i]
            # project the corner onto both lane lines
            def proj(l):
                return (l["p"][0] + l["h"][0] * ((c[0] - l["p"][0]) * l["h"][0] + (c[1] - l["p"][1]) * l["h"][1]),
                        l["p"][1] + l["h"][1] * ((c[0] - l["p"][0]) * l["h"][0] + (c[1] - l["p"][1]) * l["h"][1]))
            a, b = proj(lin), proj(lout)
            ctr = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
            rad = math.dist(a, b) / 2
            a0 = math.atan2(a[1] - ctr[1], a[0] - ctr[0])
            # left U-turn (anticlockwise) for right-hand traffic
            arc = [(ctr[0] + rad * math.cos(a0 + math.pi * k / 16), ctr[1] + rad * math.sin(a0 + math.pi * k / 16))
                   for k in range(17)]
            if math.dist(arc[-1], b) > 1e-6:
                arc = [(ctr[0] + rad * math.cos(a0 - math.pi * k / 16), ctr[1] + rad * math.sin(a0 - math.pi * k / 16))
                       for k in range(17)]
            pts.append(arc)
            turns.append(("U", rad))
            continue
        # intersection of the two lane lines
        (x1, y1), (dx1, dy1) = lin["p"], hi
        (x2, y2), (dx2, dy2) = lout["p"], ho
        den = dx1 * dy2 - dy1 * dx2
        t = ((x2 - x1) * dy2 - (y2 - y1) * dx2) / den
        K = (x1 + dx1 * t, y1 + dy1 * t)
        kind = "right" if cross < 0 else "left"
        r = TURN_LEG[kind]
        p0 = (K[0] - hi[0] * r, K[1] - hi[1] * r)
        p2 = (K[0] + ho[0] * r, K[1] + ho[1] * r)
        if kind == "right":       # swing wide of the inner corner so the rear axle's off-tracking clears it
            sw = L.get("swing", RIGHT_SWING) / math.sqrt(2)
            K = (K[0] + (hi[0] - ho[0]) * sw, K[1] + (hi[1] - ho[1]) * sw)
        pts.append(bezier(p0, K, p2))
        turns.append((kind, r))
    poly = []
    for arc in pts:
        poly += arc
    return poly, turns


def resample(poly, ds=0.5):
    """Closed polyline -> samples every ds: xs, ys, cumulative s, length."""
    P = poly + [poly[0]]
    seg = [math.dist(P[i], P[i + 1]) for i in range(len(P) - 1)]
    total = sum(seg)
    xs, ys = [], []
    n = round(total / ds)
    ds = total / n            # exact: sample k sits at arc length k * ds along the polyline
    i, acc = 0, 0.0
    for k in range(n):
        s = k * ds
        while i < len(seg) - 1 and acc + seg[i] < s:
            acc += seg[i]
            i += 1
        f = (s - acc) / seg[i] if seg[i] else 0
        xs.append(P[i][0] + (P[i + 1][0] - P[i][0]) * f)
        ys.append(P[i][1] + (P[i + 1][1] - P[i][1]) * f)
    return xs, ys, total, n


def build_path(L):
    """Dense samples of a loop's lane line, and its passages through the nodes."""
    poly, turns = loop_polyline(L)
    xs, ys, total, n = resample(poly)
    ds = total / n
    # headings and curvature
    hd = []
    for k in range(n):
        a, b = (xs[k - 1], ys[k - 1]), (xs[(k + 1) % n], ys[(k + 1) % n])
        hd.append(math.atan2(b[1] - a[1], b[0] - a[0]))
    curv = []
    for k in range(n):
        d = (hd[(k + 2) % n] - hd[k - 2] + math.pi) % (2 * math.pi) - math.pi
        curv.append(abs(d) / (4 * ds))
    path = dict(xs=xs, ys=ys, hd=hd, curv=curv, L=n * ds, n=n, ds=ds, turns=turns, poly=poly)
    # node passages: runs of samples inside each signalised node's approach zone
    passes = []
    for nd in NODES.values():
        zone = grow(nd["box"], APPROACH)
        inside = [contains(zone, xs[k], ys[k]) for k in range(n)]
        if not any(inside):
            continue
        k0 = next(k for k in range(n) if not inside[k])
        k = k0
        for _ in range(n):
            k = (k + 1) % n
            if inside[k] and not inside[k - 1]:
                ks = k
                ke = ks
                while inside[(ke + 1) % n]:
                    ke = (ke + 1) % n
                hin, hout = hd[ks], hd[ke]
                turn = (hout - hin + math.pi) % (2 * math.pi) - math.pi
                mv = "straight" if abs(turn) < 0.3 else ("right" if turn < -0.3 and abs(turn) < 2.5 else
                                                        ("left" if abs(turn) < 2.5 else "U"))
                phase = "A" if abs(math.cos(hin)) > abs(math.sin(hin)) else "B"
                phase = L.get("arrow", {}).get(nd["id"], phase)
                # clear-of-box point: the end of the box plus the far crosswalk
                kc = ke
                passes.append(dict(node=nd["id"], k_in=ks, k_out=kc, move=mv, phase=phase,
                                   signal=nd["signal"]))
    path["passes"] = passes
    return path


def turn_vlim(path, cruise):
    v = []
    for c in path["curv"]:
        v.append(min(cruise, math.sqrt(A_LAT / c)) if c > 1e-4 else cruise)
    # hold the slowest speed of each curve over the whole curve (fewer profile segments)
    n = path["n"]
    out = list(v)
    k = 0
    while k < n:
        if v[k] < cruise - 1e-6:
            j = k
            while j < n and v[j] < cruise - 1e-6:
                j += 1
            m = min(v[k:j])
            for q in range(k, j):
                out[q] = m
            k = j
        else:
            k += 1
    return out


def envelope(vlim, a, b, ds):
    """Rest-to-rest speed envelope over samples (index 0 and -1 at rest)."""
    n = len(vlim)
    vf = [0.0] * n
    for i in range(1, n):
        vf[i] = min(vlim[i], math.sqrt(vf[i - 1] ** 2 + 2 * ACCEL * ds))
    vf[-1] = 0.0
    for i in range(n - 2, -1, -1):
        vf[i] = min(vf[i], math.sqrt(vf[i + 1] ** 2 + 2 * DECEL * ds))
    return vf


def times_from(v, ds, t0):
    t = [t0]
    for i in range(len(v) - 1):
        t.append(t[-1] + 2 * ds / max(v[i] + v[i + 1], 1e-9))
    return t


def signal_ok(node, phase, t_cross, t_last_cross, t_clear):
    off = NODES[node]["offset"]
    g0 = phase_window(phase, t_cross, off)
    p = PH[phase]
    green_end = g0 + p["green_end"] - p["start"]
    deadline = g0 + p["end"] - p["start"]
    return t_cross >= g0 and t_last_cross <= green_end + AMBER_ENTRY and t_clear <= deadline


def next_green(node, phase, t):
    off = NODES[node]["offset"]
    g0 = phase_window(phase, t, off)
    return g0 if g0 >= t - 1e-9 else g0 + CYCLE


def plan_loop(L, path):
    """The leader's profile over one lap: segments (t, s, v, a, dur). The lap starts at rest at
    the first signalised stop line at its approach's green (+REACTION) and ends waiting at the
    same line for a later green, so the lap is a whole number of cycles."""
    ds = path["ds"]
    n = path["n"]
    members = L["platoons"][0]
    lens = [CAR_TYPES[c]["len"] for c in members]
    G = [0.0]
    for j in range(1, len(members)):
        G.append(G[-1] + lens[j - 1] + REST_GAP)
    tail = G[-1] + lens[-1]
    lag = (len(members) - 1) * FOLLOW_LAG
    sig = [p for p in path["passes"] if p["signal"]]
    sig.sort(key=lambda p: p["k_in"])
    k0 = sig[0]["k_in"]
    # rotate so sample 0 is the anchor stop line
    order = [(k0 + i) % n for i in range(n)]
    pos = {k: i for i, k in enumerate(order)}
    stops = sorted([dict(i=pos[p["k_in"]], j=pos[p["k_out"]], node=p["node"], phase=p["phase"]) for p in sig],
                   key=lambda d: d["i"])
    forced = []
    if L.get("stop"):
        # the bus stop: the sample on the boulevard's north curb lane where x == BUS_STOP_FRONT
        best = min(range(n), key=lambda k: abs(path["xs"][k] - BUS_STOP_FRONT) + 50 * (path["ys"][k] < ST["BV"]["c"]))
        forced.append(dict(i=pos[best], dwell=BUS_DWELL))
    best_res = None
    for cruise in [L["cruise"] - d for d in range(0, 13)]:
        vl = turn_vlim(path, cruise)
        vlim = [vl[k] for k in order] + [vl[order[0]]]
        res = simulate(vlim, ds, stops, forced, G, tail, lag)
        if res["lap_end_red"] and res["cycles"] in ALLOWED_CYCLES:
            best_res = res
            best_res["cruise"] = cruise
            break
        if best_res is None:
            best_res = res
            best_res["cruise"] = cruise
    best_res["order"] = order
    best_res["k0"] = k0
    best_res["G"] = G
    best_res["lag"] = lag
    best_res["stops"] = stops
    return best_res


def simulate(vlim, ds, stops, forced, G, tail, lag):
    n = len(vlim) - 1
    first = stops[0]
    t = next_green(first["node"], first["phase"], 0.0) + REACTION
    t_start = t
    i0 = 0
    segs = []
    events = []
    while True:
        target = n
        # candidate rest point: the next forced stop past i0, else the lap end
        fs = [f for f in forced if f["i"] > i0]
        if fs:
            target = min(target, fs[0]["i"])
        while True:
            v = envelope(vlim[i0:target + 1], ACCEL, DECEL, ds)
            tt = times_from(v, ds, t)
            fail = None
            for st in stops:
                if st["i"] <= i0 or st["i"] >= target:
                    continue
                def at(i):
                    i = min(i, target)
                    return tt[i - i0]
                gi = int(round(G[-1] / ds))
                ci = int(round(tail / ds))
                ok = signal_ok(st["node"], st["phase"], at(st["i"]), at(st["i"] + gi) + lag,
                               at(st["j"] + ci) + lag)
                if not ok:
                    fail = st
                    break
            if fail is None:
                break
            target = fail["i"]
        segs_from_profile(segs, v, tt, i0, ds)
        t = tt[-1]
        if target == n:
            # the lap end: wait at the anchor line for its green
            st = first
            gi = int(round(G[-1] / ds))
            g = next_green(st["node"], st["phase"], t)
            red = not signal_ok(st["node"], st["phase"], t, t, t)
            if g < t + 0.5:
                g += CYCLE
            t_go = g + REACTION
            segs.append([t, n * ds, 0.0, 0.0, t_go - t])
            t = t_go
            break
        f = [f for f in forced if f["i"] == target]
        st = [s for s in stops if s["i"] == target]
        if f:
            t_go = t + f[0]["dwell"]
            events.append(("dwell", target * ds, t, t_go))
        else:
            t_go = next_green(st[0]["node"], st[0]["phase"], t) + REACTION
            events.append(("red", st[0]["node"], t, t_go))
        segs.append([t, target * ds, 0.0, 0.0, t_go - t])
        t = t_go
        i0 = target
    T = t - t_start
    m = round(T / CYCLE)
    for s in segs:
        s[0] -= t_start
    return dict(segs=compress(segs), T=T, cycles=m, events=events, lap_end_red=red, t_start=t_start, L=n * ds)


def segs_from_profile(segs, v, tt, i0, ds):
    for k in range(len(v) - 1):
        s0 = (i0 + k) * ds
        segs.append([tt[k], s0, v[k], (v[k + 1] ** 2 - v[k] ** 2) / (2 * ds), tt[k + 1] - tt[k]])


def compress(segs):
    """Merge runs of equal acceleration into one segment (exact: v^2 is linear in s)."""
    out = []
    for t, s, v, a, d in segs:
        if d <= 1e-9:
            continue
        if out and abs(out[-1][3] - a) < 0.02 and (out[-1][2] > 0 or v > 0 or a != 0) and not (v == 0 and a == 0):
            continue_seg = out[-1]
            continue_seg[4] = t + d - continue_seg[0]
            continue
        out.append([t, s, v, a, d])
    # recompute each segment's acceleration from its end points so the merge stays exact
    for i, sg in enumerate(out):
        t, s, v, a, d = sg
        s1 = out[i + 1][1] if i + 1 < len(out) else None
        if v == 0 and a == 0:
            continue
        if s1 is None:
            continue
        ds_ = s1 - s
        sg[3] = 2 * (ds_ - v * d) / (d * d)
    return out


def S_at(prof, t):
    """Leader front position (unwrapped) at time t from the periodic profile."""
    T, Lp = prof["T"], prof["L"]
    t = t - prof["t_start"]
    k = math.floor(t / T)
    tau = t - k * T
    segs = prof["segs"]
    i = bisect.bisect_right(prof["t_idx"], tau) - 1
    i = max(i, 0)
    t0, s0, v0, a, d = segs[i]
    dt = min(tau - t0, d)
    return k * Lp + s0 + v0 * dt + 0.5 * a * dt * dt


def S_inv(prof, s):
    """First time (in [lap of s]) the leader's front reaches s."""
    Lp, T = prof["L"], prof["T"]
    k = math.floor(s / Lp)
    sr = s - k * Lp
    segs = prof["segs"]
    for t0, s0, v0, a, d in segs:
        s1 = s0 + v0 * d + 0.5 * a * d * d
        if s1 >= sr - 1e-9 and (v0 > 0 or a > 0):
            x = sr - s0
            if abs(a) < 1e-9:
                dt = x / v0
            else:
                disc = max(v0 * v0 + 2 * a * x, 0)
                dt = (-v0 + math.sqrt(disc)) / a
            return prof["t_start"] + k * T + t0 + max(dt, 0)
    return prof["t_start"] + k * T + T


def cars():
    """All car slots: loop, platoon, member index, type, lag and distance offset."""
    out = []
    for L in LOOPS:
        prof = L["prof"]
        m = prof["cycles"]
        npl = len(L["platoons"])
        for p, members in enumerate(L["platoons"]):
            start = round(p * m / npl) * CYCLE         # platoons spread as evenly as whole cycles allow
            G = [0.0]
            for j in range(1, len(members)):
                G.append(G[-1] + CAR_TYPES[members[j - 1]]["len"] + REST_GAP)
            for j, ty in enumerate(members):
                out.append(dict(loop=L["id"], platoon=p, member=j, type=ty, delay=start + j * FOLLOW_LAG,
                                back=G[j], len=CAR_TYPES[ty]["len"], wid=CAR_TYPES[ty]["wid"]))
    return out


def path_point(L, s):
    prof, path = L["prof"], L["path"]
    k = int((s % prof["L"]) / path["ds"]) % path["n"]
    kk = prof["order"][k]
    return path["xs"][kk], path["ys"][kk]


def tractrix(L, wheelbase):
    """Rear-axle points for a front axle running the lane line (a kinematic bicycle: the rear
    axle is pulled toward the front axle at a fixed wheelbase). It depends only on the path, so
    it is a table by path sample, computed once (the client builds the same table on load)."""
    key = round(wheelbase, 2)
    cache = L.setdefault("tractrix", {})
    if key in cache:
        return cache[key]
    path, order = L["path"], L["prof"]["order"]
    n = path["n"]
    xs = [path["xs"][k] for k in order]
    ys = [path["ys"][k] for k in order]
    rx, ry = xs[0] - wheelbase * math.cos(path["hd"][order[0]]), ys[0] - wheelbase * math.sin(path["hd"][order[0]])
    out = [None] * n
    for lap in range(2):
        for i in range(n):
            dx, dy = xs[i] - rx, ys[i] - ry
            d = math.hypot(dx, dy)
            rx, ry = xs[i] - dx / d * wheelbase, ys[i] - dy / d * wheelbase
            if lap:
                out[i] = (rx, ry)
    cache[key] = out
    return out


def car_state(L, car, t):
    """The front axle rides the lane line OVERHANG[0] behind the front (s); the rear axle
    trails it on the tractrix; the body lies along the axles. Returns s, front point, heading."""
    s = S_at(L["prof"], t - car["delay"]) - car["back"]
    ln = car["len"]
    of = OVERHANG[0] * ln
    wb = ln * (1 - OVERHANG[0] - OVERHANG[1])
    ax, ay = path_point(L, s - of)
    k = int(((s - of) % L["prof"]["L"]) / L["path"]["ds"]) % L["path"]["n"]
    bx, by = tractrix(L, wb)[k]
    h = math.atan2(ay - by, ax - bx)
    return s, ax + math.cos(h) * of, ay + math.sin(h) * of, h


# --- traffic kit (step C): the smooth pose, the export, the kit's check and the model samples ------
def car_pose(L, car, t):
    """car_state between path samples: the front axle and its tractrix point are interpolated
    linearly between samples k and k + 1, so the pose moves smoothly. CarModel.luau's pose()."""
    s = S_at(L["prof"], t - car["delay"]) - car["back"]
    ln = car["len"]
    of = OVERHANG[0] * ln
    wb = ln * (1 - OVERHANG[0] - OVERHANG[1])
    path, order, n = L["path"], L["prof"]["order"], L["path"]["n"]
    u = ((s - of) % L["prof"]["L"]) / path["ds"]
    k = int(u)
    f = u - k
    k %= n
    k1 = (k + 1) % n
    ax = path["xs"][order[k]] + (path["xs"][order[k1]] - path["xs"][order[k]]) * f
    ay = path["ys"][order[k]] + (path["ys"][order[k1]] - path["ys"][order[k]]) * f
    tr = tractrix(L, wb)
    bx = tr[k][0] + (tr[k1][0] - tr[k][0]) * f
    by = tr[k][1] + (tr[k1][1] - tr[k][1]) * f
    h = math.atan2(ay - by, ax - bx)
    return s, ax + math.cos(h) * of, ay + math.sin(h) * of, h


def car_colours():
    out, i = [], 0
    for c in cars():
        if c["type"] in FLEET_TYPES:
            out.append(CAR_COLOURS[0])
        else:
            out.append(CAR_COLOURS[i % len(CAR_COLOURS)])
            i += 1
    return out


def traffic_export():
    return dict(
        loops={L["id"]: dict(n=L["path"]["n"], k0=L["prof"]["k0"]) for L in LOOPS},
        colours=car_colours(),
        kit=CAR_KIT,
        shapes={k: {f: (list(v) if isinstance(v, tuple) else
                        [list(r) for r in v] if f == "rows" else v)
                    for f, v in sh.items() if f != "why"} for k, sh in CAR_SHAPES.items()},
        car_range=CAR_RANGE, signal_range=SIGNAL_RANGE, flash_hz=FLASH_HZ, chunk=CAR_CHUNK, lamp_tag=LAMP_TAG,
    )


def check_car_kit():
    """Each car type's pieces fit: wheels in their arches, the arches under the belt, the glass
    on the body, seats and dash inside the canopy clear of its faces, seams off the arches."""
    print("\n7. car kit (step C)")
    K = CAR_KIT
    bad = []
    for ty, sh in CAR_SHAPES.items():
        T = CAR_TYPES[ty]
        ln, H = T["len"], T["h"]
        xf, xr = ln / 2 - OVERHANG[0] * ln, -ln / 2 + OVERHANG[1] * ln
        r, a = sh["r"], sh["r"] + K["arch_gap"]
        arch_top = 2 * r + K["arch_gap"]
        g0, g1 = sh["glass"]
        top = H - K["roof"]
        if not (sh["clear"] < r and arch_top + K["light_h"] <= sh["belt"] < top):
            bad.append(f"{ty}: clear < r, a light bar under the belt, the belt under the roof")
        if not (xr - a > -ln / 2 and xr + a < xf - a and xf + a < ln / 2):
            bad.append(f"{ty}: the arches inside the body with a block between them")
        if not (g1 + sh["ws"] <= ln / 2 - sh["nose"] + 1e-9):
            bad.append(f"{ty}: the windscreen ends on the body (before the nose)")
        if not (g1 + K["cam_l"] <= ln / 2 - sh["nose"] + 1e-9):
            bad.append(f"{ty}: the camera pods sit on the body's shoulder")
        if sh["rs"] and not (g0 - sh["rs"] >= -ln / 2 + sh["tail"] - 1e-9):
            bad.append(f"{ty}: the rear glass ends on the body (behind the tail)")
        if not sh["rs"] and sh["tail"]:
            bad.append(f"{ty}: a box behind the canopy runs to a square tail")
        lo = g0 + K["inset"]
        hi = g1 - K["inset"] - (K["dash_d"] if sh["dash"] else 0)
        for x, _ in sh["rows"]:
            if not (lo <= x - K["seat_d"] / 2 and x + K["seat_d"] / 2 <= hi):
                bad.append(f"{ty}: a seat row at {x} inside the canopy, clear of the dash")
        if sh["belt"] - K["seat_drop"] + K["back_h"] >= top:
            bad.append(f"{ty}: the seat backs under the roof")
        for x in sh["seams"]:
            if not (-ln / 2 + sh["tail"] < x < ln / 2 - sh["nose"] + 1e-9) or abs(x - xf) < a or abs(x - xr) < a:
                bad.append(f"{ty}: the seam at {x} on the body side, off the arches")
        if sh["board"] and K["board_h"] + K["dash_h"] >= top - sh["belt"]:
            bad.append(f"{ty}: the board over the dash")
    for b in bad:
        print("    " + b)
    return report(not bad, "every car type's wheels, arches, glass, seats and seams fit its body")


def car_samples():
    """(car, t) pairs for studio/context/tests/carmodel.luau: CARS index (1-based), t, the discrete
    car_state front point and heading, and the smooth car_pose ones."""
    CARS = cars()
    LB = {L["id"]: L for L in LOOPS}
    picks = [(1, 0.0), (2, 37.3), (1, 61.25), (3, 123.45), (4, 480.2), (6, 1000.7), (9, -50.3),
             (12, 333.3), (15, 777.7), (20, 12.5), (22, 1440.0), (26, 95.0), (29, 250.5),
             (30, 3.4), (31, 47.0), (32, 183.2), (33, 600.6), (36, 1234.5), (38, 89.9), (40, 3.3),
             (5, 1761800000.25), (27, 1761812345.678), (34, 1761899999.9)]
    rows = []
    for i, t in picks:
        c = CARS[i - 1]
        L = LB[c["loop"]]
        _, x, y, h = car_state(L, c, t)
        _, sx, sy, sh = car_pose(L, c, t)
        rows.append(f"\t{{ car = {i}, t = {t!r}, x = {x:.4f}, y = {y:.4f}, h = {h:.5f}, "
                    f"sx = {sx:.4f}, sy = {sy:.4f}, sh = {sh:.5f} }}, -- {c['loop']} {c['type']}")
    return rows


# ======================================================================================
# checks
# ======================================================================================
def poly_obb(x, y, h, ln, wd):
    c, s = math.cos(h), math.sin(h)
    pts = []
    for a, b in ((0, wd / 2), (0, -wd / 2), (-ln, -wd / 2), (-ln, wd / 2)):   # front at (x, y)
        pts.append((x + a * c - b * s, y + a * s + b * c))
    return pts


def seg_dist(p, a, b):
    dx, dy = b[0] - a[0], b[1] - a[1]
    L2 = dx * dx + dy * dy
    t = 0 if L2 == 0 else max(0, min(1, ((p[0] - a[0]) * dx + (p[1] - a[1]) * dy) / L2))
    return math.hypot(p[0] - a[0] - t * dx, p[1] - a[1] - t * dy)


def poly_inside(p, poly):
    sgn = 0
    for i in range(4):
        a, b = poly[i], poly[(i + 1) % 4]
        cr = (b[0] - a[0]) * (p[1] - a[1]) - (b[1] - a[1]) * (p[0] - a[0])
        if cr != 0:
            if sgn == 0:
                sgn = 1 if cr > 0 else -1
            elif (cr > 0) != (sgn > 0):
                return False
    return True


def poly_dist(P, Q):
    if any(poly_inside(p, Q) for p in P) or any(poly_inside(q, P) for q in Q):
        return 0.0
    return min(min(seg_dist(p, Q[i], Q[(i + 1) % 4]) for p in P for i in range(4)),
               min(seg_dist(q, P[i], P[(i + 1) % 4]) for q in Q for i in range(4)))


def report(ok, label):
    print(f"  {'PASS' if ok else 'FAIL'}  {label}")
    return ok


def check_footprints(bld, walks):
    print("\n1. tower footprints (nothing over a tower but its own lobby or deck link)")
    towers = tower_rects()
    roads = roadways()
    ok = True
    items = [("street " + k, r) for k, r in roads.items()]
    items += [("building " + b["tag"], b["rect"]) for b in bld]
    items += [("deck " + n, r) for n, r, _ in DECK] + [("stair " + st[0], st[1]) for st in STAIRS]
    items += [(n, r) for n, r, lv, k in walks]
    items += [("median", r) for r in medians()]
    # a near tower's own forecourt runs from its street face (lobby_point) out across its footprint's margin
    # a deck link runs across its own tower's footprint margin to the tower's face (deck_links)
    links = {"deck " + n: [t for t, _ in deck_links(r)] for n, r, _ in DECK}
    bad = [(n, t) for n, r in items for t, tr in towers.items()
           if overlaps(r, tr) and n != "forecourt " + t and t not in links.get(n, [])]
    for n, t in bad[:8]:
        print(f"    overlap: {n} on {t}")
    ok &= report(not bad, f"{len(items)} pieces against {len(towers)} tower footprints (mid towers included)")
    links = {}
    for n, r, _ in DECK:
        for t, tr in towers.items():
            if t != "Dalbit" and rect_point_dist(tr, (r[0] + r[2]) / 2, (r[1] + r[3]) / 2) < 1e9 and \
                    inter(grow(r, 0.01), tr)[2] >= inter(grow(r, 0.01), tr)[0] and \
                    inter(grow(r, 0.01), tr)[3] >= inter(grow(r, 0.01), tr)[1]:
                links.setdefault(t, []).append(n)
    miss = [t for t in NEAR if t not in links]
    ok &= report(not miss, "every near tower has a deck link to its base at +%d: %s" %
                 (DECK_Z, ", ".join(f"{t} ({'/'.join(links.get(t, ['none']))})" for t in NEAR)))
    return ok


def check_setbacks():
    print(f"\n2. tower setbacks (min {SETBACK} from every curb)")
    ok = True
    curbs = []
    for s in STREETS:
        r = street_at(s, 0)
        curbs.append((s["id"], r))
    print("    tower      N      S      E      W   (curb gap per face)")
    for name, tr in list(tower_rects().items()):
        gaps = {}
        for f in "NSEW":
            g = math.inf
            for sid, r in curbs:
                if f == "N" and r[1] >= tr[3] and r[0] < tr[2] and r[2] > tr[0]:
                    g = min(g, r[1] - tr[3])
                if f == "S" and r[3] <= tr[1] and r[0] < tr[2] and r[2] > tr[0]:
                    g = min(g, tr[1] - r[3])
                if f == "E" and r[0] >= tr[2] and r[1] < tr[3] and r[3] > tr[1]:
                    g = min(g, r[0] - tr[2])
                if f == "W" and r[2] <= tr[0] and r[1] < tr[3] and r[3] > tr[1]:
                    g = min(g, tr[0] - r[2])
            gaps[f] = g
        near = name in NEAR or name == "Dalbit"
        good = all(g >= SETBACK for g in gaps.values()) if near else all(g >= SETBACK for g in gaps.values() if g < 300)
        print("    %-8s " % name + " ".join("%6s" % ("-" if g == math.inf else f"{g:.0f}") for g in gaps.values()) +
              ("" if near else "   (beyond the ring: only curbs nearer than 300)"))
        ok &= good
    return report(ok, "every tower's nearest curb on each face is at least %d away" % SETBACK)


def walk_graph(bld):
    """Rectangle adjacency graph. Walkable rects minus obstacles (buildings at the same level,
    stair bodies at street level, the pool, the shelter, the market stalls); two pieces of one
    level connect when their shared edge or overlap is at least the wider of their two minimum
    widths; a stair joins its two levels where its landings overlap a piece by its width."""
    walks = walkways()
    obst = {lv: [] for lv in LEVELS}
    for b in bld:
        obst[b["level"]].append(b["rect"])
    obst["street"] += [st[1] for st in STAIRS if LEVELS[st[3]] == 0] + [POOL, SHELTER]
    obst["street"] += [SUNKEN]
    obst["sunken"] += STALLS
    pieces = []
    for name, r, lv, kind in walks:
        cut = [o for o in obst[lv] if not (kind == "sunken" and o == SUNKEN)]
        for p in subtract_max(r, cut):
            if narrow(p) >= MIN_WIDTH[kind] - 1e-6:
                pieces.append(dict(name=name, r=p, lv=lv, kind=kind))
    n = len(pieces)
    adj = [[] for _ in range(n)]
    for i in range(n):
        for j in range(i + 1, n):
            a, b = pieces[i], pieces[j]
            if a["lv"] != b["lv"]:
                continue
            I = inter(a["r"], b["r"])
            ox, oy = I[2] - I[0], I[3] - I[1]
            if ox < -1e-6 or oy < -1e-6:
                continue
            door = max(ox, oy)
            if door >= max(MIN_WIDTH[a["kind"]], MIN_WIDTH[b["kind"]]) - 1e-6:
                adj[i].append(j)
                adj[j].append(i)
    stairs = []
    for st in STAIRS:
        k = len(pieces)
        pieces.append(dict(name="stair " + st[0], r=st[1], lv="stair", kind="stair"))
        adj.append([])
        for which, lv in (("low", st[3]), ("high", st[4])):
            land = stair_landing(st, which)
            for i, p in enumerate(pieces[:-1]):
                if p["lv"] != lv:
                    continue
                I = inter(land, p["r"])
                if I[2] - I[0] >= MIN_WIDTH["stair"] - 1e-6 or I[3] - I[1] >= MIN_WIDTH["stair"] - 1e-6:
                    if I[2] - I[0] >= -1e-6 and I[3] - I[1] >= -1e-6:
                        adj[k].append(i)
                        adj[i].append(k)
        stairs.append(k)
    return pieces, adj


def check_walk(bld):
    print("\n3. walkability (rectangle adjacency graph, breadth-first from Dalbit's G lobby)")
    pieces, adj = walk_graph(bld)
    ok = True
    narrow_bad = [(nm, r) for nm, r, lv, k in walkways() if narrow(r) < MIN_WIDTH[k] - 1e-6]
    narrow_bad += [("stair " + st[0], st[1]) for st in STAIRS if narrow(st[1]) < MIN_WIDTH["stair"]]
    for nm, r in narrow_bad[:6]:
        print(f"    too narrow: {nm} {r}")
    ok &= report(not narrow_bad, "minimum widths: sidewalks 8, alleys 12, decks, bridges and stairs 12")
    runs = [st for st in STAIRS if abs((st[1][2] - st[1][0]) if st[2] in "EW" else (st[1][3] - st[1][1]))
            != abs(LEVELS[st[4]] - LEVELS[st[3]]) * TREAD]
    ok &= report(not runs, f"every stair's run is its rise x {TREAD} (one-stud risers)" +
                 ("" if not runs else ": " + ", ".join(s[0] for s in runs)))

    def touching(lv, x, y, tol=1.0):
        return [i for i, p in enumerate(pieces) if p["lv"] == lv and rect_point_dist(p["r"], x, y) <= tol]

    start = touching("street", *lobby_point("Dalbit"))
    seen = set(start)
    q = list(start)
    while q:
        i = q.pop()
        for j in adj[i]:
            if j not in seen:
                seen.add(j)
                q.append(j)
    targets = [("Dalbit G lobby", "street", lobby_point("Dalbit"))]
    targets += [(f"{t} lobby", "street", lobby_point(t)) for t in NEAR]
    targets += [("transit stop", "street", ((SHELTER[0] + SHELTER[2]) / 2, SHELTER[1] - 3))]
    targets += [("sunken market", "sunken", ((SUNKEN[0] + SUNKEN[2]) / 2, -110))]
    for n, r, _ in DECK:
        targets.append((f"deck {n}", "deck", ((r[0] + r[2]) / 2, (r[1] + r[3]) / 2)))
    for b in bld:
        if b.get("shop"):
            targets.append((f"shop door: {b['shop']['kind']}", b["level"], b["shop"]["door"]))
    bad = [t for t in targets if not any(i in seen for i in touching(t[1], *t[2], tol=1.5))]
    for t in bad:
        print(f"    UNREACHABLE {t[0]} at {t[2]} ({t[1]})")
    print(f"    {len(pieces)} walkable pieces, {sum(len(a) for a in adj) // 2} joins, {len(seen)} reached")
    ok &= report(not bad, f"one network reaches all {len(targets)} targets (lobbies, transit stop, market, every deck span, shop doors)")
    return ok, pieces, seen


def check_traffic(verbose=True):
    print("\n4. traffic (deterministic loops, one signal schedule)")
    ok = True
    print(f"    cycle {CYCLE} s: " + ", ".join(f"{n} green {g} amber {a} all-red {r}" if n != "P" else
                                              f"P walk {g} flash {a} all-red {r}" for n, g, a, r in PHASES))
    lcm = 1
    print("    loop      length  lap(s) cycles cruise  cars  stops/lap  lap-end red")
    for L in LOOPS:
        prof = L["prof"]
        lcm = lcm * prof["cycles"] // math.gcd(lcm, prof["cycles"])
        reds = sum(1 for e in prof["events"] if e[0] == "red")
        ncar = sum(len(p) for p in L["platoons"])
        print(f"    {L['id']:9} {prof['L']:7.0f} {prof['T']:6.0f} {prof['cycles']:5d}  {prof['cruise']:5.0f} {ncar:5d}"
              f"  {reds:6d}      {'yes' if prof['lap_end_red'] else 'NO (waits at a green)'}"
              f"{'' if prof['cycles'] in ALLOWED_CYCLES else '   (cycles outside ALLOWED_CYCLES)'}")
        ok &= abs(prof["T"] - prof["cycles"] * CYCLE) < 1e-6
        closes = math.dist((L["path"]["xs"][0], L["path"]["ys"][0]), (L["path"]["xs"][-1], L["path"]["ys"][-1])) < 2
        ok &= closes
    ok &= report(True, "every loop closes and its lap is a whole number of cycles")
    allred = all(L["prof"]["lap_end_red"] for L in LOOPS)
    ok &= report(allred, "every leader reaches its lap-end line on red (it never waits at a green)")
    P = CYCLE * lcm
    CARS = cars()
    print(f"    {len(CARS)} cars; schedule period = cycle x lcm(cycles) = {P} s")
    ok &= report(len(CARS) == CAR_SLOTS, f"{CAR_SLOTS} car slots (the user's Q4)")

    # lane ownership: no two loops share a lane outside the node zones
    zones = [grow(nd["box"], APPROACH) for nd in NODES.values()]
    grid = {}
    for L in LOOPS:
        p = L["path"]
        for k in range(0, p["n"], 4):
            x, y = p["xs"][k], p["ys"][k]
            if any(contains(z, x, y) for z in zones):
                continue
            grid.setdefault((int(x // 16), int(y // 16)), []).append((L["id"], x, y))
    shared = set()
    for (gx, gy), pts in grid.items():
        near = [q for dx in (-1, 0, 1) for dy in (-1, 0, 1) for q in grid.get((gx + dx, gy + dy), [])]
        for a in pts:
            for b in near:
                if a[0] < b[0] and math.hypot(a[1] - b[1], a[2] - b[2]) < LANE * 0.75:
                    shared.add((a[0], b[0], round(a[1]), round(a[2])))
    for s in list(shared)[:6]:
        print(f"    shared lane: {s}")
    ok &= report(not shared, "lane ownership: no two loops share a lane between nodes")

    # conflicts inside nodes: paths that cross or pass closer than a car width must differ in phase
    conflicts = []
    moves = {}
    for L in LOOPS:
        p = L["path"]
        w = max(CAR_TYPES[c]["wid"] for pl in L["platoons"] for c in pl)
        for ps in p["passes"]:
            k, kk = ps["k_in"], ps["k_out"]
            idx = [(k + i) % p["n"] for i in range(((kk - k) % p["n"]) + 1)]
            moves.setdefault(ps["node"], []).append((L["id"], ps["phase"] if ps["signal"] else "-", ps["move"],
                                                     [(p["xs"][i], p["ys"][i]) for i in idx[::2]], w))
    for node, ms in moves.items():
        box = grow(NODES[node]["box"], CW_GAP + CW)
        for i in range(len(ms)):
            for j in range(i + 1, len(ms)):
                a, b = ms[i], ms[j]
                if a[0] == b[0]:
                    continue
                pa = [q for q in a[3] if contains(box, *q)]
                pb = [q for q in b[3] if contains(box, *q)]
                if not pa or not pb:
                    continue
                d = min(math.dist(u, v) for u in pa for v in pb)
                if d < (a[4] + b[4]) / 2 + 1 and (a[1] == b[1]):
                    conflicts.append((node, a[0], a[2], b[0], b[2], a[1], round(d, 1)))
    for c in conflicts[:6]:
        print(f"    conflict: {c}")
    nmov = sum(len(v) for v in moves.values())
    ok &= report(not conflicts, f"{nmov} movements in {len(moves)} nodes: crossing or touching movements are never green together")
    ped = [m for ms in moves.values() for m in ms if m[1] == "P"]
    ok &= report(not ped, "no car movement is green in the pedestrian phase")

    # roadway: every car type's body corners (front axle on the lane, rear on the tractrix) stay
    # off every block, edge strip and median (blocks with curb fillets); the body depends on s only
    blocks = [b["rect"] for b in BLOCKS] + list(edge_strips().values())
    solid = [(r, FILLET) for r in blocks] + [(r, 2) for r in medians()]
    reach = cull.rect_table([grow(r, 1) for r, _ in solid])     # a corner inside one of these is measured to it
    off = []
    worst_all = 0.0
    for L in LOOPS:
        for ty in sorted({c for pl in L["platoons"] for c in pl}):
            car = dict(delay=0, back=0, len=CAR_TYPES[ty]["len"], wid=CAR_TYPES[ty]["wid"])
            prof = L["prof"]
            worst = math.inf
            pxs, pys = [], []
            for k in range(0, L["path"]["n"], 3):
                s0 = k * L["path"]["ds"]
                ln = car["len"]
                of = OVERHANG[0] * ln
                ax, ay = path_point(L, s0 - of)
                kk = int(((s0 - of) % prof["L"]) / L["path"]["ds"]) % L["path"]["n"]
                bx, by = tractrix(L, ln * (1 - OVERHANG[0] - OVERHANG[1]))[kk]
                h = math.atan2(ay - by, ax - bx)
                for px, py in poly_obb(ax + math.cos(h) * of, ay + math.sin(h) * of, h, ln, car["wid"]):
                    if abs(px) > 5000:
                        continue
                    pxs.append(px)
                    pys.append(py)
            for q, j in cull.inside_pairs(pxs, pys, reach):
                worst = min(worst, rounded_sdf(solid[j][0], pxs[q], pys[q], solid[j][1]))
            if worst < -APRON:
                off.append((L["id"], ty, round(-worst, 1)))
            worst_all = min(worst_all, worst)
    for o in off:
        print(f"    body over a curb: {o[0]} {o[1]} by {o[2]}")
    ok &= report(not off, f"every car body stays on the roadway through every turn (curb fillets r {FILLET}; "
                 f"deepest {-worst_all:.1f} onto a {APRON}-stud flush corner apron)")

    # signal compliance per car and node passage
    viol = []
    spill = []
    for L in LOOPS:
        prof, path = L["prof"], L["path"]
        for car in [c for c in CARS if c["loop"] == L["id"]]:
            for st in prof["stops"]:
                s_in = st["i"] * path["ds"]
                s_clr = st["j"] * path["ds"]
                for lap in range(2):
                    base = lap * prof["L"]
                    t_in = S_inv(prof, base + s_in + car["back"] + 0.05) + car["delay"]
                    t_out = S_inv(prof, base + s_clr + car["back"] + car["len"]) + car["delay"]
                    if s_clr < s_in:
                        t_out = S_inv(prof, base + prof["L"] + s_clr + car["back"] + car["len"]) + car["delay"]
                    nd = NODES[st["node"]]
                    g0 = phase_window(st["phase"], t_in - 1e-6, nd["offset"])
                    ph = PH[st["phase"]]
                    good = (t_in >= g0 + 0 and t_in <= g0 + (ph["green_end"] - ph["start"]) + AMBER_ENTRY
                            and t_out <= g0 + (ph["end"] - ph["start"]) + 1e-6)
                    if not good:
                        viol.append((L["id"], car["platoon"], car["member"], st["node"], round(t_in % CYCLE, 1),
                                     round(t_out % CYCLE, 1)))
            # queue spillback: a stopped car's tail stays out of the previous node's zone
        stopped_at = {e[1] for e in prof["events"] if e[0] == "red"} | {prof["stops"][0]["node"]}
        for st in prof["stops"]:
            ks = st["i"]
            prev = [q for q in prof["stops"] if q["i"] < ks]
            if prev and st["node"] in stopped_at:
                lastj = prev[-1]["j"]
                for pl in L["platoons"]:
                    G = [0.0]
                    for j in range(1, len(pl)):
                        G.append(G[-1] + CAR_TYPES[pl[j - 1]]["len"] + REST_GAP)
                    tail = ks * path["ds"] - G[-1] - CAR_TYPES[pl[-1]]["len"]
                    if tail < lastj * path["ds"]:
                        spill.append((L["id"], st["node"]))
    for v in viol[:8]:
        print(f"    signal violation: {v}")
    ok &= report(not viol, "every car enters on green (or within %.0f s of amber) and clears before the next phase" % AMBER_ENTRY)
    ok &= report(not spill, "a stopped platoon's tail never reaches back into the previous node" +
                 ("" if not spill else f": {sorted(set(spill))}"))

    # sampled gaps over the whole period
    dt = 0.2
    min_lane, min_side = math.inf, math.inf
    where_lane = where_side = None
    byloop = {}
    for c in CARS:
        byloop.setdefault(c["loop"], []).append(c)
    LB = {L["id"]: L for L in LOOPS}
    steps = int(P / dt)
    poses = []                    # every step's states, in the order the pair search below walks them
    for step in range(steps):
        t = step * dt
        states = []
        poses.append(states)
        for lid, cs in byloop.items():
            L = LB[lid]
            Lp = L["prof"]["L"]
            ss = []
            for c in cs:
                s, x, y, h = car_state(L, c, t)
                ss.append((s % Lp, c))
                states.append((x, y, h, c))
            ss.sort(key=lambda q: q[0])
            for i in range(len(ss)):
                ahead = ss[(i + 1) % len(ss)]
                if len(ss) == 1:
                    break
                gap = (ahead[0] - ahead[1]["len"] - ss[i][0]) % Lp
                if gap < min_lane:
                    min_lane, where_lane = gap, (lid, round(t, 1))
    # body gaps between loops: the pairs of cars of different loops within PAIR_REACH both ways, step by step, each
    # measured unless its bodies' boxes already stand further apart than the tightest gap so far
    for step, i, j in cull.near_pairs([[q[0] for q in st] for st in poses], [[q[1] for q in st] for st in poses],
                                      [q[3]["loop"] for q in poses[0]], PAIR_REACH):
        xi, yi, hi, ci = poses[step][i]
        xj, yj, hj, cj = poses[step][j]
        pi, pj = poly_obb(xi, yi, hi, ci["len"], ci["wid"]), poly_obb(xj, yj, hj, cj["len"], cj["wid"])
        if cull.box_gap(pi, pj) > min_side + cull.SLACK:
            continue
        d = poly_dist(pi, pj)
        if d < min_side:
            min_side, where_side = d, (ci["loop"], cj["loop"], round(step * dt, 1))
    print(f"    sampled every {dt} s over {P} s: tightest bumper gap in a lane {min_lane:.1f} at {where_lane}; "
          f"tightest body gap between loops {min_side:.1f} at {where_side}")
    ok &= report(min_lane >= MIN_GAP, f"bumper gap in a lane at least {MIN_GAP}")
    ok &= report(min_side >= MIN_SIDE, f"body gap between cars of different loops at least {MIN_SIDE} (adjacent lanes)")
    return ok


def check_clearance():
    print(f"\n5. clearances (bus {BUS_H} + margin {CLEAR_MARGIN} = {BUS_H + CLEAR_MARGIN} under decks and bridges)")
    ok = True
    roads = roadways()
    under = DECK_Z - DECK_DEPTH
    over = [(n, k) for n, r, _ in DECK for k, rr in roads.items() if overlaps(r, rr)]
    ok &= report(under >= BUS_H + CLEAR_MARGIN, f"deck underside +{under} over {len(over)} street crossings "
                 f"({', '.join(sorted(set(n for n, _ in over)))})")
    boxes = [(n, nd["id"]) for n, r, _ in DECK for nd in NODES.values()
             if any(overlaps(r, q) for q in [nd["box"]] + [c for _, c, _ in crosswalks(nd)])]
    ok &= report(not boxes, "no deck or bridge spans a node or its crosswalks (signal mast arms)" +
                 ("" if not boxes else f": {boxes}"))
    ok &= report(CANOPY_Z - 2 >= BUS_H + CLEAR_MARGIN or not any(overlaps(CANOPY, r) for r in roads.values()),
                 "the lobby canopy stays over the plaza")
    return ok


def ped_routes():
    """Walking routes: closed loops of (x, y, level), the laid-out routes (laid_routes) with their legs centred
    between obstacles (centre_routes; the moves are in _WALK["moved"]). Each carries WALKERS_PER_ROUTE walkers
    (WALKERS in all). At a crossing waypoint pair the walker waits at the curb for the P walk and only starts while
    walk + flash left >= crossing length / WALK_SPEED."""
    if "routes" not in _WALK:
        _WALK["routes"] = laid_routes()           # what g_all and the walkable pieces see while this is worked out
        bld = buildings()
        pieces = walk_graph(bld)[0]
        _WALK["routes"], _WALK["moved"] = centre_routes(_WALK["routes"], walk_obstacles(bld, g_all(bld)), pieces)
    return _WALK["routes"]


def laid_routes():
    """The routes as laid out: waypoints on the sidewalk centre lines, the crosswalks and the decks; goals at a
    tower face stand WALK_ROOM off it."""
    s, d, k = "street", "deck", "sunken"
    A = LOBBY_AXIS
    def cw(node, leg):
        """Centre line of a node's crosswalk on a leg (y for N/S legs, x for E/W legs)."""
        r = [q for l, q, _ in crosswalks(NODES[node]) if l == leg][0]
        return (r[1] + r[3]) / 2 if leg in "NS" else (r[0] + r[2]) / 2

    bvn, bvs = BVN - 8, curb("BV", -1) - 8              # the boulevard's sidewalk centre lines
    nss = curb("NS", -1) - 6                             # Byeolbit-ro's south sidewalk
    nsn = curb("NS", +1) + 6
    wsw, wse = curb("WS", -1) - 4, curb("WS", +1) + 4    # Namu-gil's sidewalks
    avw, ave = curb("AV", -1) - 7, curb("AV", +1) + 7    # Haneul-ro's sidewalks
    jgw, jge = curb("JG", -1) - 4, curb("JG", +1) + 4
    wee = curb("WE", +1) + 4
    avc = avw + 1 / 2                    # Haneul-ro's west walk past a Jade deck column, still clear of S-H1's escalator
    brn = [r for n, r, _ in DECK if n == "BR-north"][0]
    bnx = (brn[0] + brn[2]) / 2          # BR-north's centre line, where its column stands on Byeolbit-ro's south walk
    col = (bnx, brn[1] + G["col_in"])    # that column: the bridge's first stands col_in in from its end
    # the south walk's jog past it (from bnx - SPAN to bnx + SPAN): nearest the walk's line that keeps WALK_ROOM off it
    nsc = next(round(nss + k * SHIFT_STEP, 2) for k in range(1, 100)
               if seg_dist(col, (bnx - SPAN, nss), (bnx, nss + k * SHIFT_STEP)) - G["col_r"] >= WALK_ROOM)
    cWS, cAV, cJG = cw("BVxWS", "N"), cw("BVxAV", "N"), cw("BVxJG", "N")   # crossing the side streets
    cBV = cw("BVxWS", "W")                                                   # crossing the boulevard
    cNSWS, cNSAV = cw("NSxWS", "S"), cw("NSxAV", "E")
    ex, ey = lobby_point("E")
    bse, bsw = BR_SE_X + SPAN / 2, BR_SW_X - SPAN / 2        # the SE and SW bridges' centre lines
    jm, gm = JADE_Y + SPAN / 2, GUREUM_Y + SPAN / 2          # the Jade deck's and Gureum deck's centre lines
    jo = jm + SPAN / 4                                       # Ok alley: between the Jade deck's columns and its edge
    h6 = BR_SW_X + SPAN / 2                                  # on SOUTH, over H6, east of the SW bridge
    R = [
        ("Dalbit plaza and market", [(A, -WALK_ROOM, s), (A, -20, s), (170, -20, s), (170, -38, s), (170, -40, s),
                                     (170, -68, k), (170, -84, k), (218, -84, k), (218, -104, k), (218, -106, k),
                                     (218, -134, s), (218, -140, s), (A, -140, s), (A, -20, s)]),
        ("West blocks circuit", [(avc, bvn, s), (wse, bvn, s), (wse, cWS, s), (wsw, cWS, s), (wsw, bvn, s),
                                 (wee, bvn, s), (wee, nss, s), (wsw, nss, s), (wsw, cNSWS, s), (wse, cNSWS, s),
                                 (wse, nss, s), (bnx - SPAN, nss, s), (bnx, nsc, s), (bnx + SPAN, nss, s), (avc, nss, s)]),
        ("Deck south: SE and SW bases", [(269, -8, s), (269, -12, s), (269, -60, d), (251, -64, d), (251, -278, d),
                                         (bse, -278, d), (bse, DW("SE", "N") + WALK_ROOM, d), (bse, -278, d), (h6, -278, d),
                                         (bsw, -294, d), (bsw, DW("SW", "N") + WALK_ROOM, d), (bsw, -294, d), (h6, -278, d),
                                         (251, -278, d), (251, -64, d),
                                         (269, -60, d), (269, -12, s)]),
        ("Deck east: the Jade Pagoda", [(269, -8, s), (269, -12, s), (269, -60, d), (268, jm, d),
                                        (DW("E", "W") - WALK_ROOM, jm, d), (643, jm, d), (643, JADE_Y + SPAN, d),
                                        (643, JADE_Y + SPAN + RUN, s),
                                        (643, ey, s), (jge, ey, s), (jge, cJG, s), (jgw, cJG, s), (jgw, bvn, s),
                                        (ave, bvn, s), (ave, cAV, s), (avw, cAV, s), (avw, bvn, s), (A, bvn, s),
                                        (A, -6, s), (269, -6, s)]),
        ("Deck north: NW and NE-a", [(269, -8, s), (269, -12, s), (269, -60, d), (253, -60, d), (253, 470, d),
                                     (266, gm, d), (DW("NW", "E") + WALK_ROOM, gm, d), (266, gm, d), (266, 548, d),
                                     (DW("NE-a", "W") - WALK_ROOM, 548, d), (266, 548, d), (253, 470, d), (253, -60, d),
                                     (269, -60, d), (269, -12, s)]),
        ("Avenue-east circuit", [(490, 490, s), (490, nsn, s), (cNSAV, nsn, s), (cNSAV, nss, s), (ave, nss, s),
                                 (ave, jo, s), (jgw, jo, s), (jgw, nss, s), (cNSAV, nss, s), (cNSAV, nsn, s)]),
        ("Boulevard north", [(ex - WALK_ROOM, ey, s), (jge, ey, s), (jge, cJG, s), (jgw, cJG, s), (jgw, bvn, s),
                             (ave, bvn, s), (ave, cAV, s), (avw, cAV, s), (avw, bvn, s), (A, bvn, s), (avw, bvn, s),
                             (avw, cAV, s), (ave, cAV, s), (ave, bvn, s), (jgw, bvn, s), (jgw, cJG, s), (jge, cJG, s),
                             (jge, ey, s)]),
        ("Boulevard crossing: SW", [(-210, TF("SW", "N") + WALK_ROOM, s), (-210, bvs, s), (cBV, bvs, s), (cBV, bvn, s),
                                    (wsw, bvn, s), (wsw, cWS, s), (wse, cWS, s), (wse, bvn, s), (A, bvn, s),
                                    (wse, bvn, s), (wse, cWS, s), (wsw, cWS, s), (wsw, bvn, s), (cBV, bvn, s),
                                    (cBV, bvs, s), (-210, bvs, s)]),
    ]
    return R


WALK_SPEED = 6            # NPC walking pace, studs/s (1.8 m/s brisk)
WALKERS_PER_ROUTE = 4


def check_peds(pieces):
    print("\n3b. pedestrian routes")
    ok = True
    cws = [(nd["id"], leg, r, ln) for nd in NODES.values() if nd["signal"] for leg, r, ln in crosswalks(nd)]
    road = list(roadways().values())
    walk_t = PH["P"]["amber_end"] - PH["P"]["start"]
    bad, crossings = [], 0
    for name, pts in ped_routes():
        n = len(pts)
        for i in range(n):
            a, b = pts[i], pts[(i + 1) % n]
            L = math.dist(a[:2], b[:2])
            steps = max(1, int(L / 2))
            if a[2] != b[2]:
                st = [q for q in STAIRS if all(contains(q[1], a[0] + (b[0] - a[0]) * f, a[1] + (b[1] - a[1]) * f, 0.6)
                                               for f in (0.1, 0.5, 0.9))]
                if not st:
                    bad.append((name, a, b, "level change off a stair"))
                continue
            on_road = a[2] == "street" and any(contains(r, (a[0] + b[0]) / 2, (a[1] + b[1]) / 2) for r in road)
            for q in range(steps + 1):
                x = a[0] + (b[0] - a[0]) * q / steps
                y = a[1] + (b[1] - a[1]) * q / steps
                if not any(p["lv"] == a[2] and contains(p["r"], x, y, 0.6) for p in pieces) and \
                        not any(contains(st[1], x, y, 0.6) for st in STAIRS):
                    bad.append((name, (round(x), round(y)), a[2]))
                    break
            if on_road:
                cw = [c for c in cws if contains(c[2], (a[0] + b[0]) / 2, (a[1] + b[1]) / 2)]
                if not cw:
                    bad.append((name, a, b, "crosses a road off a crosswalk"))
                else:
                    crossings += 1
                    if cw[0][3] / WALK_SPEED > walk_t:
                        bad.append((name, cw[0][0], "crossing longer than walk + flash"))
    for b in bad[:8]:
        print(f"    {b}")
    longest = max(c[3] for c in cws)
    ok &= report(len(ped_routes()) * WALKERS_PER_ROUTE == WALKERS, f"{WALKERS} walkers (the user's Q4)")
    ok &= report(not bad, f"{len(ped_routes())} routes x {WALKERS_PER_ROUTE} walkers stay on walkable pieces, "
                 f"change level only on stairs, cross only on crosswalks ({crossings} crossings)")
    ok &= report(longest / WALK_SPEED <= walk_t, f"longest crosswalk {longest:.0f} takes {longest / WALK_SPEED:.1f} s "
                 f"at {WALK_SPEED} st/s, within walk + flash {walk_t} s")
    return ok


# ======================================================================================
# step A: the ground (studio/context/District.luau). Values, generated geometry and checks:
# the ground plates, the block slabs, curbs with their fillets and aprons, markings, the
# medians, signals, the deck's structure, stairs and escalators, the sunken market, the pool,
# the transit stop and the street furniture. Exported as GROUND. Studs; heights above the street.
# ======================================================================================
DETAIL_GROUND = dict(
    road_z=-0.5,              # asphalt top under the walking level (z 0): a 15 cm curb, stepped without a jump
    plate_t=0.05,             # plates laid on a surface (markings, bands, aprons, grates): flush to the eye
    ground_t=2,               # the ground plate under the asphalt
    reach=CP["FADE_GONE"],    # the ground runs on past the district to where the haze ends
    east_lawn=4 * DETAIL_PLACES["joint_step"],   # where a Seoul tower stands past the plate's east edge, the ground
                              # runs on east (g_plate_east) this much lawn past its setback: four of the house's tiles
    max_part=2048,            # Roblox's largest part dimension
    curb_w=0.6,               # 18 cm granite curb
    turns=6,                  # turns in each curb fillet: 15 degrees each, chords about 6 studs
    apron=APRON,              # the plan's flush corner apron inside each fillet
    seed=SEED,                # the furniture's sizes and turns
    chunk=900,                # parts per chunk model at most (the brief's "about 1,000")
    fz=4,                     # the sidewalk's furniture band, from the curb face (the plan's furniture stands 3 in)
    drain=dict(l=3, w=0.6, step=48),   # gutter grate strips: 0.9 m long, a curb's width, one per 48 of curb
    line_w=0.5,               # 15 cm lane line
    dash=10, gap=16,          # Korean urban lane line: 3 m painted, 5 m gap
    centre_gap=0.5,           # the double yellow centre line's gap (streets of two lanes a way or more)
    bar_w=1.5, bar_pitch=3,   # crosswalk bars 45 cm wide with 45 cm gaps
    stop_w=1.5,               # 45 cm stop line
    median_shrub=12,          # median planting: a shrub block every 12,
    median_tree=3,            # and every third of them a tree
    shrub=dict(w=4, h=2),     # median shrub block footprint across the median's soil and height
    # deck and bridges at DECK_Z
    slab_t=1.5,               # deck slab; the rest of DECK_DEPTH is the beams under it
    beam_w=1.5,               # edge and cross beams
    col_r=1.5,                # 0.9 m round columns
    cap=dict(h=1, grow=0.5),  # column capital under the beams: this tall, this much wider than the shaft
    col_pitch=32,             # columns along a span at most this far apart (the plan's estimate)
    col_in=4,                 # on a wide deck the two column rows stand this far in from its long edges
    one_row=20,               # decks up to this wide stand on one row of columns on their centre line
    col_clear=1,              # a column keeps this clear of roads, crosswalks, stairs and lots
    span_max=100,             # longest free span: a steel box girder over the boulevard (86 curb to curb)
    guard_h=4,                # 1.2 m glass guard to the rail's top
    glass_t=0.3,
    shoe=dict(w=0.6, h=0.5),  # the stainless shoe the glass stands in
    rail=dict(w=0.5, h=0.3),  # the brass top rail on the glass
    nosing=0.5,               # a stair tread's dark stone nosing strip
    esc=dict(w=5.5, slope=30, rise=2 / 3, land=3, bal_t=0.3, rail_w=0.4, skirt=0.5),  # escalator: 1.6 m wide,
                              # 30 degrees, 20 cm steps, flat landings at both ends; balustrade glass, handrail, skirt
    # signals (Korean practice: far-side heads on mast arms, one more on the pole; pedestrian heads at each crosswalk end)
    pole_r=0.5, pole_set=1.5, # signal pole radius; its face this far behind the curb face
    base=dict(r=0.9, h=1.5),  # the pole's footing collar
    head_z=BUS_H + CLEAR_MARGIN,   # the underside of a car head over the road: the bus clearance (5.1 m)
    head=dict(lamp=1, pitch=1.3, d=1, rim=0.15, back=0.1),   # 30 cm lamps at 39 cm pitch in a housing 1 deep
    pole_head_z=8,            # the pole-mounted car head's underside (2.4 m)
    ped=dict(z=6, lamp=1, w=1.4, d=0.8),       # pedestrian head: two lamps stacked, from 1.8 m
    arm_t=0.6,                # mast arm section
    blade=dict(l=8, h=1.6, t=0.2, pps=40, text=0.4),   # street-name blade under the arm: 2.4 m x 0.5 m;
                              # SurfaceGui pixels per stud; each line's text height as a share of the blade
    cabinet=dict(w=2, d=1.2, h=4),    # one signal controller cabinet per node
    # Dalbit's south side
    pool=dict(coping=1, water=0.3),   # pool coping width; the water's top this far under the plaza (on the ground plate)
    market=dict(wall=2, unit_wall=1, slab=2, stall_h=8, stall_post=0.4, counter_h=3, counter_d=2, roof_t=0.4),
                              # retaining and unit walls, floor slab; stall canopy height, posts, counter, canopy
    shelter=dict(h=10, roof_t=0.6, post=0.5, board=dict(w=4, h=6, t=0.3)),   # transit stop: 3 m roof, a route board
    # street furniture: where it stands (the pieces themselves are STREET's, StreetKit.luau)
    lamp=dict(h=14, step=40, edge_step=80),   # the head's underside 4.2 m up; one per 40 of sidewalk (half that on the
                              # outer edge strips)
    bench=dict(d=2),          # 60 cm seat depth (the transit shelter's seat)
    bin=dict(w=1.2),          # a bin's width: the shelter's bin stands two of them past its east end
    bollard=dict(r=0.6),      # an 80 cm stone bollard's radius: a pair at each crosswalk end, just behind the curb
    planter=dict(l=8, w=3),   # a forecourt planter's footprint: they flank each near tower's lobby
    rack=dict(l=8),           # a bike rack's length: one on each forecourt and at the transit shelter
)
G = DETAIL_GROUND
ROAD_Z = G["road_z"]
FILLET_CORE = FILLET - APRON          # the curb face's distance from the fillet centre, at the fillet's ends


def g_union(rects):
    """Union of rects by coordinate compression: xs, ys, and the set of covered cells (i, j)."""
    xs = sorted({v for r in rects for v in (r[0], r[2])})
    ys = sorted({v for r in rects for v in (r[1], r[3])})
    cells = set()
    for r in rects:
        for i in range(bisect.bisect_left(xs, r[0]), bisect.bisect_left(xs, r[2])):
            for j in range(bisect.bisect_left(ys, r[1]), bisect.bisect_left(ys, r[3])):
                cells.add((i, j))
    return xs, ys, cells


def g_cells_to_rects(xs, ys, cells):
    """Covered cells merged into non-overlapping rects (row runs, then equal runs stacked)."""
    runs = {}
    for j in range(len(ys) - 1):
        i = 0
        while i < len(xs) - 1:
            if (i, j) in cells:
                k = i
                while (k + 1, j) in cells:
                    k += 1
                runs[(i, k, j)] = True
                i = k + 1
            else:
                i += 1
    out = []
    used = set()
    for (i, k, j) in sorted(runs, key=lambda q: (q[2], q[0])):
        if (i, k, j) in used:
            continue
        j1 = j
        while (i, k, j1 + 1) in runs and (i, k, j1 + 1) not in used:
            j1 += 1
            used.add((i, k, j1))
        out.append((xs[i], ys[j], xs[k + 1], ys[j1 + 1]))
    return out


def g_union_rects(rects, cuts=()):
    xs, ys, cells = g_union(list(rects) + list(cuts))
    keep = set()
    for (i, j) in cells:
        cx, cy = (xs[i] + xs[i + 1]) / 2, (ys[j] + ys[j + 1]) / 2
        if any(contains(r, cx, cy, -1e-9) for r in rects) and not any(contains(c, cx, cy, -1e-9) for c in cuts):
            keep.add((i, j))
    return g_cells_to_rects(xs, ys, keep)


def g_outline(rects):
    """Outline loops of a union of rects, anticlockwise (inside on the left), as point lists."""
    xs, ys, cells = g_union(rects)
    edges = {}
    for (i, j) in cells:
        if (i, j - 1) not in cells:
            edges[(xs[i], ys[j])] = (xs[i + 1], ys[j])
        if (i + 1, j) not in cells:
            edges[(xs[i + 1], ys[j])] = (xs[i + 1], ys[j + 1])
        if (i, j + 1) not in cells:
            edges[(xs[i + 1], ys[j + 1])] = (xs[i], ys[j + 1])
        if (i - 1, j) not in cells:
            edges[(xs[i], ys[j + 1])] = (xs[i], ys[j])
    loops = []
    while edges:
        a = next(iter(edges))
        loop = [a]
        b = edges.pop(a)
        while b != a:
            loop.append(b)
            b = edges.pop(b)
        # drop collinear points
        pts = []
        n = len(loop)
        for k in range(n):
            p, q, r = loop[k - 1], loop[k], loop[(k + 1) % n]
            if (q[0] - p[0]) * (r[1] - q[1]) - (q[1] - p[1]) * (r[0] - q[0]) != 0:
                pts.append(q)
        loops.append(pts)
    return loops


def g_split_long(r, axis_max):
    """A rect split into equal pieces no longer than axis_max on either side."""
    nx = max(1, math.ceil((r[2] - r[0]) / axis_max))
    ny = max(1, math.ceil((r[3] - r[1]) / axis_max))
    w, h = (r[2] - r[0]) / nx, (r[3] - r[1]) / ny
    return [(r[0] + i * w, r[1] + j * h, r[0] + (i + 1) * w, r[1] + (j + 1) * h) for i in range(nx) for j in range(ny)]


# --- the pit: the sunken market and its wall units, cut through the ground ---------------
PIT = (min(u[0] for u in MARKET_UNITS), SUNKEN[1], max(u[2] for u in MARKET_UNITS), SUNKEN[3])


def g_pavilions():
    """Step B's street lobby pavilions (DETAIL_BUILDINGS lobby): w wide, proj deep off each near tower's lobby face."""
    L = DETAIL_BUILDINGS["lobby"]
    out = []
    for n in NEAR:
        x, y = lobby_point(n)
        w, p = L["w"], L["proj"]
        out.append(dict(N=(x - w / 2, y, x + w / 2, y + p), S=(x - w / 2, y - p, x + w / 2, y),
                        E=(x, y - w / 2, x + p, y + w / 2), W=(x - p, y - w / 2, x, y + w / 2))[LOBBY_FACE[n]])
    return out


def g_district_bounds():
    """The district's own extent (its blocks, edge strips and core roadways, without the Seoul site's extension,
    service road and walks), grown by an edge row."""
    rs = [b["rect"] for b in CORE_BLOCKS] + list(edge_strips().values())
    rs += [r for r in (core_roadway(s) for s in STREETS) if r is not None]
    r = (min(q[0] for q in rs), min(q[1] for q in rs), max(q[2] for q in rs), max(q[3] for q in rs))
    return grow(r, EDGE_DEPTH)


def g_plate_tiles():
    """The ground's tiling: the district's bounds grown to the haze, and its run east (g_plate_east), in plates no
    larger than a part may be."""
    east = g_plate_east()
    tiles = g_split_long(grow(g_district_bounds(), G["reach"]), G["max_part"])
    return tiles if east is None else tiles + g_split_long(east, G["max_part"])


def g_plate_east():
    """The ground's run east of the plate's east edge (the district's bounds grown by the haze reach), or None: under
    the Seoul tower whose footprint reaches furthest east, when it stands within SETBACK and east_lawn of that edge or
    past it; east to its footprint's east edge plus both, across its footprint's y range grown by both. The haze fade
    carries on beyond; the Seoul site's lawn and walks run on over it (seoul_landscape_base.Site)."""
    plate = grow(g_district_bounds(), G["reach"])
    towers = [f[FP_POINTS] for f in SITE[SEOUL["FOOTPRINTS_KEY"]] if f[FP_PART] == SEOUL["PART_TOWER"]]
    if not towers:
        return None
    pts = max(towers, key=lambda q: max(p[0] for p in q))
    reach = SETBACK + G["east_lawn"]
    x1 = max(p[0] for p in pts) + reach
    if x1 <= plate[2]:
        return None
    return (plate[2], min(p[1] for p in pts) - reach, x1, max(p[1] for p in pts) + reach)


def rect_of(d):
    return (d["x0"], d["y0"], d["x1"], d["y1"])


def site_plate_cuts():
    """The Seoul site's openings in the ground plates: its cuts (under the stadium and the towers) and its sections'
    openings, less any opening wholly inside a cut (the cut already leaves it open; s5 lists every named head)."""
    cuts = [rect_of(d) for d in SITE["PlateCuts"]]
    openings = [rect_of(d) for d in SITE["PlateOpenings"]]
    return cuts + [o for o in openings if not any(rect_within(o, c) for c in cuts)]


def rect_within(a, b):
    """True when rect a lies wholly inside rect b (both (x0, y0, x1, y1)), edges included."""
    return all(contains(b, x, y) for x, y in ((a[0], a[1]), (a[2], a[3])))


def g_plate_cuts():
    """What the ground plates leave open: the pit, the moon pool's basin and the Seoul site's (site_plate_cuts)."""
    return [PIT, POOL] + site_plate_cuts()


def g_ground_plates():
    """The ground under the asphalt: the plate tiles (g_plate_tiles) with g_plate_cuts cut out."""
    out = []
    for r in g_plate_tiles():
        cuts = [q for q in g_plate_cuts() if overlaps(r, q)]
        out += subtract(r, cuts) if cuts else [r]
    return out


# --- curbs and fillets ----------------------------------------------------------------
def g_corner_kind(x, y):
    """A slab outline's corner is a fillet when it is a corner of a node's box (a street corner)."""
    for nd in NODES.values():
        b = nd["box"]
        if any(abs(x - cx) < 1e-6 and abs(y - cy) < 1e-6 for cx in (b[0], b[2]) for cy in (b[1], b[3])):
            return nd
    return None


def g_fillet(X, Y, sx, sy):
    """One fillet at the slab corner (X, Y), whose slab lies toward -sx, -sy. Local frame: u along
    sx, v along sy, origin at the fillet's centre (FILLET in from both edges). Returns the curb's
    centre-line points (in order from the u = FILLET edge to the v = FILLET edge), the slab fill
    polygon inside the curb, and the apron's centre-line points."""
    w, hw, k = G["curb_w"], G["curb_w"] / 2, G["turns"]
    phi = math.pi / 2 / k
    ro = FILLET_CORE - hw                 # the curb face's radius about c = (hw, hw)
    rc, ri, ra = ro - hw, ro - w, ro + APRON / 2
    c = (hw, hw)

    def W(u, v):
        return (round(X - sx * (FILLET - u), 4), round(Y - sy * (FILLET - v), 4))

    def poly(r):
        return [W(c[0] + r / math.cos(phi / 2) * math.cos(phi / 2 + j * phi),
                  c[1] + r / math.cos(phi / 2) * math.sin(phi / 2 + j * phi)) for j in range(k)]
    curb = [W(FILLET - hw, hw), W(c[0] + rc, hw)] + poly(rc) + [W(hw, c[1] + rc), W(hw, FILLET - hw)]
    fill = [W(0, 0), W(c[0] + ri, 0)] + poly(ri) + [W(0, c[1] + ri)]
    apron = [W(c[0] + ra, w)] + poly(ra) + [W(w, c[1] + ra)]
    return curb, fill, apron


def g_curb_loop(loop, curb_edge):
    """A slab outline loop (anticlockwise) to curb runs: open runs along the curb edges (curb_edge(a, b)),
    or one closed run, with fillets at street corners. Returns runs [{closed, pts}], fills, aprons,
    and the corner squares the slab leaves to the fills."""
    hw = G["curb_w"] / 2
    n = len(loop)
    is_curb = [curb_edge(loop[i], loop[(i + 1) % n]) for i in range(n)]
    pts_at = []          # per corner: list of centre-line points, in loop order
    fills, aprons, squares = [], [], []
    for i in range(n):
        p, a, b = loop[i], loop[i - 1], loop[(i + 1) % n]
        din = (p[0] - a[0], p[1] - a[1])
        dout = (b[0] - p[0], b[1] - p[1])
        cross = din[0] * dout[1] - din[1] * dout[0]
        # the inward normal of an edge (inside on the left)
        def inward(d):
            L = math.hypot(*d)
            return (-d[1] / L, d[0] / L)
        nin, nout = inward(din), inward(dout)
        corner_pt = (p[0] + (nin[0] + nout[0]) * hw, p[1] + (nin[1] + nout[1]) * hw)
        if cross > 0 and is_curb[i - 1] and is_curb[i] and g_corner_kind(*p):
            sx = -(nin[0] + nout[0])
            sy = -(nin[1] + nout[1])
            curb, fill, apron = g_fillet(p[0], p[1], sx, sy)
            # canonical order runs from the u edge (x = const, a north-south edge) to the v edge
            if din[0] == 0:
                pts_at.append(curb)
            else:
                pts_at.append(curb[::-1])
            fills.append(fill)
            aprons.append(apron)
            squares.append((min(p[0], p[0] - sx * FILLET), min(p[1], p[1] - sy * FILLET),
                            max(p[0], p[0] - sx * FILLET), max(p[1], p[1] - sy * FILLET)))
        else:
            pts_at.append([(round(corner_pt[0], 4), round(corner_pt[1], 4))])
    runs = []
    if all(is_curb):
        pts = [q for i in range(n) for q in pts_at[i]]
        runs.append(dict(closed=True, pts=pts))
    else:
        # open runs: start at a corner whose incoming edge is not a curb
        start = [i for i in range(n) if not is_curb[i - 1] and is_curb[i]]
        for s in start:
            pts = []
            i = s
            # the free start: the outline corner itself, at the curb's centre line
            p, b = loop[i], loop[(i + 1) % n]
            pts.append(g_on_edge(p, b, hw))
            i = (i + 1) % n
            while is_curb[i]:
                pts += pts_at[i]
                i = (i + 1) % n
            a, p = loop[i - 1], loop[i]
            pts.append(g_on_edge(p, a, hw, back=True))
            runs.append(dict(closed=False, pts=pts))
    return runs, fills, aprons, squares


def g_on_edge(p, q, hw, back=False):
    """The point at outline corner p on the curb centre line of edge p -> q (hw in, to its left);
    with back, of edge q -> p."""
    d = (q[0] - p[0], q[1] - p[1]) if not back else (p[0] - q[0], p[1] - q[1])
    L = math.hypot(*d)
    nx, ny = -d[1] / L, d[0] / L
    return (round(p[0] + nx * hw, 4), round(p[1] + ny * hw, 4))


def g_inset_cuts(loop, curb_edge, w):
    """Rect strips under the curb along each curb edge (the slab stops at the curb's inner face)."""
    out = []
    n = len(loop)
    for i in range(n):
        a, b = loop[i], loop[(i + 1) % n]
        if not curb_edge(a, b):
            continue
        d = (b[0] - a[0], b[1] - a[1])
        L = math.hypot(*d)
        nx, ny = -d[1] / L, d[0] / L
        c = (a[0] + nx * w, a[1] + ny * w)
        e = (b[0] + nx * w, b[1] + ny * w)
        out.append((min(a[0], b[0], c[0], e[0]), min(a[1], b[1], c[1], e[1]),
                    max(a[0], b[0], c[0], e[0]), max(a[1], b[1], c[1], e[1])))
    return out


def g_road_edge(roads):
    """curb_edge: an outline edge lies on a roadway's boundary (its midpoint touches a road)."""
    def f(a, b):
        mx, my = (a[0] + b[0]) / 2, (a[1] + b[1]) / 2
        d = (b[0] - a[0], b[1] - a[1])
        L = math.hypot(*d)
        ox, oy = d[1] / L, -d[0] / L       # outward (right of travel)
        return any(contains(r, mx + ox * 0.5, my + oy * 0.5, -1e-6) for r in roads)
    return f




# --- slab regions: blocks, the edge frame, medians ----------------------------------------
def g_zones():
    """Surface zones inside the blocks, in priority order: (finish key, rect)."""
    z = [("Stone", r) for r in [STONE_N, FORECOURT, PLAZA_S, PLAZA_E] + PLAZA_W]
    z += [("Stone", r) for _, r in forecourts()] + [("Stone", r) for _, r in plaza_rings()]
    z += [("Stone", TOWER_RING)]
    z += [("Lawn", POCKET_PARK)]
    return z


TOWER_RING = (0, 240, 240, 270)   # walkways(): "Dalbit tower ring"


def g_edge_rows():
    """The outer edge strips with the frontage rows behind them, by side."""
    es = edge_strips()
    return dict(W=[es["W"], (es["W"][0] - EDGE_DEPTH, es["W"][1], es["W"][0], es["W"][3])],
                N=[es["N"], (es["N"][0], es["N"][3], es["N"][2], es["N"][3] + EDGE_DEPTH)],
                E=[es["E"], (es["E"][2], es["E"][1], es["E"][2] + EDGE_DEPTH, es["E"][3])],
                S=[es["S"], (es["S"][0], es["S"][1] - EDGE_DEPTH, es["S"][2], es["S"][1])])


def g_slab_region(rects, curb_edge, zones=(), holes=()):
    """A slab region at street level (z ROAD_Z to 0): the union of rects. Returns the slab pieces
    (rect, finish key), the corner fills, the curb runs and the aprons."""
    w = G["curb_w"]
    runs, fills, aprons, squares, cuts = [], [], [], [], []
    for lp in g_outline(rects):
        r_, f_, a_, s_ = g_curb_loop(lp, curb_edge)
        runs += r_
        fills += f_
        aprons += a_
        squares += s_
        cuts += g_inset_cuts(lp, curb_edge, w)
    pieces = g_union_rects(rects, cuts + squares + [h for h in holes if any(overlaps(h, r) for r in rects)])
    slabs = []
    for p in pieces:
        rest = [p]
        for fin, z in zones:
            nxt = []
            for q in rest:
                if overlaps(q, z):
                    slabs.append((inter(q, z), fin))
                    nxt += subtract(q, [z])
                else:
                    nxt.append(q)
            rest = nxt
        slabs += [(q, "Paving") for q in rest]
    return dict(slabs=slabs, fills=fills, curbs=runs, aprons=aprons)


def g_split_run(run, side_of):
    """An open curb run split into one run per side (by each member's midpoint): at each split the
    earlier piece runs on past the shared corner by half the curb (the through member) and the later
    one stops on its face, so the two meet flush across models."""
    pts = run["pts"]
    segs = [side_of((pts[i][0] + pts[i + 1][0]) / 2, (pts[i][1] + pts[i + 1][1]) / 2) for i in range(len(pts) - 1)]
    out = []
    i = 0
    while i < len(segs):
        j = i
        while j + 1 < len(segs) and segs[j + 1] == segs[i]:
            j += 1
        piece = dict(side=segs[i], pts=pts[i:j + 2], start=run.get("start"), finish=run.get("finish"))
        if out:
            a, p = pts[i - 1], pts[i]
            L = math.dist(a, p)
            out[-1]["finish"] = dict(extend=G["curb_w"] / 2)
            piece["start"] = dict(abut=G["curb_w"], across=[(p[0] - a[0]) / L, (p[1] - a[1]) / L, 0])
        out.append(piece)
        i = j + 1
    return out


def g_regions():
    """Every slab region by streaming model: blocks, the four edge sides, the boulevard's medians."""
    roads = list(roadways().values())
    curb_edge = g_road_edge(roads)
    zones = g_zones()
    out = {}
    for b in CORE_BLOCKS:
        out["Block_" + b["id"]] = g_slab_region([b["rect"]], curb_edge, zones, [SUNKEN, POOL])
    rows = g_edge_rows()
    frame = g_slab_region([r for rs in rows.values() for r in rs], curb_edge)

    def side_of(x, y):
        best = None
        for k, rs in rows.items():
            d = min(rect_point_dist(r, x, y) for r in rs)
            if best is None or d < best[0] - 1e-9:
                best = (d, k)
        return best[1]
    for k in rows:
        out["Edge_" + k] = dict(slabs=[], fills=[], curbs=[], aprons=[])
    for p, fin in frame["slabs"]:
        # a slab piece crossing from one side's rects into another's is cut at their shared edge
        for k, rs in rows.items():
            for r in rs:
                if overlaps(p, r):
                    q = inter(p, r)
                    # a cell shared by two sides' rects (the frame's corners) goes to the first side
                    taken = [inter(q, r2) for k2, rs2 in rows.items() if "WNES".index(k2) < "WNES".index(k)
                             for r2 in rs2 if overlaps(q, r2)]
                    for piece in subtract(q, taken):
                        for piece2 in subtract(piece, [r3 for r3 in rs if r3 is not r and rs.index(r3) < rs.index(r)
                                                       and overlaps(piece, r3)]):
                            out["Edge_" + k]["slabs"].append((piece2, fin))
    for run in frame["curbs"]:
        for piece in g_split_run(run, side_of):
            out["Edge_" + piece["side"]]["curbs"].append(piece)
    for i, m in enumerate(medians()):
        reg = g_slab_region([m], lambda a, b: True)
        reg["slabs"] = [(r, "Lawn") for r, _ in reg["slabs"]]
        out.setdefault("Street_BV", dict(slabs=[], fills=[], curbs=[], aprons=[]))
        for k in ("slabs", "fills", "curbs", "aprons"):
            out["Street_BV"][k] += reg[k]
    # the Seoul site's walks: one region of their rects each (SITE_BLOCKS)
    site = {}
    for b in SITE_BLOCKS:
        site.setdefault(b["id"], []).append(b["rect"])
    for region, rects in site.items():
        out["Block_" + region] = g_slab_region(rects, curb_edge)
    return out


# --- the curb face: how far a plan point stands inside it ---------------------------------
def g_depth(x, y):
    """How far (x, y) stands inside the curb face of the block or edge slab holding it (negative:
    outside every slab). In a fillet's corner square the face is the arc FILLET_CORE about the
    fillet's centre; elsewhere the slab's edge."""
    best = -math.inf
    for b in SITE_BLOCKS:
        best = max(best, g_curbed_depth(b["rect"], x, y))
    for b in CORE_BLOCKS:
        r = b["rect"]
        if not contains(r, x, y):
            continue
        d = min(x - r[0], r[2] - x, y - r[1], r[3] - y)
        for cx, sx in ((r[0], -1), (r[2], 1)):
            for cy, sy in ((r[1], -1), (r[3], 1)):
                if g_corner_kind(cx, cy):
                    ox, oy = cx - sx * FILLET, cy - sy * FILLET
                    if (x - ox) * sx >= 0 and (y - oy) * sy >= 0:
                        d = min(d, FILLET_CORE - math.hypot(x - ox, y - oy))
        best = max(best, d)
    for rs, u, curbed in g_edge_slabs():
        for r in rs:
            if contains(r, x, y):
                best = max(best, min(x - r[0], r[2] - x, y - r[1], r[3] - y))
        if curbed:
            best = max(best, g_curbed_depth(u, x, y))     # the east side's fillet at the boulevard (its strip and
                                                          # row side by side, one slab)
    return best


@functools.lru_cache(maxsize=None)
def g_edge_slabs():
    """Each side's edge strip and row (g_edge_rows) for g_depth: (rects, their union's bounds u, whether a corner of u
    is a built fillet), worked out once."""
    out = []
    for rs in g_edge_rows().values():
        u = (min(r[0] for r in rs), min(r[1] for r in rs), max(r[2] for r in rs), max(r[3] for r in rs))
        out.append((rs, u, any(g_curbed_corner(u, cx, cy) for cx in (u[0], u[2]) for cy in (u[1], u[3]))))
    return tuple(out)


def g_curbed_corner(r, cx, cy):
    """A rect's corner is a built fillet: a node's corner whose two faces of r both meet a roadway."""
    if not g_corner_kind(cx, cy):
        return False
    sx, sy = (1 if cx == r[2] else -1), (1 if cy == r[3] else -1)
    roads = roadways().values()
    side = (cx + sx * 0.5, cy - sy * FILLET / 2)       # just outside the x face, along it
    end = (cx - sx * FILLET / 2, cy + sy * 0.5)        # just outside the y face, along it
    return any(contains(q, *side) for q in roads) and any(contains(q, *end) for q in roads)


def g_curbed_depth(r, x, y):
    """How far (x, y) stands inside rect r's faces, its built fillets (g_curbed_corner) rounding them; -inf outside."""
    if not contains(r, x, y):
        return -math.inf
    d = min(x - r[0], r[2] - x, y - r[1], r[3] - y)
    for cx, sx in ((r[0], -1), (r[2], 1)):
        for cy, sy in ((r[1], -1), (r[3], 1)):
            ox, oy = cx - sx * FILLET, cy - sy * FILLET
            if (x - ox) * sx >= 0 and (y - oy) * sy >= 0 and g_curbed_corner(r, cx, cy):
                d = min(d, FILLET_CORE - math.hypot(x - ox, y - oy))
    return d


def g_node_zones(sid):
    """Intervals along a street's axis taken by its nodes' boxes and approaches (no lane lines)."""
    s = ST[sid]
    out = []
    for nd in NODES.values():
        if s["id"] not in (nd["ew"], nd["ns"]):
            continue
        b = nd["box"]
        lo, hi = (b[0], b[2]) if s["axis"] == "EW" else (b[1], b[3])
        out.append((lo - APPROACH, hi + APPROACH))
    # a dead end: the lane lines stop an approach short of it, as at a node
    r = street_at(s, 0)
    lo, hi = (r[0], r[2]) if s["axis"] == "EW" else (r[1], r[3])
    ends = s.get("ends", NO_ENDS)
    if ends[0] == DEAD_END:
        out.append((lo, lo + APPROACH))
    if ends[1] == DEAD_END:
        out.append((hi - APPROACH, hi))
    return out


def g_cut(a0, a1, zones):
    segs = [(a0, a1)]
    for p, q in sorted(zones):
        nxt = []
        for a, b in segs:
            if q <= a or p >= b:
                nxt.append((a, b))
                continue
            if a < p:
                nxt.append((a, p))
            if q < b:
                nxt.append((q, b))
        segs = nxt
    return [s for s in segs if s[1] - s[0] > G["dash"]]


def g_axis_rect(s, a0, a1, l0, l1):
    """A rect from along-axis a0..a1 and lateral (from the street's centre line) l0..l1."""
    if s["axis"] == "EW":
        return (a0, s["c"] + l0, a1, s["c"] + l1)
    return (s["c"] + l0, a0, s["c"] + l1, a1)


def g_markings():
    """Per street: solid lines (rect, colour), dashed runs (rect, axis), drain grates (rect)."""
    out = {}
    lw = G["line_w"]
    for s in STREETS:
        r = street_at(s, 0)
        a0, a1 = (r[0], r[2]) if s["axis"] == "EW" else (r[1], r[3])
        segs = g_cut(a0, a1, g_node_zones(s["id"]))
        solid, dashed, drains = [], [], []
        for p, q in segs:
            if not s["median"]:
                if s["lanes"] >= 2:
                    for d in (-1, 1):
                        m = d * (G["centre_gap"] / 2 + lw / 2)
                        solid.append((g_axis_rect(s, p, q, m - lw / 2, m + lw / 2), "yellow"))
                else:
                    solid.append((g_axis_rect(s, p, q, -lw / 2, lw / 2), "yellow"))
            for d in (-1, 1):
                for i in range(1, s["lanes"]):
                    m = d * (s["median"] / 2 + i * LANE)
                    dashed.append(g_axis_rect(s, p, q, m - lw / 2, m + lw / 2))
            # gutter grates against both curbs, where a slab stands beyond the curb
            Dr = G["drain"]
            n = int((q - p) // Dr["step"])
            for k in range(n):
                c = p + (q - p) * (k + 0.5) / n
                for d in (-1, 1):
                    edge = d * s["half"]
                    probe = g_axis_rect(s, c, c, edge + d * G["curb_w"], edge + d * G["curb_w"])
                    if g_depth(probe[0], probe[1]) <= 0:
                        continue
                    drains.append(g_axis_rect(s, c - Dr["l"] / 2, c + Dr["l"] / 2,
                                              min(edge, edge - d * Dr["w"]), max(edge, edge - d * Dr["w"])))
        out[s["id"]] = dict(solid=[(rr(q), c) for q, c in solid], dashed=[(rr(q), s["axis"]) for q in dashed],
                            drains=[rr(q) for q in drains])
    return out


LEG_DIR = dict(N=(0, 1), S=(0, -1), E=(1, 0), W=(-1, 0))


def g_stop_lines(nd):
    """One stop line per approach: across the lanes arriving from the leg, APPROACH out from the box."""
    out = []
    b = nd["box"]
    for leg in nd["legs"]:
        s = ST[nd["ns"]] if leg in "NS" else ST[nd["ew"]]
        dx, dy = LEG_DIR[leg]
        tx, ty = -dx, -dy                       # travel toward the node
        rx, ry = ty, -tx                        # the driver's right: the lanes' side of the centre line
        lat0, lat1 = s["median"] / 2, s["half"]
        if leg in "NS":
            y = b[3] + APPROACH if leg == "N" else b[1] - APPROACH
            ya, yb = (y - G["stop_w"], y) if leg == "N" else (y, y + G["stop_w"])
            xs = sorted((s["c"] + rx * lat0, s["c"] + rx * lat1))
            out.append(dict(leg=leg, rect=rr((xs[0], ya, xs[1], yb))))
        else:
            x = b[2] + APPROACH if leg == "E" else b[0] - APPROACH
            xa, xb = (x - G["stop_w"], x) if leg == "E" else (x, x + G["stop_w"])
            ys = sorted((s["c"] + ry * lat0, s["c"] + ry * lat1))
            out.append(dict(leg=leg, rect=rr((xa, ys[0], xb, ys[1]))))
    return out


def g_zebras(nd):
    """Each crosswalk's bar field: the part of its rect over the roadway, the bars' axis (x: bars
    stand along x, set out along y)."""
    out = []
    b = nd["box"]
    for leg, r, _ in crosswalks(nd):
        if leg in "NS":
            out.append(dict(leg=leg, rect=rr((b[0], r[1], b[2], r[3])), along="x"))
        else:
            out.append(dict(leg=leg, rect=rr((r[0], b[1], r[2], b[3])), along="y"))
    return out


# --- signals -----------------------------------------------------------------------------
def g_pole_at(nd, sx, sy):
    """A node corner's pole position (sx, sy: the corner's side), or None where no slab holds it."""
    b = nd["box"]
    cx, cy = (b[2] if sx > 0 else b[0]), (b[3] if sy > 0 else b[1])
    hl, vl = ("E" if sx > 0 else "W"), ("N" if sy > 0 else "S")
    back = G["pole_set"] + G["pole_r"]
    if hl in nd["legs"] and vl in nd["legs"]:
        ox, oy = cx + sx * FILLET, cy + sy * FILLET
        d = (FILLET_CORE - back) / math.sqrt(2)
        p = (ox - sx * d, oy - sy * d)
    else:
        p = (cx + (0 if hl in nd["legs"] else sx * back), cy + (0 if vl in nd["legs"] else sy * back))
    if g_depth(*p) < back - 1e-6:
        return None
    return (round(p[0], 3), round(p[1], 3))


def g_arrow_legs():
    """(node, approach leg) -> phase for the loops' turn arrows (LOOPS' arrow)."""
    out = {}
    for L in LOOPS:
        for node, ph in L.get("arrow", {}).items():
            cs = L["corners"]
            i = cs.index(node)
            px, py = corner_point(cs[i - 1])
            nd = NODES[node]
            dx, dy = px - nd["x"], py - nd["y"]
            leg = ("E" if dx > 0 else "W") if abs(dx) > abs(dy) else ("N" if dy > 0 else "S")
            out[(node, leg)] = ph
    return out


def g_signals(nd, arrows):
    """A node's poles with their mast arms, car heads, pedestrian heads, street-name blades and the
    controller cabinet. Car heads: one on the arm over the departing lanes beyond the box, one on the
    pole, both on the far-right corner as the approach sees it, facing it. Pedestrian heads: on each
    corner's pole, facing across each crosswalk that starts there."""
    poles = {}
    for sx in (-1, 1):
        for sy in (-1, 1):
            p = g_pole_at(nd, sx, sy)
            if p:
                poles[(sx, sy)] = dict(at=list(p), arms=[], heads=[], blades=[])
    H = G["head"]
    head_h = H["lamp"] + 2 * H["rim"]
    arm_z = G["head_z"] + head_h + G["arm_t"] / 2
    missing = []
    for leg in nd["legs"]:
        dx, dy = LEG_DIR[leg]
        tx, ty = -dx, -dy
        rx, ry = ty, -tx
        # the far-right corner, else (no slab there) the near-right, the far-left, the near-left
        pole = None
        for corner in ((tx + rx, ty + ry), (rx - tx, ry - ty), (tx - rx, ty - ry), (-tx - rx, -ty - ry)):
            if corner in poles:
                pole = poles[corner]
                break
        if not pole:
            missing.append(leg)
            continue
        s = ST[nd["ns"]] if leg in "NS" else ST[nd["ew"]]
        h_lat = s["median"] / 2 + (s["half"] - s["median"] / 2) / 2
        px, py = pole["at"]
        p_lat = (px - nd["x"]) * rx + (py - nd["y"]) * ry
        lamps = ["red", "amber", "green"]
        phase = "A" if leg in "EW" else "B"
        extra = arrows.get((nd["id"], leg))
        if extra:
            lamps.append("arrow")
        width = len(lamps) * H["pitch"] + 2 * H["rim"]
        sg = 1 if h_lat > p_lat else -1
        to = (px + rx * (h_lat + sg * width / 2 - p_lat), py + ry * (h_lat + sg * width / 2 - p_lat))
        pole["arms"].append(dict(to=[round(to[0], 3), round(to[1], 3)], z=arm_z))
        face = [-tx, -ty]
        hx, hy = px + rx * (h_lat - p_lat), py + ry * (h_lat - p_lat)
        for at in ((hx, hy, G["head_z"] + head_h / 2),
                   (px + face[0] * (G["pole_r"] + H["d"] / 2), py + face[1] * (G["pole_r"] + H["d"] / 2),
                    G["pole_head_z"] + head_h / 2)):
            pole["heads"].append(dict(kind="car", at=[round(v, 3) for v in at], face=face, along=[rx, ry],
                                      approach=leg, phase=phase, lamps=lamps, arrow=extra or ""))
        # the cross street's name on the arm, beside the pole, facing the approach
        cross = ST[nd["ew"]] if leg in "NS" else ST[nd["ns"]]
        B = G["blade"]
        off = sg * (G["pole_r"] + B["l"] / 2)
        pole["blades"].append(dict(at=[round(px + rx * off, 3), round(py + ry * off, 3),
                                       arm_z - G["arm_t"] / 2 - B["h"] / 2],
                                   along=[rx, ry], face=face, street=cross["id"]))
    P_ = G["ped"]
    for (sx, sy), pole in poles.items():
        hl, vl = ("E" if sx > 0 else "W"), ("N" if sy > 0 else "S")
        for leg, face in ((vl, (-sx, 0)), (hl, (0, -sy))):
            if leg not in nd["legs"]:
                continue
            px, py = pole["at"]
            off = G["pole_r"] + P_["d"] / 2
            tall = 2 * G["head"]["pitch"] + 2 * G["head"]["rim"]      # two lamps stacked in the housing
            pole["heads"].append(dict(kind="ped", at=[round(px + face[0] * off, 3), round(py + face[1] * off, 3),
                                                     P_["z"] + tall / 2],
                                      face=list(face), along=[-face[1], face[0]], approach=leg, phase="P",
                                      lamps=["dont", "walk"], arrow=""))
    cab = None
    for (sx, sy), pole in sorted(poles.items()):
        C = G["cabinet"]
        d = G["pole_r"] + C["d"] + G["pole_set"]
        q = (pole["at"][0] + sx * d, pole["at"][1] + sy * d)
        if g_depth(*q) > C["w"]:
            cab = [round(q[0], 3), round(q[1], 3)]
            break
    return dict(poles=[dict(corner=[k[0], k[1]], **v) for k, v in sorted(poles.items())], cabinet=cab,
                missing=missing)


# --- escalators, the deck's openings, columns and beams -------------------------------------
def g_escalators(bld):
    """An escalator for each stair in ESCALATORS: as long as a street-to-deck stair and esc.w wide,
    rising onto the deck the stair lands on. It goes beside the stair where there is room, else at
    the nearest place on any edge of that deck where it lands on the deck, stands clear of roads,
    sidewalks, crosswalks, alleys, street-level lots, stairs, the pit and the pool, on a slab, with
    nothing over it but the deck at its top landing. Returns {stair id: (rect, high side)}."""
    ew = G["esc"]["w"]
    gw = max(G["shoe"]["w"], G["rail"]["w"], G["glass_t"])     # a guard's footprint
    run = DECK_Z * TREAD
    lots = [b["rect"] for b in bld if b["level"] == "street"]
    hard = list(roadways().values()) + lots + [s[1] for s in STAIRS] + [PIT, POOL, SHELTER] + g_pavilions()
    sidewalks = [r for _, r in sidewalk_rects()] + list(edge_strips().values())
    hard += [c for nd in NODES.values() for _, c, _ in crosswalks(nd)]
    out = {}

    walks = [(a, b) for _, pts in ped_routes() for a, b in zip(pts, pts[1:] + pts[:1]) if a[2] == b[2] == "street"]

    def crosses(c, a, b):
        n = max(1, int(math.dist(a[:2], b[:2])))
        return any(contains(c, a[0] + (b[0] - a[0]) * k / n, a[1] + (b[1] - a[1]) * k / n) for k in range(n + 1))

    def lands(c, hi, deck):
        """c's high end lies on deck's facing edge, its whole width on it."""
        e = dict(N=c[3], S=c[1], E=c[2], W=c[0])[hi]
        f = dict(N=deck[1], S=deck[3], E=deck[0], W=deck[2])[hi]
        lo, up = (c[0], c[2]) if hi in "NS" else (c[1], c[3])
        d0, d1 = (deck[0], deck[2]) if hi in "NS" else (deck[1], deck[3])
        return abs(e - f) < 1e-6 and d0 - 1e-6 <= lo and up <= d1 + 1e-6

    def clear(c, hi, deck, taken):
        if not lands(c, hi, deck) or any(overlaps(c, q) for q in hard + taken):
            return False
        # a sidewalk or alley it stands in keeps its minimum width beside it
        for kind, rs in (("sidewalk", sidewalks), ("alley", [r for _, r in ALLEYS])):
            for al in rs:
                if overlaps(c, al):
                    i = inter(c, al)
                    left = narrow(al) - (i[3] - i[1] if al[2] - al[0] > al[3] - al[1] else i[2] - i[0])
                    if left < MIN_WIDTH[kind]:
                        return False
        if any(crosses(c, a, b) for a, b in walks):
            return False
        top = G["esc"]["land"]
        body = dict(N=(c[0], c[1], c[2], c[3] - top), S=(c[0], c[1] + top, c[2], c[3]),
                    E=(c[0], c[1], c[2] - top, c[3]), W=(c[0] + top, c[1], c[2], c[3]))[hi]
        # nothing over it, and no deck edge along it (only its high end meets a deck)
        if any(overlaps(grow(body, gw), d) for _, d, _ in DECK):
            return False
        return all(g_depth(x, y) > 0 for x in (c[0] + 1e-3, c[2] - 1e-3) for y in (c[1] + 1e-3, c[3] - 1e-3))

    for st in STAIRS:
        if st[0] not in ESCALATORS:
            continue
        r, hi = st[1], st[2]
        land = stair_landing(st, "high")
        mine = [d for _, d, _ in DECK if overlaps(land, d)][0]
        taken = [q[0] for q in out.values()]
        cands = []
        side = ((r[0] - ew, r[1], r[0], r[3]), (r[2], r[1], r[2] + ew, r[3])) if hi in "NS" else \
            ((r[0], r[1] - ew, r[2], r[1]), (r[0], r[3], r[2], r[3] + ew))
        cands += [(0, c, hi, mine) for c in side]
        cx, cy = (r[0] + r[2]) / 2, (r[1] + r[3]) / 2
        for _, deck, _ in DECK:
            x0, y0, x1, y1 = deck
            for h, (a0, a1) in dict(N=(x0, x1), S=(x0, x1), E=(y0, y1), W=(y0, y1)).items():
                # an escalator below the deck's h edge rises toward it: its high side faces the edge; it
                # steps along the edge by TREAD, and may also line up with the stair's sides
                at = [a0 + k * TREAD for k in range(int((a1 - a0 - ew) // TREAD) + 1)]
                at += [v for v in ((r[0] - ew, r[2]) if h in "NS" else (r[1] - ew, r[3])) if a0 <= v <= a1 - ew]
                for a in at:
                    if h == "N":
                        c = (a, y1, a + ew, y1 + run)
                        hs = "S"
                    elif h == "S":
                        c, hs = (a, y0 - run, a + ew, y0), "N"
                    elif h == "E":
                        c, hs = (x1, a, x1 + run, a + ew), "W"
                    else:
                        c, hs = (x0 - run, a, x0, a + ew), "E"
                    d = math.hypot((c[0] + c[2]) / 2 - cx, (c[1] + c[3]) / 2 - cy)
                    cands.append((d, c, hs, deck))
        for _, c, hs, deck in sorted(cands, key=lambda q: q[0]):
            if clear(c, hs, deck, taken):
                out[st[0]] = (tuple(round(v, 3) for v in c), hs)
                break
    return out


def g_arrivals(esc):
    """Where stairs and escalators meet the deck: (rect, high side) for each."""
    out = [(st[1], st[2]) for st in STAIRS if st[4] == "deck"]
    out += list(esc.values())
    return out


def g_deck(esc, bld):
    """The deck's slab pieces, the guard runs (with their free ends), the edge-beam loops, columns
    and cross beams."""
    rects = [r for _, r, _ in DECK]
    links = {(t, side) for r in rects for t, side in deck_links(r)}
    # the walking slab, notched round the jade podium's fins where it runs past their line
    fins = [f for t, side in links for f in deck_fins(t, side)]
    slabs = g_union_rects(rects, [f for f in fins if any(overlaps(f, r) for r in rects)])
    loops = g_outline(rects)
    struct = [deck_struct(r) for r in rects]
    ends = [(t, side, DW(t, side)) for t, side in links]     # the ends open onto a tower, on its walk line
    gw = max(G["shoe"]["w"], G["rail"]["w"], G["glass_t"])
    arrivals = g_arrivals(esc)

    def openings(a, b):
        """Intervals (along a -> b, from a) with no guard: tower faces and arrivals."""
        L = math.dist(a, b)
        ux, uy = (b[0] - a[0]) / L, (b[1] - a[1]) / L
        ox, oy = uy, -ux                        # outward
        cuts = []
        for t, side, w in ends:
            # the stretch of this edge on a tower's walk line, the tower beyond it
            n = dict(N=(0, -1), S=(0, 1), E=(-1, 0), W=(1, 0))[side]       # outward from the deck toward the tower
            tr = TOWERS[t]["rect"]
            if (ox, oy) != n:
                continue
            if abs(ux) > 0.5 and abs(a[1] - w) < 1e-6:
                t0, t1 = sorted(((tr[0] - a[0]) / ux, (tr[2] - a[0]) / ux))
            elif abs(uy) > 0.5 and abs(a[0] - w) < 1e-6:
                t0, t1 = sorted(((tr[1] - a[1]) / uy, (tr[3] - a[1]) / uy))
            else:
                continue
            if t1 > 0 and t0 < L:
                cuts.append((max(0, t0), min(L, t1), "tower"))
        for r, hi in arrivals:
            land = stair_landing(("", r, hi, "", ""), "high")
            mx, my = (land[0] + land[2]) / 2, (land[1] + land[3]) / 2
            # the arrival's edge on this outline edge: its side planes, gw / 2 in
            if abs((mx - a[0]) * ox + (my - a[1]) * oy) > land_depth(land) + 1e-6:
                continue
            if hi in "NS":
                s0, s1 = r[0] + gw / 2, r[2] - gw / 2
                t0, t1 = (s0 - a[0]) / ux if ux else None, (s1 - a[0]) / ux if ux else None
            else:
                s0, s1 = r[1] + gw / 2, r[3] - gw / 2
                t0, t1 = (s0 - a[1]) / uy if uy else None, (s1 - a[1]) / uy if uy else None
            if t0 is None:
                continue
            t0, t1 = sorted((t0, t1))
            if t1 > 0 and t0 < L:
                cuts.append((max(0, t0), min(L, t1), "arrival"))
        # arrivals side by side (a stair and its escalator) share one opening: no sliver of guard between
        cuts.sort()
        merged = []
        for c in cuts:
            if merged and c[2] == merged[-1][2] == "arrival" and c[0] - merged[-1][1] <= gw + 1e-6:
                merged[-1] = (merged[-1][0], max(merged[-1][1], c[1]), "arrival")
            else:
                merged.append(c)
        return merged

    guards = []
    beams = []
    # the edge beams run round the structure's outline (its tower ends on the beam line)
    for lp in g_outline(struct):
        bw = G["beam_w"]
        beams.append([[round(p[0] + (g_inward(lp[i - 1], p)[0] + g_inward(p, lp[(i + 1) % len(lp)])[0]) * bw / 2, 3),
                       round(p[1] + (g_inward(lp[i - 1], p)[1] + g_inward(p, lp[(i + 1) % len(lp)])[1]) * bw / 2, 3)]
                      for i, p in enumerate(lp)])
    for lp in loops:
        n = len(lp)
        inset = []
        for i in range(n):
            p, a, b = lp[i], lp[i - 1], lp[(i + 1) % n]
            nin = g_inward(a, p)
            nout = g_inward(p, b)
            inset.append((p[0] + (nin[0] + nout[0]) * gw / 2, p[1] + (nin[1] + nout[1]) * gw / 2))
        # kept stretches per edge, on the inset line (parameters along the outline edge)
        kept = []
        for i in range(n):
            a, b = lp[i], lp[(i + 1) % n]
            L = math.dist(a, b)
            segs = [[0, L, None, None]]
            for c0, c1, kind in openings(a, b):
                nxt = []
                for s0, s1, k0, k1 in segs:
                    if c1 <= s0 or c0 >= s1:
                        nxt.append([s0, s1, k0, k1])
                        continue
                    if s0 < c0:
                        nxt.append([s0, c0, k0, kind])
                    if c1 < s1:
                        nxt.append([c1, s1, kind, k1])
                segs = nxt
            kept.append(segs)
        # chain into runs: a corner joins two edges when both are kept up to it
        def pt(i, t):
            a, b = inset[i], inset[(i + 1) % n]
            A, B = lp[i], lp[(i + 1) % n]
            L = math.dist(A, B)
            ux, uy = (B[0] - A[0]) / L, (B[1] - A[1]) / L
            # an inset point at parameter t of the outline edge; the corners are the inset corners
            if t <= 0:
                return a
            if t >= L:
                return b
            return (A[0] + ux * t + (a[0] - A[0]) * (1 if abs(ux) < 1e-9 else 0) + (0 if abs(ux) < 1e-9 else 0),
                    A[1] + uy * t + (a[1] - A[1]) * (1 if abs(uy) < 1e-9 else 0))
        full = all(len(k) == 1 and k[0][0] <= 1e-9 and k[0][1] >= math.dist(lp[i], lp[(i + 1) % n]) - 1e-9
                   for i, k in enumerate(kept))
        def cover(i, at_start):
            """The kind of opening covering edge i's start (at_start) or its end."""
            L = math.dist(lp[i], lp[(i + 1) % n])
            for c0, c1, kind in openings(lp[i], lp[(i + 1) % n]):
                if (at_start and c0 <= 1e-9) or (not at_start and c1 >= L - 1e-9):
                    return kind
            return "tower"
        if full:
            guards.append(dict(closed=True, pts=[[round(v, 3) for v in p] for p in inset]))
            continue
        pieces = []
        for i in range(n):
            L = math.dist(lp[i], lp[(i + 1) % n])
            for s0, s1, k0, k1 in kept[i]:
                pieces.append([i, s0, s1, L, k0, k1])
        # join a piece ending at its edge's end to the next edge's piece starting at 0
        runs = []
        used = set()
        for k, (i, s0, s1, L, k0, k1) in enumerate(pieces):
            if k in used:
                continue
            if s0 <= 1e-9:
                prev = [q for q, pq in enumerate(pieces) if pq[0] == (i - 1) % n and pq[2] >= pq[3] - 1e-9]
                if prev:
                    continue            # it continues another run
            run = [pt(i, s0)]
            start = k0 if s0 > 1e-9 else cover((i - 1) % n, False)
            used.add(k)
            cur = k
            while True:
                i, s0, s1, L, _, k1 = pieces[cur]
                if s1 >= L - 1e-9:
                    nxt = [q for q, pq in enumerate(pieces) if pq[0] == (i + 1) % n and pq[1] <= 1e-9 and q not in used]
                    if nxt:
                        run.append(pt(i, L))
                        cur = nxt[0]
                        used.add(cur)
                        continue
                run.append(pt(i, s1))
                finish = k1 if s1 < L - 1e-9 else cover((i + 1) % n, True)
                break
            pts = []
            for q in run:
                if not pts or math.dist(pts[-1], q) > 1e-6:
                    pts.append(q)
            if len(pts) >= 2:
                runs.append(dict(closed=False, pts=[[round(v, 3) for v in p] for p in pts], start=start, finish=finish))
        guards += runs
    cols = g_columns(esc, bld)
    cross = g_cross_beams(cols, struct, beams)
    return dict(slabs=[rr(r) for r in slabs], guards=guards, beams=beams, cols=cols, cross=cross)


def land_depth(land):
    return min(land[2] - land[0], land[3] - land[1])


def g_inward(a, b):
    d = (b[0] - a[0], b[1] - a[1])
    L = math.hypot(*d)
    return (-d[1] / L, d[0] / L)


def g_column_blocks(esc, bld):
    """What a deck column stands clear of (g_column_free): the roadways, crosswalks, stairs, escalators, street lots,
    towers, the pit, the pool, the shelter and the pavilions as a rect table (`all`), the same without the roadways
    (`median`: a column on a median stands in its roadway), and the medians shrunk by the curb and the column's room."""
    r = G["col_r"] + G["col_clear"]
    roads = list(roadways().values())
    bad = list(roads)
    bad += [c for nd in NODES.values() for _, c, _ in crosswalks(nd)]
    bad += [st[1] for st in STAIRS] + [e[0] for e in esc.values()] + [b["rect"] for b in bld if b["level"] == "street"]
    bad += list(tower_rects().values()) + [PIT, POOL, SHELTER] + g_pavilions()
    return dict(all=cull.rect_table(bad), median=cull.rect_table([q for q in bad if q not in roads]),
                medians=[grow(m, -G["curb_w"] - r) for m in medians()])


def g_column_free(x, y, blocks):
    """A deck column at (x, y) stands clear of every block (g_column_blocks), and on a median or on a slab its
    room inside the curb face."""
    r = G["col_r"] + G["col_clear"]
    box = (x - r, y - r, x + r, y + r)
    on_median = any(contains(m, x, y) for m in blocks["medians"])
    if cull.overlap_any(blocks["median"] if on_median else blocks["all"], box):
        return False
    return on_median or g_depth(x, y) >= r


def g_columns(esc, bld):
    """Columns under each deck rect: one row on the centre line of a narrow deck, two rows col_in
    in from a wide deck's long edges, at most col_pitch apart along it, each skipped where it would
    stand in a road, a crosswalk, a stair, a lot or a tower; columns of overlapping rects closer than
    a column's width merge."""
    out = []
    blocks = g_column_blocks(esc, bld)
    for name, r in [(n, deck_struct(q)) for n, q, _ in DECK]:
        along_x = (r[2] - r[0]) >= (r[3] - r[1])
        a0, a1 = (r[0], r[2]) if along_x else (r[1], r[3])
        b0, b1 = (r[1], r[3]) if along_x else (r[0], r[2])
        rows = [(b0 + b1) / 2] if b1 - b0 <= G["one_row"] else [b0 + G["col_in"], b1 - G["col_in"]]
        n = max(1, math.ceil((a1 - a0 - 2 * G["col_in"]) / G["col_pitch"]))
        for k in range(n + 1):
            a = a0 + G["col_in"] + (a1 - a0 - 2 * G["col_in"]) * k / n
            # slide a blocked column line along its span, up to half the pitch either way and no nearer its
            # ends than col_in (its cross beam keeps clear of the end beams): the first place where every row
            # stands free, else the first where one does (that row alone)
            shifts = [0] + [s * d for d in range(1, int(G["col_pitch"] / 2) + 1) for s in (1, -1)]
            lines = [[(aa, b) if along_x else (b, aa) for b in rows] for aa in (a + sh for sh in shifts)
                     if a0 + G["col_in"] <= aa <= a1 - G["col_in"]]
            free = [[p for p in pts if g_column_free(p[0], p[1], blocks)] for pts in lines]
            best = next((f for f in free if len(f) == len(rows)), None) or next((f for f in free if f), [])
            for x, y in best:
                if not any(math.dist((x, y), c[:2]) < 2 * G["col_r"] + G["beam_w"] for c in out):
                    out.append((round(x, 2), round(y, 2), name, "x" if along_x else "y"))
    return [list(c) for c in out]


def g_cross_beams(cols, rects, beams):
    """A beam across the deck at each column, between the edge beams' inner faces: the piece through the
    column between the edge beams and the earlier cross beams (it stops at their faces), none where an
    edge beam already runs along its line (no two beams share a volume)."""
    xs, ys, cells = g_union(rects)
    bw = G["beam_w"]
    edge = []                                   # the edge beams' footprints
    for loop in beams:
        for a, b in zip(loop, loop[1:] + loop[:1]):
            edge.append(grow((min(a[0], b[0]), min(a[1], b[1]), max(a[0], b[0]), max(a[1], b[1])), bw / 2))
    segs = [(a, b) for loop in beams for a, b in zip(loop, loop[1:] + loop[:1])]
    out = []
    for x, y, name, axis in cols:
        # the beam runs across the span: along y on an x-running span
        if axis == "x":
            lo, hi = g_extent(xs, ys, cells, x, y, "y")
        else:
            lo, hi = g_extent(xs, ys, cells, x, y, "x")
        k = 0 if axis == "x" else 1             # the coordinate across the beam

        def piece(c):
            """The piece through the column on the line c (across the beam) between the edge beams and
            earlier cross beams, if a whole beam wide."""
            r = (c - bw / 2, lo + bw, c + bw / 2, hi - bw) if k == 0 else (lo + bw, c - bw / 2, hi - bw, c + bw / 2)
            if r[2] <= r[0] or r[3] <= r[1]:
                return None
            p = (c, y) if k == 0 else (x, c)
            for q in subtract(r, [e for e in edge + out if overlaps(e, r)]):
                if contains(q, *p) and min(q[2] - q[0], q[3] - q[1]) >= bw - 1e-6 and \
                        max(q[2] - q[0], q[3] - q[1]) > bw:
                    return q
            return None
        q = piece((x, y)[k])
        if q is None:
            continue
        # a piece within a beam's width of a parallel edge beam that ends where it ends runs on that edge beam's
        # line instead, continuing it end to end (still over the column's cap), so the two never meet off-plane
        p0, p1 = q[1 - k], q[3 - k]
        for a, b in segs:
            if abs(a[k] - b[k]) < 1e-6 and 0 < abs(a[k] - (x, y)[k]) < bw:
                s0, s1 = sorted((a[1 - k], b[1 - k]))
                if -1e-6 < s0 - p1 < bw or -1e-6 < p0 - s1 < bw:
                    q = piece(a[k]) or q
                    break
        out.append(q)
    return [rr(r) for r in out]


def g_extent(xs, ys, cells, x, y, axis):
    """The union's extent through (x, y) along an axis."""
    i = bisect.bisect_right(xs, x) - 1
    j = bisect.bisect_right(ys, y) - 1
    if axis == "y":
        lo = j
        while (i, lo - 1) in cells:
            lo -= 1
        hi = j
        while (i, hi + 1) in cells:
            hi += 1
        return ys[lo], ys[hi + 1]
    lo = i
    while (lo - 1, j) in cells:
        lo -= 1
    hi = i
    while (hi + 1, j) in cells:
        hi += 1
    return xs[lo], xs[hi + 1]


def g_span_check(cols):
    """Per deck rect: the longest stretch along it with no column, measured between its columns and
    its ends (an end on another deck rect or a tower face counts as held)."""
    worst = []
    towers = list(tower_rects().values())
    for name, r, _ in DECK:
        along_x = (r[2] - r[0]) >= (r[3] - r[1])
        a0, a1 = (r[0], r[2]) if along_x else (r[1], r[3])
        pts = sorted({(c[0] if along_x else c[1]) for c in cols if contains(r, c[0], c[1])})
        ends = []
        for a in (a0, a1):
            probe = [(a, (r[1] + r[3]) / 2) if along_x else ((r[0] + r[2]) / 2, a)]
            held = any(contains(grow(t, 0.01), *probe[0]) for t in towers) or \
                any(n != name and contains(grow(d, 0.01), *probe[0]) for n, d, _ in DECK)
            ends.append(a if held else None)
        xs = [e for e in ends if e is not None] + pts
        if len(xs) < 2:
            worst.append((name, math.inf))
            continue
        xs.sort()
        gaps = [b - a for a, b in zip(xs, xs[1:])]
        free = [a - a0 for a in xs[:1] if ends[0] is None] + [a1 - xs[-1]] * (ends[1] is None)
        worst.append((name, max(gaps + [2 * f for f in free])))
    return worst


# --- the market, the pool, the transit stop -------------------------------------------------
def g_market():
    """The sunken market: floor, retaining walls (cut where the stairs arrive), unit side walls, the
    ceiling under the plaza over the units, the street-level guard round the opening, the stalls."""
    M = G["market"]
    x0, y0, x1, y1 = PIT
    w = M["wall"]
    ceil = ROAD_Z - G["ground_t"]
    walls, caps = [], []
    for r, cap in (((x0, y1 - w, x1, y1), True), ((x0, y0, x1, y0 + w), True),
                   ((x0, y0 + w, x0 + w, y1 - w), False), ((x1 - w, y0 + w, x1, y1 - w), False)):
        cuts = [st[1] for st in STAIRS if st[3] == "sunken" and overlaps(st[1], r)]
        for q in subtract(r, cuts):
            # every wall stops at the ceiling under the plaza; along the open market a cap rises on it to the street
            walls.append(rr(q))
            if cap and overlaps(q, SUNKEN):
                caps.append(rr(inter(q, SUNKEN)))
    units = []
    for u in MARKET_UNITS:
        uw = M["unit_wall"]
        # the side walls run from the back wall's face (the retaining wall) to the unit's front
        a0, a1 = (u[0] + w, u[2]) if u[0] < x0 + w + 1e-6 else (u[0], u[2] - w)
        units.append(rr((a0, u[1], a1, u[1] + uw)))
        units.append(rr((a0, u[3] - uw, a1, u[3])))
    ceilings = [rr(q) for q in subtract(PIT, [SUNKEN])]
    # the guard round the opening, on the slab outside it, open where the stairs arrive
    gw = max(G["shoe"]["w"], G["rail"]["w"], G["glass_t"])
    o = grow(SUNKEN, gw / 2)
    gaps = []
    for st in STAIRS:
        if st[3] == "sunken":
            r = st[1]
            gaps.append((r[0] + gw / 2, r[2] - gw / 2, "S" if st[2] == "S" else "N"))
    runs = []
    # the ring starts at the north-west corner and runs clockwise as one open run per stretch
    north = [g for g in gaps if g[2] == "N"]
    south = [g for g in gaps if g[2] == "S"]
    seq = [(o[0], o[3])]
    for a, b, _ in sorted(north):
        seq.append((a, o[3]))
        runs.append(seq)
        seq = [(b, o[3])]
    seq += [(o[2], o[3]), (o[2], o[1])]
    for a, b, _ in sorted(south, reverse=True):
        seq.append((b, o[1]))
        runs.append(seq)
        seq = [(a, o[1])]
    seq += [(o[0], o[1])]
    # join the last stretch to the first through the north-west corner
    runs[0] = seq + runs[0]
    guards = [dict(closed=False, pts=[[round(v, 3) for v in p] for p in q], start="arrival", finish="arrival")
              for q in runs]
    stalls = [rr(r) for r in STALLS]
    return dict(walls=walls, caps=caps, units=units, ceilings=ceilings, floor=rr(PIT), guards=guards, stalls=stalls,
                ceiling_z=ceil)


# --- street furniture ------------------------------------------------------------------------
def g_furniture(bld, esc, cols):
    """Lamps, trees, benches, bins, bollards, planters and bike racks: plan points (FURNITURE's trees
    and benches) plus the lamps on every sidewalk, benches and bins in the wide sidewalks' lamp slots,
    bollard pairs at the crosswalk ends."""
    plan = furniture()
    # what this step adds on the walks: no plan point may stand on it
    hard = [grow(e[0], 2) for e in esc.values()] + [(c[0] - 3, c[1] - 3, c[0] + 3, c[1] + 3) for c in cols]
    hard += [grow(st[1], 2) for st in STAIRS] + [grow(SHELTER, 2)] + [grow(r, 2) for r in g_pavilions()]
    avoid = [grow(r, 4) for nd in NODES.values() for _, r, _ in crosswalks(nd)]
    avoid += [grow(SHELTER, 4)] + [grow(r, 6) for _, r in forecourts()] + [grow(FORECOURT, -1)] + hard
    plan = [(k, p) for k, p in plan if not any(contains(a, *p) for a in hard)]
    out = dict(tree=[], lamp=[], bench=[], bin=[], bollard=[], planter=[], rack=[])
    for k, (x, y) in plan:
        if k == "tree":
            out["tree"].append([x, y])
    # benches and bins in the wide sidewalks' lamp slots, facing the sidewalk (back to the road); the Seoul site's
    # after the district's own (below)
    i = 0
    site_slots = [(k, p) for k, p in plan if k == "lamp" and any(contains(r, *p) for r in site_walk_rects())]
    for k, (x, y) in plan:
        if k == "lamp" and (k, (x, y)) in site_slots:
            continue
        if k == "lamp":
            face = slot_face(x, y)
            out["bench" if i % 2 == 0 else "bin"].append([x, y, face[0], face[1]])
            i += 1
        if k == "bench":
            face = (0, 1) if contains(POCKET_PARK, x, y) else (0, -1)
            out["bench"].append([x, y, face[0], face[1]])
    # lamps along every block side's furniture line, outside the fillets
    line = (G["curb_w"] + G["fz"]) / 2
    L = G["lamp"]
    for b in CORE_BLOCKS:
        out["lamp"] += kerb_lamps(b, avoid, out["tree"])
    for side, r in edge_strips().items():
        horizontal = side in "NS"
        a0, a1 = (r[0], r[2]) if horizontal else (r[1], r[3])
        face = dict(N=(0, 1), S=(0, -1), W=(-1, 0), E=(1, 0))[side]     # the street side of an edge strip
        fixed = (r[1] + line if side == "N" else r[3] - line) if horizontal else (r[2] - line if side == "W" else r[0] + line)
        a = (EDGE_E_ROW_Y0 if side == "E" else a0) + L["edge_step"] / 2   # the east row's phase (EDGE_E_ROW_Y0)
        while a < a0:
            a += L["edge_step"]
        while a <= a1:
            x, y = (a, fixed) if horizontal else (fixed, a)
            if not any(contains(q, x, y) for q in avoid):
                out["lamp"].append([round(x, 2), round(y, 2), -face[0], -face[1]])
            a += L["edge_step"]
    for b in SITE_BLOCKS:      # last, so the district's own lamps keep their order
        out["lamp"] += kerb_lamps(b, avoid, out["tree"])
    # bollards: a pair at each crosswalk end, on the crosswalk's two edges, just behind the curb
    Bo = G["bollard"]
    for nd in NODES.values():
        b = nd["box"]
        for leg, r, _ in crosswalks(nd):
            for end in (-1, 1):
                for edge in (0, 1):
                    if leg in "NS":
                        y = r[1] if edge == 0 else r[3]
                        x = b[2] if end > 0 else b[0]
                        d = 0
                        while g_depth(x + end * d, y) < G["curb_w"] + Bo["r"] + G["pole_set"] and d < FILLET:
                            d += 0.5
                        p = (x + end * d, y)
                    else:
                        x = r[0] if edge == 0 else r[2]
                        y = b[3] if end > 0 else b[1]
                        d = 0
                        while g_depth(x, y + end * d) < G["curb_w"] + Bo["r"] + G["pole_set"] and d < FILLET:
                            d += 0.5
                        p = (x, y + end * d)
                    if d < FILLET:
                        out["bollard"].append([round(p[0], 2), round(p[1], 2)])
    # planters flank each near tower's forecourt at the lobby; a bike rack on each forecourt
    Pl = G["planter"]
    off = DETAIL_BUILDINGS["lobby"]["proj"] + Pl["l"]       # past the lobby pavilion
    for n, r in forecourts():
        lx, ly = lobby_point(n)
        dx, dy = dict(N=(0, 1), S=(0, -1), E=(1, 0), W=(-1, 0))[LOBBY_FACE[n]]   # out from the lobby face
        if dx == 0:
            yy = ly + dy * off
            for xx in (r[0] + Pl["w"], r[2] - Pl["w"]):
                out["planter"].append([round(xx, 2), round(yy, 2), 0, 1])
            out["rack"].append([round(r[0] + Pl["w"], 2), round(ly + dy * (off + Pl["l"]), 2), 0, 1])
        else:
            xx = lx + dx * off
            for yy in (r[1] + Pl["w"], r[3] - Pl["w"]):
                out["planter"].append([round(xx, 2), round(yy, 2), 1, 0])
            out["rack"].append([round(lx + dx * (off + Pl["l"]), 2), round(r[1] + Pl["w"], 2), 1, 0])
    out["rack"].append([SHELTER[0] - G["rack"]["l"], (SHELTER[1] + SHELTER[3]) / 2, 1, 0])
    out["bin"].append([SHELTER[2] + G["bin"]["w"] * 2, (SHELTER[1] + SHELTER[3]) / 2, 0, -1])
    for _, (x, y) in site_slots:
        face = slot_face(x, y)
        out["bench" if i % 2 == 0 else "bin"].append([x, y, face[0], face[1]])
        i += 1
    return out


def slot_face(x, y):
    """A lamp slot's bench or bin faces into its block from the nearest side (its back to the road)."""
    b = [q for q in BLOCKS if contains(q["rect"], x, y)][0]["rect"]
    side = min((abs(x - b[0]), "W"), (abs(x - b[2]), "E"), (abs(y - b[1]), "S"), (abs(y - b[3]), "N"))[1]
    return dict(W=(1, 0), E=(-1, 0), S=(0, 1), N=(0, -1))[side]


def kerb_lamps(b, avoid, trees):
    """A block's lamps along each sidewalk's furniture line, outside the fillets, clear of avoid and the trees."""
    line = (G["curb_w"] + G["fz"]) / 2
    L = G["lamp"]
    out = []
    x0, y0, x1, y1 = b["rect"]
    for side, sw in b["sw"].items():
        if not sw:
            continue
        wide = sw >= 12
        step = 2 * FURNITURE_STEP["tree"] if wide else L["step"]
        first = 14 + FURNITURE_STEP["tree"] / 2 if wide else FILLET + L["step"] / 2
        if side in "SN":
            a0, a1, fixed = x0, x1, (y0 + line if side == "S" else y1 - line)
        else:
            a0, a1, fixed = y0, y1, (x0 + line if side == "W" else x1 - line)
        face = dict(S=(0, 1), N=(0, -1), W=(1, 0), E=(-1, 0))[side]
        a = a0 + first
        while a <= a1 - FILLET:
            x, y = (a, fixed) if side in "SN" else (fixed, a)
            if not any(contains(q, x, y) for q in avoid) and not any(math.dist((x, y), t) < 4 for t in trees):
                out.append([round(x, 2), round(y, 2), face[0], face[1]])
            a += step
    return out


# --- step A's checks and export ---------------------------------------------------------------
_GROUND = {}


def g_all(bld):
    if not _GROUND:
        esc = g_escalators(bld)
        deck = g_deck(esc, bld)
        arrows = g_arrow_legs()
        nodes = {}
        for nd in NODES.values():
            if not nd["signal"]:      # the service road's bends: no stop lines, crossings or signals
                nodes[nd["id"]] = dict(stops=[], zebras=[], poles=[], cabinet=None, missing=[])
                continue
            sig = g_signals(nd, arrows)
            nodes[nd["id"]] = dict(stops=g_stop_lines(nd), zebras=g_zebras(nd), **sig)
        _GROUND.update(regions=g_regions(), lines=g_markings(), nodes=nodes, esc=esc, deck=deck,
                       market=g_market(), furniture=g_furniture(bld, esc, deck["cols"]),
                       plates=g_ground_plates())
        g_mark_inline(_GROUND)
    return _GROUND


def check_ground(bld):
    print("\n6. the ground (step A: District.luau)")
    g = g_all(bld)
    ok = True
    roads = list(roadways().values())
    lanes = []
    for r in roads:
        lanes += subtract(r, [grow(m, -G["curb_w"]) for m in medians() if overlaps(m, r)])
    walks = [c for nd in NODES.values() for _, c, _ in crosswalks(nd)] + [nd["box"] for nd in NODES.values()]
    bad = [c for c in g["deck"]["cols"]
           if any(overlaps(grow((c[0], c[1], c[0], c[1]), G["col_r"]), q) for q in lanes + walks)]
    ok &= report(not bad, f"{len(g['deck']['cols'])} deck columns: none in a lane, a node or a crosswalk" +
                 ("" if not bad else f": {bad[:4]}"))
    spans = g_span_check(g["deck"]["cols"])
    worst = max(spans, key=lambda q: q[1])
    ok &= report(worst[1] <= G["span_max"], f"longest free deck span {worst[1]:.0f} ({worst[0]}), at most {G['span_max']}")
    missing = [k for k in ESCALATORS if k not in g["esc"]]
    ok &= report(not missing, f"an escalator for each of {', '.join(ESCALATORS)} (landing on the deck, clear of "
                 f"roads, sidewalks, lots, stairs and walker routes)" + ("" if not missing else f": none for {missing}"))
    unsig = [(k, n["missing"]) for k, n in g["nodes"].items() if n["missing"]]
    ok &= report(not unsig, "every approach of every node has its car heads" + ("" if not unsig else f": {unsig}"))
    big = [r for r in g["plates"] if max(r[2] - r[0], r[3] - r[1]) > G["max_part"]]
    ok &= report(not big, f"{len(g['plates'])} ground plates, none over {G['max_part']}")
    walk_len = sum(max(r[2] - r[0], r[3] - r[1]) for _, r in sidewalk_rects())
    nl = len(g["furniture"]["lamp"])
    print(f"    street lamps: {nl} (one per {walk_len / nl:.0f} of block sidewalk; edge strips at {G['lamp']['edge_step']})")
    print("    escalators: " + ", ".join(f"{k} {v[0]} up {v[1]}" for k, v in g["esc"].items()))
    under = [n for n, r in [(st[0], st[1]) for st in STAIRS] + [(k + " escalator", v[0]) for k, v in g["esc"].items()]
             if any(overlaps(r, d) for _, d, _ in DECK)]
    ok &= report(not under, "no stair or escalator reaches under a deck span (each meets its deck edge flush)" +
                 ("" if not under else ": " + ", ".join(under)))
    pav = [k for k, pts in g["furniture"].items() for q in pts if any(contains(r, q[0], q[1]) for r in g_pavilions())]
    pav += ["column" for c in g["deck"]["cols"] if any(contains(grow(r, G["col_r"]), c[0], c[1]) for r in g_pavilions())]
    ok &= report(not pav, "nothing of the ground stands in a street lobby pavilion (step B's)" +
                 ("" if not pav else ": " + ", ".join(pav)))
    return ok


def g_export(bld):
    g = g_all(bld)

    def run(r):
        d = dict(closed=r.get("closed", False), pts=[[round(v, 3) for v in p] for p in r["pts"]])
        for k in ("start", "finish"):
            if r.get(k):
                d[k] = r[k]
        return d
    regions = {}
    for k, reg in g["regions"].items():
        regions[k] = dict(slabs=[rr(r) + [f] for r, f in reg["slabs"]],
                          fills=[[[round(v, 3) for v in p] for p in f] for f in reg["fills"]],
                          curbs=[run(r) for r in reg["curbs"]],
                          aprons=[[[round(v, 3) for v in p] for p in a] for a in reg["aprons"]])
    lines = {k: dict(solid=[q + [c] for q, c in v["solid"]], dashed=[q + [a] for q, a in v["dashed"]],
                     drains=v["drains"]) for k, v in g["lines"].items()}
    nodes = {}
    for k, n in g["nodes"].items():
        poles = []
        for q in n["poles"]:
            heads = [[h["kind"]] + h["at"] + h["face"] + h["along"] + [h["approach"], h["phase"], h["lamps"], h["arrow"]]
                     for h in q["heads"]]
            blades = [b["at"] + b["along"] + b["face"] + [b["street"]] for b in q["blades"]]
            arms = [a["to"] + [a["z"]] for a in q["arms"]]
            poles.append(dict(at=q["at"], arms=arms, heads=heads, blades=blades))
        nodes[k] = dict(stops=[s["rect"] + [s["leg"]] for s in n["stops"]],
                        zebras=[z["rect"] + [z["along"]] for z in n["zebras"]], poles=poles, cabinet=n["cabinet"] or [])
    return dict(
        # rows: heads {kind, x, y, z, face x, y, along x, y, approach, phase, lamps, arrow}; blades {x, y, z,
        # along x, y, face x, y, street}; arms {to x, y, z}; stops and zebras {x0, y0, x1, y1, leg or along};
        # slabs {x0, y0, x1, y1, finish}; lines {x0, y0, x1, y1, colour or axis}; cols {x, y, span, axis};
        # furniture {x, y, face x, y}; street (StreetKit's pieces, street_plan): poles, benches, bins, planters, racks,
        # cafe_sets, boards, crates, carts, pots, deck_benches, deck_planters {x, y, face x, y}; lanterns and
        # bollards {x, y}; trees {x, y, seed}; medians and troughs' maple: maple_plan.py's records; joints by model
        # {x0, y0, x1, y1}; cafes: the cafe fronts' DP.BUILDINGS ids
        D=DETAIL_GROUND, road_z=ROAD_Z, plate_t=G["plate_t"], unit_ceiling_z=g["market"]["ceiling_z"],
        plates=[rr(r) for r in g["plates"]], pit=rr(PIT),
        edges={k: [rr(r) for r in v] for k, v in g_edge_rows().items()},
        regions=regions, lines=lines, nodes=nodes,
        deck=dict(slabs=g["deck"]["slabs"], guards=[run(r) for r in g["deck"]["guards"]], beams=g["deck"]["beams"],
                  cols=g["deck"]["cols"], cross=g["deck"]["cross"]),
        escalators=[dict(stair=k, rect=list(v[0]), high=v[1]) for k, v in g["esc"].items()],
        market={k: v for k, v in g["market"].items() if k != "ceiling_z"},
        pool=dict(rect=rr(POOL)), shelter=dict(rect=rr(SHELTER)),
        furniture=g["furniture"], bands=g_bands(),
        street=street_plan(g, bld),
        tails=g_tails(g),
    )


def g_bands():
    """Sidewalk bands by model: the dark-sett furniture band along each curb (from the curb's inner face to fz)
    between the fillets (the walk past it has the street's paving joints, street_plan)."""
    out = {}
    w, fz = G["curb_w"], G["fz"]
    for model, r, side, sw, c0, c1 in st_sides():
        horizontal = side in "SN"
        a0, a1 = ((r[0], r[2]) if horizontal else (r[1], r[3]))
        a0, a1 = a0 + c0, a1 - c1
        e = dict(S=r[1], N=r[3], W=r[0], E=r[2])[side]
        sg = 1 if side in "SW" else -1
        f0, f1 = sorted((e + sg * w, e + sg * fz))
        q = (a0, f0, a1, f1) if horizontal else (f0, a0, f1, a1)
        if q[2] - q[0] > 1e-6 and q[3] - q[1] > 1e-6:
            out.setdefault(model, []).append(rr(q))
    return out


def g_tails(g):
    """How each stair's and escalator's side guards end at their high edge (by side -1, 1): "inline"
    where a deck or pit guard run starts on that side's plane (it carries on along it), else "corner"
    (a guard runs across the plane: the side guard's level tail runs on to its far face)."""
    ends = []
    for run in g["deck"]["guards"] + g["market"]["guards"]:
        p = run["pts"]
        ends += [(p[0], run.get("start")), (p[-1], run.get("finish"))]
    return {name: ["inline" if any(math.dist(q, e) < 1e-3 and k == "inline" for e, k in ends) else "corner"
                   for q, _ in sides]
            for name, sides in g_side_points(g).items()}


def g_side_points(g):
    """Each stair's and escalator's side planes where they cross into the deck: name -> [(point, u)] by
    side -1, 1 (District's convention: the plane lies along n = (u_y, -u_x) from the centre line), the
    point gw / 2 past the high edge, where a guard run along the deck's edge has its centre line."""
    gw = max(G["shoe"]["w"], G["rail"]["w"], G["glass_t"])
    out = {}
    items = [(st[0], st[1], st[2]) for st in STAIRS] + [(k + " escalator", v[0], v[1]) for k, v in g["esc"].items()]
    for name, r, hi in items:
        u = dict(N=(0, 1), S=(0, -1), E=(1, 0), W=(-1, 0))[hi]
        n = (u[1], -u[0])
        cx, cy = (r[0] + r[2]) / 2, (r[1] + r[3]) / 2
        half_len = abs(u[0]) * (r[2] - r[0]) / 2 + abs(u[1]) * (r[3] - r[1]) / 2
        half_w = abs(u[1]) * (r[2] - r[0]) / 2 + abs(u[0]) * (r[3] - r[1]) / 2
        out[name] = [((cx + u[0] * (half_len + gw / 2) + n[0] * side * (half_w - gw / 2),
                       cy + u[1] * (half_len + gw / 2) + n[1] * side * (half_w - gw / 2)), u) for side in (-1, 1)]
    return out


def g_mark_inline(g):
    """A guard run that ends where a stair's side guard comes in along its own line is "inline" there."""
    pts = [q for v in g_side_points(g).values() for q in v]
    for run in g["deck"]["guards"] + g["market"]["guards"]:
        p = run["pts"]
        for key, a, b in (("start", p[0], p[1]), ("finish", p[-1], p[-2])):
            for q, u in pts:
                if math.dist(a, q) < 1e-3 and abs((b[0] - a[0]) * u[1] - (b[1] - a[1]) * u[0]) < 1e-6:
                    run[key] = "inline"


# ======================================================================================
# part estimate
# ======================================================================================
PARTS = dict(
    road_slab=(1, "one asphalt slab per street segment between nodes"),
    curb_per_40=(2, "curb and gutter pieces per 40 studs of curb"),
    sidewalk_per_40=(2, "paving slab plus a joint band per 40 studs of sidewalk"),
    lane_dash=(1, "a dashed lane line: 6 painted, 6 gap"),
    edge_line_per_80=(1, "solid centre and edge lines per 80 studs"),
    zebra_stripe=(1, "crosswalk stripes 1 wide at 2 pitch, plus the diagonal scramble marks"),
    stop_line=(1, "one per approach"),
    median_per_24=(4, "median curb pair, soil and a shrub per 24 studs"),
    fillet=(3, "corner curb as three wedges"),
    shop_ground=(34, "ground storey: glazed shopfront, mullions, door, lit interior panel, awning, sill, sign slot"),
    shop_upper=(14, "per upper storey on the street face: windows, mullions, slab edge, spandrel"),
    shop_side=(6, "per storey on an exposed side wall"),
    shop_roof=(8, "parapet, roof slab, plant box, water tank"),
    edge_storey=(6, "outer frontage per storey: facade slab with banded windows"),
    back_storey=(6, "back building per storey: walls with banded windows on the faces seen over the rows"),
    sign_blade=(3, "vertical blade sign (Seoul style) per upper storey on a third of shophouses"),
    deck_per_16=(7, "deck slab, two glass guards, two rails, and a column with cap every 32"),
    stair=(40, "24 treads + stringers + rails; escalators add 20"),
    escalator=(20, "escalator body, steps band, rails"),
    market=(400, "sunken market: retaining walls, coping, stalls, lights"),
    pool=(40, "reflecting pool: basin, coping, water, stepping stones"),
    canopy=(60, "lobby canopy: slab, brass edge, posts, soffit lights"),
    signal_head=(7, "car signal: housing, three lamps, visor, back plate, bracket"),
    ped_head=(4, "pedestrian signal: housing, two lamps, countdown"),
    signal_pole=(6, "pole, mast arm, base, cabinet, push-button, street name blade"),
    street_piece=(11.5, "a street piece (StreetKit: tree, lamp, seokdeung, bench, bin, bollard, planter, rack, cafe "
                  "set, board, crate, cart, pot, trough with its maple) on average: the Furniture chunks built on the "
                  "mock over street_footprints' pieces"),
    shelter=(30, "transit stop: roof, glass, bench, route board, map"),
    car=(45, "an original EV: body, glass, wheels, lights"),
    bus=(80, "a city bus"),
    enterable=(300, "the user's figure for each enterable shop interior"),
    walker=(20, "R15 NPC with clothing (6a's look pool)"),
)


def estimate(bld):
    c = PARTS
    f = {}
    roads = 0
    for s in STREETS:
        r = street_at(s, 0)
        length = (r[2] - r[0]) if s["axis"] == "EW" else (r[3] - r[1])
        nodes = len([nd for nd in NODES.values() if nd[("ew" if s["axis"] == "EW" else "ns")] == s["id"]])
        roads += c["road_slab"][0] * max(nodes - 1, 1)
        roads += c["curb_per_40"][0] * 2 * length / 40
        lines = 2 * s["lanes"] - 2 + (0 if s["median"] else 0)
        roads += c["lane_dash"][0] * lines * length / 12
        roads += c["edge_line_per_80"][0] * 3 * length / 80
    roads += sum(c["sidewalk_per_40"][0] * max(r[2] - r[0], r[3] - r[1]) / 40 for _, r in sidewalk_rects())
    roads += sum(c["sidewalk_per_40"][0] * max(r[2] - r[0], r[3] - r[1]) / 40 for r in edge_strips().values())
    roads += sum(c["sidewalk_per_40"][0] * max(r[2] - r[0], r[3] - r[1]) / 40 for r in site_walk_rects())
    roads += sum(c["median_per_24"][0] * (r[2] - r[0]) / 24 for r in medians())
    for nd in NODES.values():
        roads += c["fillet"][0] * 4
        if nd["signal"]:
            roads += sum(c["zebra_stripe"][0] * ln / 2 for _, _, ln in crosswalks(nd)) + 2 * 20
            roads += c["stop_line"][0] * len(nd["legs"])
    f["streets, curbs, markings"] = roads
    b = 0
    back = 0
    edge = 0
    signs = 0
    for bd in bld:
        r = bd["rect"]
        front = (r[2] - r[0]) if bd["front"] in "NS" else (r[3] - r[1])
        scale = max(front / 32, 0.6)
        if bd["tag"] == "edge":
            edge += c["edge_storey"][0] * bd["storeys"] * scale + 4
            continue
        if bd["tag"] == "back":
            back += c["back_storey"][0] * bd["storeys"] + c["shop_roof"][0]
            continue
        b += (c["shop_ground"][0] + c["shop_upper"][0] * (bd["storeys"] - 1)) * scale
        b += c["shop_side"][0] * bd["storeys"] + c["shop_roof"][0]
        if hash(bd["rect"]) % 3 == 0:
            signs += c["sign_blade"][0] * (bd["storeys"] - 1)
    f["shophouses (street and alley rows)"] = b
    f["edge frontage (outer side of the edge streets)"] = edge
    f["back buildings (block interiors)"] = back
    f["signs"] = signs
    f["enterable shops"] = c["enterable"][0] * len([x for x in bld if x.get("shop")])
    deck = sum(c["deck_per_16"][0] * max(r[2] - r[0], r[3] - r[1]) / 16 *
               (max(1, min(r[2] - r[0], r[3] - r[1]) / 16)) for _, r, _ in DECK)
    deck += c["stair"][0] * len(STAIRS) + c["escalator"][0] * len(ESCALATORS)
    f["deck, bridges, stairs"] = deck
    f["plaza, market, pool, canopy"] = c["market"][0] + c["pool"][0] + c["canopy"][0] + 2 * (STONE_N[2] - STONE_N[0]) / 8
    furn_parts = c["street_piece"][0] * len(street_footprints(street_plan(g_all(bld), bld))) + c["shelter"][0]
    f["street furniture and trees"] = furn_parts
    sig = 0
    for nd in NODES.values():
        if nd["signal"]:
            legs = len(nd["legs"])
            sig += legs * (2 * c["signal_head"][0] + c["signal_pole"][0]) + 2 * legs * c["ped_head"][0]
    f["signals"] = sig
    ncars = [ty for L in LOOPS for pl in L["platoons"] for ty in pl]
    f["cars"] = sum(c["bus"][0] if ty == "bus" else c["car"][0] for ty in ncars)
    f["pedestrian NPCs"] = c["walker"][0] * WALKERS_PER_ROUTE * len(ped_routes())
    return f


# ======================================================================================
# drawing
# ======================================================================================
SC = 1.0                       # px per stud
VIEW = (-500, -840, 2140, 900)  # plan window x0, y0, x1, y1: the district, the boulevard's extension and the
                                # service road to the loading yard
MARG_TOP, MARG_RIGHT = 90, 380
WIDTH = int((VIEW[2] - VIEW[0]) * SC) + MARG_RIGHT
HEIGHT = int((VIEW[3] - VIEW[1]) * SC) + MARG_TOP + 20


def X(x):
    return (x - VIEW[0]) * SC


def Y(y):
    return MARG_TOP + (VIEW[3] - y) * SC


def R(r, **a):
    attrs = " ".join(f'{k.replace("_", "-")}="{v}"' for k, v in a.items())
    return (f'<rect x="{X(r[0]):.1f}" y="{Y(r[3]):.1f}" width="{(r[2] - r[0]) * SC:.1f}" '
            f'height="{(r[3] - r[1]) * SC:.1f}" {attrs}/>')


def T(x, y, s, size=11, **a):
    a.setdefault("fill", "#222")
    a.setdefault("text_anchor", "middle")
    attrs = " ".join(f'{k.replace("_", "-")}="{v}"' for k, v in a.items())
    return f'<text x="{X(x):.1f}" y="{Y(y):.1f}" font-size="{size}" {attrs}>{s}</text>'


def L_(a, b, **k):
    attrs = " ".join(f'{q.replace("_", "-")}="{v}"' for q, v in k.items())
    return f'<line x1="{X(a[0]):.1f}" y1="{Y(a[1]):.1f}" x2="{X(b[0]):.1f}" y2="{Y(b[1]):.1f}" {attrs}/>'


def storey_fill(n):
    shade = {1: "#e6dccb", 2: "#ddd1bc", 3: "#d2c4ab", 4: "#c3b393", 5: "#b09d7b", 6: "#9a8664"}
    return shade.get(n, "#9a8664")


def svg(bld, furn, pieces, seen):
    o = [f'<rect width="{WIDTH}" height="{HEIGHT}" fill="#f5f2ec"/>']
    o.append('<defs><pattern id="hatch" width="6" height="6" patternUnits="userSpaceOnUse" patternTransform="rotate(45)">'
             '<line x1="0" y1="0" x2="0" y2="6" stroke="#3a6ea5" stroke-width="2"/></pattern>'
             '<pattern id="steps" width="4" height="4" patternUnits="userSpaceOnUse">'
             '<line x1="0" y1="0" x2="4" y2="0" stroke="#555" stroke-width="1"/></pattern>'
             '<marker id="arr" viewBox="0 0 6 6" refX="3" refY="3" markerWidth="5" markerHeight="5" orient="auto">'
             '<path d="M0,0 L6,3 L0,6 z" fill="context-stroke"/></marker></defs>')
    # ground: blocks and edge strips
    for b in BLOCKS:
        o.append(R(b["rect"], fill="#e9e4da", stroke="#b8b0a0", stroke_width=0.5))
    # roads
    for k, r in roadways().items():
        o.append(R(r, fill="#4a4d52"))
    for r in medians():
        o.append(R(r, fill="#6f9a5a"))
    # sidewalks
    for _, r in sidewalk_rects():
        o.append(R(r, fill="#cfc8bb"))
    for r in edge_strips().values():
        o.append(R(r, fill="#cfc8bb"))
    for r in site_walk_rects():
        o.append(R(r, fill="#cfc8bb"))
    # lane lines (dashed between same-direction lanes, solid centre)
    for s in STREETS:
        r = street_at(s, 0)
        for d in (-1, 1):
            for i in range(1, s["lanes"]):
                off = s["median"] / 2 + i * LANE
                if s["axis"] == "EW":
                    y = s["c"] + d * off
                    o.append(L_((r[0], y), (r[2], y), stroke="#eee", stroke_width=0.8, stroke_dasharray="6 6"))
                else:
                    x = s["c"] + d * off
                    o.append(L_((x, r[1]), (x, r[3]), stroke="#eee", stroke_width=0.8, stroke_dasharray="6 6"))
        if not s["median"]:
            if s["axis"] == "EW":
                o.append(L_((r[0], s["c"]), (r[2], s["c"]), stroke="#e8c547", stroke_width=1))
            else:
                o.append(L_((s["c"], r[1]), (s["c"], r[3]), stroke="#e8c547", stroke_width=1))
    # node boxes, crosswalks, stop lines, signals
    for nd in NODES.values():
        o.append(R(nd["box"], fill="#4a4d52"))
        if not nd["signal"]:
            continue
        for leg, r, _ in crosswalks(nd):
            o.append(R(r, fill="none", stroke="none"))
            if leg in "NS":
                for x in frange(r[0] + 1.5, r[2] - 1.5, 2):
                    o.append(L_((x, r[1]), (x, r[3]), stroke="#f4f4f4", stroke_width=1 * SC))
            else:
                for y in frange(r[1] + 1.5, r[3] - 1.5, 2):
                    o.append(L_((r[0], y), (r[2], y), stroke="#f4f4f4", stroke_width=1 * SC))
        x0, y0, x1, y1 = nd["box"]
        o.append(L_((x0, y0), (x1, y1), stroke="#f4f4f4", stroke_width=0.6, stroke_dasharray="2 2"))
        o.append(L_((x0, y1), (x1, y0), stroke="#f4f4f4", stroke_width=0.6, stroke_dasharray="2 2"))
        for cx, cy in ((x0 - 2, y0 - 2), (x1 + 2, y0 - 2), (x0 - 2, y1 + 2), (x1 + 2, y1 + 2)):
            o.append(f'<circle cx="{X(cx):.1f}" cy="{Y(cy):.1f}" r="2.6" fill="#1e8449" stroke="#111" stroke-width="0.6"/>')
    # plazas and alleys
    for n, r, lv, k in walkways():
        if k == "plaza":
            o.append(R(r, fill="#d9d2c4"))
        if k == "alley":
            o.append(R(r, fill="#d6cdb8"))
    o.append(R(STONE_N, fill="#cbc2b0"))
    o.append(R(FORECOURT, fill="#cbc2b0"))
    o.append(R(POOL, fill="#7fa7c4", stroke="#4f7c9b", stroke_width=1))
    o.append(R(SUNKEN, fill="#a99f8b", stroke="#5a5040", stroke_width=1.5))
    for r in STALLS:
        o.append(R(r, fill="#8a6d4b"))
    o.append(R(POCKET_PARK, fill="#a9c48f"))
    # buildings
    for bd in bld:
        r = bd["rect"]
        o.append(R(r, fill=storey_fill(bd["storeys"]) if bd["level"] == "street" else "#b9ab90",
                   stroke="#7a6d58", stroke_width=0.6, opacity=0.95 if bd["tag"] != "edge" else 0.6))
        # frontage tick
        x0, y0, x1, y1 = r
        fr = dict(N=((x0, y1), (x1, y1)), S=((x0, y0), (x1, y0)), E=((x1, y0), (x1, y1)), W=((x0, y0), (x0, y1))).get(bd["front"])
        if fr:
            o.append(L_(fr[0], fr[1], stroke="#2b5d8a" if bd["sign"] == "unlit" else "#e0a030", stroke_width=1.6))
        if bd["tag"] not in ("edge",) and (r[2] - r[0]) * (r[3] - r[1]) > 500:
            o.append(T((x0 + x1) / 2, (y0 + y1) / 2 - 3, str(bd["storeys"]), size=8, fill="#4a3f30"))
        if bd.get("shop"):
            sh = bd["shop"]
            o.append(R(sh["rect"], fill="#f3d27a", stroke="#8a5a00", stroke_width=1.5))
            o.append(f'<circle cx="{X(sh["door"][0]):.1f}" cy="{Y(sh["door"][1]):.1f}" r="2.5" fill="#8a5a00"/>')
            o.append(T(sh["rect"][0] + (sh["rect"][2] - sh["rect"][0]) / 2, sh["rect"][3] + 3, sh["kind"], size=9,
                       fill="#6b4500", font_weight="bold"))
    # towers
    for name, r in tower_rects().items():
        o.append(R(r, fill="#3b3833" if name != "Dalbit" else "#22201d", stroke="#111", stroke_width=1))
        cx, cy = (r[0] + r[2]) / 2, (r[1] + r[3]) / 2
        label = name if name not in TOWERS else f'{name}  {TOWERS[name]["design"].replace("_", " ")}'
        o.append(T(cx, cy + 4, label, size=14, fill="#fff", font_weight="bold"))
        if name in NEAR or name == "Dalbit":
            lx, ly = lobby_point(name)
            o.append(f'<circle cx="{X(lx):.1f}" cy="{Y(ly):.1f}" r="4" fill="#f0c040" stroke="#000"/>')
            o.append(T(cx, cy - 12, "lobby" + (" (G)" if name == "Dalbit" else ""), size=10, fill="#f0c040"))
    o.append(R(LOBBY_HALL, fill="#5a4a32", stroke="#c9a85a", stroke_width=1))
    o.append(T((LOBBY_HALL[0] + LOBBY_HALL[2]) / 2, 60, "G lobby hall (double height)", size=9, fill="#f0dca0"))
    o.append(R(tuple(CORE), fill="#2c2c2c", stroke="#c9a85a", stroke_width=1))
    o.append(T((CORE[0] + CORE[2]) / 2, (CORE[1] + CORE[3]) / 2, "lift core", size=9, fill="#c9a85a"))
    o.append(R(CANOPY, fill="none", stroke="#c9a85a", stroke_width=1.2, stroke_dasharray="4 2"))
    # deck, bridges, stairs
    for n, r, k in DECK:
        o.append(R(r, fill="url(#hatch)", stroke="#1f4e79", stroke_width=1.2, opacity=0.85))
    for st in STAIRS:
        o.append(R(st[1], fill="url(#steps)", stroke="#222", stroke_width=1))
        hl = stair_landing(st, "high")
        o.append(R(hl, fill="#c0392b"))
    # transit stop
    o.append(R(SHELTER, fill="#2e4053"))
    o.append(T((SHELTER[0] + SHELTER[2]) / 2, SHELTER[1] - 12, "transit stop", size=10, fill="#2e4053", font_weight="bold"))
    # furniture
    for k, (x, y) in furn:
        if k == "tree":
            o.append(f'<circle cx="{X(x):.1f}" cy="{Y(y):.1f}" r="{4 * SC:.1f}" fill="#4f7d3a" opacity="0.8"/>')
        elif k == "lamp":
            o.append(f'<circle cx="{X(x):.1f}" cy="{Y(y):.1f}" r="1.5" fill="#f0c040" stroke="#333" stroke-width="0.5"/>')
        elif k == "bench":
            o.append(R((x - 4, y - 1, x + 4, y + 1), fill="#6b4f2a"))
    # car loops and slots at t = 0
    for L in LOOPS:
        p = L["path"]
        pts = " ".join(f"{X(x):.1f},{Y(y):.1f}" for x, y in zip(p["xs"][::6], p["ys"][::6]))
        o.append(f'<polyline points="{pts}" fill="none" stroke="{L["colour"]}" stroke-width="1.2" opacity="0.9" '
                 f'stroke-dasharray="10 4"/>')
        for car in [c for c in cars() if c["loop"] == L["id"]]:
            s, x, y, h = car_state(L, car, 0.0)
            poly = poly_obb(x, y, h, car["len"], car["wid"])
            o.append('<polygon points="' + " ".join(f"{X(a):.1f},{Y(b):.1f}" for a, b in poly) +
                     f'" fill="{L["colour"]}" stroke="#000" stroke-width="0.6"/>')
    # pedestrian routes
    for name, pts in ped_routes():
        ps = " ".join(f"{X(x):.1f},{Y(y):.1f}" for x, y, _ in pts + pts[:1])
        o.append(f'<polyline points="{ps}" fill="none" stroke="#d81b60" stroke-width="1.4" stroke-dasharray="2 3"/>')
    # street labels
    for s in STREETS:
        r = street_at(s, 0)
        lab = f'{s["name"]} {s["kr"]}  {s["width"]:.0f} + walks {s["sw"][0]}/{s["sw"][1]}  ({s["lanes"] * 2} lanes)'
        if s["axis"] == "EW":
            x = (r[0] + r[2]) / 2 - (120 if s["id"] == "BV" else 0)
            o.append(T(x, s["c"] - 3, lab, size=11, fill="#fff", font_weight="bold"))
        else:
            x, y = s["c"], (r[1] + r[3]) / 2 + (60 if s["id"] == "AV" else 0)
            o.append(f'<text x="{X(x) + 4:.1f}" y="{Y(y):.1f}" font-size="11" fill="#fff" font-weight="bold" '
                     f'text-anchor="middle" transform="rotate(-90 {X(x) + 4:.1f} {Y(y):.1f})">{lab}</text>')
    for b in CORE_BLOCKS:
        x0, y0, x1, y1 = b["rect"]
        o.append(T(x0 + 6, y1 - 12, "block " + b["id"], size=10, fill="#6a6050", text_anchor="start", font_style="italic"))
    for c in site_plate_cuts():
        o.append(R(c, fill="none", stroke="#8a5a00", stroke_width=1.2, stroke_dasharray="8 4"))
    yd = rect_of(SITE["Yard"])
    o.append(R(yd, fill="none", stroke="#2e4053", stroke_width=1.2, stroke_dasharray="4 3"))
    o.append(T((yd[0] + yd[2]) / 2, yd[3] + 4, "loading yard (Seoul site)", size=10, fill="#2e4053"))
    o.append(T((SUNKEN[0] + SUNKEN[2]) / 2, -125, f"sunken market {SUNKEN_Z}", size=10, fill="#fff", font_weight="bold"))
    o.append(T((POOL[0] + POOL[2]) / 2, -92, "pool", size=9, fill="#fff"))
    # title, legend, scale
    o.append(f'<text x="16" y="34" font-size="24" fill="#222" font-weight="bold">Dalbit ground district: phase 5o draft '
             f'(plan north up, {SC:g} px per stud)</text>')
    o.append(f'<text x="16" y="60" font-size="13" fill="#444">Ground z {GROUND_Z:.0f}. Deck +{DECK_Z} (hatched), '
             f'sunken market {SUNKEN_Z}. Streets: name, roadway width + sidewalks. Buildings shaded by storeys '
             f'(number); frontage line blue = unlit sign, amber = lit sign. Car loops dashed with the 40 slots at t = 0; '
             f'walker routes dotted pink.</text>')
    lx = WIDTH - MARG_RIGHT + 20
    ly = MARG_TOP + 10
    leg = [("#22201d", "tower footprint (+ lobby dot)"), ("#4a4d52", "roadway"), ("#6f9a5a", "planted median"),
           ("#cfc8bb", "sidewalk"), ("#d9d2c4", "plaza / forecourt"), ("#d6cdb8", "alley (pedestrian)"),
           ("#a99f8b", "sunken market"), ("url(#hatch)", "deck and bridges +%d" % DECK_Z),
           ("url(#steps)", "stair (red = top)"), ("#f3d27a", "enterable shop (door dot)"),
           ("#1e8449", "signal pole")]
    for i, (fill, lab) in enumerate(leg):
        o.append(f'<rect x="{lx}" y="{ly + i * 22}" width="18" height="14" fill="{fill}" stroke="#333" stroke-width="0.5"/>')
        o.append(f'<text x="{lx + 26}" y="{ly + i * 22 + 12}" font-size="12" fill="#222">{lab}</text>')
    ly += len(leg) * 22 + 10
    for i, n in enumerate(range(1, 7)):
        o.append(f'<rect x="{lx + i * 26}" y="{ly}" width="24" height="14" fill="{storey_fill(n)}" stroke="#555" stroke-width="0.5"/>')
        o.append(f'<text x="{lx + i * 26 + 12}" y="{ly + 11}" font-size="10" text-anchor="middle">{n}</text>')
    o.append(f'<text x="{lx}" y="{ly + 30}" font-size="12">storeys (ground {GROUND_STOREY}, then {FLOOR:g} each)</text>')
    ly += 50
    for i, L in enumerate(LOOPS):
        n = sum(len(p) for p in L["platoons"])
        o.append(f'<line x1="{lx}" y1="{ly + i * 20 + 6}" x2="{lx + 22}" y2="{ly + i * 20 + 6}" stroke="{L["colour"]}" '
                 f'stroke-width="3"/>')
        o.append(f'<text x="{lx + 28}" y="{ly + i * 20 + 10}" font-size="11">{L["id"]}: {n} cars, lap '
                 f'{L["prof"]["T"]:.0f} s</text>')
    ly += len(LOOPS) * 20 + 14
    o.append(f'<text x="{lx}" y="{ly}" font-size="11">Signals: cycle {CYCLE} s; A east-west, B north-south,</text>')
    o.append(f'<text x="{lx}" y="{ly + 16}" font-size="11">P pedestrian scramble (all walk).</text>')
    # scale bar and north
    bx, by = 20, HEIGHT - 20
    o.append(f'<line x1="{bx}" y1="{by}" x2="{bx + 100 * SC}" y2="{by}" stroke="#222" stroke-width="3"/>')
    o.append(f'<text x="{bx}" y="{by - 6}" font-size="12">100 studs (~{100 * M_PER_STUD:.0f} m)</text>')
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{WIDTH}" height="{HEIGHT}" viewBox="0 0 {WIDTH} {HEIGHT}" '
            f'font-family="Helvetica, Arial">' + "".join(o) + "</svg>")


# ======================================================================================
# export
# ======================================================================================
def lua(v, ind=1):
    """context_plan.py's Luau writer, plus ["key"] for keys that are not identifiers (NE-a)."""
    if isinstance(v, dict):
        pad = "\t" * (ind + 1)
        def key(k):
            return k if re.fullmatch(r"[A-Za-z_][A-Za-z0-9_]*", k) else f'["{k}"]'
        return "{\n" + "".join(f"{pad}{key(k)} = {lua(x, ind + 1)},\n" for k, x in v.items()) + "\t" * ind + "}"
    if isinstance(v, (list, tuple)):
        return "{" + ", ".join(lua(x, ind) for x in v) + "}"
    return CP["lua"](v, ind)


def r1(v):
    return round(v, 2) if isinstance(v, float) else v


def rr(r):
    return [r1(float(v)) for v in r]


def export_luau(path_out, bld, furn):
    loops = []
    for L in LOOPS:
        p, prof = L["path"], L["prof"]
        # the lane polyline (straights joined by sampled turns); s = 0 is the anchor stop line,
        # `anchor` along the polyline from its first point
        pts = [[round(x, 3), round(y, 3)] for x, y in p["poly"]]
        loops.append(dict(
            id=L["id"], length=round(prof["L"], 3), period=r1(prof["T"]), start=r1(prof["t_start"]),
            cycles=prof["cycles"], cruise=prof["cruise"], anchor=round(prof["k0"] * p["ds"], 3), points=pts,
            profile=[[round(t, 3), round(s, 3), round(v, 3), round(a, 4), round(d, 3)] for t, s, v, a, d in prof["segs"]],
            platoons=L["platoons"],
        ))
    car_list = [dict(loop=c["loop"], type=c["type"], delay=r1(float(c["delay"])), back=r1(float(c["back"])))
                for c in cars()]
    nodes = []
    for nd in NODES.values():
        nodes.append(dict(id=nd["id"], x=nd["x"], y=nd["y"], box=rr(nd["box"]), legs=nd["legs"],
                          signal=nd["signal"], offset=nd["offset"],
                          crosswalks=[dict(leg=l, rect=rr(r)) for l, r, _ in crosswalks(nd)] if nd["signal"] else []))
    free = walk_free(bld)
    data = dict(
        GROUND_Z=GROUND_Z,
        LEVELS=LEVELS,
        DECK=dict(z=DECK_Z, depth=DECK_DEPTH, spans=[dict(id=n, rect=rr(r), kind=k) for n, r, k in DECK]),
        STAIRS=[dict(id=s[0], rect=rr(s[1]), high=s[2], low_level=s[3], high_level=s[4],
                     escalator=s[0] in ESCALATORS) for s in STAIRS],
        STREETS=[dict(id=s["id"], name=s["name"], kr=s["kr"], axis=s["axis"], c=s["c"], span=list(s["span"]),
                      lanes=s["lanes"], median=s["median"], sidewalks=list(s["sw"]), rect=rr(street_at(s, 0)),
                      **core_export(s))
                 for s in STREETS],
        LANE=LANE, FILLET=FILLET, MEDIANS=[rr(r) for r in medians()],
        NODES=nodes,
        SIGNALS=dict(cycle=CYCLE, reaction=REACTION, phases=[dict(name=n, green=g, amber=a, allred=r) for n, g, a, r in PHASES]),
        BLOCKS=[dict(id=b["id"], rect=rr(b["rect"]), sidewalks=b["sw"]) for b in BLOCKS],
        SIDEWALKS=[rr(r) for _, r in sidewalk_rects()] + [rr(r) for r in edge_strips().values()]
        + [rr(r) for r in site_walk_rects()],
        SIDEWALK_SPREADS=sidewalk_spreads(),
        PLAZAS=dict(stone=rr(STONE_N), forecourt=rr(FORECOURT), south=rr(PLAZA_S), east=rr(PLAZA_E),
                    pool=rr(POOL), pocket_park=rr(POCKET_PARK),
                    lobby_hall=rr(LOBBY_HALL), lobby_doors=list(LOBBY_DOORS), lobby_h=LOBBY_H,
                    canopy=rr(CANOPY), canopy_z=CANOPY_Z,
                    towers=[dict(tower=n, rect=rr(r)) for n, r in plaza_rings()],
                    forecourts=[dict(tower=n, rect=rr(r)) for n, r in forecourts()]),
        SUNKEN=dict(rect=rr(SUNKEN), z=SUNKEN_Z, stalls=[rr(r) for r in STALLS]),
        ALLEYS=[dict(name=n, rect=rr(r)) for n, r in ALLEYS],
        TRANSIT=dict(shelter=rr(SHELTER), bus_front_x=BUS_STOP_FRONT, dwell=BUS_DWELL),
        LOBBIES={n: rr(lobby_point(n)) for n in NEAR + ["Dalbit"]},
        LOBBY_CHEEKS={n: rr(lobby_cheek(n)) for n in NEAR if lobby_cheek(n)},
        # rows, to keep the module small: x0, y0, x1, y1, front, storeys, sign, level, block, id (the building's seed
        # and the key SHOPS, BOUTIQUE, DETAIL_POLISH.vista and GROUND.street.cafes name it by)
        BUILDING_FIELDS=["x0", "y0", "x1", "y1", "front", "storeys", "sign", "level", "block", "id"],
        BUILDINGS=[rr(b["rect"]) + [b["front"], b["storeys"], b["sign"], b["level"], b["tag"], b["id"]] for b in bld],
        SHOPS=[dict(kind=b["shop"]["kind"], rect=rr(b["shop"]["rect"]), door=rr(b["shop"]["door"]), front=b["front"],
                    level=b["level"], building=b["id"]) for b in bld if b.get("shop")],
        STOREY=dict(ground=GROUND_STOREY, upper=FLOOR),
        DETAIL_BUILDINGS=DETAIL_BUILDINGS,
        DETAIL_SHOPS=DETAIL_SHOPS,
        BOUTIQUE=boutique_export(bld),
        DETAIL_POLISH=dict(DETAIL_POLISH, vista=polish_vista(bld)),
        KEEPERS={n: dict(at=rr(k["at"]), faces=rr(k["faces"]), level=k["level"], z=r1(float(k["z"])),
                         counter={q: (r1(float(v)) if q != "wall" else v) for q, v in k["counter"].items()})
                 for n, k in shop_keepers(bld).items()},
        TRIM_BACK=TRIM_BACK,
        REACH=REACH,
        FURNITURE={k: [rr(p) for q, p in furn if q == k] for k in sorted({q for q, _ in furn})},
        CAR_TYPES={k: dict(len=v["len"], wid=v["wid"], h=v["h"]) for k, v in CAR_TYPES.items()},
        MOTION=dict(accel=ACCEL, decel=DECEL, follow_lag=FOLLOW_LAG, rest_gap=REST_GAP, overhang=list(OVERHANG)),
        LOOPS=loops,
        CARS=car_list,
        TRAFFIC=traffic_export(),
        WALK=dict(speed=WALK_SPEED, per_route=WALKERS_PER_ROUTE,
                  routes=[dict(name=n, pts=[[r1(float(x)), r1(float(y)), lv] for x, y, lv in pts], free=free[n])
                          for n, pts in ped_routes()]),
        GROUND=g_export(bld),
        PLACES=places_export(g_all(bld)),
    )
    lines = ["-- Generated by studio/context/district_plan.py (the source of truth for the ground",
             "-- district; it prints the checks and draws the plan). Do not edit; change the script",
             "-- and re-export (laid out by StyLua). Units: studs. Plan frame: x east, y north; heights above the street",
             "-- (world Y = GROUND_Z + z, world X = x, world Z = -y).",
             "-- Car model (t = workspace:GetServerTimeNow()): a car's front is at s = S(t - delay) - back.",
             "-- S(u): tau = u - start, k = floor(tau / period), tau -= k * period; take the profile row",
             "-- {t0, s0, v0, a, dur} with t0 <= tau (constant acceleration); S = k * length + s0 + v0 * dt",
             "-- + a * dt^2 / 2 with dt = min(tau - t0, dur). s = 0 is the anchor stop line, `anchor` studs",
             "-- along `points` (a closed polyline) from points[1]. The front axle rides the polyline",
             "-- MOTION.overhang[1] x len behind the front; the rear axle trails it (a tractrix at",
             "-- wheelbase len x (1 - both overhangs)); the body lies along the axles.",
             "-- Walkers: at a crossing (consecutive waypoints across a road), wait for the P walk; start",
             "-- only while walk + flash left >= crossing length / WALK.speed. A route's free[k] is its leg k's",
             "-- (point k to the next) free width: the least room across it, square to it (walk_free).",
             "return {"]
    lines += [f"\t{k} = {lua(v)}," for k, v in data.items()]
    lines.append("}")
    Path(path_out).write_text(stylua("\n".join(lines) + "\n", Path(path_out)), encoding="utf-8")
    return Path(path_out).stat().st_size


STYLUA = "stylua"
STYLUA_CONFIG = HERE.parent.parent / "stylua.toml"


STYLUA_PASSES = 3   # StyLua settles the export's nested tables in two passes; one more proves it settled


def stylua(text, path):
    """text laid out by StyLua with the repo's config (the code-quality gate's check), as seoul_plan.py's exports,
    pass after pass until it stops changing (an error if it hasn't within STYLUA_PASSES)."""
    for _ in range(STYLUA_PASSES):
        try:
            done = subprocess.run([STYLUA, "--config-path", str(STYLUA_CONFIG), "--stdin-filepath", str(path), "-"],
                                  input=text, capture_output=True, text=True, check=False)
        except FileNotFoundError:
            raise RuntimeError(f"district_plan: {STYLUA} isn't on PATH (the code-quality gate needs it too)") from None
        if done.returncode != 0:
            raise RuntimeError(f"district_plan: {STYLUA} failed on {path.name}: {done.stderr.strip()}")
        if done.stdout == text:
            return text
        text = done.stdout
    raise RuntimeError(f"district_plan: {STYLUA} still changes {path.name} after {STYLUA_PASSES} passes")


# ---- brief 42: the roadways stay clear (the Seoul site's streets and walks among the district's) ----
FP_NAME, FP_PART, FP_POINTS = SEOUL["FP_NAME"], SEOUL["FP_PART"], SEOUL["FP_POINTS"]   # a footprint's keys


def check_footprint_setback(roads):
    """Every roadway and site walk at least SETBACK off every Seoul footprint polygon (the least printed)."""
    geom = SEOUL["GEOM"]                  # the Seoul site's plan polygons (seoul_landscape_geom)
    pieces = list(roads.items()) + [(f"site walk {b['id']}", b["rect"]) for b in SITE_BLOCKS]
    fps = SITE[SEOUL["FOOTPRINTS_KEY"]]
    gaps = [(geom["dist_poly_poly"](f[FP_POINTS], geom["box_poly"](r)), k, f"{f[FP_NAME]}'s {f[FP_PART]}")
            for k, r in pieces for f in fps]
    near = sorted(g for g in gaps if g[0] < SETBACK)
    for d, k, what in near[:6]:
        print(f"    {d:.1f} from {what}: {k}")
    least = min(gaps) if gaps else None
    return report(not near and least is not None, f"every roadway and site walk at least {SETBACK} off each of "
                  f"{len(fps)} Seoul footprints" + ("" if least is None else
                                                   f" (the least {least[0]:.1f}: {least[1]} to {least[2]})"))


def check_roadways(bld):
    """Nothing built or walked on stands on a roadway: no lot, building, sidewalk, edge strip or edge row, and no
    Seoul site walk overlaps any street's roadway (its medians are the roadway's own). No roadway or site walk comes
    within SETBACK of a tower's slot (the context towers' and Dalbit's) or of a Seoul footprint (SITE's Footprints:
    seoul_plan's ctx.footprints(), the Seoul towers' and any other section's), and no sidewalk stands on one."""
    print("\nI. the roadways (brief 42: the boulevard's extension and the service road among the district's streets)")
    roads = roadways()
    pieces = [(f"{b['tag']} lot {b['rect']}", b["rect"]) for b in bld]
    pieces += [("sidewalk " + n, r) for n, r in sidewalk_rects()]
    pieces += [(f"edge {k} {i}", r) for k, rs in g_edge_rows().items() for i, r in enumerate(rs)]
    pieces += [(f"site walk {b['id']} {b['rect']}", b["rect"]) for b in SITE_BLOCKS]
    bad = [(n, k) for n, r in pieces for k, q in roads.items() if overlaps(r, q)]
    for n, k in bad[:6]:
        print(f"    on the roadway of {k}: {n}")
    ok = report(not bad, f"{len(pieces)} lots, sidewalks, edge rows and site walks off all {len(roads)} roadways")
    slots = {n: grow(r, SETBACK) for n, r in tower_rects().items()}
    near = [(k, n) for k, q in roads.items() for n, s in slots.items() if overlaps(q, s)]
    near += [(f"site walk {b['id']}", n) for b in SITE_BLOCKS for n, s in slots.items() if overlaps(b["rect"], s)]
    near += [(f"sidewalk {k}", n) for k, r in sidewalk_rects() for n, s in tower_rects().items() if overlaps(r, s)]
    for k, n in near[:6]:
        print(f"    by tower {n}: {k}")
    ok &= report(not near, f"every roadway and site walk at least {SETBACK} off each of {len(slots)} towers' slots, "
                 "and no sidewalk on one")
    ok &= check_footprint_setback(roads)
    open_ = site_plate_cuts()
    holed = [(k, c) for k, q in roads.items() for c in open_ if overlaps(q, c)]
    holed += [(f"site walk {b['id']}", c) for b in SITE_BLOCKS for c in open_ if overlaps(b["rect"], c)]
    for k, c in holed[:6]:
        print(f"    over the plate's opening {c}: {k}")
    ok &= report(not holed, f"every roadway and site walk on the plate, off the Seoul site's {len(open_)} cuts and "
                 "openings")
    return ok
# ---- end brief 42 ----


# ---- 5o place settings (b1): the fall height under the district ----
def check_fall():
    """Workspace.FallenPartsDestroyHeight (context_plan.py FALL_Z) lies under the district's lowest built part."""
    print("\nF. place settings (Build5o.settings)")
    low = min(SUNKEN_Z - DETAIL_GROUND["market"]["slab"], ROAD_Z - DETAIL_GROUND["ground_t"],
              pool_bed() - DETAIL_GROUND["ground_t"])
    return report(GROUND_Z + low > CP["FALL_Z"], f"fall height {CP['FALL_Z']:.0f} under the lowest built part "
                  f"(z {low:g}, world {GROUND_Z + low:.0f})")
# ---- end 5o place settings ----


# ======================================================================================
def main():
    for L in LOOPS:
        L["path"] = build_path(L)
        L["prof"] = plan_loop(L, L["path"])
        L["prof"]["t_idx"] = [s[0] for s in L["prof"]["segs"]]
    bld = buildings()
    furn = furniture()
    walks = walkways()
    print(f"district plan: ground z {GROUND_Z:.0f}; deck +{DECK_Z} (bus {BUS_H} + margin {CLEAR_MARGIN} + sign band "
          f"{SIGN_ZONE} + structure {DECK_DEPTH}); sunken {SUNKEN_Z}; storeys {GROUND_STOREY} then {FLOOR:g}")
    print("streets: " + ", ".join(f"{s['name']} {s['width']:.0f}" for s in STREETS))
    ok = True
    ok &= check_footprints(bld, walks)
    ok &= check_setbacks()
    good, pieces, seen = check_walk(bld)
    ok &= good
    ok &= check_peds(pieces)
    ok &= check_walk_room(bld)
    ok &= check_traffic()
    ok &= check_clearance()
    ok &= check_ground(bld)
    ok &= check_places(bld)
    ok &= check_car_kit()
    ok &= check_keepers(bld)
    ok &= check_boutique(bld)
    ok &= check_fall()
    ok &= check_street(bld)
    ok &= check_roadways(bld)
    est = estimate(bld)
    nb = len([b for b in bld if b["tag"] != "edge"])
    ne = len([b for b in bld if b["tag"] == "edge"])
    print(f"\nbuildings: {nb} district lots + {ne} edge frontage; enterable shops: " +
          ", ".join(f"{b['shop']['kind']} {b['shop']['rect']}" for b in bld if b.get("shop")))
    total = sum(est.values())
    print("parts (method: plan item counts x per-item costs in PARTS):")
    for k, v in est.items():
        print(f"    {k:40} {v:8.0f}")
    print(f"    {'total':40} {total:8.0f}   (b1's district budget 50,000-70,000)")
    print("\nchecks", "PASS" if ok else "FAIL")
    for arg in sys.argv[1:]:
        if arg == "--car-samples":
            print("\n".join(car_samples()))
        elif arg.endswith(".boutique.svg"):
            Path(arg).write_text(boutique_svg(bld), encoding="utf-8")
        elif arg.endswith(".svg"):
            Path(arg).write_text(svg(bld, furn, pieces, seen), encoding="utf-8")
        elif arg.endswith(".luau"):
            size = export_luau(arg, bld, furn)
            print(f"wrote {arg} ({size} bytes)")
    return ok


if __name__ == "__main__":
    sys.exit(0 if main() else 1)
