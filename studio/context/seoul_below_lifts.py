#!/usr/bin/env python3
"""The five lifts below the Seoul 2100 stadium (brief 42 answers 44, 59 to 61; s5's fit-out contract): for every Lift
record, the shaft and, at each stop, the landing Moonlight's lift runtime (studio/lifts, b3's tower banks) binds, and
the bank record b3 reads (LiftFields). Pure Python 3, stdlib only; build emits rows into the section's writer.

What it builds (per Lift record `{id, shaft {cx, cy, yaw, w, d}, car {w, d, h}, door_yaw, stops: [{key, ko, en,
label, z, lobby: Room or None, head: bool, flush: bool (optional), enclosed: bool (optional), landing: str
(optional)}], top_z (optional)}`;
top_z, when given, is the shaft's top: its roof (or its head's) rises there, over the car's roof and gap; the void and
the stops are unchanged):
- The shaft (model `<id>_Shaft`): concrete walls WALL_T thick (the kit's back-of-house wall) inside the record's w by
  d (its outer envelope), round a clear void from the pit (the car's floor slab and running gap under the lowest stop)
  to the car's roof and gap over the top stop, a pit slab and a roof slab over the void. One door face: the wall whose
  outward normal is door_yaw (0 or 180: b3's banks have their door wall across plan x), every stop's door on it at
  the shaft's middle, so the stops stack at one plan x, y. The door wall is tiled round each landing (the landing's
  own wall, its lobby's slabs and corner walls), so no piece is built twice. The shaft's faces are plain concrete.
- At each stop, its landing model (`<id>_<key>`, the path b3's lobby lookup walks): the landing wall with Moonlight's
  lift door in it: two LiftDoor leaves (DOOR_LEAF_T, unlocked, unflagged: the runtime switches their collision), the
  first stopped SEAM_W short of the middle with the LiftSeam strip in the gap (decor, the seam's d back from both
  faces), a stainless sill on the slab, the wall's lintel over LIFT_DOOR_H (Moonlight's infill over a lift door), the
  graphite architrave (LIFT_FRAME_W wide, LIFT_FRAME_D proud, decor; on a flush stop it lines a reveal cut round the
  door in the landing wall, the wall's depth, its face on the door face, so nothing stands out of it), the call
  panel's and floor display's spots (attachments, NAMES), a bilingual stop plate opposite the call panel, and the
  lobby (kit.room_shell) when the stop has one. A lobby omits its side facing the shaft (the landing wall is that side)
  and stands with that side's clear face on the shaft's door face, its floor at the stop's z.
- An enclosed stop (`enclosed` True: the top stop, no lobby, not the head; a tower lobby's, whose interiors build the
  shaft's enclosure and the landing door over its floor): nothing of this module at it. The shaft's walls stop at its
  floor (the stop's z), with no roof: the car runs on up into the other section's enclosure. It carries `landing`, the
  path under Workspace of the other section's landing model (where that section's door leaves stand, a tower's named
  from Kit.Lifts.Service.DoorName), and its LiftFields floor's lobby is that path; no other stop carries one.
- The stage lift's deck stop (head True, the top stop, no lobby): its landing wall is a short stainless wall DOOR_H
  high on the deck carrying the leaves, and over the deck the shaft is the glass head s2 asked for (model `<id>_Head`:
  stainless corner posts, glass on the closed sides and over the door wall, a ring beam and a roof). It is a flush
  stop: the door face is the edge of s2's deck opening, so only the stop plate (SIGN_T) stands out of it, inside the
  trim round that opening.

Conventions
- door_yaw: the plan direction out of the car through its door into the landing. The working frame of a lift is the
  kit's Frame at the shaft's centre turned to door_yaw, at z 0 (absolute heights): u out of the door, v along the face
  to its left, z above the street.
- A stop's z is its finished floor (the car's floor is flush with it), above the street.
- Landing paths are under Workspace: <SeoulNames ROOT>.<Models.Below>.<id>.<id>_<key>; the Models rows must keep these
  names (no chunk renaming: each lift model is far under the cap). An enclosed stop's is its `landing` (another
  section's model, for example <ROOT>.<Models.Towers>.<tower key>.Lobby.Heads; seoul_below_base.tower_heads_path).

API
    build(ctx, layout, w, kit) -> None      every record in layout["Lifts"]
    lift_fields(layout, kit) -> [Tower]     LiftFields: b3's Kit.Lifts.Towers records (LiftTowers' Tower type), pure
    LIFT_FIELDS_TYPE                        their Luau type text (seoul_below's luau_types)
    check(record, values) -> dict           a record's geometry; raises ValueError naming the lift and the reason
    exit_lane(record, width, depth) -> poly the plan rectangle out of the door, on the door face, centred on the door
    lift_values(house) -> mapping           the values the lifts use (the kit's house() and the lift's own)
    NAMES                                   every name the lift runtime finds, read from its own tables

Values: the kit's house() (Kit.Lifts' and Kit.Detail's lift values included); names from studio/lifts/client/
LiftNames.luau, Kit.Lifts and SeoulNames.luau, read through the kit's one Luau reader (VALUES, luau_block, luau_fields,
luau_string). Teleports (answer 61, one per level): only the stops keyed TELEPORT_KEYS carry a floor's teleport.
The suite: python3 studio/context/tests/seoul_below_lifts_test.py
"""
import math
import os
import re
import sys
from types import MappingProxyType

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import seoul_below_kit as KIT  # noqa: E402 (the one Luau value reader; build() is handed the same module)
from seoul_rows import FLAG_DECOR, FLAG_STRUCTURAL, FINISH_CONTEXT, STREAM_ATOMIC  # noqa: E402
from seoul_rows import STREAM_DEFAULT, corners  # noqa: E402

