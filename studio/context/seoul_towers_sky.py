#!/usr/bin/env python3
"""The towers' sky floors (brief 42, s4; answers 10, 27, 31, 52, 53, 67, 79, 82, 84): seoul_towers.section(ctx) runs
this module's `add(ctx, rows, towers)` and `checks(ctx, tables)`. Each tower built here (sky_towers) gets a Model
`SkyFloor` (stream default) in its Persistent model: an observation deck round the tower's lift bank with a lounge bar.

An archive tower's level (LEVEL_M, answers 52, 10 and 53): NEEDLE 800 m, GUST 850 m, SKY GATE 750 m (ctx.z), each
snapped to the facade's floor-line grid (seoul_towers.LOBBY_TOP + j * FLOOR, the nearest j), the finished floor there;
the room is STOREYS floors tall for the view. NEEDLE's and GUST's floors fill the envelope inside the facade's glass,
which turns clear over the room (`ClearBands`: the facade builds clear P:Glass and no lit panels there). SKY GATE's
level is over its shaft's top, in the aperture: a glass pod spans the slot between the posts' inner faces (answer 53,
plan y) and the frame's pod box along plan x, past the posts both ways (pod_box).
A design tower's (DESIGN_KIND, DESIGN_LEVEL_M): NEEDLE's floor is its crown's clear-glass room (answer 82;
seoul_towers_crown.needle_room: the finished floor at its level, the floor inside the crown's glass by FLOOR_IN, an oak
board under the crown's roof; the glass is the crown's, so no ClearBands row); GUST's is an envelope floor at the floor
line nearest 850 m with its ClearBands row; SKY GATE's pod (answer 84) isn't built: its lift hall would stand in the
crown's body behind the opening's glazed far face, and the core's offset (seoul_towers_crown.sky_gate_core_offset) is
measured through seoul_towers_lift.lift_layout, which would read it back, so add() prints POD_NOTE instead.
The design floors are roomier (answer 79): a bar of DESIGN_STOOLS stools, SOFA_GROUPS lounge sofa groups and
DESIGN_BENCHES benches, each as many as fit.

Each floor holds (placement only through ctx, the tower records and the lift layout; no world coordinates):
- the LiftLobby (seoul_towers_lobby.lift_lobby, floor key SkyFloor: the same plan x, y as the ground lobby's, so the
  landings stack), its shaft walls up to the ceiling, and the lobby's core_skin over it to the ceiling (the hall's
  upper sides and lintel, board-formed bands, brass rings);
- the floor slab (stone, cut round the shafts), the oak ceiling, a brass inlay ring round the core, and the lobby's
  cove round the glass under the ceiling (Fitout.cove's ledge, lip and glow strip, a Kit.Light Cove);
- the low guards inside the glass as the Sky Garden's (stone shoe, glass on its centre line, brass rail, the rail's
  top GUARD_H over the floor), GUARD_SET in from the glass's inner face; on the pod, none against a post, and each
  run stops an aisle short of a post so the passages beside the core keep CLEAR_AISLE;
- telescopes as the garden's observatory with a plate beside each naming the towers it looks at (Korean, then English:
  two rows on two parts), built by seoul_towers_sky_view (the towers in view, the slots, the spots);
- the bar (answers 27 and 31) on the core face looking furthest from the telescopes: a back bar on the core's
  wall (a cabinet with oak shelves over it, a lit cove under its canopy), a staff lane where the face is deep
  enough (else the counter stands at the back bar: a NOTE line says so), the counter (BlackStone front on a recessed
  kick, a stone CounterTop with a brass edge line, a lit strip under its overhang, a brass foot rail at FOOTREST_Z),
  up to BAR_STOOLS stools (a design floor's DESIGN_STOOLS; Seats at BAR_SEAT_Z), as many as leave an aisle behind
  them over the counter's length (a design floor's counter may run past the core's corners, its back bar with it);
- the lounge, floating off the glass and the walls: an archive floor's one group (a low oak table, a lounge chair at
  each end, Seats at SEAT_Z), a design floor's SOFA_GROUPS sofa groups (Moonlight's lounge group: a low table between
  two SOFA_SEATS-seat sofas, a Seat per sitter at SEAT_Z), each an aisle off the core, the guards and the rest;
- BENCHES garden benches facing the view (a design floor's DESIGN_BENCHES), floating as the lounge.
Every stool, sofa place and bench place is a Seat, one per sitter. The bars are not tagged (the main director, via
d2): no TabletPlaces or TabletSeats rows. `BarAnchors` records each bar's order point (where Kit.tabletPlace would
stand the tablet: the CounterTop's middle, TABLET_INSET in from its front, turned as the stools' sitters face) and its
seats, and the lounge's (a design lounge's: every group's seats, its order point on the first group's table), for
whoever switches them on later.

API
    add(ctx, rows, towers) -> {"ClearBands": {key: [{z0, z1}]}, "Lifts": {key: {"SkyFloor": Lifts row}},
        "SkyFloors": [...], "BarAnchors": {...}}: the floors of sky_towers(towers) (a design pod has no rows here and
        POD_NOTE names it); every tower stays in each floor's view
        Lifts: the sky landings' rows in the lobby's Lifts layout (seoul_towers.section merges the nested dicts).
        SkyFloors: per tower {key, z, top, kind ("envelope" | "pod" | "room"), barFace, staffLane, stools, scopes, names
        [[ko, en], ...], benches, view (towers in view)}.
        BarAnchors: per tower key {key, orderPoint {x, y, z, yaw}, seats [{x, y, z, yaw}], lounge {key, orderPoint,
        seats}}: yaw is Kit.yaw's (the sitter faces (-sin yaw, cos yaw)), z the Seat's or the top's height.
    level(ctx, key, levels=LEVEL_M) -> (z, j): the floor line nearest levels[key] and its index.
    design_level(ctx, tower) -> (z, j): a design tower's finished floor (NEEDLE's the crown room's level) and the floor
        line nearest it.
    sky_towers(towers, stem=None) -> [tower]: the towers built here (the archive towers and the design towers whose
        kind is in DESIGN_BUILT); given stem, POD_NOTE for each design tower left out.
    pod_box(ctx, z) -> dict: the pod's plan box {x0, y0, x1, y1, z0, z1} (outer faces: floor slab's bottom to the roof's
        top) and its slot {y0, y1, xPost0, xPost1} (the posts' inner faces and their plan x span).
    checks(ctx, tables) -> [(passed, message)]: seoul_towers_sky_checks.py's, given this module's namespace.
The module is three files under the house's size: this one (the floors), seoul_towers_sky_view.py (the view and the
observatory) and seoul_towers_sky_checks.py (the checks).

The suite: python3 studio/context/tests/seoul_towers_sky_test.py
"""
import math
import re
import runpy
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
MODULE = Path(__file__).stem   # this module's stem, for sky_towers' POD_NOTE
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(HERE.parent / "gates"))
import seoul_rows as SR  # noqa: E402
import seoul_towers as ST  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402
from kit_source import kit_text  # noqa: E402
import seoul_towers_layout as LY  # noqa: E402
import seoul_towers_lift as LF  # noqa: E402
import seoul_towers_loft as TL  # noqa: E402
import seoul_towers_lobby as LB  # noqa: E402
import seoul_towers_sky_view as SV  # noqa: E402

FRAME = runpy.run_path(str(HERE / "seoul_towers_frame.py"), run_name="notmain")
SG = runpy.run_path(str(HERE / "skygarden_plan.py"), run_name="notmain")   # the Sky Garden's guard, scopes, benches
RP = LY.RP                                                           # Moonlight's plan values
CP = ST.CP
_KIT = kit_text()


def _kit_line(pattern, what):
    m = re.search(pattern, _KIT, re.M)
    if m is None:
        raise ValueError("seoul_towers_sky: Kit has no %s" % what)
    return m.group(1)


