"""The Seoul 2100 stadium's DJ platform (brief 42, s2): the stage's rows on a seoul_rows writer, from the archive's
stage.* objects (read through ctx) and the shared values in seoul_stadium_dims.

What it owns
- The Stage model: the base (stage.stage_base.001), a faceted wall on the dims.STAGE_FACETS-gon with a recessed kick
  at its foot and fine vertical joints at its facet vertices; the deck (dims.DECK_BOTTOM to dims.STAGE_TOP, out to
  dims.PARAPET_INNER_R, structural) with the spiral stair's opening cut exactly, a
  brass trim flush round it (house.stage.deck_trim.002) and a glass
  guard (shoe, glass, brass cap rail) round the stair opening's outline: none on the stretch the step-off stands on
  (the open side, that one piece's edge), a box per straight run, square corners
  only (one run through each corner, the other stopping at its face), each end stopping at the trim beyond it; the
  parapet (stage.parapet.001) with a brass cap line on its top.
  The base wall and the parapet are one wall in two leaves: an inner leaf from the street to the parapet's top
  (its foot below the outer leaf is the recessed kick, recessed by the outer leaf's depth), an outer leaf below and
  above the lighting reveal. The volume under the deck is closed and unbuilt.
- Reveal01..Reveal10: the lighting reveal (stage.lighting_reveal.001), a recessed Glow strip in the parapet's outer
  face, six facets per station centred on its azimuth, attribute Station (s3 binds them by Model name).
- Counter01..Counter10: each station's counter (stage.dj_counter.00n: a top with a brass inner edge, a cabinet with a
  recessed kick and a panel joint, a Glow task strip under the top's lip, parts named TaskLight<nn>) and console
  (stage.dj_console.00n: a body with two media players, a mixer and their details), beside it on the counter top an
  open laptop on its stand on the DJ's right and headphones lying on the DJ's left (ECLIPSE's booth's, Build/Club's
  djGear, in Kit.Detail's sizes). The laptop and its stand sit wholly on the counter top, their DJ side DESK_EDGE_CLEAR
  past the brass edge, and the DJ's stand ring (dj_stand_r, the archive's dj_location radius moved outward to it) keeps
  ECLIPSE's distances from the DJ to the trackpad, where DjgLoad's hand lands. No move touches the headphones (the gestures hold a cup to the ear), so they lie on the top at ECLIPSE's distance along
  the row. Attributes
  Station and FacingYaw (the plan yaw of the station's facing azimuth). One Kit.Light.DjFront light (Kit.light names it
  DJ_FRONT) on the DJ-side face of the cabinet facet just counter-clockwise of the station's centre, lighting the DJ's
  face as ECLIPSE's console does; the client finds it by the model's name.
- stage.access_lift.001 (the spiral's core) and stage.stage_service_pit.001 are s5's (below the street); the deck
  closes over the core.

API
- build(ctx, w, openings) -> dict: emits every row through the writer `w` (ctx.rows()) and returns
  {RECORD_KEY: {"models": {model name: Models index}, "stations": [{"station", "counter", "reveal", "facingYaw",
  "console": (x, y, z)}], "openings": {"stair": its pieces' plan polygons, "stepOff": the
  step-off point, "stepOffYaw": the open side's outward plan yaw}}} (plan studs).
  openings[OPENINGS_KEY] (the facade's OPEN_DECK) is the
  spiral stair's opening as plan-stud rectangles whose union is the opening (s5's pieces). The open side is the stretch of the
  stair opening's outline nearest s5's step-off (openings[seoul_stadium.OPEN_DECK_STEPS], the spiral's one; a
  ValueError when it is absent).
- checks(ctx, tables) -> list[(bool, str)]: tables is the section's table holding build's record (RECORD_KEY). It
  rebuilds the stage from the record's openings into a fresh writer through Recorder (each part's model, source id,
  component and corners by the writer's own composition), never reading the tables' rows, and checks: every
  stage.* id built in its own models (s5's two named as s5's); the ten reveals and counters; the consoles on their
  counters with the gear inside the archive's box; every part of every station's laptop over its counter top past the
  brass edge, its headphones likewise, each on its side of the DJ; one DJ front light per counter, on a cabinet part, facing the stage's centre; the openings inside dims.OPENINGS_INSIDE_R, cut and none overlapping another; parts per model at
  most MODEL_PART_CAP; no coplanar overlap and no overlapping volume among its parts (seoul_stadium_checks.coplanar
  and solids).
- dj_stand_r(ctx) -> float: the plan-stud radius a DJ stands at, from the stage's centre (seoul_stadium's interface
  djStandR, seoul_production's Spots.Counters).
- gear_layout(console_h), desk_layout(frame), DeskFrame, Recorder, rebuild(ctx, record) and model_counts(recorder): for the
  offline test.

Units: sizes here are archive metres (named below with their reason or archive id) and archive degrees (CCW from
archive +x); plan studs and plan yaws come only through ctx.xy, ctx.z, ctx.studs and ctx.yaw. The laptop and headphones alone are in
studs, Kit.Detail's.
"""
from __future__ import annotations

import math
from typing import Any, NamedTuple, Optional, Sequence

import seoul_rows as rows
import seoul_stadium as facade
import seoul_stadium_checks as sc
import seoul_stadium_dims as dims
import seoul_stadium_geom as geom
import seoul_stadium_parts as parts

Point = geom.Point
Check = tuple[bool, str]

# --- archive ids and roles -----------------------------------------------------------------------------------------
GROUP = "stage"
BASE_ID = "stage.stage_base.001"
PARAPET_ID = "stage.parapet.001"
REVEAL_ID = "stage.lighting_reveal.001"
ROLE_COUNTER = "dj_counter"
ROLE_CONSOLE = "dj_console"
S5_IDS = ("stage.access_lift.001", "stage.stage_service_pit.001")  # s5's: built below the street
TRIM_ID = "house.stage.deck_trim.002"  # the stair opening's trim
GUARD_ID = "house.stage.stair_guard.001"
META_STATION = "station_number"
META_FACING = "facing_azimuth_deg"

# --- names ---------------------------------------------------------------------------------------------------------
MODEL_STAGE = "Stage"
MODEL_COUNTER = "Counter%02d"
MODEL_REVEAL = "Reveal%02d"
TASK_LIGHT = "TaskLight%02d"
DJ_FRONT = "DjFront"      # the Kit.Light kind, and the light's name in the place (Kit.light)
FACE_DJ = "Back"          # a ring box's face toward the stage's centre (local +Z, a quarter turn clockwise of its yaw)
ATTR_STATION = "Station"
ATTR_FACING_YAW = "FacingYaw"
RECORD_KEY = "StageRecord"
UNLOCKED_MODELS = (MODEL_COUNTER, MODEL_REVEAL)   # fixtures: the only Stadium models the structural lock leaves editable
OPENINGS_KEY = facade.OPEN_DECK

# components (Meta's ComponentType)
C_INNER_LEAF = "inner_leaf"
C_WALL = "outer_leaf"
C_JOINT = "joint"
C_DECK = "deck"
C_TRIM = "trim"
C_SHOE, C_GLASS, C_RAIL = "guard_shoe", "guard_glass", "guard_rail"
C_PARAPET = "outer_leaf_upper"
C_CAP = "cap_line"
C_REVEAL = "reveal"
C_TOP, C_EDGE, C_CABINET, C_CAB_KICK, C_TASK = "top", "edge", "cabinet", "cabinet_kick", "task_light"
C_CONSOLE = "console_body"
C_GROMMET = "grommet"
C_STAND_LEG, C_STAND_TOP, C_LAPTOP, C_LAPTOP_KEYS, C_LAPTOP_PAD = "stand_leg", "stand_top", "laptop", "keys", "trackpad"
C_LAPTOP_LID, C_LAPTOP_SCREEN = "laptop_lid", "laptop_screen"
C_LAPTOP_PARTS = (C_STAND_LEG, C_STAND_TOP, C_LAPTOP, C_LAPTOP_KEYS, C_LAPTOP_PAD, C_LAPTOP_LID, C_LAPTOP_SCREEN)
C_CUSHION, C_EAR_CUP, C_CUP_RING, C_BAND = "ear_cushion", "ear_cup", "cup_ring", "headband"
C_PHONES_PARTS = (C_CUSHION, C_EAR_CUP, C_CUP_RING, C_BAND)

# --- finishes and flags (d2's settlement) ---------------------------------------------------------------------------
STONE = rows.FINISH_PALETTE + "BlackStone"
BRASS = rows.FINISH_PALETTE + "Brass"
BRONZE = rows.FINISH_PALETTE + "Fin"
DECK = rows.FINISH_PALETTE + "PolishedBlack"
GLASS = rows.FINISH_PALETTE + "Glass"
GLOW = rows.FINISH_PALETTE + "Glow"
GEAR = rows.FINISH_PALETTE + "Hood"          # the house's gear bodies (Kit.Finish.ClubFixture's swatch)
GEAR_STEEL = rows.FINISH_PALETTE + "Stainless"   # platters and knobs (ClubCable's)
GEAR_FADER = rows.FINISH_PALETTE + "Grate"       # fader slots (ClubMetal's)
GEAR_SCREEN = rows.FINISH_PALETTE + "LedWhite"   # displays (ClubLens's)
GEAR_CABLE = rows.FINISH_PALETTE + "Black"       # cable grommets (ClubCone's)
GEAR_CUSHION = rows.FINISH_PALETTE + "CharcoalWool"  # the ear cushions (Kit's headphones' swatch)
JOINT_FINISH = rows.FINISH_PALETTE + "Hood"      # a matte black line in the stone
LOCKED = rows.FLAG_STRUCTURAL
DECOR = rows.FLAG_DECOR
GLASS_FLAGS = rows.FLAG_NO_SHADOW
GLOW_FLAGS = rows.FLAG_DECOR + rows.FLAG_NO_SHADOW

