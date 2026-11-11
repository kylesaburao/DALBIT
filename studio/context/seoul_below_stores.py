#!/usr/bin/env python3
"""The technical levels' stores and workshop (brief 42 answer 23), and the fit-out emitter the dock module shares: s5's
fit-out module for them, by the s5 contract (seoul_below_kit.py, the layout records, the row writer). Python 3, stdlib
only; it emits rows, Luau gets only rows. Heights are relative to a frame's floor, as the kit's.

What it owns
- Stores: each Room of a STORE_KINDS kind (L1 or L2) gets kit.room_shell, then pallet racking in a comb either side of
  a 12-wide aisle down the room's long axis (cross aisles at least 6 wide between the racks), the racks' levels stacked
  with road cases, truss sections, cable drums, LED panel crates and haze fluid drums (MIX by kind). A spares cage's +v
  side is a mesh cage (Grate wires on posts, a gateway) round steel shelving with parts bins.
- The workshop (WORKSHOP_KIND): benches with tools under pegboards on one long wall, a vice; a welding bay behind smoked
  screens, a tool cabinet and a pillar drill on the other; the floor between them clear.
- A bilingual sign over every door of these rooms, outside: the kind's ROOM_SIGNS words (seoul_below_signs), else
  SIGNS' store or workshop.
- The shared emitter (Space, Fit) and record helpers the dock module (seoul_below_dock.py) uses too.

API
    build(ctx, layout, w, kit) -> None   every store and workshop Room in layout["Rooms"] into w
    rooms_of(layout) -> [Room]           the layout's Room records (the one place the layout's key is read)
    store_layout(inside, zones, off) -> dict      a store's racks and aisles (pure; its fit frame)
    workshop_layout(inside, zones, off) -> dict   the workshop's pieces (pure; its fit frame)
    fit_frame(room) -> (yaw_add, long, short); door_points(room) -> [door]; door_zones(room, yaw_add) -> [rect]
    Space(w, kit, hs, name, ids): a space's model chunks and piece Metas (.piece(role) -> Meta, .model)
    Fit(space, frame): parts in a frame (box, rect, wedge, cyl, vcyl, sign), each carrying its piece's Meta; flags
        SOLID (the default) or DECOR, both locked (seoul_below_locks' sets, as a lit part's LIT or LIT_DECOR)
    local_xy(rec, x, y), plan_xy(rec, u, v), rect_hits(a, b), warn(msg, who)
    STORE_KINDS, SPARES_KIND, WORKSHOP_KIND, ROLES, ROLES_SET, SIGNS, AISLE

Records (the contract's): Room {name, kind, level, cx, cy, yaw, w, d (clear), z, h, doors [{side, s, width, to}],
omit}.

The suite: python3 studio/context/tests/seoul_below_stores_test.py
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import seoul_below_kit as KIT  # noqa: E402 (the racking's sizes are the kit's; build() is handed the same module)
from seoul_below_corridor_base import SERVICES_DEPTH  # noqa: E402 (the plate band's top under the ceiling)
from seoul_below_signs import corridor_plated, room_sign  # noqa: E402 (a store kind's own plate words, else STORE)
from seoul_below_locks import DECOR_LOCKED, LOCKED  # noqa: E402 (Fit's flag sets)

_KH = KIT.house()

WHO = "seoul_below_stores"  # the module name its warnings carry
LAYOUT_ROOMS = "Rooms"  # the layout's list of Room records (the contract's step A key)
LAYOUT_CORRIDORS = "Corridors"  # the layout's Corridor records (their openings carry the corridor's own plates)
STORE_KINDS = frozenset(("store_equipment", "store_cable", "spares_cage", "deep_storage"))
SPARES_KIND = "spares_cage"
WORKSHOP_KIND = "workshop"
STORE_LIGHT = "HwaDown"  # a Kit.Light kind (contract: existing kinds only)
# Fit's flags (seoul_below_locks): every part locked but what gives light. SOLID is Fit's default.
SOLID, DECOR = LOCKED, DECOR_LOCKED

# Finishes the kit's FIN roles don't name (checked against the kit's basement Palette list).
OWN_FIN = dict(screen="P:SmokedBronze")

ROLES = dict(
    rack="store_rack", goods="store_goods", cage="store_cage", shelf="store_shelf", sign="store_sign",
    bench="workshop_bench", pegboard="workshop_pegboard", tool="workshop_tool", vice="workshop_vice",
    cabinet="workshop_cabinet", drill="workshop_drill", weld="workshop_weld",
)
ROLES_SET = frozenset(ROLES.values())
SIGNS = dict(store=("창고", "STORE"), workshop=("작업장", "WORKSHOP"))

CHUNK = dict(parts=900, why="a model stays under the contract's ~1,000 parts with a piece's worth of room")
AISLE = dict(main=12, cross=6, door_side=2, door_depth=10,
             why="answer 23's fitted stores: a 12 aisle down the long axis (trolleys, two players abreast), 6 between "
                 "racks (a pallet jack and a player); a door's mouth kept clear 2 either side and 10 deep")
RACK = dict(depth=_KH["RACK_DEPTH"], bay=_KH["RACK_BAY"], post=_KH["RACK_POST"], beam_h=_KH["RACK_BEAM_H"],
            beam_t=_KH["RACK_BEAM_T"], deck_t=_KH["RACK_DECK_T"], pitch=5, ceiling_clear=2,
            why="the kit's pallet racking (kit.pallet_rack, its sizes); 1.5 m between levels; its goods 0.6 m under "
                "the ceiling's services")
GOODS = dict(
    gap=0.3, head=0.5,
    case=dict(l=3.2, d=2.0, h=2.2, band=0.15, band_proud=0.04, band_at=0.7),
    truss=dict(w=1.6, chord=0.3, plate=0.2, lace=0.12),
    drum=dict(d=3.0, l=2.4, flange=0.3, core=2.0),
    crate=dict(l=2.6, d=2.4, h=2.8, batten=0.2, batten_proud=0.05, battens=(0.2, 0.8)),
    haze=dict(d=1.8, h=2.6, lid=0.15, lid_in=0.1),
    bin=dict(l=1.2, d=1.6, h=0.8),
    why="touring kit at 1 stud = 0.3 m: a 1 m road case with a steel lid band, 0.5 m box truss, a 0.9 m cable drum, a "
        "crate of LED panels with battens, a 200 l haze fluid drum, a 36 cm parts bin; 9 cm apart, 15 cm clear above",
)
MIX = dict(store_equipment=("case", "truss", "crate", "haze", "case", "crate"),
           store_cable=("drum", "drum", "case", "drum"),
           deep_storage=("crate", "case", "drum", "truss", "haze"),
           spares_cage=("case", "crate", "drum"),
           why="each store's goods in turn: equipment cases and truss, cable drums, a deep mix")
CAGE = dict(post=0.3, panel=4, wire=0.1, wire_pitch=0.8, rail=0.2, h=8, gate=8, shelf_d=2, shelf_pitch=3,
            why="a spares cage of 2.4 m mesh on 9 cm posts about 1.2 m apart, wires 24 cm apart, an 8 gateway (the "
                "single BOH door), steel shelving 60 cm deep with shelves 90 cm apart")
BENCH = dict(l=6, d=3, h=3, top_t=0.3, leg=0.3, shelf_t=0.15, shelf_z=0.6, wall_gap=0.1,
             why="1.8 m x 0.9 m workbenches, 0.9 m high, a steel frame with a low shelf, a hair off the skirting")
PEG = dict(gap=1, h=4, t=0.2, inset=0.5, tool_t=0.1, tool_proud=0.05,
           why="a pegboard 30 cm over the worktop and 1.2 m tall; tools hang proud of it")
TOOLS = dict(toolbox=(1.6, 0.8, 0.8), drill=(0.8, 0.3, 0.8), wrench=(0.15, 1.6), hammer=(0.2, 1.2), saw=(0.6, 2.0),
             why="a toolbox and a cordless drill on the bench; a wrench, a hammer and a saw on the pegboard")
VICE = dict(l=1.2, d=1.0, h=0.5, jaw=0.3, jaw_h=0.6, inset=0.3,
            why="a 12 cm-jaw bench vice on the first bench's front corner")
CABINET = dict(l=4, d=1.6, h=6, handle=0.2, handle_l=1.6, why="a 1.2 m steel tool cabinet, 1.8 m tall")
DRILL = dict(base=2.4, base_t=0.3, col_d=0.6, col_set=0.3, h=6, table=1.6, table_z=3, table_t=0.3, head_d=1.8,
             head_h=1.4, quill_d=0.3, quill_l=0.8,
             why="a floor pillar drill, 1.8 m tall: a base, a column, a table at worktop height, the head and quill")
WELD = dict(l=10, d=7, table_l=5, table_d=2.6, table_h=3, top_t=0.3, leg=0.3, screen_h=6, screen_foot=0.5,
            screen_t=0.1, post=0.3, entry=4,
            why="a 3 m x 2.1 m welding bay: a steel table on the wall, 1.8 m smoked screens round its open sides, a "
                "1.2 m entry")


def warn(msg, who=WHO):
    """A piece the layout leaves no room for: said on stderr as "<who>: WARN <msg>", never silently dropped."""
    print("%s: WARN %s" % (who, msg), file=sys.stderr)


# --- pure plans ---------------------------------------------------------------------------------------------------
def local_xy(rec, x, y):
    """Plan (x, y) in a record's frame (u along its yaw, v to its left)."""
    c, s = math.cos(math.radians(rec["yaw"])), math.sin(math.radians(rec["yaw"]))
    dx, dy = x - rec["cx"], y - rec["cy"]
    return (dx * c + dy * s, -dx * s + dy * c)


