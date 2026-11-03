#!/usr/bin/env python3
"""Seoul 2100 (brief 42): the eight technical compounds of SeoulPlan.Production as part rows, s3's.

Reads the Production table's `Compounds` (docs/detail-notes/seoul/production.md, "Compounds") and writes each compound
through s1's row writer (seoul_rows.RowWriter, docs/detail-notes/seoul/rows.md) as one Atomic model:
- Ground: the founded pad and the plinth, each split into boxes round the riser well so the well stays open, the
  well's hatch propped open beside a kick-plate lip round the opening, and brass lines on the plinth's top edges;
- Fence: the five panels as posts (structural), rails and mesh bars at FENCE_BAR_PITCH;
- Gate: the working swing gate in the fence gap, a leaf model of frame and bar rows emitted closed at its absolute
  yaw, and one Gates row (carrier the latch-side stile, sound GATE_SOUND, the open yaw relative to closed, outward);
- Cabinets: the distribution, network and haze enclosures with a base, door seams, handles and vents (the haze
  cabinet's top stays clear for its nozzle, a fixture);
- Pylon: the columns with base plates, bolts and collars, the horizontals and diagonals (structural), the cap with
  brass lines, the cable tray with clamps, the array hanger and suspension (the line-array modules are fixtures), the
  two service landings (walkable decks round the ladder's opening, grating and kick plates) and their guards (the top
  rail, a mid rail and posts);
- Ladder: two stiles and one rung part per archive rung (climbable: rungs collide; no TrussPart).
Every archive member is exactly one part whose Meta names its id and its role as the component; detail parts carry
their member's id with the component "<role>.<detail>". Players may climb anything: nothing here stops them.

API
    rows(rs, tables) -> list of Models indices, one compound model per compound in table order
        rs a seoul_rows.RowWriter (ctx.rows()); tables the Production table (or a dict holding it as "Production")
    ladder_rows(rows, stile_a, stile_b, rungs, *, finish, meta, model, rung_d=LADDER_RUNG_D, flags=FLAG_STRUCTURAL)
        -> list of Parts indices, the two stiles then the rungs in the order given. A stile is (a, b, w, h): its ends'
        centre-line points (plan studs) and its section, w along the ladder's width; a rung is (a, b), drawn as a
        cylinder rung_d across. meta is one Meta index for every part, or a list of 2 + len(rungs) (stiles, then
        rungs). Every part collides; flags apply to all.
    STRUCTURAL_COMPONENTS: the components written with FLAG_STRUCTURAL (for checks).

Units: plan studs, z above the street; yaw in plan degrees (Kit.yaw). Every detail size below is studs.
The suite: python3 studio/context/tests/seoul_production_compounds_test.py
"""
import math
from collections import namedtuple

from seoul_rows import (FINISH_CONTEXT, FINISH_PALETTE, FLAG_DECOR, FLAG_STRUCTURAL, SHAPE_BOX, SHAPE_CYL,
                        STREAM_ATOMIC, STREAM_DEFAULT, is_finish)

# ---- detail (answer 22: detail over low poly) ----------------------------------------------------------------------
# Fence (the archive's engineered security fence)
FENCE_POST_W = 0.6          # a post's square section
FENCE_POST_PITCH = 8.0      # the most a panel's posts stand apart
FENCE_FOOT = (1.0, 0.15)    # a post's foot plate: side, thickness
FENCE_RAIL_H = 0.3          # a rail's depth (its thickness is the panel's W)
FENCE_RAIL_LIFT = 0.5       # the bottom rail's centre above the plinth top
FENCE_BAR_W = 0.15          # a mesh bar's square section
FENCE_BAR_PITCH = 0.6       # mesh bars' spacing along the panel

# Gate (the house's swing gate in the fence's gap)
GATE_SOUND = "Flush"        # its Kit.Sound.Doors key
GATE_FOOT_CLEAR = 0.3       # the leaf's bottom above the plinth top: it swings clear
GATE_STILE_W = 0.4          # the leaf's frame members' width
GATE_KNUCKLE = (0.35, 0.6)  # a hinge knuckle: diameter, height
GATE_KNUCKLE_AT = (0.15, 0.85)  # the knuckles' heights as shares of the leaf
GATE_LATCH = (0.3, 0.5, 0.6)  # the latch box: along, across, up

# Ground
PLINTH_BRASS = (0.12, 0.06)  # the brass line on the plinth's top edges: width, height above the top
HATCH_GAP = 0.1             # each side between the hatch plate and its opening, and between the lip and the plate
HATCH_T = 0.2               # the hatch plate's thickness
HATCH_KNUCKLE = (0.3, 0.8)  # a hatch hinge knuckle: diameter, length
HATCH_KNUCKLE_AT = (0.25, 0.75)  # the knuckles' places as shares along the hinge edge
HATCH_HANDLE = (0.8, 0.1, 0.15)  # the lift handle on the propped plate: along, proud, tall
HATCH_HANDLE_DROP = 0.4     # the handle's centre below the propped plate's top edge
HATCH_STOP = (0.2, 1.5, 0.4)  # the stop the propped plate leans on: thickness, height, width

