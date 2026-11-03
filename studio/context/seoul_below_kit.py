#!/usr/bin/env python3
"""The shared helpers of the technical levels below the Seoul 2100 stadium (brief 42, builder s5): every fit-out module
(seoul_below_corridor, _stair, _lifts, _crew, _stores, _plant) builds its rows through these, so the back-of-house
reads as one house (studio/Workspace.README.lua sections 6, 7 and 9: board-formed bands, Charcoal ceilings, BlackStone
tiles and skirting, brass lines, hidden light, the HWA ceiling's services on a grid). Python 3, stdlib only. Not run
by Rojo (.py). The contract: s5's contract.md, "seoul_below_kit.py API".

Frames and heights
    A Frame is a record's local frame: origin (cx, cy) in plan studs, u along its yaw (degrees CCW from plan +x), v 90
    degrees to u's left, and z its finished floor (studs above the street). EVERY height a helper takes (z, z0, z1)
    is RELATIVE TO THE FRAME'S z: 0 is the finished floor, h the ceiling lining's underside. A frame at z 0 takes
    absolute heights. Yaws a helper takes (wall_yaw, face_yaw, a box's yaw) are relative to the frame's u.
    Frame.box/wedge/cyl(w, u, v, z0, su, sv, sz, ...): the part's centre at (u, v) and z0 + sz / 2, su along its own
    x (turned by yaw within the frame), sv its own y, sz vertical (before pitch and roll). Frame.vcyl stands a
    cylinder upright from z0 to z1.

API
    house() -> dict             the house constants, read once from Plan.luau and Kit.luau text (never retyped)
    FIN                         finish roles -> "P:<Kit.Palette entry>"
    Frame(cx, cy, z, yaw); Frame.of(record); .pt(u, v); .yaw(a); .box/.wedge/.cyl/.vcyl
    hid(role, n); meta(w, role, n, component, placement)
    wall(w, f, u0, v0, u1, v1, z0, h, t, *, finish, model, openings=(), meta=0, bands=False) -> [part]
    door(w, f, u, v, z, width, wall_yaw, *, model, double=False, swing=True, wall_t=None, meta=0) -> [part]
    room_shell(w, room, *, finishes=None, model, ceiling_services=True, lights="HwaDown", floor_cuts=(), meta=0)
        -> dict
    ceiling_services(w, f, u0, v0, u1, v1, z, *, model, spacing, meta=0) -> [part]
    glow_line(w, f, u0, v0, u1, v1, z, *, model, light_kind=None, every=None, meta=0) -> [part]
    sign(w, f, u, v, z, face_yaw, ko, en, *, model, style="plate", width=None, off=0, meta=0) -> [part]
    cable_tray(w, f, u0, v0, u1, v1, z, *, model, ceiling=None, meta=0) -> [part]
    pipe_run(w, f, u0, v0, u1, v1, z, r, *, model, finish, ceiling=None, meta=0) -> [part]
    drain_channel(w, f, u0, v0, u1, v1, z, width, *, model, meta=0) -> [part]
    column(w, f, u, v, z0, z1, size, *, model, meta=0) -> [part]
    interior_zone(w, f, u0, v0, u1, v1, z0, z1, *, model, meta=0) -> part
    overlaps(rows) -> [(i, j, depth)]
    Every helper takes meta=0: given, every part it makes carries that Meta; 0 mints one id per call,
    house.basement.<role>.<nnn> (group "basement", component the piece, placement the part's model's name).

Ids, solids and decor
    Structure (walls, slabs, columns, the services, as the house's I6) is flagged "s"; trim that only dresses a face
    (casings, skirting, rings, bands of light, plates, trays, pipes) is decor "d", so it never blocks a player and the
    overlap check (solid parts only) holds without cutting trim round every joint. Decor still never shares a visible
    face with another part: each piece stands off its host.
"""
import itertools
import math
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.join(REPO, "studio", "gates"))
sys.path.insert(0, HERE)
from kit_source import kit_text  # noqa: E402
from seoul_rows import corners as _corners  # noqa: E402 (the writer's own composition)

PLAN_PATH = os.path.join(REPO, "studio", "build", "Plan.luau")

# ---------------------------------------------------------------- names (one definition each)
GROUP = "basement"                 # the Meta group of every house-added part below the stadium (contract "Ids")
ID_FORM = "house.%s.%s.%03d"       # house.<group>.<role>.<nnn>
INTERIOR_ENTRY = "LiftHall"        # the interior zone's Kit.interior entry (answer 48)
DOOR_SOUND = "Flush"               # a back-of-house leaf's Kit.Sound.Doors kind: the house's flush leaf
FACE_FRONT = "Front"               # a plate's lettered face: its own plan-local +y side (rows.md transform)
LIGHT_FACE_DOWN = "Bottom"         # a ceiling fitting's light shines down
SIDES = ("u-", "u+", "v-", "v+")   # a Room record's walls: at u = -w/2, u = +w/2, v = -d/2, v = +d/2
SERVICE_ORDER = ("sprinkler", "detector", "sprinkler", "speaker", "sprinkler", "diffuser")  # Build/init's HWA_SERVICES
STYLE_PLATE, STYLE_EXIT = "plate", "exit"
FLAG_DECOR, FLAG_STRUCT, FLAG_NOSHADOW = "d", "s", "n"
FLAGS_DECOR = FLAG_DECOR + FLAG_NOSHADOW

# Kit.Palette entries the basement may use (contract "The row writer"): FIN's values are checked against it.
PALETTE_OK = frozenset((
    "Stone Paving Oak Walnut Concrete BlackStone Brass Stainless Glass Fin Hood Lawn Fabric Glow Ember Grate Charcoal "
    "Black Water Bark Foliage Ceramic LedWhite PolishedBlack Lacquer Crystal SmokedBronze ClubLeather CharcoalWool "
    "CognacLeather ExitGreen OatmealLinen Celadon PlateBlack").split())


class _Frozen(dict):
    """A dict that refuses writes: FIN's roles are one definition."""

    def _ro(self, *a, **k):
        raise TypeError("seoul_below_kit: FIN is frozen")

    __setitem__ = __delitem__ = clear = pop = popitem = setdefault = update = _ro


def _p(entry):
    assert entry in PALETTE_OK, "seoul_below_kit: %s isn't a basement Palette entry" % entry
    return "P:" + entry