# ---------------------------------------------------------------------------------------------------- house values
FLOOR, LOBBY_TOP = ST.FLOOR, ST.LOBBY_TOP
GLASS_IN, GLASS_T = ST.TIER["glass_in"], ST.KIT_GLASS_T   # the facade's glass: its plane in from the outline, its t
SET = ST.SET
SLAB_T = ST.ROOF_SLAB_T                     # the towers' slab (the galleries' roof, the lobby's ceiling)
MULLION_W, MULLION_D, MULLION_PITCH = ST.MULLION_W, ST.MULLION_D, ST.MULLION_PITCH
BRASS_LINE, BRASS_LINE_D = ST.BRASS_LINE, ST.BRASS_LINE_D
GLOW_W, DIFFUSER_T = ST.GLOW_W, ST.DIFFUSER_T
CLEAR_PRIMARY, CLEAR_AISLE, AVATAR_H = RP["CLEAR_PRIMARY"], RP["CLEAR_AISLE"], RP["AVATAR_H"]
COUNTER_Z, BAR_SEAT_Z, FOOTREST_Z = RP["COUNTER_Z"], RP["BAR_SEAT_Z"], RP["FOOTREST_Z"]
BAR_DEPTH, BACK_BAR_D, BAR_STOOL_SET = RP["BAR_DEPTH"], RP["BACK_BAR_D"], RP["BAR_STOOL_SET"]
STOOL_HALF, STOOL_PITCH, DOOR_H = RP["STOOL_HALF"], RP["STOOL_PITCH"], RP["DOOR_H"]
SEAT_Z, SEAT_PITCH = RP["SEAT_Z"], RP["SEAT_PITCH"]
CHAIR_W, CHAIR_DEPTH, CHAIR_GAP = RP["CHAIR_W"], RP["CHAIR_DEPTH"], RP["CHAIR_GAP"]
TABLE_HALF, TABLE_H = LY.TABLE_HALF, LY.TABLE_H   # the lobby's lounge groups' low table
BACK_TOP_LOUNGE, BACK_T = LY.BACK_TOP, LY.BACK_T   # a lounge chair's back: the house's lounge sofas'
CORE_WALL = LY.CORE_WALL
AGENT_R = LY.AGENT_R
RECESS = ST.kit_scalar("RECESS")
SEAT_T = ST.kit_scalar("SEAT_T")
KICK_H, KICK_D = ST.kit_scalar("KICK_H"), ST.kit_scalar("KICK_D")
BAR_OVERHANG = ST.kit_scalar("BAR_OVERHANG")
SHELF_D, SHELF_T = ST.kit_scalar("WALL_SHELF_D"), ST.kit_scalar("WALL_SHELF_T")
SHELF_STEP = ST.kit_scalar("WALL_SHELF_STEP")
CUSHION_H = ST.kit_scalar("STOOL_CUSHION_H")
POST_FOOT_R = ST.kit_scalar("STOOL_POST_FOOT_R")
SWIVEL_R, SWIVEL_T = ST.kit_scalar("SWIVEL_R"), ST.kit_scalar("SWIVEL_T")
FOOTRING_IN, FOOTRING_R = ST.kit_scalar("FOOTRING_IN"), ST.kit_scalar("FOOTRING_R")
ROD = ST.kit_scalar("ROD")                                      # Kit.Detail.FOOT_RAIL = Kit.Detail.ROD
TABLET_INSET = float(_kit_line(r"^Kit\.Detail\.HOST_TABLET_W = ([\d.]+)", "Kit.Detail.HOST_TABLET_W"))

# The Sky Garden's observatory and edge (skygarden_plan.py), read, not retyped.
SHOE, SHOE_H = SG["GUARD"], SG["DECK_RISE"]          # the stone shoe: a riser wide and tall (the garden's shoe_top)
GUARD_GLASS, GUARD_RAIL, GUARD_RAIL_H = SG["GUARD_GLASS"], SG["GUARD_RAIL"], SG["GUARD_RAIL_H"]
GUARD_H = SG["GUARD_H"]                               # Plan.BALUSTRADE_H: the rail's top over the floor
BENCH = SG["BENCH"]
SCOPE, SCOPE_SPOT, PLATE_SET, PLATE_PANEL = SV.SCOPE, SV.SCOPE_SPOT, SV.PLATE_SET, SV.PLATE_PANEL   # the view's
SCOPE_GAP, NAME_JOIN = SV.SCOPE_GAP, SV.NAME_JOIN
# Moonlight's lounge sofa group (Plan LOUNGE_*), read, not retyped: a sofa's depth, its front to the low table and the
# table's side; a sofa's back top is BACK_TOP_LOUNGE (Plan.LOUNGE_SOFA_H)
SOFA_D = RP["LOUNGE_SOFA_X"][0][1] - RP["LOUNGE_SOFA_X"][0][0]
SOFA_GAP = RP["LOUNGE_TABLE_X"][0] - RP["LOUNGE_SOFA_X"][0][1]
SOFA_TABLE = RP["LOUNGE_TABLE_X"][1] - RP["LOUNGE_TABLE_X"][0]

# ---------------------------------------------------------------------------------------------------- decisions
LEVEL_M = dict(Needle=800.0, Gust=850.0, SkyGate=750.0)   # archive towers: answers 52, 10 (d2's settlement) and 53
DESIGN_LEVEL_M = dict(Needle=800.0, Gust=850.0, SkyGate=700.0)   # design towers: answers 52, 10 and 84
STOREYS = 2                 # the room's height in floors: floor-to-ceiling glass over two storeys, for the view
BAND_H = STOREYS * FLOOR    # the clear band's height (a single-storey room is STOREYS = 1)
FLOOR_IN = GLASS_IN + GLASS_T + SET         # the floor and ceiling stop the coplanar set inside the glass's inner face
GUARD_SET = SHOE            # floor between the glass and the guard's shoe: a shoe's width, so the guard stands free
BAR_STOOLS = 3              # a small bar (answer 27): its stools where the face has room for them and an aisle behind
MIN_STOOLS = 2              # a bar's fewest stools
BAR_END = STOOL_HALF        # the counter past the outer stools' centres, each end: a stool's half
BACK_D = BACK_BAR_D / 2     # the back bar: a slim cabinet, half the house's back bar deep (shelves above it)
STAFF_W = CLEAR_AISLE / 2   # the staff lane behind the counter where the face allows (one server; no staff runtime)
BACK_TOP = DOOR_H           # the back bar's panel and canopy top: a door's height (as Moonlight's back bars)
SHELVES = 2                 # oak shelves on the back bar's panel, SHELF_STEP apart from COUNTER_Z + SHELF_STEP
BENCHES = 2                 # garden benches per floor, facing the view
# Answer 79, the roomier design floors: a bar of DESIGN_STOOLS (fewest, most), SOFA_GROUPS lounge sofa groups (fewest,
# most) and DESIGN_BENCHES benches, each as many as fit
DESIGN_STOOLS = (6, 8)
SOFA_GROUPS = (2, 3)
DESIGN_BENCHES = 4
SOFA_SEATS = 2              # sitters per sofa: a two-seat sofa each side of the group's low table, one Seat each
SOFA_LEN = SOFA_SEATS * SEAT_PITCH
FLOAT_GAP = CLEAR_AISLE / 2  # floor round a floating group where no one needs to pass: half an aisle at least
PLACE_STEP = 0.5            # the furniture search's step along a face
POD_LEN_SET = SET           # the pod's ends stop the coplanar set inside the frame's box
POD_GLASS_IN = SET + MULLION_D / 2   # the pod's glass line: its mullions' outer faces the coplanar set in from the slab
CEIL_BOARD = SHELF_T        # the pod's oak ceiling board under its concrete roof slab
SKY_BUDGET = 1500           # the brief's parts per sky floor, about
BAR_KEY, LOUNGE_KEY = "SkyBar", "SkyLounge"   # d2's settlement: SkyBar keys per tower (+ the tower's key)
TOL = 0.05
STAND_Z = LY.STAND_Z