# --- the stage's grid -----------------------------------------------------------------------------------------------
STAGE_PHASE_DEG = 0.0     # a facet vertex at archive 0 degrees: every station centre (90 + 36(n - 1)) is a vertex
FIRST_STATION_DEG = 90.0  # stage.dj_counter.001's facing azimuth: station n faces 90 + 36(n - 1)
FULL_TURN = 360.0
HALF_TURN = 180.0
QUARTER_TURN = 90.0
SEGMENT_ROWS = 3          # parts.ring's rows per segment: a box and two wedges
RECT_CORNERS = 4          # the stair opening is a rectangle

# --- house detail (archive metres) ----------------------------------------------------------------------------------
KICK_H = 0.15             # the base's recessed kick: its height over the street (its depth is the outer leaf's)
JOINT_W = 0.02            # a vertical joint's face width at a facet vertex
JOINT_PROUD = 0.01        # its stand-off proud of the face
REVEAL_RECESS = 0.02      # the Glow strip's face behind the parapet's outer face
CAP_W = 0.04              # the brass cap line along the parapet top's outer arris
CAP_T = 0.01              # its stand-off proud of the top
TRIM_W = 0.05             # the brass trim flush in the deck round each opening
SHOE_H = 0.15             # the guard's shoe (the house balustrade's proportions)
SHOE_D = 0.18             # its depth across the guard
GLASS_T = 0.09            # the guard's glass
RAIL_W = 2 * GLASS_T      # its brass cap rail: twice the glass, as the house's stair guards
RAIL_H = 0.09             # the cap rail's height
EDGE_W = 0.03             # the counter top's brass inner (DJ-side) edge
TOP_OVERHANG = 0.08       # the top's lip over the cabinet's DJ face (the task strip sits under it)
CAB_KICK_H = 0.1          # the cabinet's recessed kick
CAB_KICK_RECESS = 0.05    # its depth behind the cabinet face
TASK_H = 0.02             # the task strip under the lip
TASK_SETBACK = 0.03       # its DJ-side face in from the top's inner edge
MODEL_PART_CAP = 1000     # rows.md: a model is a chunk of at most about 1,000 parts

# --- the console's gear (archive metres), inside stage.dj_console.00n's box; a along it, b toward the DJ ----------
CONSOLE_BODY_H = 0.03     # the body the units stand on
PLATTER_T = 0.015         # a player's platter
HUB_T = 0.015             # its hub on the platter
PLATTER_R = 0.16
HUB_R = 0.05
UNIT_D = 0.55             # the players' and mixer's depth across the console
PLAYER_W = 0.48           # a media player's width along the console
MIXER_W = 0.34            # the mixer's width
UNIT_GAP = 0.02           # between the mixer and each player
DETAIL_INSET = 0.02       # controls in from a unit's edges
DETAIL_T = 0.01           # faders and screens on a unit's top
FADER_W = 0.02            # a fader slot's width
PITCH_L = 0.2             # a player's pitch fader
CHANNELS = 4              # the mixer's channels (as the house's club mixer)
CHANNEL_FADER_L = 0.12    # a channel fader slot
KNOB_ROWS = 2             # knob rows per channel, beyond the faders
KNOB_R = 0.02
KNOB_H = 0.02
KNOB_GAP = 0.02           # between the faders' far ends and the first knob row, and between rows
SCREEN_W = 0.3            # a player's screen, beyond its platter
SCREEN_D = 0.1
MIX_SCREEN_D = 0.06       # the mixer's screen along its far edge
GROMMET_R = 0.03          # a cable grommet in the counter top behind each player
GROMMET_T = 0.005         # its stand-off proud of the top
GROMMET_GAP = 0.04        # between the console's far edge and the grommet

# --- the laptop and headphones beside the console: Kit.Detail's sizes (studs) and these shares of them ---------------
DESK_EDGE_CLEAR = 0.05    # archive metres: the laptop's and cups' DJ side off the counter's brass edge
# ECLIPSE's DJ to its gear, which DjgLoad's hand targets are authored from. Kit.ClubLife.Gear.WorkGap and Plan.COUNTER_Z
# are out of seoul_stadium_checks.kit_number's reach, so they stay here; the offline test holds them to gear_points'.
ECLIPSE_WORK_GAP = 0.9    # studs: Kit.ClubLife.Gear.WorkGap
ECLIPSE_COUNTER_Z = 3.6   # studs: Plan.COUNTER_Z, the gear's surface over the DJ's floor
PAD_W_SHARE = 1 / 3       # the trackpad's share of the laptop's width
CUSHION_SHARE = 1 / 3     # the ear cushion's share of the cup's thickness
RING_SHARE = 0.6          # the cup's steel ring's share of the cup's radius
RING_T_SHARE = 1 / 6      # its thickness's share of the cup's thickness
CUP_R_STEP_SHARE = 0.9    # the cup's radius's share of the cushion's
BAND_SEGMENTS = 5         # straight pieces of the headband's arc

# --- check tolerances -----------------------------------------------------------------------------------------------
Z_EPS = 1e-6              # studs: z spans meeting within this touch, not overlap
ANGLE_TOL_DEG = 1e-6      # degrees: angles this close agree
LENGTH_TOL = 1e-6         # studs: positions this close agree
SHARED_PROBE = 1e-4       # studs: a point this far outside an opening's edge lies in the opening sharing that edge
MAX_LISTED = 5            # offenders listed per failing check


# ==================================================================================================== geometry
def _geom(ctx: Any, oid: str) -> dict[str, Any]:
    return ctx.objects[oid]["geometry"]


def _plan_centre(ctx: Any) -> Point:
    c = _geom(ctx, BASE_ID)["center_xy"]
    return ctx.xy(c[0], c[1])


def _polar(ctx: Any, r: float, deg: float) -> Point:
    """The plan point at archive radius r (metres) and azimuth deg round the stage's centre."""
    c = _geom(ctx, BASE_ID)["center_xy"]
    a = math.radians(deg)
    return ctx.xy(c[0] + r * math.cos(a), c[1] + r * math.sin(a))


def _wrap(deg: float) -> float:
    """An angle in (-180, 180]."""
    a = math.fmod(deg, FULL_TURN)
    if a <= -HALF_TURN:
        a += FULL_TURN
    elif a > HALF_TURN:
        a -= FULL_TURN
    return a


def _facet_deg() -> float:
    return FULL_TURN / dims.STAGE_FACETS


class Band:
    """A band of the stage's n-gon: archive radii (vertex radii) and heights, optionally a sweep (archive degrees)."""

    def __init__(self, r0: float, r1: float, z0: float, z1: float, a0: Optional[float] = None,
                 sweep: Optional[float] = None):
        self.r0, self.r1, self.z0, self.z1, self.a0, self.sweep = r0, r1, z0, z1, a0, sweep

    def plan_sweep(self, ctx: Any) -> tuple[Optional[float], Optional[float]]:
        if self.a0 is None or self.sweep is None:
            return None, None
        a0 = ctx.yaw(self.a0)
        return a0, a0 + self.sweep


def _ring(ctx: Any, w: Any, band: Band, finish: str, meta: int, flags: str, model: int) -> list[int]:
    """The band as parts.ring's mitre-free rows."""
    cx, cy = _plan_centre(ctx)
    a0, a1 = band.plan_sweep(ctx)
    segs = parts.ring(w, cx, cy, ctx.studs(band.r0), ctx.studs(band.r1), dims.STAGE_FACETS,
                      ctx.yaw(STAGE_PHASE_DEG), ctx.z(band.z0), ctx.z(band.z1), finish=finish, meta=meta,
                      flags=flags, model=model, a0_deg=a0, a1_deg=a1)
    return [i for seg in segs for i in seg]


def _line(ctx: Any, w: Any, band: Band, finish: str, meta: int, flags: str, model: int) -> list[int]:
    """A thin band as one box per facet over the segment's inner chord: the boxes meet at the inner vertices and
    leave a hairline V at the outer ones (a joint, not a gap anyone sees)."""
    cx, cy = _plan_centre(ctx)
    a0, a1 = band.plan_sweep(ctx)
    out: list[int] = []
    for seg in geom.ring_trapezoids(cx, cy, ctx.studs(band.r0), ctx.studs(band.r1), dims.STAGE_FACETS,
                                    ctx.yaw(STAGE_PHASE_DEG), a0, a1):
        y0, y1, xl0, xr0 = seg["trap"][:4]
        z0, z1 = ctx.z(band.z0), ctx.z(band.z1)
        out.append(w.box(seg["centre"][0], seg["centre"][1], (z0 + z1) / 2, xr0 - xl0, y1 - y0, z1 - z0,
                         seg["yaw"], finish=finish, meta=meta, flags=flags, model=model))
    return out


