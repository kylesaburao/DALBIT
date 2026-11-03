#!/usr/bin/env python3
"""Seoul 2100 (brief 42): the eight technical compounds of SeoulPlan.Production as part rows, s3's.

Reads the Production table's `Compounds` (docs/detail-notes/seoul/production.md, "Compounds") and writes each compound
through s1's row writer (seoul_rows.RowWriter, docs/detail-notes/seoul/rows.md) as one Atomic model:
- Ground: the founded pad and the plinth, each split into boxes round the riser well so the well stays open, the
  well's hatch propped open over its hatch side's edge, and brass lines on the plinth's top edges;
- Fence: the five panels as posts (structural), rails and mesh bars at FENCE_BAR_PITCH;
- Gate: the working swing gate in the fence gap, a leaf model of frame and bar rows emitted closed at its absolute
  yaw, and one Gates row (carrier the latch-side stile, sound GATE_SOUND, the open yaw relative to closed, outward);
- Cabinets: the distribution, network and haze enclosures with a base, door seams, handles and vents (the haze
  cabinet's top stays clear for its nozzle, a fixture);
- Pylon: the columns with base plates, bolts and collars, the horizontals and diagonals (structural), the cap with
  brass lines, the cable tray with clamps, the array hanger and suspension (the line-array modules are fixtures), the
  two service landings (walkable decks round the ladder's opening, grating and kick plates) and their guards (the top
  rail, a mid rail and posts);
- Ladder: two stiles and one rung part per archive rung (climbable: rungs collide; no TrussPart), carried up to the
  cap's top by house rungs at the archive's pitch, and house stile extensions standing LADDER_HANDHOLD above it;
- The riser well (answers 108, 111): its access side, the riser box's own -u wall (ACCESS_SIDE: toward the pad's
  centre, where s5's well ladder stands), stays open with no hatch or guard; the hatch hinges on the opposite (+u,
  route) side, propped as the barrier there: its plate stands from the plinth top's height with no gap under it, its
  knuckles and handle on its well-side face, nothing proud of its outer face; a guard at the house's guard height
  (posts, a top rail and touching upright bars, every member's outer face flush on one plane at the thickest member's
  depth outside the well's edge, nothing across below the rail) closes each other side, except where the fence, a
  cabinet or the plinth's edge closes it. No kick lip anywhere round the well: a walking humanoid climbs any face with
  a hit-gap-hit pattern (open bars behind a proud rail or a lip), and touching bars on a flush face or a plate standing
  with no gap under it give it none.
The climbing line: the ladder stands on the inner face of its pylon face's horizontals, which stand proud of the rungs
on the outside, so it is climbed from the pylon's inside (toward the cap's centre). The line is the ladder's width
(each stile's outer face) by CLIMB_ROOM inward from its inner face, from the plinth to the cap's top, the topmost
surface the ladder serves (the archive's stiles run well past the upper landing toward the cap's underside).
Every landing it passes, and the cap, opens round it; nothing collidable stands in it.
Every archive member is exactly one part whose Meta names its id and its role as the component (a landing or the cap
cut round the climbing line keeps its largest piece as that part); detail parts carry their member's id with the
component "<role>.<detail>". House parts carry "house.<group>.<role>.<nnn>" ids and their parent's group and role.
Players may climb anything: nothing here stops them.

API
    rows(rs, tables) -> list of Models indices, one compound model per compound in table order
        rs a seoul_rows.RowWriter (ctx.rows()); tables the Production table (or a dict holding it as "Production")
    ladder_rows(rows, stile_a, stile_b, rungs, *, finish, meta, model, rung_d=LADDER_RUNG_D, flags=FLAG_STRUCTURAL)
        -> list of Parts indices, the two stiles then the rungs in the order given. A stile is (a, b, w, h): its ends'
        centre-line points (plan studs) and its section, w along the ladder's width; a rung is (a, b), drawn as a
        cylinder rung_d across. meta is one Meta index for every part, or a list of 2 + len(rungs) (stiles, then
        rungs). Every part collides; flags apply to all.
    STRUCTURAL_COMPONENTS: the components written with FLAG_STRUCTURAL (for checks).
    CLIMB_ROOM, LADDER_HANDHOLD: the climbing line's depth inward from the ladder's inner face, and the stiles' reach
        above the top surface, in studs (for checks).
    WELL_GUARD_ID, HATCH_ID: the riser guard's and hatch's house id patterns, by compound index (for checks).
    ACCESS_SIDE, WELL_GUARD_H: the riser box's u side left open (-1: its -u wall), and the guard's top above the
        plinth (Plan.BALUSTRADE_H), in studs (for checks).
    well_guard_depth(rail_w) -> float: the riser guard's depth outside the well's edge, its outer plane, given the top
        rail's section width rail_w (the landing guards' W), in studs (for checks).
    BASE_PLATE, CAB_BASE: a column's base plate and a cabinet's base, house detail on the plinth (the riser fit,
        seoul_production_risers.py, reads them to keep the well clear of both).

Units: plan studs, z above the street; yaw in plan degrees (Kit.yaw). Every detail size below is studs.
The suite: python3 studio/context/tests/seoul_production_compounds_test.py
"""
import math
from collections import namedtuple