# ---------------------------------------------------------------------------------------------------- names
P = SR.FINISH_PALETTE
FIN_GLASS, FIN_STAINLESS, FIN_BRASS = P + "Glass", P + "Stainless", P + "Brass"
FIN_STONE, FIN_BLACKSTONE, FIN_CONCRETE, FIN_OAK = P + "Stone", P + "BlackStone", P + "Concrete", P + "Oak"
FIN_WALNUT, FIN_GLOW, FIN_INVISIBLE = P + "Walnut", P + "Glow", P + "Invisible"
FIN_LINEN, FIN_LEATHER = P + "OatmealLinen", P + "CognacLeather"
LIGHT_BACK_BAR = SR.LIGHT_KIT + "BackBar"
LIGHT_LED = SR.LIGHT_KIT + "Led"
FACE_BOTTOM = "Bottom"
M_SKY = LY.FLOOR_SKY                  # the model's name is the Lifts floor key: SkyFloor
M_SHELL, M_GLAZING = LY.M_SHELL, LY.M_GLAZING
M_CORE, M_DECK, M_BAR, M_LOUNGE = LY.M_CORE, "Deck", "Bar", "Lounge"
N_COUNTER_TOP = "CounterTop"                # Moonlight's bars' top (Build's lowerBar finds it by this name)
N = dict(floor="SkyFloorSlab", ceiling="SkyCeiling", inlay="SkyInlay", shoe="GuardShoe", guard="GuardGlass",
         rail="GuardRail", bench_leg="BenchLeg", bench_slat="BenchSlat", seat="Seat", back_bar="BackBar",
         shelf="BackBarShelf", canopy="BackBarCanopy", front="BarFront", kick="BarKick", edge="BarEdge",
         under="BarUnderGlow", rail_bar="FootRail", rail_post="FootRailPost", stool="Stool", table="LoungeTable",
         chair="LoungeChair", sofa="LoungeSofa", pod_wall="PodGlass", mullion="PodMullion",
         fascia="PodFascia")
KIND_ENVELOPE, KIND_POD, KIND_ROOM = "envelope", "pod", "room"
# A design tower's floor (answers 82, 10, 84): NEEDLE's in its crown's clear-glass room (seoul_towers_crown.needle_room),
# GUST's in its loft (clear band), SKY GATE's in the frame's pod (seoul_towers_crown.sky_gate_pod)
DESIGN_KIND = dict(Needle=KIND_ROOM, Gust=KIND_ENVELOPE, SkyGate=KIND_POD)
DESIGN_BUILT = (KIND_ROOM, KIND_ENVELOPE)   # the design kinds built here; a design pod gets POD_NOTE instead
POD_NOTE = ("NOTE %s: %s's design pod is not built: its lift hall stands in the crown's body behind the opening's "
            "glazed far face, which has no door to the deck and pod, and the crown measures the core's offset with "
            "seoul_towers_lift.lift_layout, which itself reads the offset")
KEY_CLEAR, KEY_LIFTS, KEY_FLOORS, KEY_ANCHORS = ST.CLEAR_BANDS, LY.KEY_LIFTS, "SkyFloors", "BarAnchors"
GROUP = TR.GROUP
ROLE = dict(shell="sky_shell", glazing="sky_glazing", core="sky_core", guard="sky_guard", cove="sky_cove",
            scope="sky_telescope", plate="sky_plate", bench="sky_bench", bar="sky_bar", stool="sky_stool",
            lounge="sky_lounge", pod="sky_pod")
S, D, DN, SEAT = SR.FLAG_STRUCTURAL, SR.FLAG_DECOR, SR.FLAG_DECOR + SR.FLAG_NO_SHADOW, SR.FLAG_SEAT
EPS = 1e-6

inset, clip, inside, ccw, hull = LY.inset, LY.clip, LY.inside, LY.ccw, LY.hull
_sub, _add, _dot, _len, _unit = SV.sub, SV.add, SV.dot, SV.norm, SV.unit
_bearing, _yaw_facing, _angle_gap, _rect_poly, _cyl = SV.bearing, SV.yaw_facing, SV.angle_gap, SV.rect_poly, SV.cyl
towers_in_view, scope_spots, telescope, scope_plate = SV.towers_in_view, SV.scope_spots, SV.telescope, SV.scope_plate
plate, box_at, facing, poly_dist = LY.plate, LY.box_at, LY.facing, LY.poly_dist


def ray_hit(poly, p, d):
    """The distance from p along unit d to the polygon's boundary (the nearest crossing ahead), or None."""
    best = None
    n = len(poly)
    for k in range(n):
        a, b = poly[k], poly[(k + 1) % n]
        e = _sub(b, a)
        den = d[0] * (-e[1]) + d[1] * e[0]
        if abs(den) < EPS:
            continue
        r = _sub(a, p)
        s = (r[0] * (-e[1]) + r[1] * e[0]) / den
        t = (d[0] * r[1] - d[1] * r[0]) / den
        if s > EPS and -EPS <= t <= 1 + EPS and (best is None or s < best):
            best = s
    return best


# ---------------------------------------------------------------------------------------------------- levels and pod
def level(ctx, key, levels=None):
    j = round((ctx.z((LEVEL_M if levels is None else levels)[key]) - LOBBY_TOP) / FLOOR)
    return LOBBY_TOP + j * FLOOR, j


def crown():
    """seoul_towers_crown, imported when first asked: it loads this module itself (its BAND_H) as it imports."""
    import seoul_towers_crown as CR
    return CR


def design_level(ctx, tower):
    """A design tower's sky floor (z, j): NEEDLE's its crown room's finished floor (needle_room's level, j the floor line
    nearest it), GUST's the floor line nearest DESIGN_LEVEL_M (as level())."""
    key = tower["key"]
    if DESIGN_KIND[key] != KIND_ROOM:
        return level(ctx, key, DESIGN_LEVEL_M)
    z = crown().needle_room(ctx, tower)["level"]
    return z, round((z - LOBBY_TOP) / FLOOR)


def is_design(tower):
    return tower["source"] == TL.DESIGN


def sky_towers(towers, stem=None):
    """The towers built here: the archive towers and the design towers whose kind is in DESIGN_BUILT; given stem, a
    POD_NOTE line for each design tower left out."""
    out = []
    for t in towers:
        if is_design(t) and DESIGN_KIND[t["key"]] not in DESIGN_BUILT:
            if stem is not None:
                print(POD_NOTE % (stem, t["key"]))
            continue
        out.append(t)
    return out


def pod_box(ctx, z):
    """The pod's outer box and the slot it spans (module docstring)."""
    c, u, _, slot = FRAME["pod_frame"](ctx)
    ys = sorted(c[1] + u[1] * s for s in slot)
    posts = [b for b in FRAME["aperture_boxes"](ctx) if b[1] == ST.ROLE_POST]
    xs = [p[2][0] + sgn * TR.length(TR.scale(TR.axes(p[4], 0, 0)[2], p[3][1])) / 2 for p in posts for sgn in (-1, 1)]
    half = FRAME["POD_HALF"] - POD_LEN_SET
    return dict(x0=c[0] - half, x1=c[0] + half, y0=ys[0] + SET, y1=ys[1] - SET, z0=z - SLAB_T, z1=z + BAND_H,
                slot=dict(y0=ys[0], y1=ys[1], xPost0=min(xs), xPost1=max(xs)))