# Cabinets
CABINET_HAZE = "Haze"       # the Kind whose top stays clear (the haze nozzle is a fixture)
CAB_BASE = (0.5, 0.1)       # the base: height, reveal past the body each side
CAB_SEAM = (0.06, 0.03)     # a door seam: width, proud of the face
CAB_HEADER_AT = 0.8         # the doors' top seam as a share of the body's height
CAB_HANDLE = (0.12, 0.1, 0.6)  # a door handle: across, proud, tall
CAB_HANDLE_OFF = 0.3        # a handle's distance from the centre seam
CAB_VENT = (4, 0.12, 0.3, 0.6)  # side vents: slats, slat height, pitch, the top slat's drop below the body's top
CAB_VENT_SHARE = 0.6        # a slat's length as a share of the cabinet's depth
CAB_ROOF = (0.15, 0.12)     # the drip cap: overhang each side, thickness

# Pylon
BASE_PLATE = (2.0, 0.2)     # a column's base plate: side as a multiple of the column's width, thickness
BOLT = (0.18, 0.2, 0.25)    # an anchor bolt: diameter, height, inset from the plate's edge
COLLAR = (0.1, 0.5)         # a column collar at each horizontal's node: proud each side, height
CAP_BRASS = (0.15, 0.08)    # the brass line on the cap's top edges: width, height above the top
TRAY_CLAMP = (0.08, 0.25, 6.0)  # a cable tray clamp: proud each side, height, the most apart
SHACKLE_D = 0.5             # the shackle ball where the suspension meets the hanger
GRATING = (0.1, 0.5, 0.04)  # landing grating bars: width, pitch, proud of the deck
KICK = (0.1, 0.5)           # a landing kick plate: thickness, height
LADDER_HOLE = (0.1, 0.5, 3.0)  # the landing's opening at the ladder: clear of each stile's outer face, past the
#                               rungs inward, the climber's room outward (a standing avatar's depth with margin)
GUARD_POST = (0.25, 4.0)    # a guard post: square section, the most apart
GUARD_MID_AT = 0.5          # the guard's mid rail as a share of the top rail's height above the deck
LADDER_RUNG_D = 0.27        # ladder_rows' default rung diameter

# ---- rows ----------------------------------------------------------------------------------------------------------
CHUNK_LIMIT = 1000          # the most parts in one model (rows.md: a model is a chunk)
COMPOUND_NAME = "Compound%02d"
SUB = dict(Ground="Ground", Fence="Fence", Gate="Gate", Cabinets="Cabinets", Pylon="Pylon", Ladder="Ladder")
PLACEMENT = "compound.%02d"  # every compound part's PlacementGroup
HATCH_ID = "house.production.riser_hatch.%03d"
ID_SEP = "."
HOUSE = "house"             # a house-added object's id prefix: house.<group>.<role>.<nnn>
DETAIL_SEP = "."
EPS = 1e-6
QUARTER = 90.0              # degrees: a quarter turn (a frame's v axis; a plumb cylinder's pitch)

# Archive materials (the Finish table's keys)
MAT = dict(concrete="concrete", structural="structural", steel="steel_light", fence="fence", technical="technical",
           bronze="bronze")

# Detail names: a detail part's component is "<role>.<detail>".
D = dict(piece="piece", brass="brass", knuckle="knuckle", handle="handle", post="post", foot="foot",
         rail="rail", bar="bar", stile="stile", latch="latch", base="base", seam="seam", vent="vent", roof="roof",
         plate="plate", bolt="bolt", collar="collar", clamp="clamp", shackle="shackle", grating="grating",
         kick="kick", stop="stop")

# Components written structural: the pad, plinth, fence posts, pylon frame, landings, guard posts and the ladder.
STRUCTURAL_COMPONENTS = frozenset((
    "independent_foundation", "independent_foundation.piece", "compound_plinth", "compound_plinth.piece",
    "fence_panel.post", "pylon_column", "pylon_column.plate", "pylon_horizontal", "pylon_diagonal", "pylon_cap",
    "array_hanger", "service_platform", "service_platform.piece", "safety_guard.post", "ladder_stile", "ladder_rung"))

# ---- the adapter: the only reader of the Production table's shapes -------------------------------------------------
Beam = namedtuple("Beam", "id a b w h")
Box = namedtuple("Box", "id c s yaw")
Cabinet = namedtuple("Cabinet", "box kind")
Gate = namedtuple("Gate", "id hinge width height closed_yaw open_yaw clearance")
Riser = namedtuple("Riser", "index id box")
Pylon = namedtuple("Pylon", "columns horizontals diagonals cap stiles rungs platforms guards tray hanger suspension")
Compound = namedtuple("Compound", "index id centre yaw pad plinth fences gate cabinets riser pylon")

FINISH_TABLE = {"Palette": FINISH_PALETTE, "Context": FINISH_CONTEXT}  # A's (table, key) pairs -> finish prefixes


def _production(tables):
    return tables["Production"] if "Production" in tables else tables


def _beam(t):
    return Beam(t["Id"], tuple(t["A"]), tuple(t["B"]), t["W"], t["H"])


def _box(t):
    return Box(t["Id"], tuple(t["C"]), tuple(t["S"]), t["Yaw"])


def _finishes(prod):
    """{archive material: finish key}: a value is a finish key already, or a (table, key) pair."""
    out = {}
    for mat, v in prod["Finish"].items():
        key = v if isinstance(v, str) else FINISH_TABLE[v[0]] + v[1]
        if not is_finish(key):
            raise ValueError("seoul_production_compounds: finish %r for %s isn't a finish key" % (v, mat))
        out[mat] = key
    return out