import context_plan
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
HATCH_GAP = 0.1             # round the hatch plate inside its opening (the plate is the opening less this each side)
HATCH_T = 0.2               # the hatch plate's thickness
HATCH_KNUCKLE = (0.3, 0.8)  # a hatch hinge knuckle: diameter, length
HATCH_KNUCKLE_AT = (0.25, 0.75)  # the knuckles' places as shares along the hinge edge
HATCH_HANDLE = (0.8, 0.1, 0.15)  # the lift handle on the propped plate's well-side face: along, proud, tall
HATCH_HANDLE_DROP = 0.4     # the handle's centre below the propped plate's top edge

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
GUARD_POST = (0.25, 4.0)    # a guard post: square section, the most apart
GUARD_MID_AT = 0.5          # the guard's mid rail as a share of the top rail's height above the deck
LADDER_RUNG_D = 0.27        # ladder_rows' default rung diameter

# The climbing line (a standing avatar's height, Plan.AVATAR_H, as seoul_production reads it)
AVATAR_H = context_plan.P["AVATAR_H"]
LADDER_CLEAR = 0.1          # an opening's clearance past each stile's outer face, the ladder's back and the climber
CLIMB_ROOM_SHARE = 0.5      # the climbing line's depth as a share of a standing avatar: an R15's body (about a stud
#                             deep) with its knees and elbows bent to the rungs, and the head's margin at a landing
CLIMB_ROOM = AVATAR_H * CLIMB_ROOM_SHARE
LADDER_HANDHOLD_SHARE = 0.65  # the stiles' reach above the top surface as a share of a standing avatar: the fixed-
#                               ladder rule's 1.07 m on a 1.65 m figure, at hand height for the step off
LADDER_HANDHOLD = AVATAR_H * LADDER_HANDHOLD_SHARE

# The riser well (answer 108): its access side stays open, the propped hatch closes the opposite side, guards the rest.
ACCESS_SIDE = -1            # the riser box's own u wall that is the way in: -u faces the pad's centre (riser_boxes' Yaw
#                             is its route face's outward normal) and carries s5's well ladder
# Riser guard (answer 111): the house guard (Plan.BALUSTRADE_H) in the landing guards' post and rail section, with the
# fence's upright bars (FENCE_BAR_W) touching for infill, every member's outer face on one plane and no member across
# below its top rail, so a walking humanoid finds no rung on it (players may still jump it)
WELL_GUARD_H = context_plan.P["BALUSTRADE_H"]
TOUCHING_BAR_PITCH = FENCE_BAR_W  # bars that touch leave no gap a walking humanoid climbs (_stations spaces them at
#                                   most this far apart, so neighbours touch or overlap by a hair)

# ---- rows ----------------------------------------------------------------------------------------------------------
CHUNK_LIMIT = 1000          # the most parts in one model (rows.md: a model is a chunk)
COMPOUND_NAME = "Compound%02d"
SUB = dict(Ground="Ground", Fence="Fence", Gate="Gate", Cabinets="Cabinets", Pylon="Pylon", Ladder="Ladder")
PLACEMENT = "compound.%02d"  # every compound part's PlacementGroup
HATCH_ID = "house.production.riser_hatch.%03d"
WELL_GUARD_ID = "house.production.riser_guard.%03d"
ID_SEP = "."
HOUSE = "house"             # a house-added object's id prefix: house.<group>.<role>.<nnn>
HOUSE_NUMBER = "%03d"       # a house id's <nnn>
DETAIL_SEP = "."
EPS = 1e-6
ALIGN_TOL = 1e-2            # studs: a fence panel's ends this close across a well side run along it (the table keeps
#                             thousandths, which the compound's yaw turns into a slant this small)
QUARTER = 90.0              # degrees: a quarter turn (a frame's v axis; a plumb cylinder's pitch)