# ---------------------------------------------------------------------------------------------------- the floor plan
class Floor:
    """One sky floor's plan: its z, the glass line (the floor's outline), the deck (inside the guards), the lift
    layout and the core's faces."""

    def __init__(self, ctx, tower):
        self.ctx, self.tower, self.key = ctx, tower, tower["key"]
        self.design = is_design(tower)
        if self.design:
            self.z, self.j = design_level(ctx, tower)
            self.kind = DESIGN_KIND[self.key]
            if self.kind not in DESIGN_BUILT:
                raise ValueError("seoul_towers_sky: %s's design %s floor isn't built here" % (self.key, self.kind))
        else:
            self.z, self.j = level(ctx, self.key)
        self.top = self.z + BAND_H
        self.lay = LF.lift_layout(ctx, tower)
        if not self.design:
            self.kind = KIND_POD if self.z > tower["top"] else KIND_ENVELOPE
        if self.kind == KIND_ROOM:            # the crown's room: plumb glass, so the ceiling's outline is the floor's
            self.pod = None
            self.glass = ccw(inset(ccw(crown().needle_room(ctx, tower)["outline"]), FLOOR_IN))
            self.ceiling_poly = self.glass
        elif self.kind == KIND_POD:
            self.pod = pod_box(ctx, self.z)
            b = self.pod
            g = POD_GLASS_IN + GLASS_T / 2
            self.glass = ccw(_rect_poly((b["x0"] + g, b["y0"], b["x1"] - g, b["y1"])))
            self.ceiling_poly = self.glass
        else:
            self.pod = None
            self.glass = ccw(inset(ccw(ST.envelope(tower, self.z)), FLOOR_IN))
            self.ceiling_poly = ccw(inset(ccw(ST.envelope(tower, self.top)), FLOOR_IN))
        self.deck = ccw(inset(self.glass, GUARD_SET + SHOE))
        self.centre = (self.lay["cx"], self.lay["cy"])

    def p(self, u, v):
        return (self.lay["x"](u), self.lay["cy"] + v)

    def rect(self, u0, u1, v0, v1):
        xa, xb = sorted((self.lay["x"](u0), self.lay["x"](u1)))
        return (xa, self.lay["cy"] + v0, xb, self.lay["cy"] + v1)

    def core_rect(self):
        L = self.lay
        return self.rect(L["ub"], L["um"], L["vb0"], L["vb1"])

    def faces(self):
        """name -> (outward normal, face centre, unit tangent, half width) of the core's four faces."""
        L, s = self.lay, self.lay["s"]
        vm, um = (L["vb0"] + L["vb1"]) / 2, (L["ub"] + L["um"]) / 2
        hv, hu = (L["vb1"] - L["vb0"]) / 2, (L["um"] - L["ub"]) / 2
        out = dict(hall=((s, 0.0), self.p(L["um"], vm), hv), back=((-s, 0.0), self.p(L["ub"], vm), hv),
                   north=((0.0, 1.0), self.p(um, L["vb1"]), hu), south=((0.0, -1.0), self.p(um, L["vb0"]), hu))
        return {k: (n, c, (-n[1], n[0]), h) for k, (n, c, h) in out.items()}

    def depth(self, face, along=0.0):
        n, c, t, _ = self.faces()[face]
        hit = ray_hit(self.deck, _add(c, t, along), n)
        return 0.0 if hit is None else hit

    def guard_runs(self):
        """The guards' centre-line runs: [(a, b)] plan segments along the glass, GUARD_SET + SHOE / 2 in."""
        line = ccw(inset(self.glass, GUARD_SET + SHOE / 2))
        n = len(line)
        runs = [(line[k], line[(k + 1) % n]) for k in range(n)]
        if self.kind != KIND_POD:
            return runs
        sl = self.pod["slot"]
        x0, x1 = sl["xPost0"] - CLEAR_AISLE, sl["xPost1"] + CLEAR_AISLE   # an aisle short of each post
        out = []
        for a, b in runs:
            if abs(a[1] - b[1]) > EPS:      # the pod's ends: whole
                out.append((a, b))
                continue
            lo, hi = sorted((a[0], b[0]))
            for p, q in ((lo, min(hi, x0)), (max(lo, x1), hi)):
                if q - p > TR.MIN_LEG:
                    out.append(((p, a[1]), (q, a[1])))
        return out


# ---------------------------------------------------------------------------------------------------- the shell
def _models(rows, tower, ids):
    key = tower["key"]
    placement = key + LY.PATH_SEP + M_SKY
    sky = rows.model(M_SKY, tower["model"], SR.STREAM_DEFAULT, attrs={
        ST.ATTR_SOURCE: ids.next(ROLE["shell"]), ST.ATTR_GROUP: GROUP, ST.ATTR_COMPONENT: "sky_floor",
        ST.ATTR_PLACEMENT: placement})
    sub = {name: rows.model(name, sky, SR.STREAM_DEFAULT)
           for name in (M_SHELL, M_GLAZING, M_CORE, M_DECK, M_BAR, M_LOUNGE)}

    def meta(role, model):
        return dict(meta=rows.meta(ids.next(ROLE[role]), GROUP, ROLE[role], placement), model=sub[model])

    return sky, sub, meta


def floor_pieces(fl):
    """The floor's outline less the lift wall and the shafts (the core from its back to the lift wall's hall face)."""
    L = fl.lay
    x0, y0, x1, y1 = fl.rect(L["ub"], L["uf"], L["vb0"], L["vb1"])
    env = fl.glass if fl.kind != KIND_POD else ccw(_rect_poly((fl.pod["x0"], fl.pod["y0"], fl.pod["x1"],
                                                                  fl.pod["y1"])))
    band = clip(clip(env, (0.0, 1.0), y0), (0.0, -1.0), -y1)
    pieces = [clip(env, (0.0, -1.0), -y0), clip(env, (0.0, 1.0), y1), clip(band, (-1.0, 0.0), -x0),
              clip(band, (1.0, 0.0), x1)]
    return [ccw(p) for p in pieces if len(p) > 0]


def shell(rows, fl, kw):
    """The floor slab, the ceiling (the crown's room: an oak board under the crown's roof), the brass inlay ring round
    the core."""
    for piece in floor_pieces(fl):
        for part in plate(rows, piece, fl.z - SLAB_T, fl.z, finish=FIN_STONE, flags=S, **kw):
            rows.name(part, N["floor"])
    if fl.kind == KIND_POD:
        b = fl.pod
        rows.name(rows.box((b["x0"] + b["x1"]) / 2, (b["y0"] + b["y1"]) / 2, fl.top - SLAB_T / 2, b["x1"] - b["x0"],
                           b["y1"] - b["y0"], SLAB_T, finish=FIN_CONCRETE, flags=S, **kw), N["ceiling"])
        inner = ccw(inset(fl.glass, GLASS_T / 2 + MULLION_D / 2 + SET))
        for part in plate(rows, inner, fl.top - SLAB_T - CEIL_BOARD, fl.top - SLAB_T, finish=FIN_OAK, flags=S, **kw):
            rows.name(part, N["ceiling"])
    elif fl.kind == KIND_ROOM:
        for part in plate(rows, fl.ceiling_poly, _ceiling_z(fl), fl.top - SLAB_T, finish=FIN_OAK, flags=S, **kw):
            rows.name(part, N["ceiling"])
    else:
        for part in plate(rows, fl.ceiling_poly, fl.top - SLAB_T, fl.top, finish=FIN_OAK, flags=S, **kw):
            rows.name(part, N["ceiling"])
    L = fl.lay
    x0, y0, x1, y1 = fl.rect(L["ub"] - CORE_WALL, L["um"] + CORE_WALL, L["vb0"] - CORE_WALL, L["vb1"] + CORE_WALL)
    w, z0, z1 = BRASS_LINE, fl.z + SET - BRASS_LINE_D, fl.z + SET
    for p, q in (((x0 - w / 2, y0), (x1 + w / 2, y0)), ((x0 - w / 2, y1), (x1 + w / 2, y1)),
                 ((x0, y0 + w / 2), (x0, y1 - w / 2)), ((x1, y0 + w / 2), (x1, y1 - w / 2))):
        rows.name(box_at(rows, _add(p, _sub(q, p), 0.5), _unit(_sub(q, p)), _len(_sub(q, p)), w, z0, z1,
                         finish=FIN_BRASS, flags=D, **kw), N["inlay"])


def _corner_extend(a, b, c, w):
    """How far a member of width w along a-b runs past b so its outer edge meets the next member's (b-c) outer
    edge: w / 2 * tan(turn / 2)."""
    t1, t2 = _unit(_sub(b, a)), _unit(_sub(c, b))
    turn = math.acos(max(-1.0, min(1.0, _dot(t1, t2))))
    return w / 2 * math.tan(turn / 2)


def _ring_member(rows, a, b, ext, w, z0, z1, kw):
    t = _unit(_sub(b, a))
    p, q = _add(a, t, -ext[0]), _add(b, t, ext[1])
    return box_at(rows, _add(p, _sub(q, p), 0.5), t, _len(_sub(q, p)), w, z0, z1, **kw)