def _compound(t, clearance):
    p, g = t["Pylon"], t["Gate"]
    pylon = Pylon(
        columns=[_beam(b) for b in p["Columns"]], horizontals=[_beam(b) for b in p["Horizontals"]],
        diagonals=[_beam(b) for b in p["Diagonals"]], cap=_box(p["Cap"]),
        stiles=[_beam(b) for b in p["Ladder"]["Stiles"]], rungs=[_beam(b) for b in p["Ladder"]["Rungs"]],
        platforms=[_box(b) for b in p["Platforms"]], guards=[_beam(b) for b in p["Guards"]], tray=_box(p["Tray"]),
        hanger=_beam(p["Array"]["Hanger"]), suspension=_beam(p["Array"]["Suspension"]))
    return Compound(
        index=t["Index"], id=t["Id"], centre=tuple(t["Centre"]), yaw=t["Yaw"], pad=_box(t["Pad"]),
        plinth=_box(t["Plinth"]), fences=[_beam(b) for b in t["Fences"]],
        gate=Gate(g["Id"], tuple(g["Hinge"]), g["Width"], g["Height"], g["ClosedYaw"], g["OpenYaw"], clearance),
        cabinets=[Cabinet(_box(b), b["Kind"]) for b in t["Cabinets"]],
        riser=Riser(t["Riser"]["Index"], t["Riser"]["Id"], _box(t["Riser"])), pylon=pylon)


def _read(tables):
    prod = _production(tables)
    clearance = prod["Detail"]["GateClearance"]
    return [_compound(t, clearance) for t in prod["Compounds"]], _finishes(prod)


# ---- plan geometry -------------------------------------------------------------------------------------------------
def _unit(deg):
    return math.cos(math.radians(deg)), math.sin(math.radians(deg))


def _to_local(frame, p):
    """p's (u, v): along and across a frame (x, y, yaw)."""
    ux, uy = _unit(frame[2])
    dx, dy = p[0] - frame[0], p[1] - frame[1]
    return dx * ux + dy * uy, -dx * uy + dy * ux


def _to_plan(frame, u, v):
    ux, uy = _unit(frame[2])
    return frame[0] + u * ux - v * uy, frame[1] + u * uy + v * ux


def _frame(box):
    return box.c[0], box.c[1], box.yaw


def _top(box):
    return box.c[2] + box.s[2] / 2


def _bottom(box):
    return box.c[2] - box.s[2] / 2


def _box_corners(box):
    f = _frame(box)
    return [_to_plan(f, su * box.s[0] / 2, sv * box.s[1] / 2) for su in (-1, 1) for sv in (-1, 1)]


def _hole_in(frame_box, points):
    """The (u0, u1, v0, v1) local box of plan points in frame_box's frame, clipped to it, or None if outside."""
    f, hu, hv = _frame(frame_box), frame_box.s[0] / 2, frame_box.s[1] / 2
    loc = [_to_local(f, p) for p in points]
    u0, u1 = max(-hu, min(q[0] for q in loc)), min(hu, max(q[0] for q in loc))
    v0, v1 = max(-hv, min(q[1] for q in loc)), min(hv, max(q[1] for q in loc))
    if u1 - u0 <= EPS or v1 - v0 <= EPS:
        return None
    return u0, u1, v0, v1


def _split(box, hole):
    """box less a local hole (u0, u1, v0, v1), as local pieces (cu, cv, su, sv): the strips before and after the hole
    across its full width, then the pieces either side of it. The whole box when hole is None."""
    hu, hv = box.s[0] / 2, box.s[1] / 2
    if hole is None:
        return [(0.0, 0.0, box.s[0], box.s[1])]
    u0, u1, v0, v1 = hole
    spans = (((-hu, hu), (-hv, v0)), ((-hu, hu), (v1, hv)), ((-hu, u0), (v0, v1)), ((u1, hu), (v0, v1)))
    out = []
    for (a0, a1), (b0, b1) in spans:
        if a1 - a0 > EPS and b1 - b0 > EPS:
            out.append(((a0 + a1) / 2, (b0 + b1) / 2, a1 - a0, b1 - b0))
    return out


def _edges(box, hole):
    """The box's four top edges less where the hole meets them, as local segments (u0, v0, u1, v1, nu, nv): ends and
    the edge's inward normal."""
    hu, hv = box.s[0] / 2, box.s[1] / 2
    sides = ((-hu, hu, -hv, (0, 1)), (-hu, hu, hv, (0, -1)), (-hv, hv, -hu, (1, 0)), (-hv, hv, hu, (-1, 0)))
    out = []
    for lo, hi, at, n in sides:
        along_u = n[0] == 0
        cut = None
        if hole is not None:
            h_lo, h_hi = (hole[0], hole[1]) if along_u else (hole[2], hole[3])
            h_edge = (hole[2], hole[3]) if along_u else (hole[0], hole[1])
            if min(abs(h_edge[0] - at), abs(h_edge[1] - at)) <= EPS:
                cut = (h_lo, h_hi)
        segs = [(lo, hi)] if cut is None else [(lo, cut[0]), (cut[1], hi)]
        for a, b in segs:
            if b - a > EPS:
                out.append((a, at, b, at, n[0], n[1]) if along_u else (at, a, at, b, n[0], n[1]))
    return out


def _stations(lo, hi, pitch):
    """Evenly spaced points from lo to hi, both included, at most pitch apart."""
    n = max(1, math.ceil((hi - lo) / pitch - EPS))
    return [lo + (hi - lo) * i / n for i in range(n + 1)]


def _is_plumb(beam):
    return math.hypot(beam.b[0] - beam.a[0], beam.b[1] - beam.a[1]) <= EPS