def plan_xy(rec, u, v):
    """A record's frame point (u, v) in plan (x, y)."""
    c, s = math.cos(math.radians(rec["yaw"])), math.sin(math.radians(rec["yaw"]))
    return (rec["cx"] + u * c - v * s, rec["cy"] + u * s + v * c)


def rect_hits(a, b):
    """Two (u0, v0, u1, v1) rects overlap with area."""
    return a[0] < b[2] and b[0] < a[2] and a[1] < b[3] and b[1] < a[3]


def fit_frame(room):
    """(yaw_add, long, short): turning a room's frame by yaw_add (0 or 90) puts its longer side on u."""
    if room["d"] > room["w"]:
        return 90.0, room["d"], room["w"]
    return 0.0, room["w"], room["d"]


def _turn(p, yaw_add):
    """A room-frame point or vector in its fit frame (turned by yaw_add)."""
    return p if yaw_add == 0 else (p[1], -p[0])


def _inside(room, yaw_add):
    """The room's clear rect in its fit frame."""
    hw, hd = room["w"] / 2, room["d"] / 2
    return (-hw, -hd, hw, hd) if yaw_add == 0 else (-hd, -hw, hd, hw)


def door_points(room):
    """Each door's centre on its wall's face, outward normal and width, in the room's frame (the kit's sides)."""
    hw, hd = room["w"] / 2, room["d"] / 2
    out = []
    for d in room.get("doors", ()):
        s = d["s"]
        centre = {"u-": (-hw, s), "u+": (hw, s), "v-": (s, -hd), "v+": (s, hd)}[d["side"]]
        normal = {"u-": (-1, 0), "u+": (1, 0), "v-": (0, -1), "v+": (0, 1)}[d["side"]]
        out.append(dict(centre=centre, normal=normal, width=d["width"], side=d["side"]))
    return out