FIN = _Frozen(
    wall=_p("Concrete"),        # board-formed concrete (README section 7)
    wall_dark=_p("Charcoal"),   # lower HWA's board-formed Charcoal walls
    floor=_p("BlackStone"),     # HWA's BlackStone 16 x 16 tiles
    floor_plant=_p("Concrete"),
    slab=_p("Concrete"),        # the structural slabs behind the finishes
    ceiling=_p("Charcoal"),     # HWA's Charcoal ceiling
    skirting=_p("BlackStone"),  # Kit.Finish.Skirting
    trim=_p("Brass"),           # Kit.Finish.ArchTrim / HwaTrim: casings, thresholds, rings, pulls, kick plates
    glow=_p("Glow"),
    steel=_p("Stainless"),
    grate=_p("Grate"),
    hood=_p("Hood"),            # matte black: downlight rings, service bodies, door leaves
    glass=_p("Glass"),
    wood=_p("Walnut"),
    oak=_p("Oak"),
    seat=_p("CharcoalWool"),
    leather=_p("CognacLeather"),
    exit=_p("ExitGreen"),
    exit_text=_p("Ceramic"),    # Kit.Finish.ExitText
    sign_plate=_p("Brass"),     # Kit.Finish.SignPlate
    sign_text=_p("BlackStone"), # Kit.Finish.SignText
    led=_p("LedWhite"),
    black=_p("Black"),
)

# ---------------------------------------------------------------- house constants (read, never retyped)
_PLAN_NAMES = ("DOOR_H", "DOOR_LEAF_T", "STAIR_RISER", "STAIR_TREAD", "LIFT_DOOR", "LIFT_DOOR_H", "AVATAR_H",
               "LOWER_TILE", "PARTITION_T", "LANDING_SLAB", "HWA_CEILING_CLEAR", "PAVING", "ROOM_WALL", "CORE_WALL")
_DETAIL_NAMES = ("FINISH_T", "JOINT", "BAND", "TONE", "RECESS", "BRASS_LINE", "BRASS_LINE_D", "RING_H", "DIFFUSER_T",
                 "GLOW_W", "CARRIER_T", "SKIRTING_H", "SKIRTING_D", "CROWN_H", "CROWN_D", "SERVICE_R", "SERVICE_T",
                 "SERVICE_GRILLE", "SERVICE_RIM", "DOWNLIGHT", "DOWNLIGHT_RING", "DOWNLIGHT_H", "EXIT_SIGN_W",
                 "EXIT_SIGN_H", "EXIT_SIGN_T", "EXIT_SIGN_DROP", "EXIT_SIGN_ROD_R", "SIGN_T", "SIGN_LINE",
                 "SIGN_LEADING", "SIGN_MARGIN", "SIGN_W", "SIGN_WIDE_W", "SIGN_OVER_HEAD", "DOOR_PULL_R",
                 "DOOR_PULL_L", "DOOR_PULL_SET", "DOOR_PULL_IN", "KICK_PLATE_DOOR", "HARDWARE_T", "CASING_W",
                 "CASING_PROUD", "MULLION", "COVE_DROP", "COVE_D", "COVE_T", "LEAF_T", "CLAD_BASE_H", "CLAD_PROUD",
                 "GRATE_BAR", "GRATE_PITCH", "GRATE_DROP", "COPLANAR_SET", "DUCT_HANG", "WALL_DATUM", "PUSH_PLATE_W",
                 "PUSH_PLATE_H", "LOBBY_CEILING_T", "ROD", "KICK_H", "KICK_D", "BRACKET_T", "SEAM_W", "HANGER",
                 "CEILING_PLATE", "CEILING_PLATE_T", "THRESHOLD_T")

_NUM = r"-?[0-9]+(?:\.[0-9]+)?"


def _plan_values(text):
    return {m.group(1): float(m.group(2)) for m in re.finditer(r"^\t([A-Z_0-9]+) = (" + _NUM + r"),$", text, re.M)}


def _detail_exprs(text):
    """Every Kit.Detail definition in Kit's text, name -> expression text (the last one wins, as Kit's run order):
    the table's own `\\tNAME = v,` lines, `Kit.Detail.NAME = expr` lines and `d.NAME = expr` lines in its do-blocks."""
    out = {}
    start = text.index("Kit.Detail = {")
    end = text.index("\n}", start)
    for m in re.finditer(r"^\t([A-Z_0-9]+) = ([^,\n]+),", text[start:end], re.M):
        out[m.group(1)] = m.group(2)
    for m in re.finditer(r"^(?:Kit\.Detail|\s+d)\.([A-Z_0-9]+) = ([^\n]+)$", text, re.M):
        out[m.group(1)] = m.group(2).split("--")[0].strip().rstrip(",")
    return out


def _evaluate(name, exprs, plan, seen=()):
    expr = exprs.get(name)
    if expr is None:
        raise KeyError("seoul_below_kit: Kit.Detail.%s isn't defined in Kit's text" % name)
    if name in seen:
        raise ValueError("seoul_below_kit: Kit.Detail.%s refers to itself" % name)

    def sub(m):
        scope, ref = m.group(1), m.group(2)
        if scope == "Plan":
            return repr(plan[ref])
        return repr(_evaluate(ref, exprs, plan, seen + (name,)))

    py = re.sub(r"\b(Plan|Kit\.Detail|d|D)\.([A-Z_0-9]+)\b", sub, expr)
    if not re.fullmatch(r"[0-9.eE+\-*/() ]+", py):
        raise ValueError("seoul_below_kit: Kit.Detail.%s = %r isn't a plain number expression" % (name, expr))
    return float(eval(py, {"__builtins__": {}}, {}))  # noqa: S307 (digits and operators only, checked above)


def _read_house():
    plan_text = open(PLAN_PATH, encoding="utf-8").read()
    kit = kit_text()
    plan = _plan_values(plan_text)
    exprs = _detail_exprs(kit)
    out = {n: plan[n] for n in _PLAN_NAMES}
    out.update({n: _evaluate(n, exprs, plan) for n in _DETAIL_NAMES})
    font = re.search(r"^\tSIGN_FONT = Enum\.Font\.(\w+),", kit, re.M)
    out["SIGN_FONT"] = font.group(1)
    # The kit's own sizes, derived from the house's (each with why).
    out["WALL_T"] = out["PARTITION_T"]       # why: a back-of-house wall is the house's partition
    out["SLAB_T"] = out["LANDING_SLAB"]      # why: a room's floor and roof slab, as the house's landing slab
    out["DOOR_OPENING_H"] = out["DOOR_H"] + out["CASING_W"]  # why: a frame's head lining over a DOOR_H clear leaf
    out["LEAF_GAP"] = out["SEAM_W"]          # why: a swing leaf's undercut over the threshold, a panel seam's width
    out["FIT_OFF"] = max(out["SKIRTING_D"], out["RECESS"])  # why: fit-out stands clear of a wall's skirting and bands
    out["CASING_D"] = out["FIT_OFF"] + out["CASING_PROUD"]  # why: a casing past the skirting (Kit.Lifts' casing rule)
    out["DOOR_W_SINGLE"] = 8.0               # why: the contract's single back-of-house door width
    out["DOOR_W_DOUBLE"] = 12.0              # why: the contract's double door width (docks, stores, plant)
    out["TRAY_W"] = 1.5                      # why: a 450 mm ladder tray at 0.3 m a stud (context_plan.M_PER_STUD)
    out["TRAY_RAIL_H"] = out["BRASS_LINE"]   # why: a tray's side rail, as tall as a brass line reads
    out["TRAY_RUNG"] = out["BAND"]           # why: a rung every board band (2), so the ladder reads at a glance
    out["HANG_STEP"] = out["LOWER_TILE"] / 2  # why: tray and pipe hangers every half slate tile (8)
    out["PIPE_JOINT"] = out["LOWER_TILE"] / 2  # why: a flanged joint every half tile, a pipe length's read
    out["CABLE_H"] = out["TRAY_RAIL_H"] * 2 / 3  # why: the cable bundle lies below the rails' top
    return out