# ---- emitting ------------------------------------------------------------------------------------------------------
class _Writer:
    """One compound's emission context: the row writer, its finishes, its placement and the Meta for each id."""

    def __init__(self, rs, finishes, placement):
        self.rs, self.fin, self.placement = rs, finishes, placement

    def meta(self, source_id, detail=None):
        group, component = _component(source_id, detail)
        return self.rs.meta(source_id, group, component, self.placement)

    @staticmethod
    def flags(source_id, detail, decor):
        """FLAG_STRUCTURAL when the component is in STRUCTURAL_COMPONENTS, FLAG_DECOR when decor."""
        structural = _component(source_id, detail)[1] in STRUCTURAL_COMPONENTS
        return (FLAG_STRUCTURAL if structural else "") + (FLAG_DECOR if decor else "")

    def box(self, source_id, detail, mat, model, c, s, yaw=0.0, pitch=0.0, decor=False, shape=SHAPE_BOX):
        fn = self.rs.cyl if shape == SHAPE_CYL else self.rs.box
        return fn(c[0], c[1], c[2], s[0], s[1], s[2], yaw, pitch, finish=self.fin[mat],
                  meta=self.meta(source_id, detail), flags=self.flags(source_id, detail, decor), model=model)

    def member(self, source_id, detail, mat, model, a, b, w, h, decor=False):
        return self.rs.member(a[0], a[1], a[2], b[0], b[1], b[2], w, h, finish=self.fin[mat],
                              meta=self.meta(source_id, detail), flags=self.flags(source_id, detail, decor),
                              model=model)

    def beam(self, beam, detail, mat, model, yaw):
        """An archive beam as one part: a plumb one a box turned to yaw (its W along yaw), any other a member."""
        if _is_plumb(beam):
            c = tuple((p + q) / 2 for p, q in zip(beam.a, beam.b))
            return self.box(beam.id, detail, mat, model, c, (beam.w, beam.h, abs(beam.b[2] - beam.a[2])), yaw)
        return self.member(beam.id, detail, mat, model, beam.a, beam.b, beam.w, beam.h)

    def local(self, source_id, detail, mat, model, frame, u, v, z, s, decor=False, yaw_off=0.0, pitch=0.0,
              shape=SHAPE_BOX):
        """A part at a frame's local (u, v), centre height z, turned with the frame (plus yaw_off, then pitch)."""
        x, y = _to_plan(frame, u, v)
        return self.box(source_id, detail, mat, model, (x, y, z), s, frame[2] + yaw_off, pitch, decor, shape)


def _component(source_id, detail=None):
    """(group, component) from an id: archive "<group>.<role>.<nnn>" or house "house.<group>.<role>.<nnn>"; the
    component is the role, or "<role>.<detail>" for a detail part."""
    parts = source_id.split(ID_SEP)
    group, role = (parts[1], parts[2]) if parts[0] == HOUSE else (parts[0], parts[1])
    return group, role if detail is None else role + DETAIL_SEP + detail


def _pieces(w, box, hole, mat, model):
    """box less hole as structural pieces: the largest is the member part, the rest its pieces."""
    pieces = sorted(_split(box, hole), key=lambda p: -p[2] * p[3])
    f = _frame(box)
    for i, (cu, cv, su, sv) in enumerate(pieces):
        w.local(box.id, None if i == 0 else D["piece"], mat, model, f, cu, cv, box.c[2], (su, sv, box.s[2]))


def _edge_lines(w, box, hole, source_id, detail, mat, model, size, z_base, inset):
    """A line along each of box's top edges (less the hole): size (width, height) standing on z_base, inset from the
    edge by `inset` plus half its width."""
    f = _frame(box)
    for u0, v0, u1, v1, nu, nv in _edges(box, hole):
        off = inset + size[0] / 2
        u, v = (u0 + u1) / 2 + nu * off, (v0 + v1) / 2 + nv * off
        length = math.hypot(u1 - u0, v1 - v0)
        yaw_off = 0.0 if nv != 0 else QUARTER
        w.local(source_id, detail, mat, model, f, u, v, z_base + size[1] / 2, (length, size[0], size[1]),
                decor=detail != D["kick"], yaw_off=yaw_off)


# ---- ground --------------------------------------------------------------------------------------------------------
def _ground(w, c, model):
    riser = _box_corners(c.riser.box)
    _pieces(w, c.pad, _hole_in(c.pad, riser), MAT["concrete"], model)
    hole = _hole_in(c.plinth, riser)
    _pieces(w, c.plinth, hole, MAT["concrete"], model)
    _edge_lines(w, c.plinth, hole, c.plinth.id, D["brass"], MAT["bronze"], model, PLINTH_BRASS, _top(c.plinth), 0.0)
    if hole is not None:
        _hatch(w, c, hole, model)