# Archive materials (the Finish table's keys)
MAT = dict(concrete="concrete", structural="structural", steel="steel_light", fence="fence", technical="technical",
           bronze="bronze")

# Detail names: a detail part's component is "<role>.<detail>".
D = dict(piece="piece", brass="brass", knuckle="knuckle", handle="handle", post="post", foot="foot",
         rail="rail", bar="bar", stile="stile", latch="latch", base="base", seam="seam", vent="vent", roof="roof",
         plate="plate", bolt="bolt", collar="collar", clamp="clamp", shackle="shackle", grating="grating",
         kick="kick")

# Components written structural: the pad, plinth, fence posts, pylon frame, landings, guard posts and the ladder.
STRUCTURAL_COMPONENTS = frozenset((
    "independent_foundation", "independent_foundation.piece", "compound_plinth", "compound_plinth.piece",
    "fence_panel.post", "pylon_column", "pylon_column.plate", "pylon_horizontal", "pylon_diagonal", "pylon_cap",
    "pylon_cap.piece", "array_hanger", "service_platform", "service_platform.piece", "safety_guard.post",
    "riser_guard.post", "ladder_stile", "ladder_rung"))

# ---- the adapter: the only reader of the Production table's shapes -------------------------------------------------
Beam = namedtuple("Beam", "id a b w h")
Box = namedtuple("Box", "id c s yaw")
Cabinet = namedtuple("Cabinet", "box kind")
Gate = namedtuple("Gate", "id hinge width height closed_yaw open_yaw clearance")
Riser = namedtuple("Riser", "index id box")
Pylon = namedtuple("Pylon", "columns horizontals diagonals cap stiles rungs platforms guards tray hanger suspension")
Compound = namedtuple("Compound", "index id centre yaw pad plinth fences gate cabinets riser pylon")
# The climbing line in plan: mid the ladder's centre-line point between its stiles, across its unit width (stile 0 to
# 1), inward its unit normal into the pylon (the climbing side); half to each stile's outer face, face to its inner
# and back faces; z0 the plinth top, top the top surface (the cap's), reach the stiles' top; pitch the archive's rung
# pitch; rungs the house rungs' (a, b) ends above the archive's top rung.
Climb = namedtuple("Climb", "mid across inward half face z0 top reach pitch rungs")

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

    def __init__(self, rs, finishes, placement, serial):
        self.rs, self.fin, self.placement, self.serial = rs, finishes, placement, serial

    def house_id(self, parent_id):
        """The next house id for a part added to parent_id's group and role: house.<group>.<role>.<nnn>, numbered
        through the section (serial is shared by every compound's writer)."""
        group, role = _component(parent_id)
        key = (group, role)
        self.serial[key] = self.serial.get(key, 0) + 1
        return ID_SEP.join((HOUSE, group, role, HOUSE_NUMBER % self.serial[key]))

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
        _well_guard(w, c, hole, model)


def _riser_sides(c):
    """The riser well's access side and hatch side in the plinth's frame, each (along_u, sign) as _hole_sides gives
    them: the riser box's own ACCESS_SIDE u wall and the u wall opposite it."""
    k = round(((c.riser.box.yaw - c.plinth.yaw) % 360) / QUARTER) % 4  # the riser's +u, quarter turns past the u
    along_u, plus = k % 2 == 1, (1 if k < 2 else -1)
    return (along_u, plus * ACCESS_SIDE), (along_u, -plus * ACCESS_SIDE)


def _side_at(hole, side):
    """A hole side's coordinate across it and its span along it: (at, lo, hi)."""
    u0, u1, v0, v1 = hole
    along_u, sign = side
    if along_u:
        return (v1 if sign > 0 else v0), u0, u1
    return (u1 if sign > 0 else u0), v0, v1