def _vertex_joint(ctx: Any, w: Any, deg: float, r: float, outward: bool, z0: float, z1: float, meta: int,
                  model: int) -> int:
    """A joint strip at the n-gon vertex at archive azimuth deg on a face at vertex radius r: proud of a convex
    (outward) face from the vertex out; on a concave (inward) face set back so its corners touch the two facets."""
    if outward:
        inner = r
    else:
        inner = r - JOINT_W / 2 * math.tan(math.radians(_facet_deg() / 2)) - JOINT_PROUD
    x, y = _polar(ctx, inner + JOINT_PROUD / 2, deg)
    return w.box(x, y, ctx.z((z0 + z1) / 2), ctx.studs(JOINT_W), ctx.studs(JOINT_PROUD), ctx.z(z1) - ctx.z(z0),
                 ctx.yaw(deg) - QUARTER_TURN, finish=JOINT_FINISH, meta=meta, flags=DECOR, model=model)


# ==================================================================================================== the stage
def _wall_radii(ctx: Any) -> tuple[float, float, float]:
    """(inner face, leaf split, outer face): the parapet's faces, split at the reveal's inner radius."""
    p = _geom(ctx, PARAPET_ID)
    half = p["thickness_m"] / 2
    return p["centerline_radius_m"] - half, _geom(ctx, REVEAL_ID)["inner_radius_m"], p["centerline_radius_m"] + half


def _base_and_parapet(ctx: Any, w: Any, model: int) -> None:
    r_in, r_mid, r_out = _wall_radii(ctx)
    base, par, rev = _geom(ctx, BASE_ID), _geom(ctx, PARAPET_ID), _geom(ctx, REVEAL_ID)
    meta_base = w.meta(BASE_ID, GROUP, C_WALL, MODEL_STAGE)
    _ring(ctx, w, Band(r_in, r_mid, base["z_min"], par["z_max"]), STONE,
          w.meta(PARAPET_ID, GROUP, C_INNER_LEAF, MODEL_STAGE), LOCKED, model)
    _ring(ctx, w, Band(r_mid, r_out, base["z_min"] + KICK_H, rev["z_min"]), STONE, meta_base, LOCKED, model)
    _ring(ctx, w, Band(r_mid, r_out, rev["z_max"], par["z_max"]), STONE,
          w.meta(PARAPET_ID, GROUP, C_PARAPET, MODEL_STAGE), LOCKED, model)
    _line(ctx, w, Band(r_out - CAP_W, r_out, par["z_max"], par["z_max"] + CAP_T), BRASS,
          w.meta(PARAPET_ID, GROUP, C_CAP, MODEL_STAGE), DECOR, model)
    meta_joint = w.meta(BASE_ID, GROUP, C_JOINT, MODEL_STAGE)
    for k in range(dims.STAGE_FACETS):
        _vertex_joint(ctx, w, STAGE_PHASE_DEG + k * _facet_deg(), r_out, True, base["z_min"] + KICK_H,
                      rev["z_min"], meta_joint, model)


def _ccw(poly: Sequence[Point]) -> list[Point]:
    """The convex polygon, CCW (clipping it by itself orders it so)."""
    return geom.clip_convex(poly, poly)


def _offset(poly: Sequence[Point], d: float) -> list[Point]:
    """A convex polygon grown by d on every side: each side moved out d, the corners where the moved sides meet."""
    p = _ccw(poly)
    n = len(p)
    lines = []
    for i in range(n):
        a, b = p[i], p[(i + 1) % n]
        ln = math.dist(a, b)
        nx, ny = (b[1] - a[1]) / ln, -(b[0] - a[0]) / ln  # a CCW polygon's outward normal
        lines.append(((a[0] + nx * d, a[1] + ny * d), (b[0] - a[0], b[1] - a[1])))
    out: list[Point] = []
    for i in range(n):
        (p0, d0), (p1, d1) = lines[i - 1], lines[i]
        den = d0[0] * d1[1] - d0[1] * d1[0]
        t = ((p1[0] - p0[0]) * d1[1] - (p1[1] - p0[1]) * d1[0]) / den
        out.append((p0[0] + t * d0[0], p0[1] + t * d0[1]))
    return out


def _touches(a: Sequence[Point], b: Sequence[Point]) -> bool:
    clip = geom.clip_convex(a, b)
    return len(clip) >= geom.MIN_POLYGON_SIDES and geom.polygon_area(clip) > geom.AREA_EPS


def _deck(ctx: Any, w: Any, model: int, openings: list[list[Point]]) -> None:
    """The deck slab with every opening's trim cut out, and the trims flush round the openings: the band TRIM_W
    round their union, each opening taking the band round it that no earlier one took."""
    cx, cy = _plan_centre(ctx)
    outer = geom.regular_polygon(cx, cy, ctx.studs(dims.PARAPET_INNER_R), dims.STAGE_FACETS,
                                 ctx.yaw(STAGE_PHASE_DEG))
    grown = [_offset(p, ctx.studs(TRIM_W)) for p in openings]
    z0, z1 = ctx.z(dims.DECK_BOTTOM), ctx.z(dims.STAGE_TOP)
    pieces = [p for t in geom.strip_fill(outer, holes=grown) for p in geom.trapezoid_pieces(t)]
    parts.slab(w, pieces, z0, z1, finish=DECK, meta=w.meta(BASE_ID, GROUP, C_DECK, MODEL_STAGE), flags=LOCKED,
               model=model)
    for k, band in enumerate(grown):
        holes = [o for o in openings if _touches(band, o)] + [g for g in grown[:k] if _touches(band, g)]
        trim = [p for t in geom.strip_fill(band, holes=holes) for p in geom.trapezoid_pieces(t)]
        if len(trim) > 0:
            parts.slab(w, trim, z0, z1, finish=BRASS, meta=w.meta(TRIM_ID, GROUP, C_TRIM, MODEL_STAGE), flags=LOCKED,
                       model=model)


def _rectangle(poly: Sequence[Point]) -> list[Point]:
    """A stair opening's piece, CCW; a ValueError unless it is a rectangle."""
    p = _ccw(poly)
    if len(p) != RECT_CORNERS:
        raise ValueError("seoul_stadium_stage: the stair opening must be a rectangle, got %d corners" % len(p))
    for i in range(RECT_CORNERS):
        u, v = _unit(p[i], p[(i + 1) % RECT_CORNERS]), _unit(p[(i + 1) % RECT_CORNERS], p[(i + 2) % RECT_CORNERS])
        if abs(u[0] * v[0] + u[1] * v[1]) > LENGTH_TOL:
            raise ValueError("seoul_stadium_stage: the stair opening is not a rectangle at corner %d" % i)
    return p


def _unit(a: Point, b: Point) -> Point:
    ln = math.dist(a, b)
    return ((b[0] - a[0]) / ln, (b[1] - a[1]) / ln)


# ---------------------------------------------------------------------------------------------------- the outline
class Run(NamedTuple):
    """A stretch of the openings' outline, the openings on its left (CCW): from a to b."""
    a: Point
    b: Point


class Joint(NamedTuple):
    """A guard run's end: the outline's turn there (+1 convex, -1 reflex, 0 straight on) and, where it meets the next
    guard run, whether it runs through the corner (the other stops at its face)."""
    turn: int
    joint: bool
    through: bool


class GuardRun(NamedTuple):
    a: Point
    b: Point
    start: Joint
    end: Joint


def _covered(a: Point, b: Point, poly: Sequence[Point]) -> Optional[tuple[float, float]]:
    """The span (t0, t1) of the edge a to b (t along it, 0 to 1) whose points just outside it (SHARED_PROBE) lie in
    the convex CCW polygon: the part of the edge it shares with that polygon, or None."""
    d = (b[0] - a[0], b[1] - a[1])
    n = _unit((0.0, 0.0), (d[1], -d[0]))
    p0 = (a[0] + n[0] * SHARED_PROBE, a[1] + n[1] * SHARED_PROBE)
    t0, t1 = 0.0, 1.0
    for i in range(len(poly)):
        q, r = poly[i], poly[(i + 1) % len(poly)]
        f0 = (r[0] - q[0]) * (p0[1] - q[1]) - (r[1] - q[1]) * (p0[0] - q[0])   # >= 0 inside, at t = 0
        fd = (r[0] - q[0]) * d[1] - (r[1] - q[1]) * d[0]                       # its rate along t
        if fd == 0.0:
            if f0 < 0:
                return None
        elif fd > 0:
            t0 = max(t0, -f0 / fd)
        else:
            t1 = min(t1, -f0 / fd)
    return (t0, t1) if (t1 - t0) * math.hypot(*d) > LENGTH_TOL else None


def _exposed(openings: list[list[Point]], k: int) -> list[Run]:
    """Opening k's edges less the stretches it shares with another opening."""
    poly, out = openings[k], []
    for i in range(len(poly)):
        a, b = poly[i], poly[(i + 1) % len(poly)]
        spans = sorted(c for j, o in enumerate(openings) if j != k for c in [_covered(a, b, o)] if c is not None)
        t = 0.0
        for s0, s1 in spans + [(1.0, 1.0)]:
            if (s0 - t) * math.dist(a, b) > LENGTH_TOL:
                out.append(Run(_lerp(a, b, t), _lerp(a, b, s0)))
            t = max(t, s1)
    return out


def _lerp(a: Point, b: Point, t: float) -> Point:
    return (a[0] + t * (b[0] - a[0]), a[1] + t * (b[1] - a[1]))