def _hatch(w, c, hole, model):
    """The riser well's hatch, propped open so the well stays open (players climb down s5's ladder): a kick-plate lip
    round the opening, and the plate standing up on its knuckles beside the opening's longer side nearest the
    plinth's centre, against a stop."""
    hid, f = HATCH_ID % c.index, _frame(c.plinth)
    ptop = _top(c.plinth)
    _lip(w, c.plinth, hole, hid, model)
    u0, u1, v0, v1 = hole
    cu, cv = (u0 + u1) / 2, (v0 + v1) / 2
    along_u = u1 - u0 >= v1 - v0
    length, depth = (u1 - u0, v1 - v0) if along_u else (v1 - v0, u1 - u0)
    sign = (-1 if cv > 0 else 1) if along_u else (-1 if cu > 0 else 1)  # toward the plinth's centre
    hinge = _to_plan(f, cu, cv + sign * depth / 2) if along_u else _to_plan(f, cu + sign * depth / 2, cv)
    edge = (hinge[0], hinge[1], f[2] + (0.0 if along_u else QUARTER))
    out = sign if along_u else -sign  # the edge frame's v toward the plinth's centre, away from the opening
    plate_l, plate_h = length - 2 * HATCH_GAP, depth - 2 * HATCH_GAP
    plate_v = out * (KICK[0] + HATCH_GAP + HATCH_T / 2)
    knuckle_z = ptop + HATCH_KNUCKLE[0] / 2
    w.local(hid, None, MAT["steel"], model, edge, 0, plate_v, knuckle_z + plate_h / 2, (plate_l, HATCH_T, plate_h))
    for share in HATCH_KNUCKLE_AT:
        w.local(hid, D["knuckle"], MAT["steel"], model, edge, plate_l * (share - 0.5), plate_v, knuckle_z,
                (HATCH_KNUCKLE[1], HATCH_KNUCKLE[0], HATCH_KNUCKLE[0]), decor=True, shape=SHAPE_CYL)
    w.local(hid, D["handle"], MAT["steel"], model, edge, 0, plate_v - out * (HATCH_T + HATCH_HANDLE[1]) / 2,
            knuckle_z + plate_h - HATCH_HANDLE_DROP, HATCH_HANDLE, decor=True)
    w.local(hid, D["stop"], MAT["steel"], model, edge, 0, plate_v + out * (HATCH_T + HATCH_STOP[0]) / 2,
            ptop + HATCH_STOP[1] / 2, (HATCH_STOP[2], HATCH_STOP[0], HATCH_STOP[1]))


def _lip(w, box, hole, source_id, model):
    """A kick-plate lip just outside each of the hole's edges that lies inside box, its ends wrapping the corners."""
    hu, hv = box.s[0] / 2, box.s[1] / 2
    u0, u1, v0, v1 = hole
    t, h = KICK
    z = _top(box) + h / 2
    sides = ((v0, -hv, -1, True), (v1, hv, 1, True), (u0, -hu, -1, False), (u1, hu, 1, False))
    for at, edge, n, along_u in sides:
        if abs(at - edge) <= EPS:
            continue  # the hole meets the box's own edge here
        lo, hi = (u0, u1) if along_u else (v0, v1)
        size = (hi - lo + 2 * t, t, h)
        mid, off = (lo + hi) / 2, at + n * t / 2
        if along_u:
            w.local(source_id, D["kick"], MAT["steel"], model, _frame(box), mid, off, z, size)
        else:
            w.local(source_id, D["kick"], MAT["steel"], model, _frame(box), off, mid, z, size, yaw_off=QUARTER)


# ---- fence ---------------------------------------------------------------------------------------------------------
def _free_ends(fences):
    ends = [p for f in fences for p in (f.a, f.b)]
    return [p for p in ends if sum(1 for q in ends if math.dist(p[:2], q[:2]) <= EPS) == 1]


def _is_free(p, free):
    return any(math.dist(p[:2], q[:2]) <= EPS for q in free)


def _fence(w, c, model):
    base = _top(c.plinth)
    free = _free_ends(c.fences)
    placed = []
    for f in c.fences:
        _panel(w, f, base, free, placed, model)


def _panel(w, f, base, free, placed, model):
    """One panel: posts (a free end's post stands inside the panel, clear of the gap), three rails, mesh bars."""
    length = math.dist(f.a[:2], f.b[:2])
    yaw = math.degrees(math.atan2(f.b[1] - f.a[1], f.b[0] - f.a[0]))
    frame = (f.a[0], f.a[1], yaw)
    top = f.a[2] + f.h / 2
    s0 = FENCE_POST_W / 2 if _is_free(f.a, free) else 0.0
    s1 = length - FENCE_POST_W / 2 if _is_free(f.b, free) else length
    posts = _stations(s0, s1, FENCE_POST_PITCH)
    for s in posts:
        x, y = _to_plan(frame, s, 0)
        if any(math.dist((x, y), q) <= FENCE_POST_W / 2 for q in placed):
            continue  # a corner's post is the neighbouring panel's
        placed.append((x, y))
        w.local(f.id, D["post"], MAT["fence"], model, frame, s, 0, (base + top) / 2,
                (FENCE_POST_W, FENCE_POST_W, top - base))
        w.local(f.id, D["foot"], MAT["fence"], model, frame, s, 0, base + FENCE_FOOT[1] / 2,
                (FENCE_FOOT[0], FENCE_FOOT[0], FENCE_FOOT[1]), decor=True)
    rail_z = (top - FENCE_RAIL_H / 2, base + FENCE_RAIL_LIFT, (base + top) / 2)
    for i, z in enumerate(rail_z):
        w.member(f.id, None if i == 0 else D["rail"], MAT["fence"], model, (f.a[0], f.a[1], z), (f.b[0], f.b[1], z),
                 f.w, FENCE_RAIL_H)
    _bars(w, f.id, frame, posts, (base + FENCE_RAIL_LIFT, top - FENCE_RAIL_H), FENCE_POST_W, model)


def _bars(w, source_id, frame, posts, zs, post_w, model):
    """Mesh bars from zs[0] to zs[1] along a frame's u between its posts, at FENCE_BAR_PITCH, clear of each post."""
    clear = (post_w + FENCE_BAR_W) / 2
    for a, b in zip(posts, posts[1:]):
        for s in _stations(a + clear, b - clear, FENCE_BAR_PITCH):
            w.local(source_id, D["bar"], MAT["fence"], model, frame, s, 0, (zs[0] + zs[1]) / 2,
                    (FENCE_BAR_W, FENCE_BAR_W, zs[1] - zs[0]))