H = _read_house()  # read once at import; never written after


def house():
    """The house constants (a fresh copy each call)."""
    return dict(H)

# ---------------------------------------------------------------- frames


class Frame:
    """A record's local frame (module docstring "Frames and heights")."""

    def __init__(self, cx, cy, z, yaw):
        self.cx, self.cy, self.z, self.a = float(cx), float(cy), float(z), float(yaw)
        self._c, self._s = math.cos(math.radians(self.a)), math.sin(math.radians(self.a))

    @classmethod
    def of(cls, record):
        return cls(record["cx"], record["cy"], record["z"], record["yaw"])

    def pt(self, u, v):
        return (self.cx + u * self._c - v * self._s, self.cy + u * self._s + v * self._c)

    def yaw(self, a=0.0):
        return self.a + a

    def _shape(self, kind, w, u, v, z0, su, sv, sz, finish, model, flags, meta, yaw, pitch, roll):
        x, y = self.pt(u, v)
        return getattr(w, kind)(x, y, self.z + z0 + sz / 2, su, sv, sz, self.yaw(yaw), pitch, roll, finish=finish,
                                meta=meta, flags=flags, model=model)

    def box(self, w, u, v, z0, su, sv, sz, *, finish, model, flags="", meta=0, yaw=0.0, pitch=0.0, roll=0.0):
        return self._shape("box", w, u, v, z0, su, sv, sz, finish, model, flags, meta, yaw, pitch, roll)

    def wedge(self, w, u, v, z0, su, sv, sz, *, finish, model, flags="", meta=0, yaw=0.0, pitch=0.0, roll=0.0):
        return self._shape("wedge", w, u, v, z0, su, sv, sz, finish, model, flags, meta, yaw, pitch, roll)

    def cyl(self, w, u, v, z0, su, sv, sz, *, finish, model, flags="", meta=0, yaw=0.0, pitch=0.0, roll=0.0):
        return self._shape("cyl", w, u, v, z0, su, sv, sz, finish, model, flags, meta, yaw, pitch, roll)

    def vcyl(self, w, u, v, z0, z1, d, *, finish, model, flags="", meta=0):
        """An upright cylinder d across from z0 to z1 (its axis, the row's local x, pitched to vertical)."""
        x, y = self.pt(u, v)
        return w.cyl(x, y, self.z + (z0 + z1) / 2, z1 - z0, d, d, self.yaw(), 90.0, 0.0, finish=finish, meta=meta,
                     flags=flags, model=model)

    def run(self, u0, v0, u1, v1):
        """A straight run's length, its local yaw and its midpoint (u, v)."""
        du, dv = u1 - u0, v1 - v0
        return math.hypot(du, dv), math.degrees(math.atan2(dv, du)), ((u0 + u1) / 2, (v0 + v1) / 2)

    def along(self, u0, v0, u1, v1, s, o=0.0):
        """The point s along the run from (u0, v0) and o to its left, in this frame's (u, v)."""
        L, a, _ = self.run(u0, v0, u1, v1)
        c, sn = math.cos(math.radians(a)), math.sin(math.radians(a))
        return (u0 + s * c - o * sn, v0 + s * sn + o * c)


def sub_frame(f, u, v, yaw):
    """A frame at (u, v) in f, turned yaw from f's u, at f's floor."""
    x, y = f.pt(u, v)
    return Frame(x, y, f.z, f.yaw(yaw))


# ---------------------------------------------------------------- ids


def hid(role, n):
    return ID_FORM % (GROUP, role, n)


def meta(w, role, n, component, placement):
    return w.meta(hid(role, n), GROUP, component, placement)


class _Ids:
    """Per-writer id minting for helpers called with meta=0 (kept on the writer, never module state)."""

    ATTR = "_seoul_below_ids"

    def __init__(self, w, role, model, given):
        self.w, self.model, self.given = w, model, given
        self.n = 0
        if given == 0:
            counters = w.__dict__.setdefault(self.ATTR, {})
            counters[role] = counters.get(role, 0) + 1
            self.n, self.role = counters[role], role

    def __call__(self, component):
        if self.given != 0:
            return self.given
        return meta(self.w, self.role, self.n, component, _model_name(self.w, self.model))


def _model_name(w, model):
    cache = w.__dict__.setdefault("_seoul_below_model_names", {})
    if model not in cache:
        names = [m[0] if isinstance(m, list) else m["name"] for m in w.tables().get("Models", [])]
        for i, nm in enumerate(names):
            cache[i + 1] = nm
    return cache.get(model, GROUP)


# ---------------------------------------------------------------- walls


def _cut(intervals, a, b):
    out = []
    for x0, x1 in intervals:
        if b <= x0 or a >= x1:
            out.append((x0, x1))
            continue
        if a > x0:
            out.append((x0, a))
        if b < x1:
            out.append((b, x1))
    return out