def _turn(r: Run, s: Run) -> int:
    """The outline's turn from run r into run s: +1 left (convex), -1 right (reflex), 0 straight on; a ValueError at
    any other angle (the guard's corners are square)."""
    u, v = _unit(r.a, r.b), _unit(s.a, s.b)
    cross, dot = u[0] * v[1] - u[1] * v[0], u[0] * v[0] + u[1] * v[1]
    if abs(cross) <= LENGTH_TOL and dot > 0:
        return 0
    if abs(dot) > LENGTH_TOL:
        raise ValueError("seoul_stadium_stage: the openings' outline turns %.2f degrees at %s; the guard takes square "
                         "corners only" % (math.degrees(math.atan2(cross, dot)), (s.a,)))
    return 1 if cross > 0 else -1


def _merged(loop: list[Run]) -> list[Run]:
    """The loop with each straight run joined into one."""
    out: list[Run] = []
    for r in loop:
        if len(out) > 0 and _turn(out[-1], r) == 0:
            out[-1] = Run(out[-1].a, r.b)
        else:
            out.append(r)
    if len(out) > 1 and _turn(out[-1], out[0]) == 0:
        out[0] = Run(out[-1].a, out[0].b)
        out.pop()
    return out


def _loops(openings: list[list[Point]]) -> list[list[Run]]:
    """The union of the openings' outline as closed CCW loops of runs."""
    left = [r for k in range(len(openings)) for r in _exposed(openings, k)]
    loops = []
    while len(left) > 0:
        loop = [left.pop(0)]
        while math.dist(loop[-1].b, loop[0].a) > LENGTH_TOL:
            nxt = [i for i, r in enumerate(left) if math.dist(r.a, loop[-1].b) <= LENGTH_TOL]
            if len(nxt) != 1:
                raise ValueError("seoul_stadium_stage: the openings' outline does not close at %s" % (loop[-1].b,))
            loop.append(left.pop(nxt[0]))
        loops.append(_merged(loop))
    return loops


def _chain(loop: list[Run], first: int, count: int) -> list[GuardRun]:
    """The guard runs over loop[first:first + count] (cyclic), unguarded runs either side: at each corner between two
    the odd-numbered run runs through; each end stops at the trim of the unguarded run beyond it."""
    n = len(loop)
    runs = [loop[(first + i) % n] for i in range(count)]
    before, after = loop[(first - 1) % n], loop[(first + count) % n]
    turns = [_turn(before, runs[0])] + [_turn(r, s) for r, s in zip(runs, runs[1:])] + [_turn(runs[-1], after)]
    out = []
    for i, r in enumerate(runs):
        start = Joint(turns[i], i > 0, i % 2 == 1)
        end = Joint(turns[i + 1], i < count - 1, i % 2 == 1)
        out.append(GuardRun(r.a, r.b, start, end))
    return out


def _guard_runs(ctx: Any, openings: list[list[Point]], step: Point) -> tuple[list[GuardRun], Run]:
    """The guard's runs: the stair opening's outline but the open side, the one piece's edge the step-off stands on
    (the rest of a straight stretch running on past it is guarded); and that open run."""
    open_run = _open_run(ctx, openings, step)
    out: list[GuardRun] = []
    for loop in _loops(openings):
        cut = _with_open_run(loop, open_run)
        guarded = [r != open_run for r in cut]
        if all(guarded):
            raise ValueError("seoul_stadium_stage: a loop of the stair opening's outline has no step-off side")
        out += _chains(cut, guarded)
    return out, open_run


def _open_run(ctx: Any, openings: list[list[Point]], step: Point) -> Run:
    """The exposed edge of a piece nearest the step-off."""
    edges = [r for k in range(len(openings)) for r in _exposed(openings, k)]
    return edges[facade.step_edge(ctx, [(r.a, r.b) for r in edges], step)]


def _with_open_run(loop: list[Run], open_run: Run) -> list[Run]:
    """The loop with the merged run holding open_run cut into what comes before it, open_run, and what follows it."""
    out: list[Run] = []
    for r in loop:
        if _covers(r, open_run):
            out += [q for q in (Run(r.a, open_run.a), open_run, Run(open_run.b, r.b)) if math.dist(q.a, q.b) > LENGTH_TOL]
        else:
            out.append(r)
    return out


def _covers(r: Run, inner: Run) -> bool:
    """Whether the straight run r holds the stretch inner, running the same way."""
    u = _unit(r.a, r.b)
    t0 = (inner.a[0] - r.a[0]) * u[0] + (inner.a[1] - r.a[1]) * u[1]
    t1 = (inner.b[0] - r.a[0]) * u[0] + (inner.b[1] - r.a[1]) * u[1]
    off = abs((inner.a[0] - r.a[0]) * u[1] - (inner.a[1] - r.a[1]) * u[0])
    return off <= LENGTH_TOL and -LENGTH_TOL <= t0 < t1 <= math.dist(r.a, r.b) + LENGTH_TOL


def _chains(loop: list[Run], guarded: list[bool]) -> list[GuardRun]:
    """Every maximal stretch of guarded runs round the loop (it has an unguarded one), as guard runs."""
    n, base, k = len(loop), guarded.index(False), 1
    out: list[GuardRun] = []
    while k <= n:
        first, count = (base + k) % n, 0
        while guarded[(first + count) % n]:
            count += 1
        if count > 0:
            out += _chain(loop, first, count)
        k += count + 1
    return out


def _extension(j: Joint, c: float, trim: float, width: float) -> float:
    """How far a guard course of `width` runs past its run's end (studs): at a corner to the other run's guard line
    (c out), on through it or stopping at its face; at an end to the trim's edge (trim out) of the run beyond."""
    if j.joint:
        return j.turn * c + (width / 2 if j.through else -width / 2)
    return j.turn * trim


def _guard_course(ctx: Any, w: Any, runs: list[GuardRun], width: float, z0: float, z1: float, finish: str,
                  meta: int, flags: str, model: int) -> None:
    """One course of the guard: a box per run on the guard's line (a shoe's depth out from the trim)."""
    c, trim = ctx.studs(TRIM_W + SHOE_D / 2), ctx.studs(TRIM_W)
    zc, zh = ctx.z((z0 + z1) / 2), ctx.z(z1) - ctx.z(z0)
    for g in runs:
        u = _unit(g.a, g.b)
        n = (u[1], -u[0])   # outward: the openings are on the run's left
        e0, e1 = _extension(g.start, c, trim, width), _extension(g.end, c, trim, width)
        p0 = (g.a[0] + c * n[0] - e0 * u[0], g.a[1] + c * n[1] - e0 * u[1])
        p1 = (g.b[0] + c * n[0] + e1 * u[0], g.b[1] + c * n[1] + e1 * u[1])
        w.box((p0[0] + p1[0]) / 2, (p0[1] + p1[1]) / 2, zc, math.dist(p0, p1), width, zh,
              math.degrees(math.atan2(u[1], u[0])), finish=finish, meta=meta, flags=flags, model=model)


def _guard_h(ctx: Any) -> float:
    """The guard's height over the deck: the parapet's own (stage.parapet.001), the deck's one guard height."""
    p = _geom(ctx, PARAPET_ID)
    return p["z_max"] - p["z_min"]


def _guard(ctx: Any, w: Any, model: int, runs: list[GuardRun]) -> None:
    deck = dims.STAGE_TOP
    top = deck + _guard_h(ctx)
    _guard_course(ctx, w, runs, ctx.studs(SHOE_D), deck, deck + SHOE_H, STONE,
                  w.meta(GUARD_ID, GROUP, C_SHOE, MODEL_STAGE), "", model)
    _guard_course(ctx, w, runs, ctx.studs(GLASS_T), deck + SHOE_H, top - RAIL_H, GLASS,
                  w.meta(GUARD_ID, GROUP, C_GLASS, MODEL_STAGE), GLASS_FLAGS, model)
    _guard_course(ctx, w, runs, ctx.studs(RAIL_W), top - RAIL_H, top, BRASS,
                  w.meta(GUARD_ID, GROUP, C_RAIL, MODEL_STAGE), "", model)


def _deck_openings(openings: dict[str, Any]) -> list[list[Point]]:
    """The stair opening's pieces (each a CCW rectangle)."""
    deck = openings[OPENINGS_KEY]
    if len(deck) == 0:
        raise ValueError("seoul_stadium_stage: openings['%s'] needs the stair opening" % OPENINGS_KEY)
    return [_rectangle(p) for p in deck]


def _step_point(openings: dict[str, Any]) -> Point:
    """Where people step off onto the stair: s5's step-off; a ValueError when the openings carry none."""
    steps = openings.get(facade.OPEN_DECK_STEPS)
    if steps is None:
        raise ValueError("seoul_stadium_stage: openings['%s'] is absent: the stair opening needs s5's step-off"
                         % facade.OPEN_DECK_STEPS)
    if len(steps) != 1:
        raise ValueError("seoul_stadium_stage: openings['%s'] needs the spiral's one step-off, got %d"
                         % (facade.OPEN_DECK_STEPS, len(steps)))
    return (steps[0].x, steps[0].y)




# ==================================================================================================== the stations
def _stations(ctx: Any) -> list[tuple[int, dict[str, Any], dict[str, Any]]]:
    """(station, counter object, console object) in station order."""
    consoles = {o["metadata"][META_STATION]: o for o in ctx.role(ROLE_CONSOLE)}
    out = [(o["metadata"][META_STATION], o, consoles[o["metadata"][META_STATION]]) for o in ctx.role(ROLE_COUNTER)]
    return sorted(out, key=lambda s: s[0])