def guards(rows, fl, kw):
    """The Sky Garden's guard on each run: stone shoe, glass on its centre line, brass top rail."""
    runs = fl.guard_runs()
    z = fl.z
    closed = fl.kind != KIND_POD
    n = len(runs)
    for k, (a, b) in enumerate(runs):
        prev, nxt = runs[k - 1][0], runs[(k + 1) % n][1]
        for w, z0, z1, finish, name in ((SHOE, z, z + SHOE_H, FIN_STONE, N["shoe"]),
                                        (GUARD_GLASS, z + SHOE_H, z + GUARD_H - GUARD_RAIL_H, FIN_GLASS, N["guard"]),
                                        (GUARD_RAIL, z + GUARD_H - GUARD_RAIL_H, z + GUARD_H, FIN_BRASS, N["rail"])):
            ext = (_corner_extend(prev, a, b, w) if closed or _len(_sub(runs[k - 1][1], a)) < EPS else 0.0,
                   _corner_extend(a, b, nxt, w) if closed or _len(_sub(runs[(k + 1) % n][0], b)) < EPS else 0.0)
            rows.name(_ring_member(rows, a, b, ext, w, z0, z1, dict(kw, finish=finish, flags=S)), name)


def cove_glass(fl):
    """The glass line the lobby's cove takes (it runs the cove's wall GLASS_T / 2 inside it): the envelope floors' and
    the crown room's cove stands on the glass's inner face less the coplanar set; the pod's on its mullions' inner
    faces."""
    wall = fl.ceiling_poly if fl.kind != KIND_POD else ccw(inset(fl.glass, GLASS_T / 2 + MULLION_D / 2))
    return ccw(inset(wall, -GLASS_T / 2))


def _ceiling_z(fl):
    """The ceiling's underside: under the slab, and under the oak board where the roof is the pod's or the crown's."""
    return fl.top - SLAB_T - (CEIL_BOARD if fl.kind != KIND_ENVELOPE else 0.0)


# ---------------------------------------------------------------------------------------------------- the pod
def _wall(rows, a, c, ends, z0, z1, kw):
    """Clear glass from plan a to c between stainless mullions at the house pitch; ends (start, end): a mullion at that
    end, or the glass running to it (a post's face, a corner mullion's)."""
    t, length = _unit(_sub(c, a)), _len(_sub(c, a))
    bays = max(1, round(length / MULLION_PITCH))
    at = [min(max(length * q / bays, MULLION_W / 2), length - MULLION_W / 2) for q in range(bays + 1)]
    has = [0 < q < bays or (q == 0 and ends[0]) or (q == bays and ends[1]) for q in range(bays + 1)]
    for q in range(bays + 1):
        if has[q]:
            rows.name(box_at(rows, _add(a, t, at[q]), t, MULLION_W, MULLION_D, z0, z1, finish=FIN_STAINLESS, flags=S,
                             **kw), N["mullion"])
    for q in range(bays):
        s0 = at[q] + MULLION_W / 2 if has[q] else 0.0
        s1 = at[q + 1] - MULLION_W / 2 if has[q + 1] else length
        rows.name(box_at(rows, _add(a, t, (s0 + s1) / 2), t, s1 - s0, GLASS_T, z0, z1, finish=FIN_GLASS, flags=S,
                         **kw), N["pod_wall"])


def pod_glazing(rows, fl, kw):
    """The pod's walls: clear glass between stainless mullions at both ends (corner mullions included) and along each
    long side from the corner mullion to the post's face (the post is the jamb, so nothing stands proud of it into
    the passage beside the core), and a stainless fascia round the floor and roof slabs' edges."""
    b, sl = fl.pod, fl.pod["slot"]
    z0, z1 = fl.z, fl.top - SLAB_T
    g = POD_GLASS_IN
    for x in (b["x0"] + g, b["x1"] - g):
        _wall(rows, (x, b["y0"] + g), (x, b["y1"] - g), (True, True), z0, z1, kw)
    for y in (b["y0"] + g, b["y1"] - g):
        _wall(rows, (b["x0"] + g + MULLION_D / 2, y), (sl["xPost0"] - SET, y), (False, False), z0, z1, kw)
        _wall(rows, (sl["xPost1"] + SET, y), (b["x1"] - g - MULLION_D / 2, y), (False, False), z0, z1, kw)
    fd = MULLION_D / 2
    for zs0, zs1 in ((fl.z - SLAB_T - SET, fl.z - SET), (fl.top - SLAB_T + SET, fl.top + SET)):
        for (x0, y0, x1, y1) in ((b["x0"] - fd, b["y0"], b["x0"], b["y1"]), (b["x1"], b["y0"], b["x1"] + fd, b["y1"])):
            rows.name(rows.box((x0 + x1) / 2, (y0 + y1) / 2, (zs0 + zs1) / 2, x1 - x0, y1 - y0, zs1 - zs0,
                               finish=FIN_STAINLESS, flags=S, **kw), N["fascia"])
        for y0, y1 in ((b["y0"] - fd, b["y0"]), (b["y1"], b["y1"] + fd)):
            for x0, x1 in ((b["x0"] - fd, sl["xPost0"] - SET), (sl["xPost1"] + SET, b["x1"] + fd)):
                rows.name(rows.box((x0 + x1) / 2, (y0 + y1) / 2, (zs0 + zs1) / 2, x1 - x0, y1 - y0, zs1 - zs0,
                                   finish=FIN_STAINLESS, flags=S, **kw), N["fascia"])


# ---------------------------------------------------------------------------------------------------- furniture plan
class Layout:
    """Plan footprints placed so far (keep-outs), and the tests a new piece passes."""

    def __init__(self, fl, scopes):
        self.fl = fl
        self.keep = []                     # (poly, gap to keep from it)
        L = fl.lay
        hall_v = CLEAR_PRIMARY / 2
        u_end = L["um"] + fl.depth("hall")
        self.route = ccw(_rect_poly(fl.rect(L["uf"], u_end, (L["v0"] + L["v1"]) / 2 - hall_v,
                                            (L["v0"] + L["v1"]) / 2 + hall_v)))
        for s in scopes:
            reach = _add(s["at"], s["inward"], SCOPE_SPOT)
            far = PLATE_SET + PLATE_PANEL["w"] / 2
            foot = [_add(s["at"], s["tangent"], -SCOPE["base"]), _add(s["at"], s["tangent"], far),
                    _add(reach, s["tangent"], far), _add(reach, s["tangent"], -SCOPE["base"])]
            self.keep.append((ccw(foot), AGENT_R))

    def fits(self, poly, wall_gap, glass_gap):
        fl = self.fl
        core = ccw(_rect_poly(fl.core_rect()))
        room = ccw(inset(fl.deck, glass_gap))
        if not all(inside(room, p) for p in poly):
            return False
        if _poly_gap(poly, core) < wall_gap - EPS or _poly_gap(poly, self.route) < EPS:
            return False
        return all(_poly_gap(poly, k) >= g - EPS for k, g in self.keep)

    def add(self, poly, gap):
        self.keep.append((ccw(poly), gap))


def _poly_gap(a, b):
    """The plan gap between two convex polygons (0 when they touch or overlap)."""
    if LY.overlap(ccw(a), ccw(b), 0.0):
        return 0.0
    return min(min(poly_dist(ccw(b), p) for p in a), min(poly_dist(ccw(a), p) for p in b))


def _strip_poly(fl, face, along, a0, a1, d0, d1):
    """The plan quad of a face strip from a0 to a1 along the face (about `along`) and d0 to d1 out from it."""
    n, c, t, _ = fl.faces()[face]
    o = _add(c, t, along)
    return [_add(_add(o, t, a0), n, d0), _add(_add(o, t, a1), n, d0), _add(_add(o, t, a1), n, d1),
            _add(_add(o, t, a0), n, d1)]