def _hatch(w, c, hole, model):
    """The riser well's hatch, propped open as the barrier on its hatch side (answers 108, 111): the plate standing up
    along the hatch side's edge over the opening, its bottom at the plinth top's height with no gap under it, its back
    (its outer face) on the edge or, where the fence closes that side, on the fence posts' reach; its knuckles on its
    well-side face at its foot and its lift handle on that face, so nothing stands proud of its outer face or hangs
    below its bottom."""
    hid, f = HATCH_ID % c.index, _frame(c.plinth)
    ptop = _top(c.plinth)
    _, hatch = _riser_sides(c)
    along_u, sign = hatch
    at, lo, hi = _side_at(hole, hatch)
    u0, u1, v0, v1 = hole
    depth = v1 - v0 if along_u else u1 - u0
    mid = (lo + hi) / 2
    hinge = _to_plan(f, mid, at) if along_u else _to_plan(f, at, mid)
    edge = (hinge[0], hinge[1], f[2] + (0.0 if along_u else QUARTER))
    out = sign if along_u else -sign  # the edge frame's v out of the opening, across the hatch side
    plate_l, plate_h = hi - lo - 2 * HATCH_GAP, depth - 2 * HATCH_GAP
    reach = _fence_reach(c, (along_u, sign, at, lo, hi), _guard_depth(c))
    back = 0.0 if reach is None else min(0.0, sign * (reach - at))  # the fence's posts reaching inside the edge
    plate_v = out * (back - HATCH_T / 2)  # over the opening's edge, its back on the edge or on the fence's reach
    well_v = plate_v - out * HATCH_T / 2  # its well-side face
    w.local(hid, None, MAT["steel"], model, edge, 0, plate_v, ptop + plate_h / 2, (plate_l, HATCH_T, plate_h))
    for share in HATCH_KNUCKLE_AT:
        w.local(hid, D["knuckle"], MAT["steel"], model, edge, plate_l * (share - 0.5),
                well_v - out * HATCH_KNUCKLE[0] / 2, ptop + HATCH_KNUCKLE[0] / 2,
                (HATCH_KNUCKLE[1], HATCH_KNUCKLE[0], HATCH_KNUCKLE[0]), decor=True, shape=SHAPE_CYL)
    w.local(hid, D["handle"], MAT["steel"], model, edge, 0, well_v - out * HATCH_HANDLE[1] / 2,
            ptop + plate_h - HATCH_HANDLE_DROP, HATCH_HANDLE, decor=True)


def _hole_sides(hole):
    """The hole's four sides as (along_u, sign, at, lo, hi): along_u when the side runs along u, sign its outward
    normal's sign, at its coordinate across, (lo, hi) its span along."""
    u0, u1, v0, v1 = hole
    return [(True, -1, v0, u0, u1), (True, 1, v1, u0, u1), (False, -1, u0, v0, v1), (False, 1, u1, v0, v1)]


def _fence_reach(c, side, room):
    """Where the fence reaches toward the hole (in the plinth's frame, across the side: its posts' and foot plates'
    inner faces, ALIGN_TOL clear) when a fence panel parallel to the side leaves less than room (the riser guard's
    depth, _guard_depth) between its inner face and the hole's edge; None if none does."""
    along_u, sign, at, lo, hi = side
    f = _frame(c.plinth)
    for fb in c.fences:
        a, b = _to_local(f, fb.a), _to_local(f, fb.b)
        k = 1 if along_u else 0  # the coordinate across the side
        if abs(a[k] - b[k]) > ALIGN_TOL:
            continue  # not parallel to the side
        s0, s1 = sorted((a[1 - k], b[1 - k]))
        if s1 <= lo + EPS or hi - EPS <= s0:
            continue  # beside the side, not across from it
        line = (a[k] + b[k]) / 2
        face = line - sign * fb.w / 2
        if sign * (line - at) > 0 and sign * (face - at) < room:
            # the panel's centre line lies outside the edge, its inner face too close for a guard
            return line - sign * (max(fb.w, FENCE_POST_W, FENCE_FOOT[0]) / 2 + ALIGN_TOL)
    return None