REPO = os.path.dirname(os.path.dirname(HERE))
LIFT_NAMES_LUAU = os.path.join(REPO, "studio", "lifts", "client", "LiftNames.luau")
SEOUL_NAMES_LUAU = os.path.join(HERE, "SeoulNames.luau")

MODULE = "seoul_below_lifts"
LAYOUT_KEY = "Lifts"     # the layout's table of Lift records (the contract's step A tables)
FLUSH = "flush"          # a stop's flag: its door's architrave sits in the landing wall (the module docstring)
ENCLOSED = "enclosed"    # a stop's flag: another section builds its landing and the shaft over it (the docstring)
LANDING = "landing"      # an enclosed stop's landing model's path under Workspace (the other section's)
FULL_TURN = 360.0
QUARTER_TURN = 90.0
HALF_TURN = 180.0
TOL = 1e-6               # why: float noise in plan arithmetic, far under any part size
TELEPORT_KEYS = frozenset(("PIT", "DOCK", "PLANT"))  # answer 61: the stage pit, the dock and the plant level's stops
GROUP = "Below"          # the banks' staff teleport group, its own field (b3: never derived from a model's name)
KEY_WORD = re.compile(r"[A-Za-z0-9]+")  # a stop key is one word (PIT, DOCK, L1), so <id>_<key> splits once


def _names():
    part = KIT.luau_fields(KIT.luau_block(KIT.strip_comments(KIT.read_text(LIFT_NAMES_LUAU)), r"^LiftNames\.Part\s*="))
    seoul = KIT.strip_comments(KIT.read_text(SEOUL_NAMES_LUAU))
    root = re.search(r"^local ROOT\s*=\s*(\"[^\"]*\")", seoul, re.M)
    if root is None:
        raise ValueError("%s: no ROOT in SeoulNames.luau" % MODULE)
    lifts = KIT.VALUES.table("Lifts")
    models = KIT.luau_fields(KIT.luau_block(seoul, r"^local Models\s*="))
    return MappingProxyType({
        # the runtime's (Lifts.tagLandings finds a landing's leaves and seam strips by these names under its lobby)
        "door": KIT.luau_string(lifts["DoorName"]),
        "seam": KIT.luau_string(KIT.luau_fields(lifts["Seam"])["name"]),
        # the call panel's and floor display's spots: LiftBuild's part names plus SPOT (this module's own)
        "call_spot": KIT.luau_string(part["CallPanel"]) + SPOT,
        "display_spot": KIT.luau_string(part["Display"]) + SPOT,
        # the landing paths' heads (SeoulNames: the Workspace root and the section's model, also the bank's group)
        "root": KIT.luau_string(root.group(1)),
        "below": KIT.luau_string(models["Below"]),
        "towers": KIT.luau_string(models["Towers"]),
    })


# this module's own names (each defined once here)
SPOT = "Spot"            # a spot attachment: <LiftBuild part name>Spot
SEP = "_"                # a lift's sub-models: <id>_<key>, <id>_Shaft, <id>_Head; a floor key is its landing's name
SHAFT = "Shaft"
HEAD = "Head"
PATH_SEP = "."           # the dotted path Lifts.find walks (a Tower floor's lobby)
ROLE = "lift"            # the house ids' role: house.basement.lift.<nnn>
AXIS_X = "x"             # LiftGeometry.Axis.X: a door wall across plan x (the only one b3's banks build)

NAMES = _names()