def counter_back(staff):
    """The counter's back face out from the wall: past the back bar's cabinet and the staff lane, or (a wall bar)
    against the back bar's panel."""
    return SET + (BACK_D + STAFF_W if staff else RECESS + SET)


def bar_need(staff):
    """The bar's depth out from its wall: to the counter, the counter, the stools to their backs."""
    return counter_back(staff) + BAR_DEPTH + BAR_STOOL_SET + STOOL_HALF


def bar_half(stools):
    """Half the counter's length over its overhang: the stools at their pitch, BAR_END past the outer ones."""
    return ((stools - 1) * STOOL_PITCH + 2 * BAR_END) / 2 + BAR_OVERHANG


def bar_fit(fl, face, staff, stools=(MIN_STOOLS, BAR_STOOLS)):
    """The most stools (stools: fewest, most) for which the face is deep enough, over the whole counter, for the bar
    and an aisle behind its stools; 0 when not even the fewest fit."""
    for n in range(stools[1], stools[0] - 1, -1):
        h = bar_half(n)
        if min(fl.depth(face, a) for a in (-h, 0.0, h)) >= bar_need(staff) + CLEAR_AISLE:
            return n
    return 0


def choose_bar(fl, scopes, stools=(MIN_STOOLS, BAR_STOOLS)):
    """The bar's face: the non-hall face looking furthest (in bearing) from the telescopes, of those with room for the
    bar (bar_fit, stools: fewest, most); the staff lane where that face has room for it too; (face, staff, stools)."""
    best = None
    for face in ("back", "north", "south"):
        if bar_fit(fl, face, False, stools) == 0:
            continue
        b = _bearing(fl.faces()[face][0])
        gap = min((_angle_gap(b, s["bearing"]) for s in scopes), default=180.0)
        key = (round(gap, 6), fl.depth(face))
        if best is None or key > best[0]:
            best = (key, face)
    if best is None:
        raise ValueError("seoul_towers_sky: %s has no core face deep enough for its bar" % fl.key)
    face = best[1]
    staff = bar_fit(fl, face, True, stools) == bar_fit(fl, face, False, stools)
    return face, staff, bar_fit(fl, face, staff, stools)


# ---------------------------------------------------------------------------------------------------- the bar
def bar(rows, fl, face, staff, stools, kw_bar, kw_stool):
    """The bar on the core's face (module docstring); returns its anchor {orderPoint, seats} and its footprint."""
    n, c, t, _ = fl.faces()[face]
    z = fl.z
    half = bar_half(stools) - BAR_OVERHANG

    def piece(a0, a1, d0, d1, z0, z1, finish, name, flags=S, kw=kw_bar):
        q = _strip_poly(fl, face, 0.0, a0, a1, d0, d1)
        mid = _add(q[0], _sub(q[2], q[0]), 0.5)
        part = box_at(rows, mid, t, a1 - a0, d1 - d0, z0, z1, finish=finish, flags=flags, **kw)
        rows.name(part, name)
        return part

    d = SET                                                    # the back bar stands the coplanar set off the wall
    if staff:
        piece(-half, half, d, d + BACK_D, z, z + COUNTER_Z, FIN_WALNUT, N["back_bar"])
        piece(-half, half, d, d + BACK_D, z + COUNTER_Z, z + COUNTER_Z + SHELF_T, FIN_STONE, N["back_bar"])
        piece(-half, half, d, d + RECESS, z + COUNTER_Z + SHELF_T, z + BACK_TOP, FIN_WALNUT, N["back_bar"])
    else:
        piece(-half, half, d, d + RECESS, z, z + BACK_TOP, FIN_WALNUT, N["back_bar"])
    for k in range(1, SHELVES + 1):
        zs = z + COUNTER_Z + k * SHELF_STEP
        piece(-half + RECESS, half - RECESS, d + RECESS, d + RECESS + SHELF_D, zs, zs + SHELF_T, FIN_OAK, N["shelf"])
    canopy = piece(-half, half, d + RECESS, d + BACK_D, z + BACK_TOP - SHELF_T, z + BACK_TOP, FIN_WALNUT, N["canopy"])
    glow = piece(-half + RECESS, half - RECESS, d + BACK_D - GLOW_W - RECESS, d + BACK_D - RECESS,
                 z + BACK_TOP - SHELF_T - DIFFUSER_T, z + BACK_TOP - SHELF_T, FIN_GLOW, N["canopy"], DN)
    rows.light(glow, LIGHT_BACK_BAR, FACE_BOTTOM, 0, 0, 0, "", shadows=False)
    rows.name(canopy, N["canopy"])
    c0 = counter_back(staff)                                   # the counter's back face
    c1 = c0 + BAR_DEPTH                                        # its front face
    piece(-half, half, c0, c1 - KICK_D, z, z + KICK_H, FIN_BLACKSTONE, N["kick"])
    piece(-half, half, c0, c1, z + KICK_H, z + COUNTER_Z - SHELF_T, FIN_BLACKSTONE, N["front"])
    top = piece(-half - BAR_OVERHANG, half + BAR_OVERHANG, c0, c1 + BAR_OVERHANG, z + COUNTER_Z - SHELF_T,
                z + COUNTER_Z, FIN_STONE, N_COUNTER_TOP)
    zl = z + COUNTER_Z - SHELF_T - BRASS_LINE
    piece(-half - BAR_OVERHANG + SET, half + BAR_OVERHANG - SET, c1 + BAR_OVERHANG - BRASS_LINE_D - SET,
          c1 + BAR_OVERHANG - SET, zl, z + COUNTER_Z - SHELF_T, FIN_BRASS, N["edge"], D)
    under = piece(-half, half, c1, c1 + BAR_OVERHANG - BRASS_LINE_D - 2 * SET, zl, zl + DIFFUSER_T, FIN_GLOW,
                  N["under"], DN)
    rows.light(under, LIGHT_LED, FACE_BOTTOM, 0, 0, 0, "", shadows=False)
    rd = c1 + BAR_OVERHANG + ROD / 2 + SET                     # the foot rail under the top's front edge
    piece(-half, half, rd - ROD / 2, rd + ROD / 2, z + FOOTREST_Z - ROD / 2, z + FOOTREST_Z + ROD / 2, FIN_BRASS,
          N["rail_bar"], "")
    for a in (-half + ROD, 0.0, half - ROD):
        piece(a - ROD / 2, a + ROD / 2, c1, rd - ROD / 2, z + FOOTREST_Z - ROD / 2, z + FOOTREST_Z + ROD / 2,
              FIN_BRASS, N["rail_post"], "")
    sitter = (-n[0], -n[1])
    seats = []
    for i in range(stools):
        a = -half + BAR_END + i * STOOL_PITCH
        p = _add(_add(c, t, a), n, c1 + BAR_STOOL_SET)
        seats.append(stool(rows, fl, p, sitter, kw_stool))
    mid = _add(c, n, c1 - TABLET_INSET)
    order = dict(x=mid[0], y=mid[1], z=z + COUNTER_Z, yaw=_yaw_facing(sitter))
    foot = _strip_poly(fl, face, 0.0, -half - BAR_OVERHANG, half + BAR_OVERHANG, 0.0, c1 + BAR_STOOL_SET + STOOL_HALF)
    return dict(orderPoint=order, seats=seats, top=top), foot