def _station_deg(ctx: Any) -> float:
    """One station's share of the turn (36 degrees for the archive's ten)."""
    return FULL_TURN / len(ctx.role(ROLE_COUNTER))


def unlocked_models(record: dict[str, Any]) -> list[int]:
    """The Models indices of every station's UNLOCKED_MODELS, from build's record."""
    return [record["models"][name % s["station"]] for s in record["stations"] for name in UNLOCKED_MODELS]


def _reveal(ctx: Any, w: Any, n: int, facing: float) -> int:
    model = w.model(MODEL_REVEAL % n, attrs={ATTR_STATION: n})
    _, r_mid, r_out = _wall_radii(ctx)
    g = _geom(ctx, REVEAL_ID)
    step = _station_deg(ctx)
    _ring(ctx, w, Band(r_mid, r_out - REVEAL_RECESS, g["z_min"], g["z_max"], facing - step / 2, step), GLOW,
          w.meta(REVEAL_ID, GROUP, C_REVEAL, MODEL_REVEAL % n), GLOW_FLAGS, model)
    return model


def _front_facet(ctx: Any, band: Band, counter: dict[str, Any]) -> int:
    """The band's facet (its index in ring order) just counter-clockwise of the station's centre, a facet vertex."""
    cx, cy = _plan_centre(ctx)
    a0, a1 = band.plan_sweep(ctx)
    facing = ctx.yaw(counter["metadata"][META_FACING])
    segs = geom.ring_trapezoids(cx, cy, ctx.studs(band.r0), ctx.studs(band.r1), dims.STAGE_FACETS,
                                ctx.yaw(STAGE_PHASE_DEG), a0, a1)
    return min(range(len(segs)), key=lambda k: _wrap(segs[k]["mid"] - facing) % FULL_TURN)


def _counter_body(ctx: Any, w: Any, n: int, counter: dict[str, Any], model: int) -> None:
    """The counter: its top (a brass inner edge), its cabinet and recessed kick, the task strip under the top's lip
    and a panel joint on the cabinet's DJ face at the station's centre."""
    g = _geom(ctx, counter["id"])
    a0, sweep = g["start_deg"], g["sweep_deg"]
    r0, r1, top0, top1 = g["inner_radius_m"], g["outer_radius_m"], g["z_min"], g["z_max"]
    deck = dims.STAGE_TOP
    cab = r0 + TOP_OVERHANG

    def meta(component: str) -> int:
        return w.meta(counter["id"], GROUP, component, MODEL_COUNTER % n)

    _ring(ctx, w, Band(r0 + EDGE_W, r1, top0, top1, a0, sweep), BRONZE, meta(C_TOP), "", model)
    _line(ctx, w, Band(r0, r0 + EDGE_W, top0, top1, a0, sweep), BRASS, meta(C_EDGE), "", model)
    cabinet = Band(cab, r1, deck + CAB_KICK_H, top0, a0, sweep)
    pieces = _ring(ctx, w, cabinet, BRONZE, meta(C_CABINET), "", model)
    w.light(pieces[_front_facet(ctx, cabinet, counter) * SEGMENT_ROWS], rows.LIGHT_KIT + DJ_FRONT, FACE_DJ, 0, 0, 0, "")
    _ring(ctx, w, Band(cab + CAB_KICK_RECESS, r1, deck, deck + CAB_KICK_H, a0, sweep), BRONZE, meta(C_CAB_KICK),
          "", model)
    for part in _line(ctx, w, Band(r0 + TASK_SETBACK, cab, top0 - TASK_H, top0, a0, sweep), GLOW, meta(C_TASK),
                      GLOW_FLAGS, model):
        w.name(part, TASK_LIGHT % n)
    _vertex_joint(ctx, w, counter["metadata"][META_FACING], cab, False, deck + CAB_KICK_H, top0 - TASK_H,
                  meta(C_JOINT), model)


Piece = tuple[str, str, float, float, float, float, float, float, str, str]


def gear_layout(console_h: float) -> list[Piece]:
    """The gear on a console `console_h` high (archive metres), in its frame: (component, shape, a, b, z0, z1, la,
    lb, finish, flags), a along the console, b toward the DJ, z up from the console's foot (the counter top); a
    "cyl" stands upright, la its diameter. The units stand on the body; the hubs' tops meet the console's top."""
    unit0 = CONSOLE_BODY_H
    unit1 = console_h - PLATTER_T - HUB_T
    box, cyl = rows.SHAPE_BOX, rows.SHAPE_CYL
    out: list[Piece] = [("mixer", box, 0, 0, unit0, unit1, MIXER_W, UNIT_D, GEAR, DECOR)]
    fader_b = UNIT_D / 2 - DETAIL_INSET - CHANNEL_FADER_L / 2
    span = MIXER_W - 2 * DETAIL_INSET
    for k in range(CHANNELS):
        a = -span / 2 + (k + 1 / 2) * span / CHANNELS
        out.append(("channel_fader", box, a, fader_b, unit1, unit1 + DETAIL_T, FADER_W, CHANNEL_FADER_L,
                    GEAR_FADER, DECOR))
        for r in range(KNOB_ROWS):
            b = fader_b - CHANNEL_FADER_L / 2 - (r + 1) * KNOB_GAP - (2 * r + 1) * KNOB_R
            out.append(("knob", cyl, a, b, unit1, unit1 + KNOB_H, 2 * KNOB_R, 2 * KNOB_R, GEAR_STEEL, DECOR))
    sb = -(UNIT_D / 2 - DETAIL_INSET - MIX_SCREEN_D / 2)
    out.append(("mixer_screen", box, 0, sb, unit1, unit1 + DETAIL_T, span, MIX_SCREEN_D, GEAR_SCREEN, DECOR))
    for side in (-1, 1):
        out.extend(_player(side * (MIXER_W / 2 + UNIT_GAP + PLAYER_W / 2), side, unit0, unit1))
    return out


def _player(a: float, side: int, unit0: float, unit1: float) -> list[Piece]:
    """A media player at a: its body, platter and hub toward the DJ, its screen beyond, its pitch fader outboard."""
    box, cyl = rows.SHAPE_BOX, rows.SHAPE_CYL
    pb = UNIT_D / 2 - DETAIL_INSET - PLATTER_R
    sb = -(UNIT_D / 2 - DETAIL_INSET - SCREEN_D / 2)
    fa = a + side * (PLAYER_W / 2 - DETAIL_INSET - FADER_W / 2)
    hub0 = unit1 + PLATTER_T
    return [
        ("player", box, a, 0, unit0, unit1, PLAYER_W, UNIT_D, GEAR, DECOR),
        ("platter", cyl, a, pb, unit1, hub0, 2 * PLATTER_R, 2 * PLATTER_R, GEAR_STEEL, DECOR),
        ("hub", cyl, a, pb, hub0, hub0 + HUB_T, 2 * HUB_R, 2 * HUB_R, GEAR, DECOR),
        ("player_screen", box, a, sb, unit1, unit1 + DETAIL_T, SCREEN_W, SCREEN_D, GEAR_SCREEN, DECOR),
        ("pitch_fader", box, fa, pb, unit1, unit1 + DETAIL_T, FADER_W, PITCH_L, GEAR_FADER, DECOR),
    ]


def _grommets(console_d: float) -> list[Piece]:
    """A cable grommet in the counter top behind each player, beyond the console's far edge."""
    b = -(console_d / 2 + GROMMET_GAP + GROMMET_R)
    a = MIXER_W / 2 + UNIT_GAP + PLAYER_W / 2
    return [(C_GROMMET, rows.SHAPE_CYL, side * a, b, 0, GROMMET_T, 2 * GROMMET_R, 2 * GROMMET_R, GEAR_CABLE, DECOR)
            for side in (-1, 1)]


class DeskPiece(NamedTuple):
    """A part of the laptop or headphones in the console's frame, in studs: a along the console, b toward the DJ, z its
    centre over the counter top; la, lb, lz its size; turn degrees about the vertical from the console's yaw, roll
    degrees about its length. A "cyl" stands upright, la its diameter."""

    component: str
    shape: str
    a: float
    b: float
    z: float
    la: float
    lb: float
    lz: float
    finish: str
    turn: float = 0.0
    roll: float = 0.0


def _row_offset() -> float:
    """Studs along the gear's row from its centre to the end of ECLIPSE's player (Build/Club's gearLayout), plus the
    gap beyond it: where its laptop and headphones begin."""
    d = sc.kit_detail
    return d("MIXER_W") / 2 + d("DECK_GAP") + d("CDJ_W") + d("LAPTOP_GAP")


class DeskFrame(NamedTuple):
    """Where the desk gear goes round a console, in studs: near_b from the console's centre toward the DJ to
    DESK_EDGE_CLEAR past the counter's brass edge on the console's line; top_over_deck the counter top over the DJ's
    floor; radial the console's centre from the stage's centre; edge_r the radius near_b stands on."""

    near_b: float
    top_over_deck: float
    radial: float
    edge_r: float


def trackpad_from_dj() -> tuple[float, float, float]:
    """ECLIPSE's trackpad from its DJ, studs: to the right, ahead, and its base's top over the DJ's floor
    (Build/Club's Laptop_Pad at Kit.ClubLife.B2B.Deck)."""
    d = sc.kit_detail
    ahead = ECLIPSE_WORK_GAP + d("EQUIP_INSET") + d("DECK_D") / 2 - d("LAPTOP_D") / 4
    return _row_offset() + d("LAPTOP_W") / 2, ahead, ECLIPSE_COUNTER_Z + d("LAPTOP_STAND_H") + 2 * d("LAPTOP_T")