def lift_values(house):
    """The values the lifts use, all from the kit's house constants (Kit.Lifts' and Kit.Detail's lift values too)."""
    return MappingProxyType({
        "DOOR_H": house["DOOR_H"],
        "LEAF_T": house["DOOR_LEAF_T"],
        "LIFT_DOOR": house["LIFT_DOOR"],
        "LIFT_DOOR_H": house["LIFT_DOOR_H"],
        "FINISH_T": house["FINISH_T"],
        "AVATAR_H": house["AVATAR_H"],
        "WALL_T": house["WALL_T"],     # the shaft's and landing's walls: the kit's room walls, so a lobby's meet them
        "SLAB_T": house["SLAB_T"],     # a lobby's floor and roof slabs (room_shell's), which run under its landing side
        "SIGN_W": house["SIGN_W"],
        "GLASS_T": house["GLASS_T"],
        "FRAME_W": house["LIFT_FRAME_W"],
        "FRAME_D": house["LIFT_FRAME_D"],
        "SEAM_W": house["LIFT_SEAM_W"],
        "SEAM_D": house["LIFT_SEAM_D"],
        "CAR_GAP": house["LIFT_CAR_GAP"],
        "CAR_WALL": house["LIFT_CAR_WALL"],
        "CAR_FRONT": house["LIFT_CAR_FRONT"],
        "CAR_FLOOR_T": house["LIFT_CAR_FLOOR_T"],
        "CAR_CEILING_T": house["LIFT_CAR_CEILING_T"],
        "FRONT_STEP": house["LIFT_FRONT_STEP"],
        "CALL_W": house["LIFT_CALL_W"],
        "CALL_Z": house["LIFT_CALL_Z"],
    })


# finishes: the kit's roles, and the lift's own where Moonlight's has its own
SEAM_FINISH = KIT.VALUES.finish_palette("LiftDoorSeam")
# why: Moonlight's leaves and architraves are Kit.Finish.LiftDoorDark (graphite metal), not a Palette entry; answer 20
# allows Palette and Context.Finish only, and CarGraphite is the Context graphite nearest it (an open question to s5)
LEAF_FINISH = FINISH_CONTEXT + "CarGraphite"


# ------------------------------------------------------------------ geometry (pure: the record and the values)

def _fail(rec, why):
    raise ValueError("%s: lift %s: %s" % (MODULE, rec.get("id", "?"), why))


def _dir(yaw):
    r = math.radians(yaw)
    return (math.cos(r), math.sin(r))


def _same_yaw(a, b):
    d = (a - b) % FULL_TURN
    return min(d, FULL_TURN - d) < TOL


def _to_frame(cx, cy, yaw, x, y):
    """A plan point in the frame at (cx, cy) turned to yaw: (u, v)."""
    du, dv = _dir(yaw), _dir(yaw + QUARTER_TURN)
    return ((x - cx) * du[0] + (y - cy) * du[1], (x - cx) * dv[0] + (y - cy) * dv[1])


def _room_pt(room, u, v):
    du, dv = _dir(room["yaw"]), _dir(room["yaw"] + QUARTER_TURN)
    return (room["cx"] + u * du[0] + v * dv[0], room["cy"] + u * du[1] + v * dv[1])


def _facing(rec, stop):
    """The lobby's side on the shaft's door face (its landing wall, which the lifts build: room_shell's `keep`) and
    that side's ends in the room's frame, its v walls' reach past the corners included (kit.shell_pad)."""
    room, key = stop["lobby"], stop["key"]
    hw, hd = room["w"] / 2, room["d"] / 2
    sides = (("u+", 0.0), ("u-", HALF_TURN), ("v+", QUARTER_TURN), ("v-", -QUARTER_TURN))
    facing = [s for s in sides if _same_yaw(room["yaw"] + s[1], rec["door_yaw"] + HALF_TURN)]
    if len(facing) != 1:
        _fail(rec, "stop %s: its lobby isn't square to the door face" % key)
    side = facing[0][0]
    pad = KIT.shell_pad(room, keep=(side,))
    if side[0] == "u":
        sgn = 1 if side == "u+" else -1
        return side, (sgn * hw, -hd), (sgn * hw, hd)
    sgn = 1 if side == "v+" else -1
    return side, (-hw - pad["u-"], sgn * hd), (hw + pad["u+"], sgn * hd)


def _lobby(rec, stop, U, val):
    """The landing wall's span along the lobby's side on the door face, in the lift's v: the clear span of an
    omitted u side, an omitted v side's length with the v walls' reach past the corners (kit.shell_pad)."""
    del val
    room, key = stop["lobby"], stop["key"]
    if abs(room["z"] - stop["z"]) > TOL:
        _fail(rec, "stop %s: its lobby's floor z %s isn't the stop's %s" % (key, room["z"], stop["z"]))
    side, a, b = _facing(rec, stop)
    if side not in room.get("omit", ()):
        _fail(rec, "stop %s: its lobby must omit side %s (the landing wall is that side)" % (key, side))
    pts = [_to_frame(rec["shaft"]["cx"], rec["shaft"]["cy"], rec["door_yaw"], *_room_pt(room, *p)) for p in (a, b)]
    if any(abs(u - U / 2) > TOL for u, _ in pts):
        _fail(rec, "stop %s: its lobby's side %s isn't on the shaft's door face" % (key, side))
    return tuple(sorted(p[1] for p in pts))