def _well_guard_runs(c, hole):
    """The riser guard's runs, [(along_u, sign, plane, lo, hi)] in the plinth's frame: one per side that is neither the
    access side nor the hatch side (not at the plinth's edge, not closed by the fence), sign its outward normal's sign
    and plane its members' outer faces, _guard_depth outside the hole's edge; its ends (post centres) wrapping the
    corners or stopping short of the fence (_fence_reach) or at the plinth's edge."""
    hu, hv = c.plinth.s[0] / 2, c.plinth.s[1] / 2
    access, hatch = _riser_sides(c)
    depth = _guard_depth(c)
    off = depth - GUARD_POST[0] / 2  # a post's centre outside the hole's edge, its outer face on the guard's plane
    stop = {}  # (along_u, sign) -> where a run along the other axis ends at that side
    open_sides = []
    for side in _hole_sides(hole):
        along_u, sign, at = side[:3]
        edge = hv if along_u else hu
        reach = _fence_reach(c, side, depth)
        if abs(abs(at) - edge) <= EPS:
            stop[(along_u, sign)] = sign * edge - sign * GUARD_POST[0] / 2
        elif reach is not None:
            stop[(along_u, sign)] = reach - sign * GUARD_POST[0] / 2
        else:
            stop[(along_u, sign)] = at + sign * off
            if (along_u, sign) not in (access, hatch):
                open_sides.append(side)
    return [(along_u, sign, at + sign * depth, stop[(not along_u, -1)], stop[(not along_u, 1)])
            for along_u, sign, at, _, _ in open_sides]


def _floor_items(c):
    """What stands on the plinth beside the well, as local (u0, u1, v0, v1) boxes in the plinth's frame: each cabinet
    with its base's reveal, each pylon column's base plate (its collars inside it), the cable tray's foot, and each
    fence post's foot plate."""
    f = _frame(c.plinth)

    def local_box(points, grow=0.0):
        loc = [_to_local(f, p) for p in points]
        us, vs = [q[0] for q in loc], [q[1] for q in loc]
        return min(us) - grow, max(us) + grow, min(vs) - grow, max(vs) + grow
    out = [local_box(_box_corners(cab.box), CAB_BASE[1]) for cab in c.cabinets]
    for col in c.pylon.columns:
        half = col.w * BASE_PLATE[0] / 2
        out.append(local_box([(col.a[0], col.a[1])], half))
    out.append(local_box(_box_corners(c.pylon.tray)))
    free = _free_ends(c.fences)
    for fb in c.fences:
        frame, posts = _posts(fb, free)
        out += [local_box([_to_plan(frame, s, 0.0)], FENCE_FOOT[0] / 2) for s in posts]
    return out


def _item_spans(c, along_u, at, reach):
    """The spans (lo, hi) along a line at `at` (across it) where an item of _floor_items stands within reach of the
    line, each widened by reach and ALIGN_TOL: the item closes the side there."""
    out = []
    for u0, u1, v0, v1 in _floor_items(c):
        lo_a, hi_a, lo_x, hi_x = (u0, u1, v0, v1) if along_u else (v0, v1, u0, u1)
        if lo_x < at + reach and at - reach < hi_x:
            out.append((lo_a - reach - ALIGN_TOL, hi_a + reach + ALIGN_TOL))
    return out


def _free_spans(lo, hi, blocked, shortest=GUARD_POST[0]):
    """[lo, hi] less the blocked spans, as the pieces longer than shortest."""
    pieces, start = [], lo
    for a, b in sorted(blocked):
        if a > start:
            pieces.append((start, min(a, hi)))
        start = max(start, b)
    if start < hi:
        pieces.append((start, hi))
    return [(a, b) for a, b in pieces if b - a > shortest]


def well_guard_depth(rail_w):
    """The riser guard's depth outside the well's edge (its outer plane) given its top rail's section width rail_w: its
    thickest member's, a post, the rail or a bar."""
    return max(GUARD_POST[0], rail_w, FENCE_BAR_W)


def _guard_rail(c):
    """The landing guard whose section the riser guard's top rail takes."""
    if len(c.pylon.guards) == 0:
        raise ValueError("seoul_production_compounds: compound %d has no landing guard to take the riser guard's "
                         "rail section from" % c.index)
    return c.pylon.guards[0]


def _guard_depth(c):
    return well_guard_depth(_guard_rail(c).w)