def wall(w, f, u0, v0, u1, v1, z0, h, t, *, finish, model, openings=(), meta=0, bands=False, inset=0.0,
         face=None):
    """A straight wall from (u0, v0) to (u1, v1), t thick centred on that line, z0 to z0 + h (frame heights).
    openings: (s from the start to the opening's centre, width, height[, sill]) with height (and sill) above z0; the
    wall over each is its lintel. bands: board-formed, a piece per BAND course from z0, every other course (the odd
    ones) RECESS proud of both faces, so the boards read (rows carry no tone; the house's +/-TONE shade is a builder
    matter). inset: the proud courses stop this far in from the wall's ends (RECESS where a wall butts another's
    banded face, so the two walls' proud courses meet flush instead of crossing). Structure ("s"). Returns the
    parts. face: (lo, hi) above z0, the height of the wall's exposed face (the courses count from lo; nothing proud
    outside it, where floors and linings meet the wall); default the whole wall."""
    ids = _Ids(w, "wall", model, meta)
    lo, hi = (0.0, h) if face is None else face
    L, a, _ = f.run(u0, v0, u1, v1)
    cuts = []
    for op in openings:
        s, width, height = op[0], op[1], op[2]
        sill = op[3] if len(op) > 3 else 0.0
        cuts.append((s - width / 2, s + width / 2, sill, height))
    zs = {0.0, h}
    if bands:
        zs.update(z for z in (lo, hi) if 0 < z < h)
        k = 1
        while lo + k * H["BAND"] < hi - H["JOINT"]:
            zs.add(lo + k * H["BAND"])
            k += 1
    for c in cuts:
        zs.update(z for z in (c[2], c[3]) if 0 < z < h)
    zs = sorted(zs)
    parts = []
    for za, zb in zip(zs, zs[1:]):
        mid = (za + zb) / 2
        spans = [(0.0, L)]
        for c in cuts:
            if c[2] < mid < c[3]:
                spans = _cut(spans, c[0], c[1])
        proud = bands and lo < mid < hi and int((mid - lo) // H["BAND"]) % 2 == 1
        th = t + 2 * H["RECESS"] if proud else t
        for sa, sb in spans:
            if proud:
                sa, sb = (sa + inset if sa <= 0 else sa), (sb - inset if sb >= L else sb)
            if sb - sa <= H["JOINT"] / 2:
                continue
            cu, cv = f.along(u0, v0, u1, v1, (sa + sb) / 2)
            parts.append(f.box(w, cu, cv, z0 + za, sb - sa, th, zb - za, finish=finish, model=model,
                               flags=FLAG_STRUCT, meta=ids("band" if bands else "wall"), yaw=a))
    return parts


# ---------------------------------------------------------------- doors


def door(w, f, u, v, z, width, wall_yaw, *, model, double=False, swing=True, wall_t=None, meta=0):
    """A house back-of-house door in an opening `width` wide (the rough opening, DOOR_OPENING_H high from the finished
    floor z) centred at (u, v) on a wall t (wall_t, default WALL_T) thick running along wall_yaw: steel jamb and head
    linings in the reveal, a brass threshold flush with the floor, brass casings on both faces standing CASING_D off
    the wall (past skirting and bands), one or two Hood leaves DOOR_H high (clear), each with a brass kick plate and a
    pull bar on standoffs on both faces. swing: each leaf a sub-model working through w.gate (it opens toward the
    door frame's +v, the wall's left seen along wall_yaw). Returns the parts."""
    ids = _Ids(w, "door", model, meta)
    t = H["WALL_T"] if wall_t is None else wall_t
    g = sub_frame(f, u, v, wall_yaw)
    g.z = f.z + z
    cw, ft = H["CASING_W"], H["FINISH_T"]
    half, clear = width / 2, width - 2 * cw
    top = H["DOOR_OPENING_H"]
    parts = []
    for k in (-1, 1):  # jamb linings, floor slab top to the opening's head
        parts.append(g.box(w, k * (half - cw / 2), 0, -ft, cw, t, top + ft, finish=FIN["steel"], model=model,
                           meta=ids("jamb")))
    parts.append(g.box(w, 0, 0, H["DOOR_H"], clear, t, top - H["DOOR_H"], finish=FIN["steel"], model=model,
                       meta=ids("head")))
    parts.append(g.box(w, 0, 0, -ft, clear, t, ft, finish=FIN["trim"], model=model, meta=ids("threshold")))
    cd = H["CASING_D"]
    for side in (-1, 1):  # casings on both faces: legs outside the opening, the head over them
        n = side * (t / 2 + cd / 2)
        for k in (-1, 1):
            parts.append(g.box(w, k * (half + cw / 2), n, 0, cw, cd, top, finish=FIN["trim"], model=model,
                               flags=FLAG_DECOR, meta=ids("casing")))
        parts.append(g.box(w, 0, n, top, width + 2 * cw, cd, cw, finish=FIN["trim"], model=model, flags=FLAG_DECOR,
                           meta=ids("casing")))
    leaves = 2 if double else 1
    lw = clear / leaves
    for i in range(leaves):
        hinge = -clear / 2 if i == 0 else clear / 2
        out = 1 if i == 0 else -1  # the leaf runs from its hinge toward the middle
        parts += _leaf(w, g, model, ids, hinge, out, lw, swing)
    return parts


def _leaf(w, g, model, ids, hinge, out, lw, swing):
    lt, gap = H["DOOR_LEAF_T"], H["LEAF_GAP"]
    lm = w.model("Leaf", parent=model) if swing else model
    mid = hinge + out * lw / 2
    parts = [g.box(w, mid, 0, gap, lw, lt, H["DOOR_H"] - gap, finish=FIN["hood"], model=lm, meta=ids("leaf"))]
    leaf = parts[0]
    ht, kick = H["HARDWARE_T"], H["KICK_PLATE_DOOR"]
    inset = H["DOOR_PULL_IN"]
    latch = hinge + out * (lw - inset)  # the pull bar sits DOOR_PULL_IN in from the latch edge
    pz = H["AVATAR_H"] / 2              # why: the pull's middle at the prompt's height, half an avatar
    pl, pr, ps = H["DOOR_PULL_L"], H["DOOR_PULL_R"], H["DOOR_PULL_SET"]
    for side in (-1, 1):
        face = side * lt / 2
        parts.append(g.box(w, mid, face + side * ht / 2, gap, lw - 2 * H["SEAM_W"], ht, kick, finish=FIN["trim"],
                           model=lm, flags=FLAG_DECOR, meta=ids("kick")))
        bar = face + side * (ps + pr)
        parts.append(g.vcyl(w, latch, bar, pz - pl / 2, pz + pl / 2, 2 * pr, finish=FIN["trim"], model=lm,
                            flags=FLAG_DECOR, meta=ids("pull")))
        for k in (-1, 1):  # standoffs from the leaf face to the bar
            sz = pz + k * (pl / 2 - H["DOOR_PULL_IN"] / 2)
            so = face + side * ps / 2
            parts.append(g.cyl(w, latch, so, sz - pr, ps, 2 * pr, 2 * pr, finish=FIN["trim"], model=lm,
                               flags=FLAG_DECOR, meta=ids("standoff"), yaw=90.0))
    if swing:
        hx, hy = g.pt(hinge, 0)
        cx, cy = g.pt(mid, 0)
        w.gate(lm, hx, hy, g.z, lw, cx, cy, 90.0 * out, leaf, DOOR_SOUND)
    return parts


# ---------------------------------------------------------------- ceilings and light


def ceiling_services(w, f, u0, v0, u1, v1, z, *, model, spacing, meta=0):
    """The HWA ceiling's services (Fitout.ceilingService, README section 6) on a grid `spacing` apart, centred in the
    rect (u0, v0)-(u1, v1) and at least HWA_CEILING_CLEAR in from its edges, under a ceiling at z, their kinds in
    SERVICE_ORDER: sprinklers (a brass escutcheon and pendant head), detectors (a Hood disc), speakers (a Hood plate, a
    round Grate grille) and diffusers (a Hood plate, a Grate face, a Grate core), each piece SERVICE_T deep under the
    last. Structure ("s"), as the house's. Returns the parts."""
    ids = _Ids(w, "service", model, meta)
    clear = H["HWA_CEILING_CLEAR"]
    us, vs = _grid(u0, u1, spacing, clear), _grid(v0, v1, spacing, clear)
    parts = []
    for i, (pu, pv) in enumerate(itertools.product(us, vs)):
        parts += _service(w, f, pu, pv, z, SERVICE_ORDER[i % len(SERVICE_ORDER)], model, ids)
    return parts


def _grid(a0, a1, pitch, clear):
    span = a1 - a0 - 2 * clear
    if span < 0:
        return []
    n = int(span // pitch) + 1
    first = (a0 + a1) / 2 - (n - 1) * pitch / 2
    return [first + i * pitch for i in range(n)]


def _service(w, f, u, v, z, kind, model, ids):
    t, gs, rim, r = H["SERVICE_T"], H["SERVICE_GRILLE"], H["SERVICE_RIM"], H["SERVICE_R"]
    layers = {
        "sprinkler": ((2 * r, FIN["trim"], True), (r, FIN["trim"], True)),
        "detector": ((2 * r, FIN["hood"], True, 2),),
        "speaker": ((gs, FIN["hood"], False), (gs - 2 * rim, FIN["grate"], True)),
        "diffuser": ((gs, FIN["hood"], False), (gs - 2 * rim, FIN["grate"], False), (gs / 2, FIN["grate"], False)),
    }[kind]
    parts, top = [], z
    for layer in layers:
        side, finish, round_ = layer[0], layer[1], layer[2]
        deep = t * (layer[3] if len(layer) > 3 else 1)
        if round_:
            parts.append(f.vcyl(w, u, v, top - deep, top, side, finish=finish, model=model, flags=FLAG_STRUCT,
                                meta=ids(kind)))
        else:
            parts.append(f.box(w, u, v, top - deep, side, side, deep, finish=finish, model=model, flags=FLAG_STRUCT,
                               meta=ids(kind)))
        top -= deep
    return parts


def glow_line(w, f, u0, v0, u1, v1, z, *, model, light_kind=None, every=None, meta=0):
    """A recessed Glow strip under a ceiling at z from (u0, v0) to (u1, v1): a Hood channel (two lips DOWNLIGHT_RING
    wide and DOWNLIGHT_H deep, end caps) round a GLOW_W Glow strip DIFFUSER_T deep, its face recessed above the lips'.
    light_kind: a Kit.Light kind on the strip shining down, one per `every` studs (the strip split there) or one for
    the whole strip. Decor, no shadow. Returns the parts."""
    ids = _Ids(w, "glowline", model, meta)
    L, a, _ = f.run(u0, v0, u1, v1)
    ring, dh, gw = H["DOWNLIGHT_RING"], H["DOWNLIGHT_H"], H["GLOW_W"]
    parts = []
    inner = L - 2 * ring
    for k in (-1, 1):  # lips along the run, the caps between them at its ends
        pu, pv = f.along(u0, v0, u1, v1, L / 2, k * (gw / 2 + ring / 2))
        parts.append(f.box(w, pu, pv, z - dh, L, ring, dh, finish=FIN["hood"], model=model, flags=FLAGS_DECOR,
                           meta=ids("channel"), yaw=a))
    for s in (ring / 2, L - ring / 2):
        pu, pv = f.along(u0, v0, u1, v1, s)
        parts.append(f.box(w, pu, pv, z - dh, ring, gw, dh, finish=FIN["hood"], model=model, flags=FLAGS_DECOR,
                           meta=ids("channel"), yaw=a))
    n = 1 if every is None else max(1, int(round(inner / every)))
    seg = inner / n
    for i in range(n):
        pu, pv = f.along(u0, v0, u1, v1, ring + (i + 0.5) * seg)
        strip = f.box(w, pu, pv, z - H["DIFFUSER_T"], seg, gw, H["DIFFUSER_T"], finish=FIN["glow"], model=model,
                      flags=FLAGS_DECOR, meta=ids("glow"), yaw=a)
        parts.append(strip)
        if light_kind is not None:
            w.light(strip, "kit:" + light_kind, LIGHT_FACE_DOWN, 0, 0, 0, "")
    return parts


# ---------------------------------------------------------------- signs


def sign(w, f, u, v, z, face_yaw, ko, en, *, model, style=STYLE_PLATE, width=None, off=0.0, meta=0):
    """A bilingual sign on a face: its back at (u, v) (plus `off` out from it), facing face_yaw (frame yaw of the
    face's outward normal), centred z up. style "plate": a brass plate SIGN_T thick, SIGN_W wide (or width), as two
    parts, Korean over English, one line each, BlackStone lettering (Kit.Display's spacing, applied by the builder).
    style "exit": the house's exit sign, two ExitGreen plates EXIT_SIGN_W by EXIT_SIGN_H with Ceramic lettering.
    Decor, no shadow. Returns the parts (upper, lower)."""
    ids = _Ids(w, "sign", model, meta)
    if style == STYLE_EXIT:
        pw, ph, pt, finish, text = H["EXIT_SIGN_W"], H["EXIT_SIGN_H"], H["EXIT_SIGN_T"], FIN["exit"], FIN["exit_text"]
    else:
        pw = H["SIGN_W"] if width is None else width
        ph = H["SIGN_LINE"] * H["SIGN_LEADING"] + H["SIGN_MARGIN"]  # one line and its share of the margin
        pt, finish, text = H["SIGN_T"], FIN["sign_plate"], FIN["sign_text"]
    g = sub_frame(f, u, v, face_yaw - 90.0)  # its u along the face, +v out of it (the plate's Front)
    parts = []
    for k, line in ((0, ko), (-1, en)):
        p = g.box(w, 0, off + pt / 2, z + k * ph, pw, pt, ph, finish=finish, model=model, flags=FLAGS_DECOR,
                  meta=ids(style))
        w.sign(p, FACE_FRONT, line, H["SIGN_FONT"], text, style=style)
        parts.append(p)
    return parts


# ---------------------------------------------------------------- services in the open


def _hangers(w, f, ids, model, u0, v0, u1, v1, ztop, ceiling, o=0.0):
    """Steel hanger rods HANGER across from ztop up to the ceiling's z, about HANG_STEP apart along the run (o to its
    left); none without a ceiling over the run."""
    if ceiling is None or ceiling <= ztop:
        return []
    L = f.run(u0, v0, u1, v1)[0]
    n = max(1, int(L // H["HANG_STEP"]))
    parts = []
    for i in range(n):
        pu, pv = f.along(u0, v0, u1, v1, (i + 0.5) * L / n, o)
        parts.append(f.vcyl(w, pu, pv, ztop, ceiling, H["HANGER"], finish=FIN["steel"], model=model,
                            flags=FLAG_DECOR, meta=ids("hanger")))
    return parts


def cable_tray(w, f, u0, v0, u1, v1, z, *, model, ceiling=None, meta=0):
    """A steel ladder tray TRAY_W wide with its underside at z, from (u0, v0) to (u1, v1): two side rails, rungs
    TRAY_RUNG apart, a Black cable bundle on the rungs, and (given the ceiling's z) hanger rods to it at the rails.
    Decor. Returns the parts."""
    ids = _Ids(w, "tray", model, meta)
    L, a, _ = f.run(u0, v0, u1, v1)
    tw, rh, rt = H["TRAY_W"], H["TRAY_RAIL_H"], H["BRACKET_T"]
    parts = []
    for k in (-1, 1):
        pu, pv = f.along(u0, v0, u1, v1, L / 2, k * (tw / 2 - rt / 2))
        parts.append(f.box(w, pu, pv, z, L, rt, rh, finish=FIN["steel"], model=model, flags=FLAG_DECOR,
                           meta=ids("rail"), yaw=a))
        parts += _hangers(w, f, ids, model, u0, v0, u1, v1, z + rh, ceiling, k * (tw / 2 - rt / 2))
    n = max(2, int(L // H["TRAY_RUNG"]) + 1)
    for i in range(n):
        s = rt / 2 + i * (L - rt) / (n - 1)
        pu, pv = f.along(u0, v0, u1, v1, s)
        parts.append(f.box(w, pu, pv, z, rt, tw - 2 * rt, rt, finish=FIN["steel"], model=model, flags=FLAG_DECOR,
                           meta=ids("rung"), yaw=a))
    pu, pv = f.along(u0, v0, u1, v1, L / 2)
    parts.append(f.box(w, pu, pv, z + rt, L - 2 * rt, tw - 4 * rt, H["CABLE_H"], finish=FIN["black"], model=model,
                       flags=FLAG_DECOR, meta=ids("cables"), yaw=a))
    return parts


def pipe_run(w, f, u0, v0, u1, v1, z, r, *, model, finish, ceiling=None, meta=0):
    """A pipe of radius r, its axis at z, from (u0, v0) to (u1, v1): the pipe, a flanged joint (a collar RECESS
    proud, BRASS_LINE long) every PIPE_JOINT, and (given the ceiling's z) hanger rods to it. Decor. Returns parts."""
    ids = _Ids(w, "pipe", model, meta)
    L, a, (mu, mv) = f.run(u0, v0, u1, v1)
    parts = [f.cyl(w, mu, mv, z - r, L, 2 * r, 2 * r, finish=finish, model=model, flags=FLAG_DECOR,
                   meta=ids("pipe"), yaw=a)]
    cr, cl = r + H["RECESS"], H["BRASS_LINE"]
    n = int(L // H["PIPE_JOINT"])
    for i in range(1, n + 1):
        s = i * L / (n + 1)
        pu, pv = f.along(u0, v0, u1, v1, s)
        parts.append(f.cyl(w, pu, pv, z - cr, cl, 2 * cr, 2 * cr, finish=FIN["grate"], model=model,
                           flags=FLAG_DECOR, meta=ids("flange"), yaw=a))
    parts += _hangers(w, f, ids, model, u0, v0, u1, v1, z + r, ceiling)
    return parts


def drain_channel(w, f, u0, v0, u1, v1, z, width, *, model, meta=0):
    """A grated trench in the floor finish (finished floor z; room_shell's floor_cuts leave it a gap in the tiles):
    steel edges BRASS_LINE wide flush with the floor, a Black channel bed on the slab, and Grate bars along it
    GRATE_PITCH apart, their tops GRATE_DROP under the floor. The edges and bed are solid. Returns the parts."""
    ids = _Ids(w, "drain", model, meta)
    L, a, _ = f.run(u0, v0, u1, v1)
    ft, e = H["FINISH_T"], H["BRASS_LINE"]
    bed = H["JOINT"] / 2  # why: a thin bed under the bars, half a joint
    parts = []
    for k in (-1, 1):
        pu, pv = f.along(u0, v0, u1, v1, L / 2, k * (width / 2 - e / 2))
        parts.append(f.box(w, pu, pv, z - ft, L, e, ft, finish=FIN["steel"], model=model, meta=ids("edge"), yaw=a))
    inner = width - 2 * e
    pu, pv = f.along(u0, v0, u1, v1, L / 2)
    parts.append(f.box(w, pu, pv, z - ft, L, inner, bed, finish=FIN["black"], model=model, meta=ids("bed"), yaw=a))
    bars = max(1, int(inner // H["GRATE_PITCH"]))
    bh = ft - H["GRATE_DROP"] - bed
    for i in range(bars):
        o = -inner / 2 + (i + 0.5) * inner / bars
        pu, pv = f.along(u0, v0, u1, v1, L / 2, o)
        parts.append(f.box(w, pu, pv, z - ft + bed, L, H["GRATE_BAR"], bh, finish=FIN["grate"], model=model,
                           flags=FLAG_DECOR, meta=ids("bar"), yaw=a))
    return parts


def column(w, f, u, v, z0, z1, size, *, model, meta=0):
    """A square board-formed concrete column `size` across from z0 to z1 (structure), with a brass ring RING_H high and
    RECESS proud at its base and its capital (decor), as the house's columns. Returns the parts."""
    ids = _Ids(w, "column", model, meta)
    parts = [f.box(w, u, v, z0, size, size, z1 - z0, finish=FIN["wall"], model=model, flags=FLAG_STRUCT,
                   meta=ids("column"))]
    ring = size + 2 * H["RECESS"]
    for zb in (z0 + H["CLAD_BASE_H"], z1 - H["CLAD_BASE_H"] - H["RING_H"]):
        parts.append(f.box(w, u, v, zb, ring, ring, H["RING_H"], finish=FIN["trim"], model=model, flags=FLAG_DECOR,
                           meta=ids("ring")))
    return parts


def interior_zone(w, f, u0, v0, u1, v1, z0, z1, *, model, meta=0):
    """An invisible decor box over the rect from z0 to z1, registered as an interior zone (Kit.interior, LiftHall)."""
    ids = _Ids(w, "zone", model, meta)
    p = f.box(w, (u0 + u1) / 2, (v0 + v1) / 2, z0, abs(u1 - u0), abs(v1 - v0), z1 - z0, finish=FIN["glass"],
              model=model, flags=FLAGS_DECOR, meta=ids("interior"))
    if hasattr(w, "interior"):
        w.interior(p, INTERIOR_ENTRY)
    else:
        w.tag(p, "DalbitInterior")
    return p


# ---------------------------------------------------------------- the room shell


def _tiles(w, f, model, ids, u0, v0, u1, v1, finish, cuts):
    """Floor tiles LOWER_TILE square on the grid from the rect's (u0, v0) corner, JOINT apart, FINISH_T thick on the
    slab, clipped to the rect; a tile meeting a cut is split round it."""
    tile, j, ft = H["LOWER_TILE"], H["JOINT"], H["FINISH_T"]
    parts = []
    nu, nv = max(1, math.ceil((u1 - u0) / tile)), max(1, math.ceil((v1 - v0) / tile))
    for i in range(nu):
        for k in range(nv):
            a0, a1 = u0 + i * tile + (j / 2 if i > 0 else 0), min(u1, u0 + (i + 1) * tile) - (j / 2 if i < nu - 1 else 0)
            b0, b1 = v0 + k * tile + (j / 2 if k > 0 else 0), min(v1, v0 + (k + 1) * tile) - (j / 2 if k < nv - 1 else 0)
            for r in _rect_minus([(a0, b0, a1, b1)], cuts):
                if r[2] - r[0] > j and r[3] - r[1] > j:
                    parts.append(f.box(w, (r[0] + r[2]) / 2, (r[1] + r[3]) / 2, -ft, r[2] - r[0], r[3] - r[1], ft,
                                       finish=finish, model=model, flags=FLAG_STRUCT, meta=ids("tile")))
    return parts


def _rect_minus(rects, cuts):
    for c in cuts:
        cu0, cv0, cu1, cv1 = min(c[0], c[2]), min(c[1], c[3]), max(c[0], c[2]), max(c[1], c[3])
        out = []
        for a0, b0, a1, b1 in rects:
            if cu1 <= a0 or cu0 >= a1 or cv1 <= b0 or cv0 >= b1:
                out.append((a0, b0, a1, b1))
                continue
            if cu0 > a0:
                out.append((a0, b0, cu0, b1))
            if cu1 < a1:
                out.append((cu1, b0, a1, b1))
            m0, m1 = max(a0, cu0), min(a1, cu1)
            if cv0 > b0:
                out.append((m0, b0, m1, cv0))
            if cv1 < b1:
                out.append((m0, cv1, m1, b1))
        rects = out
    return rects


def _side_geometry(room, t):
    """Each side's wall line (start, end, its face toward the room, the inward yaw) in the room's frame: the v walls
    (v-, v+) run the full outer length past the corners, the u walls (u-, u+) between them."""
    hw, hd = room["w"] / 2, room["d"] / 2
    return {
        "v-": dict(a=(-hw - t, -hd - t / 2), b=(hw + t, -hd - t / 2), face=-hd, inward=90.0, span=(-hw, hw)),
        "v+": dict(a=(-hw - t, hd + t / 2), b=(hw + t, hd + t / 2), face=hd, inward=-90.0, span=(-hw, hw)),
        "u-": dict(a=(-hw - t / 2, -hd), b=(-hw - t / 2, hd), face=-hw, inward=0.0, span=(-hd, hd)),
        "u+": dict(a=(hw + t / 2, -hd), b=(hw + t / 2, hd), face=hw, inward=180.0, span=(-hd, hd)),
    }


def room_shell(w, room, *, finishes=None, model, ceiling_services=True, lights="HwaDown", floor_cuts=(), meta=0):
    """A fitted back-of-house room from a Room record (contract "Layout records"): w by d clear between the walls'
    faces, h from the finished floor to the ceiling lining. Sides: "u-" is the wall at u = -w/2 (running along v),
    "v+" the wall at v = +d/2 (running along u); a door's s runs along +v on the u walls and +u on the v walls, from
    the wall's centre; a door wider than DOOR_W_SINGLE is a double. Builds the floor slab (SLAB_T) and its BlackStone tiles
    (tile joints JOINT wide show the slab FINISH_T below; floor_cuts, room-local rects, are left untiled for drains),
    the board-formed walls (WALL_T, the room's doors as openings with door(), the sides in `omit` skipped), BlackStone
    skirting SKIRTING_D proud along each wall face but the door casings, the roof slab and its Charcoal lining, glow
    lines LOWER_TILE apart along the long axis with `lights` (a Kit.Light kind, or None) every LOWER_TILE, the
    ceiling services between them (when ceiling_services), and the interior zone. finishes overrides FIN's roles
    (wall, floor, ceiling, skirting). Returns dict(frame, inside (u0, v0, u1, v1), z 0, h, faces {side: dict(a, b
    (the face's ends), inward (frame yaw into the room), off (fit-out stands this far out from the face), doors
    [(s0, s1)] spans kept clear)}, zone, parts)."""
    fin = dict(wall=FIN["wall_dark"], floor=FIN["floor"], ceiling=FIN["ceiling"], skirting=FIN["skirting"])
    fin.update(finishes or {})
    ids = _Ids(w, "room", model, meta)
    f = Frame.of(room)
    t, ft, slab = H["WALL_T"], H["FINISH_T"], H["SLAB_T"]
    hw, hd, h = room["w"] / 2, room["d"] / 2, room["h"]
    omit = set(room.get("omit", ()))
    parts = []
    ow, od = 2 * hw + 2 * t, 2 * hd + 2 * t
    parts.append(f.box(w, 0, 0, -ft - slab, ow, od, slab, finish=FIN["slab"], model=model, flags=FLAG_STRUCT,
                       meta=ids("slab")))
    parts += _tiles(w, f, model, ids, -hw, -hd, hw, hd, fin["floor"], floor_cuts)
    parts.append(f.box(w, 0, 0, h + ft, ow, od, slab, finish=FIN["slab"], model=model, flags=FLAG_STRUCT,
                       meta=ids("roof")))
    parts.append(f.box(w, 0, 0, h, 2 * hw, 2 * hd, ft, finish=fin["ceiling"], model=model, flags=FLAG_STRUCT,
                       meta=ids("lining")))
    geo = _side_geometry(room, t)
    faces = {}
    for side in SIDES:
        g = geo[side]
        doors = [d for d in room.get("doors", ()) if d["side"] == side]
        faces[side] = dict(a=_face_point(g, side, g["span"][0]), b=_face_point(g, side, g["span"][1]),
                           inward=g["inward"], off=H["FIT_OFF"],
                           doors=[(d["s"] - d["width"] / 2 - H["CASING_W"], d["s"] + d["width"] / 2 + H["CASING_W"])
                                  for d in doors])
        if side in omit:
            continue
        parts += _room_wall(w, f, model, ids, side, g, doors, h, fin, meta)
    parts += _room_ceiling(w, f, model, hw, hd, h, ceiling_services, lights, meta)
    zone = interior_zone(w, f, -hw, -hd, hw, hd, 0, h, model=model, meta=meta)
    parts.append(zone)
    return dict(frame=f, inside=(-hw, -hd, hw, hd), z=0.0, h=h, faces=faces, zone=zone, parts=parts)


def _face_point(g, side, s):
    if side[0] == "v":
        return (s, g["face"])
    return (g["face"], s)


def _room_wall(w, f, model, ids, side, g, doors, h, fin, meta):
    t, ft, cw = H["WALL_T"], H["FINISH_T"], H["CASING_W"]
    (au, av), (bu, bv) = g["a"], g["b"]
    s0, s1 = g["span"]
    lead = s0 - (au if side[0] == "v" else av)  # the wall's start before its face's span (past the corner)
    ops = [(lead + (s1 - s0) / 2 + d["s"], d["width"], H["DOOR_OPENING_H"] + ft) for d in doors]
    inset = H["RECESS"] if side[0] == "u" else 0.0  # the u walls butt the v walls' banded faces
    parts = wall(w, f, au, av, bu, bv, -ft, h + 2 * ft, t, finish=fin["wall"], model=model, openings=ops,
                 meta=meta, bands=True, inset=inset, face=(ft, h + ft))
    wall_yaw = f.run(au, av, bu, bv)[1]
    for d, op in zip(doors, ops):
        cu, cv = f.along(au, av, bu, bv, op[0])
        parts += door(w, f, cu, cv, 0, d["width"], wall_yaw, model=model, double=d["width"] > H["DOOR_W_SINGLE"],
                      meta=meta)
    # skirting along the face, room side, broken at each door's casing; the u walls' runs stop at the v walls'
    # skirting, so the two meet flush at the corner
    sk, sd = H["SKIRTING_H"], H["SKIRTING_D"]
    spans = [(s0 + sd, s1 - sd)] if side[0] == "u" else [(s0, s1)]
    for d in doors:
        spans = _cut(spans, d["s"] - d["width"] / 2 - cw, d["s"] + d["width"] / 2 + cw)
    into = -math.copysign(1.0, g["face"])  # toward the room's middle
    for a, b in spans:
        if b - a <= H["JOINT"]:
            continue
        m, c = (a + b) / 2, g["face"] + into * sd / 2
        pu, pv, su, sv = (m, c, b - a, sd) if side[0] == "v" else (c, m, sd, b - a)
        parts.append(f.box(w, pu, pv, 0, su, sv, sk, finish=fin["skirting"], model=model, flags=FLAG_DECOR,
                           meta=ids("skirting")))
    return parts


def _room_ceiling(w, f, model, hw, hd, h, services, lights, meta):
    along_u = hw >= hd
    long_half, short_half = (hw, hd) if along_u else (hd, hw)
    tile = H["LOWER_TILE"]
    n = max(1, int(round(2 * short_half / tile)))
    lines = [-short_half + (i + 0.5) * 2 * short_half / n for i in range(n)]
    margin = H["HWA_CEILING_CLEAR"]
    parts = []

    def uv(a, b):
        return (a, b) if along_u else (b, a)

    for c in lines:
        (pu0, pv0), (pu1, pv1) = uv(-long_half + margin, c), uv(long_half - margin, c)
        parts += glow_line(w, f, pu0, pv0, pu1, pv1, h, model=model, light_kind=lights,
                           every=tile if lights is not None else None, meta=meta)
    if services:
        edges = [-short_half] + lines + [short_half]
        for lo, hi in zip(edges, edges[1:]):
            (r0u, r0v), (r1u, r1v) = uv(-long_half, lo), uv(long_half, hi)
            parts += ceiling_services(w, f, min(r0u, r1u), min(r0v, r1v), max(r0u, r1u), max(r0v, r1v), h,
                                      model=model, spacing=tile, meta=meta)
    return parts


# ---------------------------------------------------------------- the overlap check


def _rows_of(rows):
    if hasattr(rows, "tables"):
        return rows.tables().get("Parts", [])
    return list(rows)


def _axes(row, pts):
    """A part's face normals and edge directions in plan space, from its corners (box: 0-4, 0-2, 0-1 edges; a wedge
    adds its slope)."""
    shape = row[0]
    if shape == "wedge":
        # corners: (x-, y-, z+), (x-, y+, z+), (x+, y-, z+), (x+, y+, z+), (x-, y-, z-), (x+, y-, z-)
        ex = _sub(pts[2], pts[0])
        ey = _sub(pts[1], pts[0])
        ez = _sub(pts[4], pts[0])
        slope = _sub(pts[4], pts[1])
        edges = [ex, ey, ez, slope]
        normals = [_cross(ey, ez), _cross(ex, ez), _cross(ex, ey), _cross(ex, slope)]
    else:
        ex, ey, ez = _sub(pts[4], pts[0]), _sub(pts[2], pts[0]), _sub(pts[1], pts[0])
        edges = [ex, ey, ez]
        normals = [_cross(ey, ez), _cross(ex, ez), _cross(ex, ey)]
    return normals, edges


def _sub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def _cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def _unit(v):
    n = math.sqrt(v[0] * v[0] + v[1] * v[1] + v[2] * v[2])
    return None if n < 1e-9 else (v[0] / n, v[1] / n, v[2] / n)


def _depth(pa, axa, pb, axb):
    """The least penetration of two convex point sets over the separating axes; <= 0 when apart or touching."""
    na, ea = axa
    nb, eb = axb
    axes = na + nb + [_cross(x, y) for x in ea for y in eb]
    best = math.inf
    for ax in axes:
        u = _unit(ax)
        if u is None:
            continue
        a = [p[0] * u[0] + p[1] * u[1] + p[2] * u[2] for p in pa]
        b = [p[0] * u[0] + p[1] * u[1] + p[2] * u[2] for p in pb]
        d = min(max(a), max(b)) - max(min(a), min(b))
        if d < best:
            best = d
            if best <= 0:
                return best
    return best


OVERLAP_TOL = 1e-3  # why: rows round to 3 decimals in SeoulPlan (seoul_plan.DIGITS); touching faces aren't overlaps


def overlaps(rows, tol=OVERLAP_TOL):
    """Pairs (i, j, depth) of solid parts (no "d" flag) that intersect deeper than tol, 1-based Parts indices, by the
    writer's corners() and the separating-axis test (a cyl or ball by its bounding box). rows: a writer or a list of
    Parts rows."""
    parts = _rows_of(rows)
    solid = []
    for i, row in enumerate(parts):
        if FLAG_DECOR in row[12]:
            continue
        pts = _corners(row)
        lo = tuple(min(p[k] for p in pts) for k in range(3))
        hi = tuple(max(p[k] for p in pts) for k in range(3))
        solid.append((lo[0], i + 1, row, pts, lo, hi))
    solid.sort(key=lambda s: s[0])
    out = []
    for n, (x0, i, ra, pa, lo, hi) in enumerate(solid):
        axa = None
        for _, j, rb, pb, lo2, hi2 in solid[n + 1:]:
            if lo2[0] >= hi[0] - tol:
                break
            if lo2[1] >= hi[1] - tol or hi2[1] <= lo[1] + tol or lo2[2] >= hi[2] - tol or hi2[2] <= lo[2] + tol:
                continue
            axa = axa or _axes(ra, pa)
            d = _depth(pa, axa, pb, _axes(rb, pb))
            if d > tol:
                out.append((min(i, j), max(i, j), d))
    return out