def _band(rec, stop, U, V, val):
    """A stop's landing: its wall's span and heights, and how far up and down it and its lobby's slabs reach."""
    z, ft, lobby = stop["z"], val["FINISH_T"], stop.get("lobby")
    if lobby is None:
        span, b1 = (-V / 2, V / 2), z + val["DOOR_H"]
        reach = (z - ft, b1)
    else:
        span = _lobby(rec, stop, U, val)
        b1 = z + lobby["h"] + ft
        reach = (z - ft - val["SLAB_T"], b1 + val["SLAB_T"])
    dh, fw = val["LIFT_DOOR"] / 2, val["FRAME_W"]
    call_v = dh + fw + val["CALL_W"]  # the call panel's centre: a panel's width clear of the architrave
    if span[1] < call_v + val["CALL_W"] / 2 - TOL:
        _fail(rec, "stop %s: no wall beside the door for the call panel" % stop["key"])
    if -dh - fw - span[0] < val["SIGN_W"] - TOL:
        _fail(rec, "stop %s: no wall beside the door for the stop plate" % stop["key"])
    enclosed = stop.get(ENCLOSED, False) is True
    if enclosed:
        b1, reach = z, (z, z)      # nothing of mine at it: the shaft stops at its floor
    return {"stop": stop, "b0": z - ft, "b1": b1, "v0": span[0], "v1": span[1], "reach": reach, "call_v": call_v,
            "plate_v": (span[0] - dh - fw) / 2, "head": stop.get("head", False) is True,
            "flush": stop.get(FLUSH, False) is True, "enclosed": enclosed}


def _check_stops(rec):
    stops = sorted(rec["stops"], key=lambda s: s["z"])
    for s in stops:
        for k in ("key", "ko", "en", "label", "z"):
            if k not in s:
                _fail(rec, "a stop has no %s" % k)
        if KEY_WORD.fullmatch(s["key"]) is None:
            _fail(rec, "stop key %r isn't one word (letters and digits)" % s["key"])
    if len(stops) < 2 or len({s["key"] for s in stops}) != len(stops) or len({s["label"] for s in stops}) != len(
            stops):
        _fail(rec, "needs two or more stops with distinct keys and labels")
    if any(b["z"] - a["z"] < TOL for a, b in zip(stops, stops[1:])):
        _fail(rec, "two stops at one level")
    heads = [s for s in stops if s.get("head", False) is True]
    if len(heads) > 1 or (len(heads) == 1 and (heads[0] is not stops[-1] or heads[0].get("lobby") is not None)):
        _fail(rec, "only the top stop may be the head, and it has no lobby")
    for s in stops:
        if s.get(ENCLOSED, False) is True and (s is not stops[-1] or s.get("lobby") is not None
                                               or s.get("head", False) is True):
            _fail(rec, "only the top stop may be enclosed, with no lobby and not the head")
        landing = s.get(LANDING)
        if (s.get(ENCLOSED, False) is True) != (isinstance(landing, str) and landing != ""):
            _fail(rec, "stop %s: an enclosed stop, and only one, names its landing's path" % s["key"])
    return stops


def _door_depth(rec):
    """The shaft's size along door_yaw (U in check): the door face stands half of it from the shaft's centre."""
    shaft = rec["shaft"]
    return shaft["d"] if _same_yaw((rec["door_yaw"] - shaft["yaw"]) % HALF_TURN, QUARTER_TURN) else shaft["w"]


def exit_lane(rec, width, depth):
    """The plan rectangle a person walks out of the lift through at every stop (the stops stack at one plan x, y):
    width wide, centred on the door, from the door face depth out along door_yaw. Counter-clockwise."""
    du, dv = _dir(rec["door_yaw"]), _dir(rec["door_yaw"] + QUARTER_TURN)
    reach = _door_depth(rec) / 2
    corner = [(reach, -width / 2), (reach + depth, -width / 2), (reach + depth, width / 2), (reach, width / 2)]
    return [(rec["shaft"]["cx"] + u * du[0] + v * dv[0], rec["shaft"]["cy"] + u * du[1] + v * dv[1]) for u, v in corner]