def _well_guard(w, c, hole, model):
    """The riser well's guard on _well_guard_runs, broken where a cabinet, a column's base plate or the cable tray's
    foot closes the run (answers 108, 111): posts at most GUARD_POST apart, a top rail at WELL_GUARD_H in the landing
    guards' section, and upright bars between the posts at TOUCHING_BAR_PITCH from the plinth to the rail, with no
    member across below it and every member's outer face on the run's plane."""
    gid, f, ptop = WELL_GUARD_ID % c.index, _frame(c.plinth), _top(c.plinth)
    g, depth = _guard_rail(c), _guard_depth(c)
    rail = ptop + WELL_GUARD_H - g.h / 2
    foot = rail - g.h / 2  # the posts' and bars' tops: the rail's underside
    post_w = GUARD_POST[0]
    for along_u, sign, plane, lo0, hi0 in _well_guard_runs(c, hole):
        origin = _to_plan(f, 0.0, plane) if along_u else _to_plan(f, plane, 0.0)
        run = (origin[0], origin[1], f[2] + (0.0 if along_u else QUARTER))  # u along the run, v across it, 0 the plane
        out = sign if along_u else -sign  # the run frame's v out of the well

        def flush(d, out=out):
            """The run-frame v of a member d deep whose outer face lies on the plane."""
            return -out * d / 2

        def plan(s, z, run=run):
            x, y = _to_plan(run, s, flush(g.w))
            return x, y, z
        for lo, hi in _free_spans(lo0, hi0, _item_spans(c, along_u, plane - sign * depth / 2, depth / 2)):
            posts = _stations(lo, hi, GUARD_POST[1])
            for s in posts:
                w.local(gid, D["post"], MAT["fence"], model, run, s, flush(post_w), (ptop + foot) / 2,
                        (post_w, post_w, foot - ptop))
            w.member(gid, None, MAT["fence"], model, plan(lo, rail), plan(hi, rail), g.w, g.h)
            _bars(w, gid, run, posts, (ptop, foot), post_w, model, TOUCHING_BAR_PITCH, flush(FENCE_BAR_W))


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


def _posts(f, free):
    """A panel's frame (at its start, u along it) and its posts' stations along it: at most FENCE_POST_PITCH apart, a
    free end's post standing inside the panel, clear of the gap."""
    length = math.dist(f.a[:2], f.b[:2])
    yaw = math.degrees(math.atan2(f.b[1] - f.a[1], f.b[0] - f.a[0]))
    s0 = FENCE_POST_W / 2 if _is_free(f.a, free) else 0.0
    s1 = length - FENCE_POST_W / 2 if _is_free(f.b, free) else length
    return (f.a[0], f.a[1], yaw), _stations(s0, s1, FENCE_POST_PITCH)


def _panel(w, f, base, free, placed, model):
    """One panel: posts (_posts) with foot plates, three rails, mesh bars."""
    frame, posts = _posts(f, free)
    top = f.a[2] + f.h / 2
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