def _laptop_near(edge_r: float) -> float:
    """Studs along a console's line from the stage's centre to the laptop's DJ side: its corner nearest the console
    (the row's nearest to the centre for its depth) on the radius edge_r."""
    right = trackpad_from_dj()[0]
    return math.sqrt(edge_r ** 2 - (right - sc.kit_detail("LAPTOP_W") / 2) ** 2)


def _desk_edge_r(ctx: Any, counter: dict[str, Any]) -> float:
    """The radius, studs, DESK_EDGE_CLEAR past the counter's brass edge."""
    return ctx.studs(_geom(ctx, counter["id"])["inner_radius_m"] + EDGE_W + DESK_EDGE_CLEAR)


def dj_stand_r(ctx: Any) -> float:
    """The radius, plan studs, a DJ stands at: the trackpad's radius on the counter less ECLIPSE's reach to it."""
    near = _laptop_near(_desk_edge_r(ctx, ctx.role(ROLE_COUNTER)[0]))
    return near + sc.kit_detail("LAPTOP_D") / 4 - trackpad_from_dj()[1]


def _laptop(frame: DeskFrame) -> list[DeskPiece]:
    """The laptop on the DJ's right (a < 0), its DJ side on _laptop_near and its trackpad trackpad_from_dj's distance
    along the row: a stand of two legs and a top, the base with its keys and trackpad, the lid hinged on the far edge and open LAPTOP_OPEN, its screen toward the DJ. Each part is inset from the one it
    stands on, so no two share a face plane; the lid clears the base by COPLANAR_SET."""
    d = sc.kit_detail
    lw, ld, lt, seam = d("LAPTOP_W"), d("LAPTOP_D"), d("LAPTOP_T"), d("SEAM_W")
    leg, line, plate = d("HANDLE_H"), d("CLUB_LINE"), d("COPLANAR_SET")
    right, _, height = trackpad_from_dj()
    a, b = -right, frame.radial - _laptop_near(frame.edge_r) - ld / 2
    top = height - frame.top_over_deck
    sh = top - 2 * lt
    leg_a = lw / 2 - 2 * seam - leg / 2
    box = rows.SHAPE_BOX
    out = [DeskPiece(C_STAND_LEG, box, a + s * leg_a, b, sh / 2, leg, ld - 4 * seam, sh, GEAR_FADER) for s in (-1, 1)]
    out.append(DeskPiece(C_STAND_TOP, box, a, b, sh + lt / 2, lw - 2 * seam, ld - 2 * seam, lt, GEAR_FADER))
    out.append(DeskPiece(C_LAPTOP, box, a, b, sh + 3 * lt / 2, lw, ld, lt, GEAR_STEEL))
    half = ld / 2 - 2 * seam
    out.append(DeskPiece(C_LAPTOP_KEYS, box, a, b - ld / 4, top + plate / 2, lw - 2 * seam, half, plate, GEAR))
    out.append(DeskPiece(C_LAPTOP_PAD, box, a, b + ld / 4, top + plate / 2, lw * PAD_W_SHARE, half, plate, GEAR_FADER))
    deg = d("LAPTOP_OPEN")
    co, si = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    hinge_z = top + abs(co) * lt / 2 + plate
    lid_b, lid_z = b - ld / 2 + co * ld / 2, hinge_z + si * ld / 2
    out.append(DeskPiece(C_LAPTOP_LID, box, a, lid_b, lid_z, lw, ld, lt, GEAR_STEEL, roll=deg))
    off = lt / 2 + line / 2
    out.append(DeskPiece(C_LAPTOP_SCREEN, box, a, lid_b + si * off, lid_z - co * off, lw - 2 * seam, ld - 2 * seam, line,
                         GEAR_SCREEN, roll=deg))
    return out


def _band(pa: float, cup_b: float, cup_r: float, ring_r: float, tall: float) -> list[DeskPiece]:
    """The headband lying between the cups, an arc of ring_r round (pa, cup_b) on the console's side of them, straight
    pieces whose inner corners meet, starting clear of each cup's bounding square."""
    width = tall / 2
    inner = ring_r - width / 2
    start = math.asin(cup_r / inner)
    step = (math.pi - 2 * start) / BAND_SEGMENTS
    out = []
    for k in range(BAND_SEGMENTS):
        t0, t1 = start + k * step, start + (k + 1) * step
        p0 = (pa + inner * math.cos(t0), cup_b - inner * math.sin(t0))
        p1 = (pa + inner * math.cos(t1), cup_b - inner * math.sin(t1))
        tm = (t0 + t1) / 2
        ca, cb = (p0[0] + p1[0]) / 2 + width / 2 * math.cos(tm), (p0[1] + p1[1]) / 2 - width / 2 * math.sin(tm)
        turn = math.degrees(math.atan2(p1[1] - p0[1], p1[0] - p0[0]))
        out.append(DeskPiece(C_BAND, rows.SHAPE_BOX, ca, cb, tall / 2, math.dist(p0, p1), width, tall, GEAR, turn))
    return out


def _phones(near_b: float) -> list[DeskPiece]:
    """The headphones lying on the DJ's left (a > 0), their DJ side at near_b: two cups, each a cushion, a shell and a
    steel ring, and the band."""
    d = sc.kit_detail
    ring_r, cup_r, ct, tall = d("PHONES_R"), d("PHONES_CUP_R"), d("PHONES_CUP_T"), d("HANDLE_H")
    pa, cup_b = _row_offset() + ring_r, near_b - cup_r
    cyl = rows.SHAPE_CYL
    cushion_t, ring_t = ct * CUSHION_SHARE, ct * RING_T_SHARE
    shell_t = ct - cushion_t
    dia, shell_dia, ring_dia = 2 * cup_r, 2 * cup_r * CUP_R_STEP_SHARE, 2 * cup_r * RING_SHARE
    out = []
    for s in (-1, 1):
        a = pa + s * ring_r
        out.append(DeskPiece(C_CUSHION, cyl, a, cup_b, cushion_t / 2, dia, dia, cushion_t, GEAR_CUSHION))
        out.append(DeskPiece(C_EAR_CUP, cyl, a, cup_b, cushion_t + shell_t / 2, shell_dia, shell_dia, shell_t, GEAR))
        out.append(DeskPiece(C_CUP_RING, cyl, a, cup_b, ct + ring_t / 2, ring_dia, ring_dia, ring_t, GEAR_STEEL))
    return out + _band(pa, cup_b, cup_r, ring_r, tall)


def desk_layout(frame: DeskFrame) -> list[DeskPiece]:
    """The laptop and headphones in the console's frame (DeskPiece)."""
    return _laptop(frame) + _phones(frame.near_b)


def _desk_frame(ctx: Any, counter: dict[str, Any], console: dict[str, Any]) -> DeskFrame:
    """A station's DeskFrame."""
    g, cg = _geom(ctx, counter["id"]), _geom(ctx, console["id"])
    radial = math.dist(g["center_xy"], cg["center"][:2])
    edge_r = _desk_edge_r(ctx, counter)
    return DeskFrame(ctx.studs(radial) - edge_r, ctx.z(g["z_max"]) - ctx.z(dims.STAGE_TOP), ctx.studs(radial), edge_r)


def _console(ctx: Any, w: Any, n: int, counter: dict[str, Any], console: dict[str, Any],
             model: int) -> tuple[float, float, float]:
    """The console's body (the archive box's plan, CONSOLE_BODY_H high on the counter top), its gear, the grommets and
    the laptop and headphones beside it. Returns the console's plan centre and its top."""
    (x, y, _), (sx, sy, _), yaw = ctx.box(console)
    g = _geom(ctx, console["id"])
    h, d = g["size"][2], g["size"][1]
    foot = g["center"][2] - h / 2
    u = (math.cos(math.radians(yaw)), math.sin(math.radians(yaw)))
    v = (-u[1], u[0])  # toward the DJ (checks: the console's local +y faces the stage's centre)
    w.box(x, y, ctx.z(foot + CONSOLE_BODY_H / 2), sx, sy, ctx.z(foot + CONSOLE_BODY_H) - ctx.z(foot), yaw,
          finish=GEAR, meta=w.meta(console["id"], GROUP, C_CONSOLE, MODEL_COUNTER % n), flags=DECOR, model=model)
    for comp, shape, a, b, z0, z1, la, lb, finish, flags in gear_layout(h) + _grommets(d):
        px = x + ctx.studs(a) * u[0] + ctx.studs(b) * v[0]
        py = y + ctx.studs(a) * u[1] + ctx.studs(b) * v[1]
        pz, ph = ctx.z(foot + (z0 + z1) / 2), ctx.z(foot + z1) - ctx.z(foot + z0)
        meta = w.meta(console["id"], GROUP, comp, MODEL_COUNTER % n)
        if shape == rows.SHAPE_CYL:
            w.cyl(px, py, pz, ph, ctx.studs(la), ctx.studs(lb), yaw, QUARTER_TURN, finish=finish, meta=meta,
                  flags=flags, model=model)
        else:
            w.box(px, py, pz, ctx.studs(la), ctx.studs(lb), ph, yaw, finish=finish, meta=meta, flags=flags,
                  model=model)
    for p in desk_layout(_desk_frame(ctx, counter, console)):
        px = x + p.a * u[0] + p.b * v[0]
        py = y + p.a * u[1] + p.b * v[1]
        meta = w.meta(console["id"], GROUP, p.component, MODEL_COUNTER % n)
        if p.shape == rows.SHAPE_CYL:
            w.cyl(px, py, ctx.z(foot) + p.z, p.lz, p.la, p.lb, yaw, QUARTER_TURN, finish=p.finish, meta=meta, flags=DECOR,
                  model=model)
        else:
            w.box(px, py, ctx.z(foot) + p.z, p.la, p.lb, p.lz, yaw + p.turn, 0.0, p.roll, finish=p.finish, meta=meta,
                  flags=DECOR, model=model)
    return x, y, ctx.z(foot + h)