def check(rec, val):
    """A Lift record's geometry in its frame (u out of the door, v along the face, z above the street); raises
    ValueError naming the lift and the reason when the record can't be built."""
    for k in ("id", "shaft", "car", "door_yaw", "stops"):
        if k not in rec:
            _fail(rec, "no %s" % k)
    if PATH_SEP in rec["id"]:
        _fail(rec, "the id has a %r (the landing path splits on it)" % PATH_SEP)
    shaft, car = rec["shaft"], rec["car"]
    if not (_same_yaw(rec["door_yaw"], 0.0) or _same_yaw(rec["door_yaw"], HALF_TURN)):
        _fail(rec, "door_yaw %s: b3's banks build door walls across plan x only (0 or 180)" % rec["door_yaw"])
    turn = (rec["door_yaw"] - shaft["yaw"]) % HALF_TURN
    if not (_same_yaw(turn, 0.0) or _same_yaw(turn, QUARTER_TURN)):
        _fail(rec, "door_yaw %s isn't a quarter turn from the shaft's yaw %s" % (rec["door_yaw"], shaft["yaw"]))
    U = _door_depth(rec)
    V = shaft["w"] if _same_yaw(turn, QUARTER_TURN) else shaft["d"]
    T, dh = val["WALL_T"], val["LIFT_DOOR"] / 2
    void = (-U / 2 + T, U / 2 - T, -V / 2 + T, V / 2 - T)
    # the car (inside size) in the void with its walls, front wall and running gaps (LiftGeometry.shaftAt's)
    if (car["d"] + val["CAR_FRONT"] + val["CAR_WALL"] + 2 * val["CAR_GAP"] > void[1] - void[0] + TOL
            or car["w"] + 2 * val["CAR_WALL"] + 2 * val["CAR_GAP"] > void[3] - void[2] + TOL):
        _fail(rec, "the car %s by %s doesn't fit the void" % (car["w"], car["d"]))
    if car["h"] <= val["LIFT_DOOR_H"]:
        _fail(rec, "the car's height %s doesn't clear the doors" % car["h"])
    # each leaf parks in the wall beside the door (LiftBuild.slide): a leaf's width of wall each side
    if V / 2 - T < dh - TOL:
        _fail(rec, "the door face %s leaves no wall for the leaves to park in" % V)
    stops = _check_stops(rec)
    z_bot = stops[0]["z"] - val["CAR_FLOOR_T"] - val["CAR_GAP"]
    z_top = stops[-1]["z"] + car["h"] + val["CAR_CEILING_T"] + val["CAR_GAP"]
    bands = [_band(rec, s, U, V, val) for s in stops]
    for a, b in zip(bands, bands[1:]):
        if a["reach"][1] > b["reach"][0] + TOL:
            _fail(rec, "stops %s and %s: the landings overlap" % (a["stop"]["key"], b["stop"]["key"]))
    head = bands[-1] if bands[-1]["head"] else None
    if bands[-1]["b1"] > z_top - TOL and bands[-1]["stop"].get("lobby") is None:
        _fail(rec, "the top landing's wall reaches the shaft's roof")
    roof = z_top  # the roof's underside: over the car's, or the record's top_z less the roof
    if rec.get("top_z") is not None:
        if rec["top_z"] - T < z_top - TOL:
            _fail(rec, "top_z %s is under the car's roof and its gap (%s) and the roof (%s)" % (rec["top_z"], z_top, T))
        roof = rec["top_z"] - T
    top = roof + T
    if head is not None:
        top = head["b0"]
    elif bands[-1]["enclosed"]:
        top = bands[-1]["stop"]["z"]
    return {"U": U, "V": V, "T": T, "dh": dh, "void": void, "z_bot": z_bot, "z_top": z_top, "roof": roof,
            "bands": bands, "head": head, "top": top, "open_top": bands[-1]["enclosed"]}


def _minus(spans, a, b):
    """Intervals less (a, b), keeping only what is longer than TOL."""
    return [p for s0, s1 in spans for p in ((s0, min(s1, a)), (max(s0, b), s1)) if p[1] - p[0] > TOL]


def _door_wall_pieces(g, taken):
    """The door wall's plain pieces in (v, z): the band -V/2..V/2 from the pit slab's foot to the top, less the rects
    (v0, v1, z0, z1) the landings and their lobbies take; each piece (v0, v1, z0, z1), kept whole up the heights where
    its span is the same."""
    V, lo, hi = g["V"], g["z_bot"] - g["T"], g["top"]
    zs = sorted({lo, hi} | {z for r in taken for z in (r[2], r[3]) if lo < z < hi})
    open_, out = {}, []
    for za, zb in zip(zs, zs[1:]):
        mid, spans = (za + zb) / 2, [(-V / 2, V / 2)]
        for r in taken:
            if r[2] < mid < r[3]:
                spans = _minus(spans, r[0], r[1])
        for key in [k for k in open_ if k not in spans]:
            out.append(key + (open_.pop(key), za))
        for key in spans:
            open_.setdefault(key, za)
    out += [key + (z0, hi) for key, z0 in open_.items()]
    return out


# ------------------------------------------------------------------ building

class _Ids:
    """The house ids' running number for one build (house.basement.lift.<nnn>)."""

    def __init__(self, w, kit):
        self.w, self.kit, self.n = w, kit, 0

    def __call__(self, component, placement):
        self.n += 1
        return self.kit.meta(self.w, ROLE, self.n, component, placement)


def _landing_name(rec, stop):
    return rec["id"] + SEP + stop["key"]


def _band_rects(w, rec, g, parts):
    """The solid parts among parts that reach into the door wall's band (u from its back face to the door face), as
    rects (v0, v1, z0, z1) in the lift's frame: a lobby's slabs and its side walls' ends, read from the rows."""
    out = []
    for i in parts:
        row = w.part(i)
        if FLAG_DECOR in row[12]:
            continue
        pts = [_to_frame(rec["shaft"]["cx"], rec["shaft"]["cy"], rec["door_yaw"], p[0], p[1]) + (p[2],)
               for p in corners(row)]
        lo = [min(p[k] for p in pts) for k in range(3)]
        hi = [max(p[k] for p in pts) for k in range(3)]
        if min(hi[0], g["U"] / 2) - max(lo[0], g["U"] / 2 - g["T"]) > TOL:
            out.append((lo[1], hi[1], lo[2], hi[2]))
    return out