def stool(rows, fl, p, sitter, kw):
    """A bar stool (Furniture.stool's "bar" kind, simplified): disc base, post, footring, swivel, Seat cushion."""
    z = fl.z
    zs = z + BAR_SEAT_Z
    body = dict(kw, flags="")
    rows.name(_cyl(rows, (p[0], p[1], z), (p[0], p[1], z + SWIVEL_T), STOOL_HALF - FOOTRING_IN, dict(body,
              finish=FIN_STAINLESS)), N["stool"])
    rows.name(_cyl(rows, (p[0], p[1], z + SWIVEL_T), (p[0], p[1], zs - CUSHION_H - SWIVEL_T), POST_FOOT_R,
                   dict(body, finish=FIN_STAINLESS)), N["stool"])
    rows.name(_cyl(rows, (p[0], p[1], z + FOOTREST_Z - FOOTRING_R), (p[0], p[1], z + FOOTREST_Z + FOOTRING_R),
                   STOOL_HALF - FOOTRING_IN, dict(body, finish=FIN_BRASS)), N["stool"])
    rows.name(_cyl(rows, (p[0], p[1], zs - CUSHION_H - SWIVEL_T), (p[0], p[1], zs - CUSHION_H), SWIVEL_R,
                   dict(body, finish=FIN_STAINLESS)), N["stool"])
    seat = facing(rows, p, sitter, 2 * STOOL_HALF, 2 * STOOL_HALF, zs - CUSHION_H, zs, finish=FIN_LEATHER,
                  flags=SEAT, **kw)
    rows.name(seat, N["seat"])
    return dict(x=p[0], y=p[1], z=zs, yaw=_yaw_facing(sitter), part=seat)


# ---------------------------------------------------------------------------------------------------- lounge, benches
def lounge_foot(fl, face, along, d, _variant=None):
    """The lounge group's footprint: chair, gap, table, gap, chair along the face; the table's depth across."""
    half = TABLE_HALF + CHAIR_GAP + CHAIR_DEPTH
    across = max(2 * TABLE_HALF, CHAIR_W)
    return _strip_poly(fl, face, along, -half, half, d, d + across)


def lounge(rows, fl, face, along, d, kw):
    n, c, t, _ = fl.faces()[face]
    across = max(2 * TABLE_HALF, CHAIR_W)
    mid = _add(_add(c, t, along), n, d + across / 2)
    body = dict(kw, flags="")
    rows.name(box_at(rows, mid, t, TABLE_HALF, TABLE_HALF, fl.z, fl.z + TABLE_H - SEAT_T, finish=FIN_BLACKSTONE,
                     **body), N["table"])
    rows.name(box_at(rows, mid, t, 2 * TABLE_HALF, 2 * TABLE_HALF, fl.z + TABLE_H - SEAT_T, fl.z + TABLE_H,
                     finish=FIN_OAK, **body), N["table"])
    seats = []
    r = TABLE_HALF + CHAIR_GAP + CHAIR_DEPTH / 2
    for sgn in (-1, 1):
        out = (t[0] * sgn, t[1] * sgn)
        toward = (-out[0], -out[1])
        p = _add(mid, out, r)
        rows.name(facing(rows, p, toward, CHAIR_W, CHAIR_DEPTH, fl.z, fl.z + SEAT_Z - SEAT_T, finish=FIN_WALNUT,
                         **body), N["chair"])
        sc = _add(p, toward, BACK_T / 2)
        seat = facing(rows, sc, toward, CHAIR_W, CHAIR_DEPTH - BACK_T, fl.z + SEAT_Z - SEAT_T, fl.z + SEAT_Z,
                      finish=FIN_LINEN, meta=kw["meta"], flags=SEAT, model=kw["model"])
        rows.name(seat, N["seat"])
        seats.append(dict(x=sc[0], y=sc[1], z=fl.z + SEAT_Z, yaw=_yaw_facing(toward), part=seat))
        bc = _add(p, out, (CHAIR_DEPTH - BACK_T) / 2)
        rows.name(facing(rows, bc, toward, CHAIR_W, BACK_T, fl.z + SEAT_Z - SEAT_T, fl.z + BACK_TOP_LOUNGE,
                         finish=FIN_LINEN, **body), N["chair"])
    order = dict(x=mid[0], y=mid[1], z=fl.z + TABLE_H, yaw=seats[0]["yaw"])
    return dict(orderPoint=order, seats=seats)


def sofa_frame(fl, face, along, d, radial):
    """(centre, a, b): a sofa group's centre (d out from the face to its near side), the axis its two sofas face each
    other along (along the face, or (radial) out from it) and their length axis."""
    n, c, t, _ = fl.faces()[face]
    a, b = (n, t) if radial else (t, n)
    span = 2 * (SOFA_D + SOFA_GAP) + SOFA_TABLE
    depth = span if radial else SOFA_LEN
    return _add(_add(c, t, along), n, d + depth / 2), a, b


def sofa_foot(fl, face, along, d, radial):
    o, a, b = sofa_frame(fl, face, along, d, radial)
    ha, hb = SOFA_TABLE / 2 + SOFA_GAP + SOFA_D, SOFA_LEN / 2
    return [_add(_add(o, a, sa * ha), b, sb * hb) for sa, sb in ((-1, -1), (1, -1), (1, 1), (-1, 1))]


def sofa_group(rows, fl, face, along, d, radial, kw):
    """A lounge sofa group (answer 79; Moonlight's lounge group, two-seat): a low oak table on a stone base and a sofa
    each side facing it (a walnut base, a linen Seat per sitter at SEAT_Z, a linen back to BACK_TOP_LOUNGE); returns
    its anchor {orderPoint, seats}."""
    o, a, b = sofa_frame(fl, face, along, d, radial)
    z = fl.z
    body = dict(kw, flags="")
    rows.name(box_at(rows, o, b, SOFA_TABLE / 2, SOFA_TABLE / 2, z, z + TABLE_H - SEAT_T, finish=FIN_BLACKSTONE,
                     **body), N["table"])
    rows.name(box_at(rows, o, b, SOFA_TABLE, SOFA_TABLE, z + TABLE_H - SEAT_T, z + TABLE_H, finish=FIN_OAK, **body),
              N["table"])
    seats = []
    for sgn in (-1, 1):
        out = (a[0] * sgn, a[1] * sgn)
        toward = (-out[0], -out[1])
        p = _add(o, out, SOFA_TABLE / 2 + SOFA_GAP + SOFA_D / 2)
        rows.name(facing(rows, p, toward, SOFA_LEN, SOFA_D, z, z + SEAT_Z - SEAT_T, finish=FIN_WALNUT, **body),
                  N["sofa"])
        for k in range(SOFA_SEATS):
            sc = _add(_add(p, toward, BACK_T / 2), b, -SOFA_LEN / 2 + (k + 0.5) * SEAT_PITCH)
            seat = facing(rows, sc, toward, SEAT_PITCH, SOFA_D - BACK_T, z + SEAT_Z - SEAT_T, z + SEAT_Z,
                          finish=FIN_LINEN, meta=kw["meta"], flags=SEAT, model=kw["model"])
            rows.name(seat, N["seat"])
            seats.append(dict(x=sc[0], y=sc[1], z=z + SEAT_Z, yaw=_yaw_facing(toward), part=seat))
        bc = _add(p, out, (SOFA_D - BACK_T) / 2)
        rows.name(facing(rows, bc, toward, SOFA_LEN, BACK_T, z + SEAT_Z - SEAT_T, z + BACK_TOP_LOUNGE,
                         finish=FIN_LINEN, **body), N["sofa"])
    order = dict(x=o[0], y=o[1], z=z + TABLE_H, yaw=seats[0]["yaw"])
    return dict(orderPoint=order, seats=seats)


def bench_frame(fl, face, along, d, radial):
    """A bench's centre, its length axis and the way its sitters face: along the face facing out (the view), or
    (radial) out from the face, facing away from the face's middle."""
    n, c, t, _ = fl.faces()[face]
    if not radial:
        return _add(_add(c, t, along), n, d + BENCH["d"] / 2), t, n
    side = 1.0 if along >= 0 else -1.0
    return _add(_add(c, t, along), n, d + BENCH["len"] / 2), n, (t[0] * side, t[1] * side)


def bench_foot(fl, face, along, d, radial):
    o, a, f = bench_frame(fl, face, along, d, radial)
    hl, hd = BENCH["len"] / 2, BENCH["d"] / 2
    return [_add(_add(o, a, sa * hl), f, sf * hd) for sa, sf in ((-1, -1), (1, -1), (1, 1), (-1, 1))]