# ==================================================================================================== build
def _build(ctx: Any, w: Any, deck: list[list[Point]], step: Point) -> dict[str, Any]:
    stage = w.model(MODEL_STAGE)
    _base_and_parapet(ctx, w, stage)
    _deck(ctx, w, stage, deck)
    runs, open_run = _guard_runs(ctx, deck, step)
    _guard(ctx, w, stage, runs)
    models = {MODEL_STAGE: stage}
    stations = []
    for n, counter, console in _stations(ctx):
        facing = counter["metadata"][META_FACING]
        reveal = _reveal(ctx, w, n, facing)
        model = w.model(MODEL_COUNTER % n, attrs={ATTR_STATION: n, ATTR_FACING_YAW: ctx.yaw(facing)})
        _counter_body(ctx, w, n, counter, model)
        cx, cy, cz = _console(ctx, w, n, counter, console, model)
        models[MODEL_REVEAL % n], models[MODEL_COUNTER % n] = reveal, model
        stations.append({"station": n, "counter": MODEL_COUNTER % n, "reveal": MODEL_REVEAL % n,
                         "facingYaw": ctx.yaw(facing), "console": (cx, cy, cz)})
    u = _unit(open_run.a, open_run.b)
    return {"models": models, "stations": stations,
            "openings": {"stair": deck, "stepOff": step,
                         "stepOffYaw": math.degrees(math.atan2(-u[0], u[1]))}}


def build(ctx: Any, w: Any, openings: dict[str, Any]) -> dict[str, Any]:
    deck = _deck_openings(openings)
    return {RECORD_KEY: _build(ctx, w, deck, _step_point(openings))}


# ==================================================================================================== checks
class Recorder:
    """A writer stand-in for checks: forwards to a fresh writer and keeps, per part, its model's name, attributes,
    Meta's source id and component, shape and corners (the writer's own composition)."""

    def __init__(self, w: Any):
        self.w = w
        self.model_names: dict[int, str] = {}
        self.model_attrs: dict[str, dict[str, Any]] = {}
        self.metas: dict[int, tuple[str, str]] = {}
        self.parts: list[dict[str, Any]] = []
        self.names: dict[int, str] = {}
        self.lights: list[dict[str, Any]] = []

    def model(self, name: str, **kw: Any) -> int:
        i = self.w.model(name, **kw)
        self.model_names[i] = name
        self.model_attrs[name] = dict(kw.get("attrs") or {})
        return i

    def meta(self, source_id: str, group: str, component: str, placement: str) -> int:
        i = self.w.meta(source_id, group, component, placement)
        self.metas[i] = (source_id, component)
        return i

    def name(self, part: int, name: str) -> int:
        self.names[part] = name
        return self.w.name(part, name)

    def light(self, part: int, cls: str, face: str, *a: Any, **kw: Any) -> int:
        self.lights.append({"part": part, "class": cls, "face": face})
        return self.w.light(part, cls, face, *a, **kw)

    def _keep(self, shape: str, i: int, kw: dict[str, Any]) -> int:
        source, component = self.metas[kw["meta"]]
        self.parts.append({"index": i, "shape": shape, "model": self.model_names[kw["model"]], "source": source,
                           "component": component, "corners": list(self.w.corners(i))})
        return i

    def box(self, *a: Any, **kw: Any) -> int:
        return self._keep(rows.SHAPE_BOX, self.w.box(*a, **kw), kw)

    def wedge(self, *a: Any, **kw: Any) -> int:
        return self._keep(rows.SHAPE_WEDGE, self.w.wedge(*a, **kw), kw)

    def cyl(self, *a: Any, **kw: Any) -> int:
        return self._keep(rows.SHAPE_CYL, self.w.cyl(*a, **kw), kw)


def rebuild(ctx: Any, record: dict[str, Any]) -> Recorder:
    """The stage rebuilt from its record's openings into a fresh writer, recorded for checks."""
    r = Recorder(ctx.rows())
    ops = record["openings"]
    _build(ctx, r, list(ops["stair"]), ops["stepOff"])
    return r


def _footprint(corners: Sequence[tuple[float, float, float]]) -> list[Point]:
    z0 = min(c[2] for c in corners)
    pts: list[Point] = []
    for c in corners:
        if abs(c[2] - z0) <= Z_EPS and not any(math.dist(c[:2], p) <= LENGTH_TOL for p in pts):
            pts.append((c[0], c[1]))
    mx, my = sum(p[0] for p in pts) / len(pts), sum(p[1] for p in pts) / len(pts)
    return sorted(pts, key=lambda p: math.atan2(p[1] - my, p[0] - mx))


def _plan_deg(ctx: Any, p: Sequence[float]) -> float:
    cx, cy = _plan_centre(ctx)
    return math.degrees(math.atan2(p[1] - cy, p[0] - cx))


def _check_ids(ctx: Any, r: Recorder) -> list[Check]:
    where: dict[str, set[str]] = {}
    for p in r.parts:
        where.setdefault(p["source"], set()).add(p["model"])
    stations = _stations(ctx)
    want = {BASE_ID: {MODEL_STAGE}, PARAPET_ID: {MODEL_STAGE},
            REVEAL_ID: {MODEL_REVEAL % n for n, _, _ in stations}}
    for n, counter, console in stations:
        want[counter["id"]] = want[console["id"]] = {MODEL_COUNTER % n}
    ids = [o["id"] for o in ctx.group(GROUP)]
    wrong = [i for i in ids if i not in S5_IDS and where.get(i) != want.get(i)]
    s5_built = [i for i in S5_IDS if i in where]
    foreign = sorted(set(where) - set(ids) - {TRIM_ID, GUARD_ID})
    return [(len(wrong) == 0, "stage: every stage.* archive id built in its own models (%d of %d wrong: %s)"
             % (len(wrong), len(ids) - len(S5_IDS), wrong[:MAX_LISTED])),
            (len(s5_built) == 0, "stage: %s are s5's (below the street), not built here (%d built)"
             % (" and ".join(S5_IDS), len(s5_built))),
            (len(foreign) == 0, "stage: no source id outside the stage's archive and house ids (%s)" % foreign)]


def _sweep_ok(ctx: Any, pts: Sequence[Sequence[float]], centre_deg: float, half: float) -> bool:
    d = [_wrap(_plan_deg(ctx, p) - ctx.yaw(centre_deg)) for p in pts]
    return abs(min(d) + half) <= ANGLE_TOL_DEG and abs(max(d) - half) <= ANGLE_TOL_DEG


def _check_reveals(ctx: Any, r: Recorder) -> list[Check]:
    step = _station_deg(ctx)
    facets = round(step / _facet_deg())
    bad = []
    for n, counter, _ in _stations(ctx):
        name = MODEL_REVEAL % n
        mine = [p for p in r.parts if p["model"] == name]
        pts = [c for p in mine for c in p["corners"]]
        ok = (len(mine) == facets * SEGMENT_ROWS and r.model_attrs.get(name, {}).get(ATTR_STATION) == n
              and len(pts) > 0 and _sweep_ok(ctx, pts, counter["metadata"][META_FACING], step / 2))
        if not ok:
            bad.append(name)
    return [(len(bad) == 0, "stage: ten Reveal models, each %d strip facets over %g degrees centred on its "
             "station, attribute %s (%d wrong: %s)" % (facets, step, ATTR_STATION, len(bad), bad))]


def _check_counters(ctx: Any, r: Recorder) -> list[Check]:
    step = _station_deg(ctx)
    bad = []
    for n, counter, _ in _stations(ctx):
        name = MODEL_COUNTER % n
        az = FIRST_STATION_DEG + step * (n - 1)
        attrs = r.model_attrs.get(name, {})
        g = _geom(ctx, counter["id"])
        tops = [p for p in r.parts if p["model"] == name and p["component"] == C_TOP]
        facets = round(g["sweep_deg"] / _facet_deg())
        ok = (counter["metadata"][META_FACING] == az and attrs.get(ATTR_STATION) == n
              and abs(attrs.get(ATTR_FACING_YAW, math.inf) - ctx.yaw(az)) <= ANGLE_TOL_DEG
              and len(tops) == facets * SEGMENT_ROWS)
        if not ok:
            bad.append(name)
    return [(len(bad) == 0, "stage: counters at %g-degree steps from %g, attributes %s and %s, tops on the "
             "%d-gon (%d wrong: %s)" % (step, FIRST_STATION_DEG, ATTR_STATION, ATTR_FACING_YAW, dims.STAGE_FACETS,
                                       len(bad), bad))]