# ---- gate ----------------------------------------------------------------------------------------------------------
def _open_yaw(g):
    """The open yaw relative to closed, in (-180, 180]."""
    d = (g.open_yaw - g.closed_yaw) % 360
    return d - 360 if d > 180 else d


def _gate(w, c, parent):
    """The leaf model (closed, at its absolute yaw) and its Gates row; returns the leaf model."""
    g, rs = c.gate, w.rs
    leaf = rs.model(SUB["Gate"], parent=parent, stream=STREAM_DEFAULT)
    frame = (g.hinge[0], g.hinge[1], g.closed_yaw)
    t = c.fences[0].w
    s_lo, s_hi = g.clearance, g.clearance + g.width
    z0, z1 = g.hinge[2] + GATE_FOOT_CLEAR, g.hinge[2] + g.height
    zc = (z0 + z1) / 2
    w.local(g.id, D["stile"], MAT["fence"], leaf, frame, s_lo + GATE_STILE_W / 2, 0, zc, (GATE_STILE_W, t, z1 - z0))
    carrier = w.local(g.id, None, MAT["fence"], leaf, frame, s_hi - GATE_STILE_W / 2, 0, zc,
                      (GATE_STILE_W, t, z1 - z0))
    inner = (s_lo + GATE_STILE_W, s_hi - GATE_STILE_W)
    for z in (z0 + GATE_STILE_W / 2, zc, z1 - GATE_STILE_W / 2):
        w.local(g.id, D["rail"], MAT["fence"], leaf, frame, sum(inner) / 2, 0, z,
                (inner[1] - inner[0], t, GATE_STILE_W))
    _bars(w, g.id, frame, [inner[0] - GATE_STILE_W / 2, inner[1] + GATE_STILE_W / 2],
          (z0 + GATE_STILE_W, z1 - GATE_STILE_W), GATE_STILE_W, leaf)
    for share in GATE_KNUCKLE_AT:
        w.local(g.id, D["knuckle"], MAT["steel"], leaf, frame, s_lo + GATE_KNUCKLE[0] / 2, 0, z0 + (z1 - z0) * share,
                (GATE_KNUCKLE[1], GATE_KNUCKLE[0], GATE_KNUCKLE[0]), decor=True, pitch=QUARTER, shape=SHAPE_CYL)
    w.local(g.id, D["latch"], MAT["steel"], leaf, frame, s_hi - GATE_STILE_W / 2, 0, zc,
            (GATE_LATCH[0], t + 2 * GATE_LATCH[1], GATE_LATCH[2]), decor=True)
    cx, cy = _to_plan(frame, g.clearance + g.width / 2, 0)
    rs.gate(leaf, g.hinge[0], g.hinge[1], g.hinge[2], g.width, cx, cy, _open_yaw(g), carrier, GATE_SOUND)
    return leaf


# ---- cabinets ------------------------------------------------------------------------------------------------------
def _cabinets(w, c, model):
    for cab in c.cabinets:
        _cabinet(w, c, cab, model)


def _cabinet(w, c, cab, model):
    b, f = cab.box, _frame(cab.box)
    hu, hv = b.s[0] / 2, b.s[1] / 2
    bottom, height = _bottom(b), b.s[2]
    w.box(b.id, None, MAT["technical"], model, b.c, b.s, b.yaw)
    w.local(b.id, D["base"], MAT["structural"], model, f, 0, 0, bottom + CAB_BASE[0] / 2,
            (b.s[0] + 2 * CAB_BASE[1], b.s[1] + 2 * CAB_BASE[1], CAB_BASE[0]))
    # the doors face the compound's centre
    front = 1 if _to_local(f, c.centre)[1] > 0 else -1
    face_v = front * (hv + CAB_SEAM[1] / 2)
    door_lo, door_hi = bottom + CAB_BASE[0], bottom + height * CAB_HEADER_AT
    w.local(b.id, D["seam"], MAT["structural"], model, f, 0, face_v, (door_lo + door_hi) / 2,
            (CAB_SEAM[0], CAB_SEAM[1], door_hi - door_lo), decor=True)
    w.local(b.id, D["seam"], MAT["structural"], model, f, 0, face_v, door_hi, (b.s[0], CAB_SEAM[1], CAB_SEAM[0]),
            decor=True)
    for side in (-1, 1):
        w.local(b.id, D["handle"], MAT["steel"], model, f, side * CAB_HANDLE_OFF,
                front * (hv + CAB_HANDLE[1] / 2), (door_lo + door_hi) / 2, (CAB_HANDLE[0], CAB_HANDLE[1],
                CAB_HANDLE[2]), decor=True)
        slats, slat_h, pitch, drop = CAB_VENT
        for k in range(slats):
            z = bottom + height - drop - k * pitch
            w.local(b.id, D["vent"], MAT["structural"], model, f, side * (hu + CAB_SEAM[1] / 2), 0, z,
                    (CAB_SEAM[1], b.s[1] * CAB_VENT_SHARE, slat_h), decor=True)
    if cab.kind != CABINET_HAZE:
        w.local(b.id, D["roof"], MAT["structural"], model, f, 0, 0, bottom + height + CAB_ROOF[1] / 2,
                (b.s[0] + 2 * CAB_ROOF[0], b.s[1] + 2 * CAB_ROOF[0], CAB_ROOF[1]), decor=True)