def _bars(w, source_id, frame, posts, zs, post_w, model, pitch=FENCE_BAR_PITCH, v=0.0):
    """Mesh bars from zs[0] to zs[1] along a frame's u at its v between its posts, at most pitch apart, the first and
    last against each post's face."""
    clear = (post_w + FENCE_BAR_W) / 2
    for a, b in zip(posts, posts[1:]):
        for s in _stations(a + clear, b - clear, pitch):
            w.local(source_id, D["bar"], MAT["fence"], model, frame, s, v, (zs[0] + zs[1]) / 2,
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
    climb = _climb(c)
    cap_hole = _ladder_hole(climb, p.cap)
    _pieces(w, p.cap, cap_hole, MAT["steel"], model)
    _edge_lines(w, p.cap, cap_hole, p.cap.id, D["brass"], MAT["bronze"], model, CAP_BRASS, _top(p.cap), 0.0)
    _tray(w, p.tray, model)
    w.beam(p.hanger, None, MAT["structural"], model, c.yaw)
    w.beam(p.suspension, None, MAT["steel"], model, c.yaw)
    top = max(p.suspension.a, p.suspension.b, key=lambda q: q[2])
    w.box(p.suspension.id, D["shackle"], MAT["steel"], model, top, (SHACKLE_D, SHACKLE_D, SHACKLE_D), decor=True)
    holes = [_ladder_hole(climb, deck) for deck in p.platforms]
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


def _climb(c):
    """The compound's Climb (the namedtuple's comment): the archive ladder's line, its climbing side into the pylon
    (toward the cap's centre), and its house rungs at the archive's pitch up to the cap's top."""
    p = c.pylon
    if len(p.stiles) != 2 or len(p.rungs) < 2:
        raise ValueError("seoul_production_compounds: compound %d's ladder needs 2 stiles and 2 rungs, has %d and %d"
                         % (c.index, len(p.stiles), len(p.rungs)))
    a, b = p.stiles
    wx, wy = b.a[0] - a.a[0], b.a[1] - a.a[1]
    wl = math.hypot(wx, wy)
    wx, wy = wx / wl, wy / wl
    mid = ((a.a[0] + b.a[0]) / 2, (a.a[1] + b.a[1]) / 2)
    nx, ny = -wy, wx
    if nx * (p.cap.c[0] - mid[0]) + ny * (p.cap.c[1] - mid[1]) < 0:
        nx, ny = -nx, -ny  # inward, toward the pylon's centre
    rungs = sorted(p.rungs, key=lambda r: r.a[2])
    pitch = (rungs[-1].a[2] - rungs[0].a[2]) / (len(rungs) - 1)
    top, last = _top(p.cap), rungs[-1]
    count = math.floor((top - last.a[2]) / pitch + EPS)
    extra = [((last.a[0], last.a[1], last.a[2] + k * pitch), (last.b[0], last.b[1], last.b[2] + k * pitch))
             for k in range(1, count + 1)]
    return Climb(mid=mid, across=(wx, wy), inward=(nx, ny), half=wl / 2 + max(a.w, b.w) / 2,
                 face=max(a.h / 2, b.h / 2, rungs[0].w / 2), z0=_top(c.plinth), top=top,
                 reach=top + LADDER_HANDHOLD, pitch=pitch, rungs=extra)


def _ladder_hole(climb, deck):
    """The deck's local opening round the climbing line: LADDER_CLEAR past each stile's outer face and the ladder's
    back, CLIMB_ROOM and LADDER_CLEAR inward from its inner face; None when the ladder misses the deck."""
    if not climb.z0 < deck.c[2] < climb.reach:
        return None
    (wx, wy), (nx, ny) = climb.across, climb.inward
    side = climb.half + LADDER_CLEAR
    pts = []
    for s in (-side, side):
        for n in (-(climb.face + LADDER_CLEAR), climb.face + CLIMB_ROOM + LADDER_CLEAR):
            pts.append((climb.mid[0] + wx * s + nx * n, climb.mid[1] + wy * s + ny * n))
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
    """The archive's top rail, posts where the deck is under them and clear of the ladder's opening, and a mid rail
    between neighbouring posts. The archive's guards stand on the landings' outer edges, behind the ladder from the
    climbing side, so the climbing line passes none of them."""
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
    """The archive's ladder one for one, then its extension (_ladder_extension)."""
    p = c.pylon
    stiles = [(s.a, s.b, s.w, s.h) for s in p.stiles]
    metas = [w.meta(s.id) for s in p.stiles] + [w.meta(r.id) for r in p.rungs]
    rung_d = p.rungs[0].w if p.rungs else LADDER_RUNG_D
    ladder_rows(w.rs, stiles[0], stiles[1], [(r.a, r.b) for r in p.rungs], finish=w.fin[MAT["steel"]], meta=metas,
                model=model, rung_d=rung_d)
    _ladder_extension(w, c, _climb(c), rung_d, model)


def _ladder_extension(w, c, climb, rung_d, model):
    """House stiles from each archive stile's top to climb.reach and house rungs at climb.rungs, through ladder_rows,
    each with its own house id in its parent's group and role."""
    p = c.pylon
    tops = [max(s.a, s.b, key=lambda q: q[2]) for s in p.stiles]
    if max(q[2] for q in tops) >= climb.reach - EPS:
        raise ValueError("seoul_production_compounds: compound %d's stiles already stand past their reach %.3f: the "
                         "extension expects them short of the cap's top" % (c.index, climb.reach))
    stiles = [(q, (q[0], q[1], climb.reach), s.w, s.h) for q, s in zip(tops, p.stiles)]
    metas = [w.meta(w.house_id(s.id)) for s in p.stiles] + [w.meta(w.house_id(p.rungs[0].id)) for _ in climb.rungs]
    ladder_rows(w.rs, stiles[0], stiles[1], climb.rungs, finish=w.fin[MAT["steel"]], meta=metas, model=model,
                rung_d=rung_d)


# ---- compounds -----------------------------------------------------------------------------------------------------
def _one(rs, c, finishes, serial):
    w = _Writer(rs, finishes, PLACEMENT % c.index, serial)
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
    serial = {}  # house ids' running numbers through the section, by (group, role)
    return [_one(rs, c, finishes, serial) for c in compounds]