def _on_counter(ctx: Any, counter: dict[str, Any], pts: Sequence[Sequence[float]], inset: float = 0.0) -> bool:
    """Every point over the counter's sector, at least inset archive metres out from its inner radius."""
    g = _geom(ctx, counter["id"])
    centre = _plan_centre(ctx)
    lo, hi = ctx.studs(g["inner_radius_m"] + inset), ctx.studs(g["outer_radius_m"])
    mid = g["start_deg"] + g["sweep_deg"] / 2
    return (all(lo - LENGTH_TOL <= math.dist(centre, p[:2]) <= hi + LENGTH_TOL for p in pts)
            and all(abs(_wrap(_plan_deg(ctx, p) - ctx.yaw(mid))) <= g["sweep_deg"] / 2 for p in pts))


def _console_ok(ctx: Any, r: Recorder, n: int, counter: dict[str, Any], console: dict[str, Any]) -> bool:
    """The body on the counter top inside its sector, the gear inside the body's plan and under the archive box's
    top, the console's local +y (the DJ's side) toward the stage's centre."""
    mine = [p for p in r.parts if p["source"] == console["id"]]
    body = [p for p in mine if p["component"] == C_CONSOLE]
    if len(body) != 1:
        return False
    g = _geom(ctx, console["id"])
    top = ctx.z(g["center"][2] + g["size"][2] / 2)
    foot = ctx.z(_geom(ctx, counter["id"])["z_max"])
    fp = _footprint(body[0]["corners"])
    beside = (C_CONSOLE, C_GROMMET) + C_LAPTOP_PARTS + C_PHONES_PARTS
    gear = [c for p in mine if p["component"] not in beside for c in p["corners"]]
    inside = all(geom.inside_convex(fp, c[:2], -LENGTH_TOL) and c[2] <= top + LENGTH_TOL for c in gear)
    on = abs(min(c[2] for c in body[0]["corners"]) - foot) <= LENGTH_TOL
    yaw = math.radians(ctx.yaw(g["rotation_z_deg"]))
    (x, y, _), _, _ = ctx.box(console)
    cx, cy = _plan_centre(ctx)
    toward = -math.sin(yaw) * (cx - x) + math.cos(yaw) * (cy - y) > 0
    return inside and on and toward and _on_counter(ctx, counter, body[0]["corners"])


def _check_consoles(ctx: Any, r: Recorder) -> list[Check]:
    bad = [MODEL_COUNTER % n for n, counter, console in _stations(ctx) if not _console_ok(ctx, r, n, counter, console)]
    per = [len([p for p in r.parts if p["source"] == console["id"]]) for _, _, console in _stations(ctx)]
    return [(len(bad) == 0, "stage: consoles on their counters, the gear inside the archive console's box and its "
             "DJ side toward the centre, %d parts a station (%d wrong: %s)" % (max(per), len(bad), bad))]


def _desk_ok(ctx: Any, r: Recorder, counter: dict[str, Any], console: dict[str, Any]) -> bool:
    """Every part of the laptop and headphones in the plan over the counter top past its brass edge and inside its sector,
    and above the top; the laptop on the right of a DJ facing the station's azimuth, the headphones on its left."""
    mine = [p for p in r.parts if p["source"] == console["id"]]
    laptop = [c for p in mine if p["component"] in C_LAPTOP_PARTS for c in p["corners"]]
    phones = [c for p in mine if p["component"] in C_PHONES_PARTS for c in p["corners"]]
    if len(laptop) == 0 or len(phones) == 0:
        return False
    foot = ctx.z(_geom(ctx, counter["id"])["z_max"])
    (x, y, _), _, _ = ctx.box(console)
    cx, cy = _plan_centre(ctx)
    out = (x - cx, y - cy)
    length = math.hypot(*out)
    right = (out[1] / length, -out[0] / length)  # a quarter turn clockwise of the DJ's outward facing

    def along(c: Sequence[float]) -> float:
        return (c[0] - x) * right[0] + (c[1] - y) * right[1]

    above = all(c[2] >= foot - LENGTH_TOL for c in laptop + phones)
    return (above and _on_counter(ctx, counter, laptop + phones, EDGE_W) and all(along(c) > 0 for c in laptop)
            and all(along(c) < 0 for c in phones))


def _check_desk(ctx: Any, r: Recorder) -> list[Check]:
    bad = [MODEL_COUNTER % n for n, counter, console in _stations(ctx) if not _desk_ok(ctx, r, counter, console)]
    return [(len(bad) == 0, "stage: every station's laptop on the DJ's right and headphones on its left, on the counter "
             "top (%d wrong: %s)" % (len(bad), bad))]


def _front_light_ok(ctx: Any, r: Recorder, n: int) -> bool:
    """One DJ front light on a cabinet part of the counter whose FACE_DJ face (its corners' mean there, against the part's
    centre) points at the stage's centre."""
    mine = [(lt, p) for lt in r.lights for p in r.parts
            if p["index"] == lt["part"] and p["model"] == MODEL_COUNTER % n]
    if len(mine) != 1 or mine[0][0]["class"] != rows.LIGHT_KIT + DJ_FRONT or mine[0][1]["component"] != C_CABINET:
        return False
    part = mine[0][1]
    pts = [c[:2] for c in part["corners"]]
    mid = (sum(q[0] for q in pts) / len(pts), sum(q[1] for q in pts) / len(pts))
    cx, cy = _plan_centre(ctx)
    inner = [q for q in pts if math.dist(q, (cx, cy)) < math.dist(mid, (cx, cy))]
    face = (sum(q[0] for q in inner) / len(inner) - mid[0], sum(q[1] for q in inner) / len(inner) - mid[1])
    row = r.w.part(part["index"])
    yaw = math.radians(row[rows.COLUMNS[rows.KEY_PARTS].index("yaw")])
    back = (math.cos(yaw - math.pi / 2), math.sin(yaw - math.pi / 2))
    return mine[0][0]["face"] == FACE_DJ and face[0] * back[0] + face[1] * back[1] > 0


def _check_front_lights(ctx: Any, r: Recorder) -> list[Check]:
    bad = [MODEL_COUNTER % n for n, _, _ in _stations(ctx) if not _front_light_ok(ctx, r, n)]
    return [(len(bad) == 0, "stage: one %s light per counter on its cabinet's DJ-side face (%d lights, %d wrong: %s)"
             % (DJ_FRONT, len(r.lights), len(bad), bad))]


def _check_openings(ctx: Any, r: Recorder, record: dict[str, Any]) -> list[Check]:
    centre = _plan_centre(ctx)
    limit = ctx.studs(dims.OPENINGS_INSIDE_R)
    polys = list(record["openings"]["stair"])
    reach = max(math.dist(centre, p) for poly in polys for p in poly)
    covered = [p["index"] for p in r.parts for poly in polys if _touches(_footprint(p["corners"]), poly)]
    apart = not any(_touches(a, b) for i, a in enumerate(polys) for b in polys[i + 1:])
    return [(reach <= limit, "stage: the %d deck openings inside r %.2f studs (reach %.2f)" % (len(polys), limit,
                                                                                               reach)),
            (len(covered) == 0 and apart, "stage: the openings cut clear and none overlapping another (%d parts over "
             "an opening)" % len(covered))]


def _check_models(r: Recorder) -> list[Check]:
    counts: dict[str, int] = {}
    for p in r.parts:
        counts[p["model"]] = counts.get(p["model"], 0) + 1
    big = sorted(k for k, v in counts.items() if v > MODEL_PART_CAP)
    return [(len(big) == 0, "stage: every model at most %d parts (%s over), %d parts in all" % (
        MODEL_PART_CAP, big, len(r.parts)))]


def _check_coplanar(r: Recorder) -> list[Check]:
    pseudo = [(p["shape"], k) for k, p in enumerate(r.parts)]
    found = sc.coplanar(pseudo, lambda row: r.parts[row[1]]["corners"])
    bad = [(r.parts[i - 1]["source"], r.parts[i - 1]["component"], r.parts[j - 1]["component"])
           for i, j, _ in found["offenders"][:MAX_LISTED]]
    return [(len(found["offenders"]) == 0, "stage: no coplanar overlap among its parts (%d compared, %d offenders%s)"
             % (found["checked"], len(found["offenders"]), ": %s" % bad if len(bad) > 0 else ""))]


def _check_solids(r: Recorder) -> list[Check]:
    pseudo = [(p["shape"], k) for k, p in enumerate(r.parts)]
    found = sc.solids(pseudo, lambda row: r.parts[row[1]]["corners"])
    bad = [(r.parts[i - 1]["component"], r.parts[j - 1]["component"]) for i, j, _ in found["offenders"][:MAX_LISTED]]
    return [(len(found["offenders"]) == 0, "stage: no overlapping volume among its parts (%d compared, %d offenders%s)"
             % (found["checked"], len(found["offenders"]), ": %s" % bad if len(bad) > 0 else ""))]


def model_counts(r: Recorder) -> dict[str, int]:
    """Parts per model, in build order."""
    out: dict[str, int] = {}
    for p in r.parts:
        out[p["model"]] = out.get(p["model"], 0) + 1
    return out


def checks(ctx: Any, tables: dict[str, Any]) -> list[Check]:
    record = tables.get(RECORD_KEY)
    if record is None:
        return [(False, "stage: the section's tables carry no %s (build's record)" % RECORD_KEY)]
    r = rebuild(ctx, record)
    return (_check_ids(ctx, r) + _check_reveals(ctx, r) + _check_counters(ctx, r) + _check_consoles(ctx, r)
            + _check_desk(ctx, r) + _check_front_lights(ctx, r) + _check_openings(ctx, r, record) + _check_models(r) + _check_coplanar(r)
            + _check_solids(r))