# ---- pylon ---------------------------------------------------------------------------------------------------------
def _pylon(w, c, model):
    p = c.pylon
    floor = _top(c.plinth)
    for col in p.columns:
        _column(w, c, col, floor, model)
    for m in p.horizontals + p.diagonals:
        w.member(m.id, None, MAT["structural"], model, m.a, m.b, m.w, m.h)
    w.box(p.cap.id, None, MAT["steel"], model, p.cap.c, p.cap.s, p.cap.yaw)
    _edge_lines(w, p.cap, None, p.cap.id, D["brass"], MAT["bronze"], model, CAP_BRASS, _top(p.cap), 0.0)
    _tray(w, p.tray, model)
    w.beam(p.hanger, None, MAT["structural"], model, c.yaw)
    w.beam(p.suspension, None, MAT["steel"], model, c.yaw)
    top = max(p.suspension.a, p.suspension.b, key=lambda q: q[2])
    w.box(p.suspension.id, D["shackle"], MAT["steel"], model, top, (SHACKLE_D, SHACKLE_D, SHACKLE_D), decor=True)
    holes = [_ladder_hole(c, deck) for deck in p.platforms]
    for deck, hole in zip(p.platforms, holes):
        _landing(w, deck, hole, model)
    for g in p.guards:
        i = _guard_deck(c, g)
        if i is None:
            raise ValueError("seoul_production_compounds: guard %s stands over no landing" % g.id)
        _guard(w, g, p.platforms[i], holes[i], model)


def _column(w, c, col, floor, model):
    w.beam(col, None, MAT["structural"], model, c.yaw)
    x, y = col.a[0], col.a[1]
    frame = (x, y, c.yaw)
    side = col.w * BASE_PLATE[0]
    w.local(col.id, D["plate"], MAT["structural"], model, frame, 0, 0, floor + BASE_PLATE[1] / 2,
            (side, side, BASE_PLATE[1]))
    off = side / 2 - BOLT[2]
    for su in (-1, 1):
        for sv in (-1, 1):
            w.local(col.id, D["bolt"], MAT["steel"], model, frame, su * off, sv * off,
                    floor + BASE_PLATE[1] + BOLT[1] / 2, (BOLT[1], BOLT[0], BOLT[0]), decor=True, pitch=QUARTER,
                    shape=SHAPE_CYL)
    nodes = sorted({round(e[2], 6) for m in c.pylon.horizontals for e in (m.a, m.b)
                    if math.dist(e[:2], (x, y)) <= col.w / 2})
    sleeve = col.w + 2 * COLLAR[0]
    for z in nodes:
        w.local(col.id, D["collar"], MAT["structural"], model, frame, 0, 0, max(z, floor + COLLAR[1] / 2),
                (sleeve, sleeve, COLLAR[1]), decor=True)


def _tray(w, tray, model):
    w.box(tray.id, None, MAT["technical"], model, tray.c, tray.s, tray.yaw)
    lo, hi = _bottom(tray) + TRAY_CLAMP[1] / 2, _top(tray) - TRAY_CLAMP[1] / 2
    for z in _stations(lo, hi, TRAY_CLAMP[2]):
        w.local(tray.id, D["clamp"], MAT["structural"], model, _frame(tray), 0, 0, z,
                (tray.s[0] + 2 * TRAY_CLAMP[0], tray.s[1] + 2 * TRAY_CLAMP[0], TRAY_CLAMP[1]), decor=True)


def _ladder_hole(c, deck):
    """The deck's local opening where the ladder passes: past each stile, past the rungs inward and the climber's room
    outward (away from the pylon's centre); None when the ladder misses the deck."""
    a, b = c.pylon.stiles[0], c.pylon.stiles[1]
    z_lo, z_hi = min(a.a[2], a.b[2]), max(a.a[2], a.b[2])
    if not z_lo < deck.c[2] < z_hi:
        return None
    wx, wy = b.a[0] - a.a[0], b.a[1] - a.a[1]
    wl = math.hypot(wx, wy)
    wx, wy = wx / wl, wy / wl
    nx, ny = -wy, wx
    mid = ((a.a[0] + b.a[0]) / 2, (a.a[1] + b.a[1]) / 2)
    if nx * (mid[0] - c.pylon.cap.c[0]) + ny * (mid[1] - c.pylon.cap.c[1]) < 0:
        nx, ny = -nx, -ny  # n points out, away from the pylon's centre
    clear, inside, outside = LADDER_HOLE
    pts = []
    for p, s in ((a.a, -(a.w / 2 + clear)), (b.a, b.w / 2 + clear)):
        for n in (-inside, outside):
            pts.append((p[0] + wx * s + nx * n, p[1] + wy * s + ny * n))
    return _hole_in(deck, pts)


def _landing(w, deck, hole, model):
    _pieces(w, deck, hole, MAT["steel"], model)
    f, top = _frame(deck), _top(deck)
    for cu, cv, su, sv in _split(deck, hole):
        for v in _stations(cv - sv / 2 + GRATING[1] / 2, cv + sv / 2 - GRATING[1] / 2, GRATING[1]):
            w.local(deck.id, D["grating"], MAT["fence"], model, f, cu, v, top + GRATING[2] / 2,
                    (su, GRATING[0], GRATING[2]), decor=True)
    _edge_lines(w, deck, hole, deck.id, D["kick"], MAT["steel"], model, (KICK[0], KICK[1]), top, 0.0)


def _guard_deck(c, g):
    """The index of the landing a guard stands on: the highest whose top is at or below the rail; None if none."""
    below = [i for i, d in enumerate(c.pylon.platforms) if _top(d) <= g.a[2] + EPS]
    if len(below) == 0:
        return None
    return max(below, key=lambda i: _top(c.pylon.platforms[i]))