def _shaft(w, kit, f, rec, g, ids, model, taken):
    U, V, T, top = g["U"], g["V"], g["T"], g["top"]
    wall, z0 = kit.FIN["wall"], g["z_bot"] - T
    m = ids("shaft_wall", rec["id"])
    for side in (1, -1):  # the side walls, from the back face to the door wall's back face
        kit.wall(w, f, -U / 2, side * (V / 2 - T / 2), U / 2 - T, side * (V / 2 - T / 2), z0, top - z0, T,
                 finish=wall, model=model, meta=m)
    kit.wall(w, f, -U / 2 + T / 2, -V / 2 + T, -U / 2 + T / 2, V / 2 - T, z0, top - z0, T, finish=wall, model=model,
             meta=m)
    for v0, v1, za, zb in _door_wall_pieces(g, taken):
        f.box(w, U / 2 - T / 2, (v0 + v1) / 2, za, T, v1 - v0, zb - za, finish=wall, model=model,
              flags=FLAG_STRUCTURAL, meta=m)
    void = g["void"]
    su, sv, cu = void[1] - void[0], void[3] - void[2], (void[0] + void[1]) / 2
    f.box(w, cu, 0, z0, su, sv, T, finish=wall, model=model, flags=FLAG_STRUCTURAL, meta=ids("pit_slab", rec["id"]))
    if g["head"] is None and not g["open_top"]:
        f.box(w, cu, 0, g["roof"], su, sv, T, finish=wall, model=model, flags=FLAG_STRUCTURAL,
              meta=ids("roof_slab", rec["id"]))


def _door(w, kit, f, g, b, val, ids, model, place):
    """The door in a landing wall: the sill, the two leaves and the seam, the architrave and the spots."""
    T, dh, z = g["T"], g["dh"], b["stop"]["z"]
    u, face = g["U"] / 2 - T / 2, g["U"] / 2
    f.box(w, u, 0, b["b0"], T, 2 * dh, val["FINISH_T"], finish=kit.FIN["steel"], model=model, flags=FLAG_STRUCTURAL,
          meta=ids("door_sill", place))
    seam_w = val["SEAM_W"]
    for v0, v1 in ((-dh, -seam_w), (0.0, dh)):  # unflagged: the runtime switches their collision; never locked
        leaf = f.box(w, u, (v0 + v1) / 2, z, val["LEAF_T"], v1 - v0, val["LIFT_DOOR_H"], finish=LEAF_FINISH,
                     model=model, meta=ids("door_leaf", place))
        w.name(leaf, NAMES["door"])
    seam = f.box(w, u, -seam_w / 2, z, val["LEAF_T"] - 2 * val["SEAM_D"], seam_w, val["LIFT_DOOR_H"],
                 finish=SEAM_FINISH, model=model, flags=FLAG_DECOR, meta=ids("door_seam", place))
    w.name(seam, NAMES["seam"])
    fw, hz = val["FRAME_W"], z + val["LIFT_DOOR_H"]
    # the architrave FRAME_D proud of the face, or on a flush stop the wall's depth in its reveal (_landing's cut)
    fd = T if b["flush"] else val["FRAME_D"]
    fu = face - fd / 2 if b["flush"] else face + fd / 2
    fm = ids("door_frame", place)
    for side in (1, -1):
        f.box(w, fu, side * (dh + fw / 2), z, fd, fw, val["LIFT_DOOR_H"], finish=LEAF_FINISH, model=model,
              flags=FLAG_DECOR, meta=fm)
    head = f.box(w, fu, 0, hz, fd, 2 * (dh + fw), fw, finish=LEAF_FINISH, model=model, flags=FLAG_DECOR, meta=fm)
    # the spots on the wall's face (part-local: x along u, y up, z along -v): the display's foot over the architrave
    # (Kit.Lifts.Display.gap goes over it), the call panel's centre beside the door at CallPanel.z
    w.attach(head, NAMES["display_spot"], face - fu, fw / 2, 0)
    w.attach(head, NAMES["call_spot"], face - fu, z + val["CALL_Z"] - hz - fw / 2, -b["call_v"])