def bench(rows, fl, face, along, d, radial, kw):
    """The garden's bench (granite legs, oak slats, Seats at SEAT_Z), as bench_frame places it."""
    o, a, f = bench_frame(fl, face, along, d, radial)
    zs = fl.z + SEAT_Z
    body = dict(kw, flags="")
    L, legw = BENCH["len"], BENCH["leg"]
    for x in (-L / 2 + legw, L / 2 - legw):
        rows.name(box_at(rows, _add(o, a, x), a, legw, BENCH["d"], fl.z, zs - SEAT_T, finish=FIN_STONE, **body),
                  N["bench_leg"])
    w = (BENCH["d"] - (BENCH["slats"] - 1) * BENCH["slat_gap"]) / BENCH["slats"]
    for k in range(BENCH["slats"]):
        dd = -BENCH["d"] / 2 + w / 2 + k * (w + BENCH["slat_gap"])
        rows.name(box_at(rows, _add(o, f, dd), a, L, w, zs - SEAT_T, zs, finish=FIN_OAK, **body), N["bench_slat"])
    m = int(L // SEAT_PITCH)
    step = L / m
    seats = []
    for k in range(m):
        p = _add(o, a, -L / 2 + (k + 0.5) * step)
        seat = facing(rows, p, f, step, BENCH["d"], zs - SEAT_T, zs, finish=FIN_INVISIBLE,
                      flags=SEAT + SR.FLAG_NO_SHADOW, **kw)
        rows.name(seat, N["seat"])
        seats.append(seat)
    return seats


def place(layout, fl, faces, foot_fn, variants, gaps):
    """The first spot (face, along, d, variant) on the faces in order where foot_fn's footprint fits (gaps: from the
    core, from the guards, kept from it after), the nearest the face's middle, its wall gap out from the core; None
    when none fits."""
    wall_gap, glass_gap, gap = gaps
    for face in faces:
        _, _, _, h = fl.faces()[face]
        depth = fl.depth(face)
        k_max = int((h + depth) / PLACE_STEP)
        for d in (wall_gap + i * PLACE_STEP for i in range(int(max(0.0, depth - wall_gap) / PLACE_STEP) + 1)):
            for k in range(k_max + 1):
                for along in ((0.0,) if k == 0 else (k * PLACE_STEP, -k * PLACE_STEP)):
                    for variant in variants:
                        foot = foot_fn(fl, face, along, d, variant)
                        if layout.fits(foot, wall_gap, glass_gap):
                            layout.add(foot, gap)
                            return face, along, d, variant
    return None


# ---------------------------------------------------------------------------------------------------- one floor
def build_floor(ctx, rows, tower, towers, ids):
    fl = Floor(ctx, tower)
    sky, sub, meta = _models(rows, tower, ids)
    shell(rows, fl, meta("shell", M_SHELL))
    guards(rows, fl, meta("guard", M_SHELL))
    LB.cove(rows, cove_glass(fl), meta("cove", M_SHELL), z_ceiling=_ceiling_z(fl))
    if fl.kind == KIND_POD:
        pod_glazing(rows, fl, meta("pod", M_GLAZING))
    _, row = LF.lift_lobby(rows, tower, fl.z, sky, ctx=ctx, ids=ids, floor_key=M_SKY, z_top=_ceiling_z(fl))
    LB.core_skin(rows, fl.lay, meta("core", M_CORE), z_floor=fl.z, z_ceiling=_ceiling_z(fl))
    view = towers_in_view(ctx, fl, towers)
    scopes = scope_spots(fl, view)
    names = []
    for s in scopes:
        telescope(rows, fl, s, meta("scope", M_DECK))
        names.append(scope_plate(rows, fl, s, meta("plate", M_DECK)))
    layout = Layout(fl, scopes)
    face, staff, stools = choose_bar(fl, scopes, DESIGN_STOOLS if fl.design else (MIN_STOOLS, BAR_STOOLS))
    anchor, foot = bar(rows, fl, face, staff, stools, meta("bar", M_BAR), meta("stool", M_BAR))
    layout.add(foot, CLEAR_AISLE)
    order_faces = sorted(("back", "north", "south", "hall"), key=lambda f: -fl.depth(f))
    gaps = (CLEAR_AISLE, FLOAT_GAP, CLEAR_AISLE)
    lounge_anchor = (sofas(rows, fl, layout, order_faces, meta) if fl.design
                     else chairs(rows, fl, layout, order_faces, gaps, meta))
    benches = 0
    most = DESIGN_BENCHES if fl.design else BENCHES
    for _ in range(most):
        spot = place(layout, fl, order_faces, bench_foot, (False, True), gaps)
        if spot is None:
            print("NOTE seoul_towers_sky: %s has room for %d of %d benches" % (fl.key, benches, most))
            break
        bench(rows, fl, *spot, meta("bench", M_DECK))
        benches += 1
    key = tower["key"]
    anchors = dict(key=BAR_KEY + key, orderPoint=anchor["orderPoint"], seats=[_seat(s) for s in anchor["seats"]],
                   lounge=dict(key=LOUNGE_KEY + key, orderPoint=lounge_anchor["orderPoint"],
                               seats=[_seat(s) for s in lounge_anchor["seats"]]))
    info = dict(key=key, z=fl.z, top=fl.top, kind=fl.kind, barFace=face, staffLane=staff, stools=stools,
                scopes=len(scopes),
                names=[list(x) for x in names], benches=benches, view=len(view))
    return fl, row, anchors, info


def chairs(rows, fl, layout, order_faces, gaps, meta):
    """An archive floor's lounge: one group of two lounge chairs (lounge()); its anchor."""
    spot = place(layout, fl, order_faces, lounge_foot, (None,), gaps)
    if spot is None:
        raise ValueError("seoul_towers_sky: %s has no room for its lounge group" % fl.key)
    return lounge(rows, fl, *spot[:3], meta("lounge", M_LOUNGE))


def sofas(rows, fl, layout, order_faces, meta):
    """A design floor's lounge (answer 79): up to SOFA_GROUPS' most sofa groups, an aisle (CLEAR_AISLE) off the core,
    the guards and each other, so each floats with room to pass behind; at least SOFA_GROUPS' fewest, else it raises.
    One anchor for the lounge: every group's seats, its order point on the first group's table."""
    groups = []
    for _ in range(SOFA_GROUPS[1]):
        spot = place(layout, fl, order_faces, sofa_foot, (False, True), (CLEAR_AISLE, CLEAR_AISLE, CLEAR_AISLE))
        if spot is None:
            break
        groups.append(sofa_group(rows, fl, *spot, meta("lounge", M_LOUNGE)))
    if len(groups) < SOFA_GROUPS[0]:
        raise ValueError("seoul_towers_sky: %s has room for %d sofa groups, short of %d" % (fl.key, len(groups),
                                                                                           SOFA_GROUPS[0]))
    if len(groups) < SOFA_GROUPS[1]:
        print("NOTE seoul_towers_sky: %s has room for %d of %d sofa groups" % (fl.key, len(groups), SOFA_GROUPS[1]))
    return dict(orderPoint=groups[0]["orderPoint"], seats=[s for g in groups for s in g["seats"]])


def _seat(s):
    return dict(x=s["x"], y=s["y"], z=s["z"], yaw=s["yaw"])


def add(ctx, rows, towers):
    ids = TR.HouseIds()
    bands, lifts, floors, anchors = {}, {}, [], {}
    for tower in sky_towers(towers, MODULE):   # every tower stays in view (build_floor's towers)
        fl, row, anchor, info = build_floor(ctx, rows, tower, towers, ids)
        bands[tower["key"]] = [dict(z0=fl.z, z1=fl.top)] if fl.kind == KIND_ENVELOPE else []
        lifts[tower["key"]] = {M_SKY: row}
        floors.append(info)
        anchors[tower["key"]] = anchor
    return {KEY_CLEAR: bands, KEY_LIFTS: lifts, KEY_FLOORS: floors, KEY_ANCHORS: anchors}


# ---------------------------------------------------------------------------------------------------- checks
def checks(ctx, tables):
    """The sky floors' checks (seoul_towers_sky_checks.py, given this module's namespace)."""
    mod = runpy.run_path(str(HERE / "seoul_towers_sky_checks.py"), run_name="notmain")
    return mod["checks"](ctx, tables, globals())