def _in_opening(deck, hole, u, v, half):
    """Whether a square post (half side `half`) at deck-local (u, v) stands in the hole, or past the deck's edge in
    front of it where the hole meets that edge."""
    if hole is None:
        return False
    hu, hv = deck.s[0] / 2, deck.s[1] / 2
    u0 = -math.inf if hole[0] <= -hu + EPS else hole[0]
    u1 = math.inf if hole[1] >= hu - EPS else hole[1]
    v0 = -math.inf if hole[2] <= -hv + EPS else hole[2]
    v1 = math.inf if hole[3] >= hv - EPS else hole[3]
    return u0 < u + half and u - half < u1 and v0 < v + half and v - half < v1


def _guard(w, g, deck, hole, model):
    """The archive's top rail, posts where the deck is under them and a mid rail between neighbouring posts. On the
    archive's landings the ladder's opening spans nearly the whole guard, so a guard there keeps its rail and two end
    posts only: a middle post or a mid rail would stand in the climb (s3's decision)."""
    top = _top(deck)
    w.member(g.id, None, MAT["fence"], model, g.a, g.b, g.w, g.h)
    length = math.dist(g.a[:2], g.b[:2])
    frame = (g.a[0], g.a[1], math.degrees(math.atan2(g.b[1] - g.a[1], g.b[0] - g.a[0])))
    post_w, pitch = GUARD_POST
    rail = g.a[2] - g.h / 2
    posts = []
    for s in _stations(post_w / 2, length - post_w / 2, pitch):
        u, v = _to_local(_frame(deck), _to_plan(frame, s, 0))
        if _in_opening(deck, hole, u, v, post_w / 2):
            continue  # in the ladder's opening or in front of it: the climb stays clear
        posts.append(s)
        w.local(g.id, D["post"], MAT["fence"], model, frame, s, 0, (top + rail) / 2, (post_w, post_w, rail - top))
    mid_z = top + (rail - top) * GUARD_MID_AT
    for a, b in zip(posts, posts[1:]):
        if b - a > pitch + EPS:
            continue  # the opening lies between these posts
        pa, pb = _to_plan(frame, a, 0), _to_plan(frame, b, 0)
        w.member(g.id, D["rail"], MAT["fence"], model, (pa[0], pa[1], mid_z), (pb[0], pb[1], mid_z), g.w, g.h)


# ---- ladder --------------------------------------------------------------------------------------------------------
def ladder_rows(rows, stile_a, stile_b, rungs, *, finish, meta, model, rung_d=LADDER_RUNG_D, flags=FLAG_STRUCTURAL):
    """Two stiles and one cylinder per rung (module docstring). Returns the Parts indices, stiles then rungs."""
    metas = [meta] * (2 + len(rungs)) if isinstance(meta, int) else list(meta)
    if len(metas) != 2 + len(rungs):
        raise ValueError("seoul_production_compounds.ladder_rows: %d metas for %d parts" % (len(metas),
                                                                                             2 + len(rungs)))
    across = math.degrees(math.atan2(stile_b[0][1] - stile_a[0][1], stile_b[0][0] - stile_a[0][0]))
    out = []
    for (a, b, w, h), m in zip((stile_a, stile_b), metas):
        if math.hypot(b[0] - a[0], b[1] - a[1]) <= EPS:
            c = tuple((p + q) / 2 for p, q in zip(a, b))
            out.append(rows.box(c[0], c[1], c[2], w, h, abs(b[2] - a[2]), across, finish=finish, meta=m,
                                flags=flags, model=model))
        else:
            out.append(rows.member(a[0], a[1], a[2], b[0], b[1], b[2], w, h, finish=finish, meta=m, flags=flags,
                                   model=model))
    for (a, b), m in zip(rungs, metas[2:]):
        out.append(rows.member(a[0], a[1], a[2], b[0], b[1], b[2], rung_d, rung_d, shape=SHAPE_CYL, finish=finish,
                               meta=m, flags=flags, model=model))
    return out


def _ladder(w, c, model):
    p = c.pylon
    stiles = [(s.a, s.b, s.w, s.h) for s in p.stiles]
    metas = [w.meta(s.id) for s in p.stiles] + [w.meta(r.id) for r in p.rungs]
    ladder_rows(w.rs, stiles[0], stiles[1], [(r.a, r.b) for r in p.rungs], finish=w.fin[MAT["steel"]], meta=metas,
                model=model, rung_d=p.rungs[0].w if p.rungs else LADDER_RUNG_D)


# ---- compounds -----------------------------------------------------------------------------------------------------
def _one(rs, c, finishes):
    w = _Writer(rs, finishes, PLACEMENT % c.index)
    top = rs.model(COMPOUND_NAME % c.index, stream=STREAM_ATOMIC)
    models = [top]
    for key, build in (("Ground", _ground), ("Fence", _fence), ("Cabinets", _cabinets), ("Pylon", _pylon),
                       ("Ladder", _ladder)):
        m = rs.model(SUB[key], parent=top, stream=STREAM_DEFAULT)
        build(w, c, m)
        models.append(m)
    models.append(_gate(w, c, top))
    for m in models:
        n = rs.parts_in(m)
        if n > CHUNK_LIMIT:
            raise ValueError("seoul_production_compounds: compound %d's model %d has %d parts, over %d"
                             % (c.index, m, n, CHUNK_LIMIT))
    return top


def rows(rs, tables):
    """The compounds' rows into rs (module docstring); returns their models."""
    compounds, finishes = _read(tables)
    return [_one(rs, c, finishes) for c in compounds]