def _landing(w, kit, f, rec, g, b, val, ids, model):
    """A stop's landing: its lobby (first, so the landing wall is cut round whatever of it reaches the door wall's
    band: its side walls' ends and their courses), the landing wall with the door, the plate. Returns the rects it
    and its lobby take from the door wall's band."""
    stop = b["stop"]
    place = _landing_name(rec, stop)
    taken = []
    if stop.get("lobby") is not None:
        keep = (_facing(rec, stop)[0],)   # the landing wall stands on the lobby's slabs
        taken = _band_rects(w, rec, g, kit.room_shell(w, stop["lobby"], model=model, keep=keep)["parts"])
    # the deck's short wall is steel, a lobby's side its walls' finish (room_shell's wall_dark), else concrete
    finish = kit.FIN["wall"]
    if b["head"]:
        finish = kit.FIN["steel"]
    elif stop.get("lobby") is not None:
        finish = kit.FIN["wall_dark"]
    u, ft = g["U"] / 2 - g["T"] / 2, val["FINISH_T"]
    # the door, centred, from the slab to its head; then a cut for each lobby piece in the wall's span and height
    openings = [(-b["v0"], 2 * g["dh"], ft + val["LIFT_DOOR_H"])]
    if b["flush"]:   # the architrave's reveal: the frame's width round the door, over the floor's finish (_door)
        fw = val["FRAME_W"]
        openings.append((-b["v0"], 2 * (g["dh"] + fw), ft + val["LIFT_DOOR_H"] + fw, ft))
    for v0, v1, z0, z1 in taken:
        v0, v1, z0, z1 = max(v0, b["v0"]), min(v1, b["v1"]), max(z0, b["b0"]), min(z1, b["b1"])
        if v1 - v0 > TOL and z1 - z0 > TOL:
            openings.append(((v0 + v1) / 2 - b["v0"], v1 - v0, z1 - b["b0"], z0 - b["b0"]))
    lobby = stop.get("lobby")
    # a wall facing a lobby is board-formed as the lobby's own walls (room_shell's): floor to lining
    face = None if lobby is None else (ft, ft + lobby["h"])
    kit.wall(w, f, u, b["v0"], u, b["v1"], b["b0"], b["b1"] - b["b0"], g["T"], finish=finish, model=model,
             openings=openings, meta=ids("landing_wall", place), bands=lobby is not None, face=face)
    _door(w, kit, f, g, b, val, ids, model, place)
    kit.sign(w, f, g["U"] / 2, b["plate_v"], stop["z"] + val["AVATAR_H"], 0.0, stop["ko"], stop["en"], model=model,
             meta=ids("stop_plate", place))
    return taken + [(b["v0"], b["v1"], b["b0"], b["b1"])]


def _head(w, kit, f, rec, g, val, ids, model):
    """The glass head over the deck: corner posts, glass on the closed sides and over the door wall, a ring beam and
    the roof."""
    U, V, T, b = g["U"], g["V"], g["T"], g["head"]
    z0, z1 = b["b0"], g["roof"]
    steel, glass = kit.FIN["steel"], kit.FIN["glass"]
    m, mg = ids("head_frame", rec["id"]), ids("head_glass", rec["id"])
    for su in (1, -1):
        pz = b["b1"] if su > 0 else z0  # the door side's posts stand on the short wall
        for sv in (1, -1):
            f.box(w, su * (U / 2 - T / 2), sv * (V / 2 - T / 2), pz, T, T, z1 + T - pz, finish=steel, model=model,
                  flags=FLAG_STRUCTURAL, meta=m)
    iu, iv = U - 2 * T, V - 2 * T
    for sv in (1, -1):
        f.box(w, 0, sv * (V / 2 - T / 2), z0, iu, val["GLASS_T"], z1 - z0, finish=glass, model=model,
              flags=FLAG_STRUCTURAL, meta=mg)
        f.box(w, 0, sv * (V / 2 - T / 2), z1, iu, T, T, finish=steel, model=model, flags=FLAG_STRUCTURAL, meta=m)
    f.box(w, -U / 2 + T / 2, 0, z0, val["GLASS_T"], iv, z1 - z0, finish=glass, model=model, flags=FLAG_STRUCTURAL,
          meta=mg)
    f.box(w, U / 2 - T / 2, 0, b["b1"], val["GLASS_T"], iv, z1 - b["b1"], finish=glass, model=model,
          flags=FLAG_STRUCTURAL, meta=mg)
    for su in (1, -1):
        f.box(w, su * (U / 2 - T / 2), 0, z1, T, iv, T, finish=steel, model=model, flags=FLAG_STRUCTURAL, meta=m)
    f.box(w, 0, 0, z1, iu, iv, T, finish=steel, model=model, flags=FLAG_STRUCTURAL, meta=ids("head_roof", rec["id"]))


def build(ctx, layout, w, kit):
    """Every lift in layout["Lifts"] into the writer w (the module docstring); ctx is the plan core's (unused)."""
    del ctx
    val = lift_values(kit.house())
    ids = _Ids(w, kit)
    for rec in layout[LAYOUT_KEY]:
        g = check(rec, val)
        f = kit.Frame(rec["shaft"]["cx"], rec["shaft"]["cy"], 0, rec["door_yaw"])
        lift = w.model(rec["id"], stream=STREAM_DEFAULT)
        shaft = w.model(rec["id"] + SEP + SHAFT, parent=lift, stream=STREAM_ATOMIC)
        taken = []  # the landings first: the door wall's pieces fill round what they take
        for b in g["bands"]:
            if b["enclosed"]:
                continue
            model = w.model(_landing_name(rec, b["stop"]), parent=lift, stream=STREAM_ATOMIC)
            taken += _landing(w, kit, f, rec, g, b, val, ids, model)
        _shaft(w, kit, f, rec, g, ids, shaft, taken)
        if g["head"] is not None:
            _head(w, kit, f, rec, g, val, ids, w.model(rec["id"] + SEP + HEAD, parent=lift, stream=STREAM_ATOMIC))