def door_zones(room, yaw_add):
    """The rect inside each door's mouth kept clear (AISLE door_side and door_depth), in the fit frame."""
    zones = []
    for d in door_points(room):
        c, n = _turn(d["centre"], yaw_add), _turn(d["normal"], yaw_add)
        half = d["width"] / 2 + AISLE["door_side"]
        if n[0] != 0:
            u_in = c[0] - n[0] * AISLE["door_depth"]
            zones.append((min(c[0], u_in), c[1] - half, max(c[0], u_in), c[1] + half))
        else:
            v_in = c[1] - n[1] * AISLE["door_depth"]
            zones.append((c[0] - half, min(c[1], v_in), c[0] + half, max(c[1], v_in)))
    return zones


def store_layout(inside, zones, off):
    """The comb of racks either side of the main aisle in a store's fit frame (long axis u). inside the clear rect,
    zones the door mouths, off the fit-out's stand-off from a wall face. Returns racks [{u, v0, v1, side, bays}] (u the
    rack's centre, v0..v1 its run across the long axis, side +1 or -1 of the main aisle), aisles [rect] (each cross
    aisle's clear rect, between racks or a rack and an end wall) and main (the main aisle's rect)."""
    u0, v0, u1, v1 = inside
    a0, a1 = u0 + off, u1 - off
    span = a1 - a0
    n = int((span + AISLE["cross"]) // (RACK["depth"] + AISLE["cross"]))
    if n < 1:
        raise ValueError("seoul_below_stores: a store %.1f long holds no rack" % span)
    gap = (span - n * RACK["depth"]) / (n - 1) if n > 1 else 0.0
    us = [a0 + RACK["depth"] / 2 + k * (RACK["depth"] + gap) for k in range(n)]
    half = AISLE["main"] / 2
    racks, aisles = [], []
    for side in (1, -1):
        wall = v1 - off if side > 0 else v0 + off
        bays = int((side * wall - half - RACK["post"]) // RACK["bay"])
        if bays < 1:
            continue
        run = bays * RACK["bay"] + RACK["post"]
        rv0, rv1 = (wall - run, wall) if side > 0 else (wall, wall + run)
        kept = []
        for u in us:
            rect = (u - RACK["depth"] / 2, rv0, u + RACK["depth"] / 2, rv1)
            if not any(rect_hits(rect, z) for z in zones):
                kept.append(u)
                racks.append(dict(u=u, v0=rv0, v1=rv1, side=side, bays=bays))
        edges = [a0] + [x for u in kept for x in (u - RACK["depth"] / 2, u + RACK["depth"] / 2)] + [a1]
        av0, av1 = (half, wall) if side > 0 else (wall, -half)
        for k in range(0, len(edges), 2):
            if edges[k + 1] - edges[k] >= AISLE["cross"] - 1e-6:
                aisles.append((edges[k], av0, edges[k + 1], av1))
    return dict(racks=racks, aisles=aisles, main=(a0, -half, a1, half))


def _span(a0, a1, end, start, length, wall, depth):
    """A rect against the wall from end (+1 the a0 end, -1 the a1 end) `start` in, `length` long, `depth` deep."""
    if end > 0:
        return (a0 + start, wall, a0 + start + length, wall + depth)
    return (a1 - start - length, wall, a1 - start, wall + depth)


def workshop_layout(inside, zones, off):
    """The workshop's pieces in its fit frame: benches [rect] on the v+ wall, the welding bay, the cabinet and the drill
    on the v- wall (a rect each, or None where a door's mouth is), and the clear floor between (rect)."""
    u0, v0, u1, v1 = inside
    a0, a1 = u0 + off, u1 - off
    back = v1 - off - BENCH["wall_gap"]
    benches = []
    u = a0
    while u + BENCH["l"] <= a1 + 1e-9:
        rect = (u, back - BENCH["d"], u + BENCH["l"], back)
        if any(rect_hits(rect, z) for z in zones):
            u += 1.0  # slide past a door's mouth a stud at a time
            continue
        benches.append(rect)
        u += BENCH["l"]
    wall = v0 + off
    spots = None
    for flip in (1, -1):    # the welding bay and its cabinet at one end, the drill at the other: the way that fits
        weld = _span(a0, a1, flip, 0.0, WELD["l"], wall, WELD["d"])
        cabinet = _span(a0, a1, flip, WELD["l"] + off, CABINET["l"], wall, CABINET["d"])
        drill = _span(a0, a1, -flip, 0.0, DRILL["base"], wall, DRILL["base"])
        trial = {k: (None if any(rect_hits(r, z) for z in zones) else r)
                 for k, r in (("weld", weld), ("drill", drill), ("cabinet", cabinet))}
        if spots is None or sum(r is not None for r in trial.values()) > sum(r is not None for r in spots.values()):
            spots = trial
    front = max([wall] + [r[3] for r in spots.values() if r is not None])
    rear = min([back] + [b[1] for b in benches])
    return dict(benches=benches, spots=spots, clear=(a0, front, a1, rear))


# --- the emitter --------------------------------------------------------------------------------------------------
class Space:
    """One space's writer, kit, house constants, placement, piece ids and model chunks."""

    def __init__(self, w, kit, hs, name, ids):
        self.w, self.kit, self.hs, self.name, self.ids = w, kit, hs, name, ids
        self.models = [w.model(name)]
        self.start = w.count()

    def piece(self, role):
        """A new piece's Meta (house.basement.<role>.<nnn>); a new model chunk first when this one is full."""
        if self.w.count() - self.start >= CHUNK["parts"]:
            self.models.append(self.w.model("%s %d" % (self.name, len(self.models) + 1)))
            self.start = self.w.count()
        n = self.ids.get(role, 0) + 1
        self.ids[role] = n
        return self.kit.meta(self.w, role, n, role, self.name)

    @property
    def model(self):
        return self.models[-1]


class Fit:
    """Parts in one frame of a space (heights over the frame's floor), each carrying its piece's Meta."""

    def __init__(self, space, f):
        self.sp, self.f = space, f
        self.fin = space.kit.FIN

    def at(self, f):
        return Fit(self.sp, f)

    def box(self, m, u, v, z0, su, sv, sz, fin, flags=SOLID, yaw=0.0, pitch=0.0):
        return self.f.box(self.sp.w, u, v, z0, su, sv, sz, finish=fin, model=self.sp.model, flags=flags, meta=m,
                          yaw=yaw, pitch=pitch)

    def rect(self, m, r, z0, sz, fin, flags=SOLID):
        """A box over a (u0, v0, u1, v1) rect."""
        return self.box(m, (r[0] + r[2]) / 2, (r[1] + r[3]) / 2, z0, r[2] - r[0], r[3] - r[1], sz, fin, flags)

    def wedge(self, m, u, v, z0, su, sv, sz, fin, flags=SOLID, yaw=0.0):
        return self.f.wedge(self.sp.w, u, v, z0, su, sv, sz, finish=fin, model=self.sp.model, flags=flags, meta=m,
                            yaw=yaw)

    def cyl(self, m, u, v, z0, length, dia, fin, flags=SOLID, yaw=0.0):
        """A lying cylinder along the frame's yaw (u at 0), resting at z0."""
        return self.f.cyl(self.sp.w, u, v, z0, length, dia, dia, finish=fin, model=self.sp.model, flags=flags,
                          meta=m, yaw=yaw)

    def vcyl(self, m, u, v, z0, z1, dia, fin, flags=SOLID):
        return self.f.vcyl(self.sp.w, u, v, z0, z1, dia, finish=fin, model=self.sp.model, flags=flags, meta=m)

    def sign(self, m, u, v, z, face_yaw, text, off=None):
        """A bilingual plate (the kit's), its back off the face by the fit-out's stand-off."""
        o = self.sp.hs["FIT_OFF"] if off is None else off
        return self.sp.kit.sign(self.sp.w, self.f, u, v, z, face_yaw, text[0], text[1], model=self.sp.model, off=o,
                                meta=m)


def rooms_of(layout):
    return layout.get(LAYOUT_ROOMS, ())


def build(ctx, layout, w, kit):
    """Every store and the workshop in layout["Rooms"], into w."""
    hs = kit.house()
    check_fin(OWN_FIN, kit)
    ids = {}
    plated = corridor_plated(layout.get(LAYOUT_CORRIDORS, ()), SERVICES_DEPTH, hs)
    for room in rooms_of(layout):
        if room["kind"] in STORE_KINDS:
            _store(w, kit, hs, room, ids, plated)
        elif room["kind"] == WORKSHOP_KIND:
            _workshop(w, kit, hs, room, ids, plated)


def check_fin(fins, kit):
    """Every Palette finish in fins is one the basement may use (the kit's list)."""
    for k, v in fins.items():
        if v.startswith("P:") and v[2:] not in kit.PALETTE_OK:
            raise ValueError("seoul_below: finish %s %s isn't a basement Palette entry" % (k, v))


def _room(w, kit, hs, room, ids, **opts):
    """The room's shell in its space's model; returns (fit in the fit frame, fit in the room's frame, yaw_add)."""
    sp = Space(w, kit, hs, room["name"], ids)
    kit.room_shell(w, room, model=sp.model, **opts)
    yaw_add = fit_frame(room)[0]
    fit = Fit(sp, kit.Frame(room["cx"], room["cy"], room["z"], room["yaw"] + yaw_add))
    return fit, fit.at(kit.Frame.of(room)), yaw_add


def _door_signs(fit, room, text, plated):
    """A bilingual plate over each door, outside on its wall's face (beside it where the head has no room); none where
    the corridor's own plate over the opening (`plated`, corridor_plated's names) already signs the room."""
    if room["name"] in plated:
        return
    hs = fit.sp.hs
    ph = hs["SIGN_LINE"] * hs["SIGN_LEADING"] + hs["SIGN_MARGIN"]
    over = hs["DOOR_OPENING_H"] + hs["CASING_W"] + hs["SIGN_OVER_HEAD"] + ph
    for d in door_points(room):
        (cu, cv), n = d["centre"], d["normal"]
        face_yaw = math.degrees(math.atan2(n[1], n[0]))
        u, v = cu + n[0] * hs["WALL_T"], cv + n[1] * hs["WALL_T"]
        m = fit.sp.piece(ROLES["sign"])
        if over + ph <= room["h"]:
            fit.sign(m, u, v, over, face_yaw, text, off=hs["CASING_D"])
        else:
            side = d["width"] / 2 + hs["CASING_W"] * 2 + hs["SIGN_W"] / 2
            fit.sign(m, u - n[1] * side, v + n[0] * side, hs["AVATAR_H"], face_yaw, text)


# --- stores -------------------------------------------------------------------------------------------------------
def _store(w, kit, hs, room, ids, plated=frozenset()):
    fit, rfit, yaw_add = _room(w, kit, hs, room, ids, lights=STORE_LIGHT)
    inside, zones, off = _inside(room, yaw_add), door_zones(room, yaw_add), hs["FIT_OFF"]
    plan = store_layout(inside, zones, off)
    racks = plan["racks"]
    if room["kind"] == SPARES_KIND:
        racks = [r for r in racks if r["side"] < 0]
        _cage(fit, inside, zones, off, room["h"])
    for i, r in enumerate(racks):
        _rack(fit, r, room["h"], MIX[room["kind"]], i)
    _door_signs(rfit, room, room_sign(room["kind"], SIGNS["store"]), plated)


def _rack_levels(h):
    """The beam levels' tops over the floor, and the height the goods may reach."""
    top = h - RACK["ceiling_clear"]
    levels, z = [], RACK["pitch"]
    while z + RACK["deck_t"] + GOODS["head"] < top:
        levels.append(z)
        z += RACK["pitch"]
    return levels, top


def _rack(fit, r, h, mix, index):
    """One pallet rack (the kit's pallet_rack: uprights, step beams, mesh decks, end-frame braces) with goods on every
    level, the floor's included."""
    levels, top = _rack_levels(h)
    if len(levels) == 0:
        raise ValueError("seoul_below_stores: a room %.1f high holds no rack level" % h)
    m = fit.sp.piece(ROLES["rack"])
    rack = fit.sp.kit.pallet_rack(fit.sp.w, fit.f, r["u"], r["v0"], r["v1"], levels, model=fit.sp.model, top=top,
                                  meta=m)
    for sl in rack["slots"]:
        kind = mix[(index * 3 + sl["bay"] * 2 + sl["level"]) % len(mix)]
        _goods(fit, kind, r["u"], sl["v0"], sl["v1"], sl["z0"], sl["z1"] - GOODS["head"],
               RACK["depth"] - 2 * RACK["beam_t"])


def _goods(fit, kind, u, va, vb, z0, zmax, depth):
    """Fill one level (v from va to vb, resting at z0, at most zmax high) with goods of a kind side by side."""
    v = va + GOODS["gap"]
    while True:
        size = _goods_size(kind, depth)
        if size is None or z0 + size[1] > zmax or v + size[0] > vb - GOODS["gap"] + 1e-9:
            return
        _GOODS_BUILDERS[kind](fit, fit.sp.piece(ROLES["goods"]), u, v + size[0] / 2, z0, zmax)
        v += size[0] + GOODS["gap"]


def _goods_size(kind, depth):
    """(length along the bay, height) of one item, or None where it doesn't fit the rack's depth."""
    g = GOODS
    if kind == "case":
        return (g["case"]["l"], g["case"]["h"]) if g["case"]["d"] <= depth else None
    if kind == "truss":
        return (RACK["bay"] - RACK["post"] - 2 * g["gap"] - 1e-6, g["truss"]["w"])
    if kind == "drum":
        return (g["drum"]["d"], g["drum"]["d"]) if g["drum"]["l"] <= depth else None
    if kind == "crate":
        return (g["crate"]["l"], g["crate"]["h"]) if g["crate"]["d"] <= depth else None
    if kind == "haze":
        return (g["haze"]["d"], g["haze"]["h"] + g["haze"]["lid"])
    raise ValueError("seoul_below_stores: unknown goods kind %r" % kind)


def _case(fit, m, u, v, z0, zmax):
    c = GOODS["case"]
    stack = 2 if z0 + 2 * c["h"] <= zmax else 1
    p = 2 * c["band_proud"]
    for i in range(stack):
        zb = z0 + i * c["h"]
        fit.box(m, u, v, zb, c["d"], c["l"], c["h"], fit.fin["black"])
        fit.box(m, u, v, zb + c["h"] * c["band_at"], c["d"] + p, c["l"] + p, c["band"], fit.fin["steel"], DECOR)


def _truss(fit, m, u, v, z0, zmax):
    t = GOODS["truss"]
    length = RACK["bay"] - RACK["post"] - 2 * GOODS["gap"]
    inner = length - 2 * t["plate"]
    off = t["w"] / 2 - t["chord"] / 2
    for du in (-1, 1):
        for zc in (0, t["w"] - t["chord"]):
            fit.box(m, u + du * off, v, z0 + zc, t["chord"], inner, t["chord"], fit.fin["steel"])
    for dv in (-1, 1):
        fit.box(m, u, v + dv * (length / 2 - t["plate"] / 2), z0, t["w"], t["plate"], t["w"], fit.fin["steel"])
    n = max(1, int(inner // t["w"]))
    seg, gap = inner / n, t["w"] - 2 * t["chord"]
    ang = math.degrees(math.atan2(gap, seg))
    for du in (-1, 1):
        for i in range(n):
            fit.box(m, u + du * off, v - inner / 2 + seg * (i + 0.5), z0 + t["w"] / 2 - t["lace"] / 2,
                    math.hypot(seg, gap), t["lace"], t["lace"], fit.fin["steel"], DECOR, yaw=90,
                    pitch=ang if i % 2 == 0 else -ang)


def _drum(fit, m, u, v, z0, zmax):
    d = GOODS["drum"]
    core = d["l"] - 2 * d["flange"]
    for du in (-1, 1):
        fit.cyl(m, u + du * (core / 2 + d["flange"] / 2), v, z0, d["flange"], d["d"], fit.fin["wood"])
    fit.cyl(m, u, v, z0 + (d["d"] - d["core"]) / 2, core, d["core"], fit.fin["black"])


def _crate(fit, m, u, v, z0, zmax):
    c = GOODS["crate"]
    p = 2 * c["batten_proud"]
    fit.box(m, u, v, z0, c["d"], c["l"], c["h"], fit.fin["oak"])
    for at in c["battens"]:
        fit.box(m, u, v, z0 + c["h"] * at - c["batten"] / 2, c["d"] + p, c["l"] + p, c["batten"], fit.fin["wood"],
                DECOR)


def _haze(fit, m, u, v, z0, zmax):
    hz = GOODS["haze"]
    fit.vcyl(m, u, v, z0, z0 + hz["h"], hz["d"], fit.fin["black"])
    fit.vcyl(m, u, v, z0 + hz["h"], z0 + hz["h"] + hz["lid"], hz["d"] - 2 * hz["lid_in"], fit.fin["steel"])


_GOODS_BUILDERS = dict(case=_case, truss=_truss, drum=_drum, crate=_crate, haze=_haze)


def _cage(fit, inside, zones, off, h):
    """The spares cage on the main aisle's +v side: a mesh front along the aisle with a gateway, steel shelving with
    parts bins on the wall behind it."""
    u0, v0, u1, v1 = inside
    a0, a1 = u0 + off, u1 - off
    vf = AISLE["main"] / 2 + CAGE["post"] / 2
    gate = (a0 + a1) / 2
    for z in zones:
        if z[1] < vf < z[3]:
            gate = (z[0] + z[2]) / 2  # the gateway opens where a door's mouth crosses the cage line
    m = fit.sp.piece(ROLES["cage"])
    for lo, hi in ((a0, gate - CAGE["gate"] / 2), (gate + CAGE["gate"] / 2, a1)):
        if hi - lo >= 2 * CAGE["post"]:
            _mesh(fit, m, lo, hi, vf)
    back, sd = v1 - off, CAGE["shelf_d"]
    if back - sd - vf - CAGE["post"] / 2 < AISLE["cross"]:
        raise ValueError("seoul_below_stores: the spares cage leaves %.1f before its shelving" % (back - sd - vf))
    levels = _shelf_levels(h)
    sv, post = back - sd / 2, RACK["post"]
    u = a0
    while u + RACK["bay"] <= a1 + 1e-9:
        if not any(rect_hits((u, back - sd, u + RACK["bay"], back), z) for z in zones):
            ms = fit.sp.piece(ROLES["shelf"])
            for pu in (u + post / 2, u + RACK["bay"] - post / 2):
                for dv in (-1, 1):
                    fit.box(ms, pu, sv + dv * (sd / 2 - post / 2), 0, post, post, levels[-1] + RACK["deck_t"],
                            fit.fin["steel"])
            for zt in levels:
                fit.box(ms, u + RACK["bay"] / 2, sv, zt, RACK["bay"] - 2 * post, sd, RACK["deck_t"],
                        fit.fin["steel"])
                _bins(fit, u + post, u + RACK["bay"] - post, sv, zt + RACK["deck_t"])
        u += RACK["bay"]


def _mesh(fit, m, lo, hi, v):
    """A run of cage mesh from u lo to hi on the line v: posts, top and bottom rails, wires between them."""
    k, p = fit.fin, CAGE["post"]
    panels = max(1, int(round((hi - lo) / CAGE["panel"])))
    step = (hi - lo - p) / panels
    posts = [lo + p / 2 + i * step for i in range(panels + 1)]
    for pu in posts:
        fit.box(m, pu, v, 0, p, p, CAGE["h"], k["grate"])
    for i in range(panels):
        pa, pb = posts[i] + p / 2, posts[i + 1] - p / 2
        for zb in (0.0, CAGE["h"] - CAGE["rail"]):
            fit.box(m, (pa + pb) / 2, v, zb, pb - pa, CAGE["rail"], CAGE["rail"], k["grate"])
        n = max(1, int((pb - pa) // CAGE["wire_pitch"]))
        for j in range(n):
            fit.box(m, pa + (pb - pa) * (j + 0.5) / n, v, CAGE["rail"], CAGE["wire"], CAGE["wire"],
                    CAGE["h"] - 2 * CAGE["rail"], k["grate"])


def _shelf_levels(h):
    top = min(CAGE["h"], h - RACK["ceiling_clear"])
    levels, z = [], CAGE["shelf_pitch"] / 2
    while z + RACK["deck_t"] + GOODS["bin"]["h"] + GOODS["head"] <= top:
        levels.append(z)
        z += CAGE["shelf_pitch"]
    if len(levels) == 0:
        raise ValueError("seoul_below_stores: a room %.1f high holds no shelf" % h)
    return levels


def _bins(fit, ua, ub, v, z0):
    """Parts bins along a shelf from u ua to ub, their long side across it."""
    b = GOODS["bin"]
    u = ua + GOODS["gap"]
    while u + b["d"] <= ub - GOODS["gap"] + 1e-9:
        fit.box(fit.sp.piece(ROLES["goods"]), u + b["d"] / 2, v, z0, b["d"], b["l"], b["h"], fit.fin["black"])
        u += b["d"] + GOODS["gap"]


# --- the workshop -------------------------------------------------------------------------------------------------
def _workshop(w, kit, hs, room, ids, plated=frozenset()):
    fit, rfit, yaw_add = _room(w, kit, hs, room, ids, lights=STORE_LIGHT)
    inside, off = _inside(room, yaw_add), hs["FIT_OFF"]
    plan = workshop_layout(inside, door_zones(room, yaw_add), off)
    for i, b in enumerate(plan["benches"]):
        _bench(fit, b, inside[3], vice=(i == 0))
    for name, build_spot in (("weld", _weld), ("cabinet", _cabinet), ("drill", _drill)):
        spot = plan["spots"][name]
        if spot is None:
            warn("%s's %s would stand in a door's mouth; left out" % (room["name"], name))
        else:
            build_spot(fit, spot)
    _door_signs(rfit, room, SIGNS["workshop"], plated)


def _bench(fit, r, face, vice):
    """A workbench on the v+ wall (face, the wall's inside face): a steel frame, a low shelf, an oak top, a pegboard
    with tools over it, a toolbox and a drill on top, and the vice on the first."""
    k, b = fit.fin, BENCH
    m = fit.sp.piece(ROLES["bench"])
    u0, v0, u1, v1 = r
    top = b["h"] - b["top_t"]
    for pu in (u0 + b["leg"] / 2, u1 - b["leg"] / 2):
        for pv in (v0 + b["leg"] / 2, v1 - b["leg"] / 2):
            fit.box(m, pu, pv, 0, b["leg"], b["leg"], top, k["steel"])
    fit.rect(m, (u0 + b["leg"], v0, u1 - b["leg"], v1), b["shelf_z"], b["shelf_t"], k["grate"])
    fit.rect(m, r, top, b["top_t"], k["oak"])
    mp = fit.sp.piece(ROLES["pegboard"])
    pz = b["h"] + PEG["gap"]
    fit.rect(mp, (u0 + PEG["inset"], face - PEG["t"], u1 - PEG["inset"], face), pz, PEG["h"], k["hood"], DECOR)
    tv = face - PEG["t"] - PEG["tool_proud"] - PEG["tool_t"] / 2
    mt = fit.sp.piece(ROLES["tool"])
    tools = (("wrench", k["steel"]), ("hammer", k["wood"]), ("saw", k["steel"]))
    for i, (name, fin) in enumerate(tools):
        wdt, ht = TOOLS[name]
        tu = u0 + (u1 - u0) * (i + 1) / (len(tools) + 1)
        fit.box(mt, tu, tv, pz + (PEG["h"] - ht) / 2, wdt, PEG["tool_t"], ht, fin, DECOR)
    bl, bd, bh = TOOLS["toolbox"]
    fit.box(mt, u1 - bl / 2 - b["leg"], (v0 + v1) / 2, b["h"], bl, bd, bh, k["hood"], DECOR)
    dl, dd, dh = TOOLS["drill"]
    fit.box(mt, (u0 + u1) / 2, (v0 + v1) / 2, b["h"], dl, dd, dh, k["black"], DECOR)
    if vice:
        mv = fit.sp.piece(ROLES["vice"])
        vu, vv = u0 + VICE["inset"] + VICE["l"] / 2, v0 + VICE["d"] / 2
        fit.box(mv, vu, vv, b["h"], VICE["l"], VICE["d"], VICE["h"], k["hood"])
        for s in (-1, 1):
            fit.box(mv, vu + s * (VICE["l"] / 2 - VICE["jaw"] / 2), vv, b["h"] + VICE["h"], VICE["jaw"], VICE["d"],
                    VICE["jaw_h"], k["steel"])


def _weld(fit, r):
    """The welding bay: a steel table on the wall, smoked screens on its two open sides with an entry."""
    k, wd = fit.fin, WELD
    m = fit.sp.piece(ROLES["weld"])
    u0, v0, u1, v1 = r
    tr = (u0 + (wd["l"] - wd["table_l"]) / 2, v0, u0 + (wd["l"] + wd["table_l"]) / 2, v0 + wd["table_d"])
    top = wd["table_h"] - wd["top_t"]
    for pu in (tr[0] + wd["leg"] / 2, tr[2] - wd["leg"] / 2):
        for pv in (tr[1] + wd["leg"] / 2, tr[3] - wd["leg"] / 2):
            fit.box(m, pu, pv, 0, wd["leg"], wd["leg"], top, k["steel"])
    fit.rect(m, tr, top, wd["top_t"], k["steel"])
    p = wd["post"]
    corner = (u1 - p / 2, v1 - p / 2)
    runs = (((corner[0], v0 + p / 2), corner), ((u0 + wd["entry"] + p / 2, corner[1]), corner))
    fit.box(m, corner[0], corner[1], 0, p, p, wd["screen_h"], k["steel"])
    for (su, sv), (eu, ev) in runs:
        fit.box(m, su, sv, 0, p, p, wd["screen_h"], k["steel"])
        L = math.hypot(eu - su, ev - sv) - p
        cu, cv = (su + eu) / 2, (sv + ev) / 2
        yaw = 0.0 if abs(ev - sv) < 1e-9 else 90.0
        fit.box(m, cu, cv, wd["screen_foot"], L, wd["screen_t"], wd["screen_h"] - wd["screen_foot"],
                OWN_FIN["screen"], yaw=yaw)


def _cabinet(fit, r):
    k = fit.fin
    m = fit.sp.piece(ROLES["cabinet"])
    fit.rect(m, r, 0, CABINET["h"], k["hood"])
    for s in (-1, 1):
        fit.box(m, (r[0] + r[2]) / 2 + s * CABINET["handle"] * 2, r[3] + CABINET["handle"] / 2,
                (CABINET["h"] - CABINET["handle_l"]) / 2, CABINET["handle"] / 2, CABINET["handle"],
                CABINET["handle_l"], k["steel"], DECOR)


def _drill(fit, r):
    """A pillar drill on its base: column at the back, table and head in front of it, the quill under the head."""
    k, dr = fit.fin, DRILL
    m = fit.sp.piece(ROLES["drill"])
    cu = (r[0] + r[2]) / 2
    fit.rect(m, r, 0, dr["base_t"], k["hood"])
    cv = r[1] + dr["col_set"] + dr["col_d"] / 2
    head0 = dr["h"] - dr["head_h"]
    fit.vcyl(m, cu, cv, dr["base_t"], head0, dr["col_d"], k["steel"])
    front = cv + dr["col_d"] / 2
    fit.box(m, cu, front + dr["table"] / 2, dr["table_z"], dr["table"], dr["table"], dr["table_t"], k["hood"])
    hv0 = r[1] + dr["col_set"]
    fit.box(m, cu, hv0 + dr["head_d"] / 2, head0, dr["col_d"] * 2, dr["head_d"], dr["head_h"], k["hood"])
    qv = hv0 + dr["head_d"] - dr["quill_d"] * 2
    fit.vcyl(m, cu, qv, head0 - dr["quill_l"], head0, dr["quill_d"], k["steel"])