# ------------------------------------------------------------------ the bank records b3 binds

def _counters(stops):
    """Each stop's counter number: 0 at the street, -1, -2 down the stops below it, 1, 2 up the stops above."""
    below = [s for s in stops if s["z"] < -TOL]
    above = [s for s in stops if s["z"] > TOL]
    out = {s["key"]: -(i + 1) for i, s in enumerate(reversed(below))}
    out.update({s["key"]: i + 1 for i, s in enumerate(above)})
    out.update({s["key"]: 0 for s in stops if abs(s["z"]) <= TOL})
    return out


# LiftFields' Luau type (the Below module exports it and writes the records through a local of it, seoul_plan's
# luau_types): lift_fields' records exactly, LiftTowers' Tower as these records fill it (floors a map by landing name,
# teleport only on the TELEPORT_KEYS stops, carH and panel always given, no directory).
LIFT_FIELDS_TYPE = """{ {
	id: string,
	group: string,
	cars: { names: { string }, numbers: { string } },
	home: string,
	tickets: boolean,
	floors: { [string]: {
		z: number,
		lobby: string,
		ko: string,
		en: string,
		label: string,
		n: number,
		framed: boolean,
		teleport: { number }?,
	} },
	doors: {
		axis: string,
		face: number,
		inward: number,
		wall: number,
		a0: number,
		pitch: number,
		size: number,
		depth: number,
		door: number,
		height: number,
		carH: number,
		panel: number,
	},
} }"""


def _landing_path(rec, stop):
    """A stop's landing model's path under Workspace: an enclosed stop's `landing`, else mine (Conventions)."""
    if stop.get(ENCLOSED, False) is True:
        return stop[LANDING]
    return PATH_SEP.join((NAMES["root"], NAMES["below"], rec["id"], _landing_name(rec, stop)))


def lift_fields(layout, kit):
    """LiftFields: one record per lift in b3's Kit.Lifts.Towers shape (studio/lifts/LiftTowers.luau's Tower, branch
    b3-42-lifts): plan studs, every z above the street (SeoulPlan.Root.z adds GROUND_Z).
        id (the bank), group (GROUP, the staff teleport group), cars {names [id], numbers ["1"]} (one
        car), home (the stop nearest the street, where players come from), tickets False,
        floors {<id>_<key>: {z (finished floor), lobby (the landing model's path under Workspace), ko, en, label (the
            figure), n (the counter: 0 at the street, down negative, up positive), framed True, and on a stop keyed
            TELEPORT_KEYS only (answer 61) teleport [x, y] (FrontStep out from the door's middle on the landing
            face)}},
        doors {axis "x", face (the landing face's plan x), inward (+1 or -1 along plan x into the landing), wall (its
            thickness), a0 (the shaft's low edge along plan y), pitch and size (the car's outer width: the void's
            less a running gap each side), depth (the door wall's back face to the back wall's inner face), door,
            height (LIFT_DOOR, LIFT_DOOR_H), carH (the record's car h), panel (the call panel's centre, plan y)}"""
    val = lift_values(kit.house())
    out = []
    for rec in layout[LAYOUT_KEY]:
        g = check(rec, val)
        stops = [b["stop"] for b in g["bands"]]
        n = _counters(stops)
        out_dir, along = _dir(rec["door_yaw"]), _dir(rec["door_yaw"] + QUARTER_TURN)
        cx, cy, U, T = rec["shaft"]["cx"], rec["shaft"]["cy"], g["U"], g["T"]
        size = g["void"][3] - g["void"][2] - 2 * val["CAR_GAP"]
        floors = {}
        for b in g["bands"]:
            s = b["stop"]
            reach = U / 2 + val["FRONT_STEP"]
            floor = {
                "z": s["z"], "lobby": _landing_path(rec, s),
                "ko": s["ko"], "en": s["en"], "label": s["label"], "n": n[s["key"]], "framed": True,
            }
            if s["key"] in TELEPORT_KEYS:
                floor["teleport"] = [cx + reach * out_dir[0], cy + reach * out_dir[1]]
            floors[_landing_name(rec, s)] = floor
        out.append({
            "id": rec["id"], "group": GROUP, "cars": {"names": [rec["id"]], "numbers": [str(1)]},
            "home": _landing_name(rec, min(stops, key=lambda s: abs(s["z"]))), "tickets": False, "floors": floors,
            "doors": {
                "axis": AXIS_X, "face": cx + U / 2 * out_dir[0], "inward": round(out_dir[0]), "wall": T,
                "a0": cy - size / 2, "pitch": size, "size": size, "depth": U - 2 * T, "door": 2 * g["dh"],
                "height": val["LIFT_DOOR_H"], "carH": rec["car"]["h"],
                "panel": cy + g["bands"][0]["call_v"] * along[1],
            },
        })
    return out
