"""The Seoul 2100 stadium shell's section (brief 42, s2): the facade seoul_plan.py loads as `seoul_stadium`. It owns
the section's assembly (one rows writer through the five section modules, in order), the openings other builders cut
into s2's floors (`peer_openings`), the towers' joints with the drum (`tower_joint`, s4's), the numbers peers read
(`interfaces`), the archive objects deliberately not built (`omitted`), and the section's checks across modules.

API (seoul_plan's section contract):
- section(ctx) -> dict: w = ctx.rows(); openings = peer_openings(ctx); each tower's joint (joints_at through
  tower_joint, printing a PROVISIONAL line per tower while s4's is not here); then seoul_stadium_floor,
  seoul_stadium_drum, seoul_stadium_entrances, seoul_stadium_lobby and seoul_stadium_stage, each
  `build(ctx, w, openings) -> dict` of extra tables, in that order. Returns w.tables() plus every module's extra tables
  (a key two modules return is an error, except OMITTED, whose lists are joined), plus:
    entrances   the entrances module's records {key, sourceId, kind, x, y, inX, inY, yaw, width} ([] until it exists)
    interfaces  plan studs peers read: washR, washZ0, washZ1 (s3's wash mounts on the concourse roof's inner fascia),
                drumTop, finR (the fins' outer radius), glazingR (the glazing's outer face), slabBottom, deckTop,
                deckBottom, deckOpeningR (s5's heads stay inside it)
    omitted     [{id, reason}]: archive objects deliberately not built (omitted(ctx))
    built       [{module, parts}]: the modules that ran, in order, and the Parts rows each added (rows are appended
                in that order, so module k owns the rows after the first k - 1 modules' counts)
  A module whose file is not yet written prints `PENDING <module>` and is skipped.
- peer_openings(ctx, log=print) -> Openings: plan-stud convex polygons (CCW vertex lists), a list per POLYGON_KEYS
  key: OPEN_RISERS (s3's eight service risers), OPEN_WELLS (s5's three concourse stair wells, in its records' name
  order), OPEN_ARRIVAL (s5's arrival stair well), OPEN_DECK (the deck's openings: the stage lift head's footprint
  first, then the spiral stair's opening as convex pieces whose union is the opening, none overlapping). With s5's
  seoul_below.stadium_heads (heads_openings) it also carries the step-offs, each list parallel to its polygons:
  OPEN_WELL_STEPS, OPEN_ARRIVAL_STEPS and OPEN_DECK_STEPS (the spiral's one), as StepOff records; without it those
  keys are absent, and the wells, the arrival well and the deck are the named PROVISIONAL constants here, each
  printing a PROVISIONAL line through `log`. The risers come only from s3's seoul_production.riser_boxes(ctx); an
  absent seoul_production, or one without riser_boxes, raises ImportError.
- heads_openings(heads) -> Openings: the wells', arrival's and deck's keys above from a stadium_heads record (s5's
  contract: "concourse" and "arrival" records {name, poly, step_off {x, y, yaw}}, "deck_lift" {name, poly},
  "deck_spiral" {name, poly, step_off, pieces}; the deck is cut by the spiral's pieces, never its non-convex poly).
- tower_joint(ctx, name, log=None) -> dict: the joint record of the tower `name` (one of TOWER_NAMES, s4's keys) with
  the drum, plan studs: s4's seoul_towers.joint(ctx, name) when that module has it, else the PROVISIONAL stand-in
  (_provisional_joint: s4's values on s4-loft 507b7968 mirrored across the arrival axis by answer 109, printing a
  PROVISIONAL line through `log`). Its fields (J_*,
  s4's names): centre; face (the tower's drum-side face, points CCW about the stadium's centre); opening {halfDeg,
  edges (its two edge points on the seam, CCW), width (their distance)}; seam (the glazing's outer face, the
  dims.RING_FACETS-gon at vertex dims.FIN_R0); crescent (between the seam and the face over the opening); gaps (the
  face to the plinth's outer line along each end ray); ring {outline (the foot ring's horseshoe closed across the
  tower's base between its inner ends, so it holds the base too, CCW), topZ}; terrace {z, ends [{inner, outer}] CCW};
  arch_spring (the outer end nearer the arrival, for the two towers the entrance arch springs from; None for the
  other). The stand-in's ring outline is an arc about the centre through the terrace ends' outer points, closed by
  the line between their inner points (s4's follows the tower's base), its face the face's two end points; the rest
  is s4's.
- joints_at(ctx, log=None) -> list[Joint]: per dims.GALLERIES row, in its order, Joint(key, deg, name, record): the
  tower standing there and its record. Which tower stands at which bearing follows the data: towers_by_gallery(ctx,
  records) puts each tower at the joint bearing nearest its record's centre (a ValueError unless each joint gets one).
- radial_rect(ctx, deg, r0, r1, across) -> plan polygon: the rectangle r0..r1 out along archive angle deg, `across`
  wide (archive metres).
- step_edge(ctx, edges, step) -> int: the index of the edge (a pair of plan points) nearest a step-off point; a
  ValueError when none lies within STEP_OFF_TOL of it (the floor's and the stage's open side).
- checks(ctx, tables) -> list[(bool, str)]: each module's checks(ctx, tables), then the section's (_section_checks:
  metas, coverage, models, budgets, signs, no coplanar overlap, no two parts interpenetrating, the deck's openings,
  the exit columns, seoul_stadium_joints' checks on every part (the joints' half-angles against s4's, the towers'
  footprints and foot rings clear, each joint's arc and lanes walkable), and the walkability round every stair and
  lift head), which read the encoded row tables only through seoul_rows.reader(tables).
- The walkability (seoul_stadium_checks.walk_round), a PASS or FAIL line per head with its least clearance in studs:
  the concourse wells and the arrival well (each grown by the floor's head_reach; walkway the floor's LANE_W; the
  step-off lane LANE_W deep off the floor's step-off side; the floor's top to Plan.luau's DOOR_H), and the deck's lift
  and spiral stair (grown by the stage's trim, and trim and shoe; walkway Plan.luau's CLEAR_AISLE; the spiral's lane
  off the edge the stage's step-off stands on; one head when the two touch, as s5's spiral wraps the lift). Every
  other opening on the same floor blocks walking, and so does every part row standing at walking height: the
  section's own, and each other section's in seoul_plan.SECTIONS whose table ctx.tables holds when these checks run
  (Production's compound fences, say), decoded through seoul_rows.reader; another section's part is never a head's
  own. Each line names the other sections counted and those not (not run before these checks, not yet written, or
  without part rows). The joints' seams are not walk heads: each joint checks its own arc and lanes.

Units: archive metres and degrees in the constants (seoul_stadium_dims for shared ones); plan studs only through
ctx.xy, ctx.z, ctx.studs and ctx.yaw.
"""
from __future__ import annotations

import importlib
import importlib.util
import math
import os
import sys
from types import ModuleType
from typing import Any, Callable, NamedTuple, Optional, Sequence, Union

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)

import seoul_rows as rows  # noqa: E402
import seoul_stadium_checks as sc  # noqa: E402
import seoul_stadium_dims as dims  # noqa: E402
import seoul_stadium_geom as geom  # noqa: E402

Polygon = list[geom.Point]
Log = Callable[[str], None]
Check = tuple[bool, str]

# The section modules, in build order (each exposes build(ctx, w, openings) and checks(ctx, tables)).
FLOOR, DRUM, ENTRANCES, LOBBY, STAGE = ("seoul_stadium_floor", "seoul_stadium_drum", "seoul_stadium_entrances",
                                        "seoul_stadium_lobby", "seoul_stadium_stage")
JOINTS_MODULE = "seoul_stadium_joints"   # the joints' geometry and checks (not a section module: it writes no rows)
SIBLINGS = (FLOOR, DRUM, ENTRANCES, LOBBY, STAGE)   # the lobby's ceiling reads the entrances' parts from the writer
PENDING = "PENDING"
PROVISIONAL = "PROVISIONAL"

# The section table's keys beside the row tables.
ENTRANCES_KEY = "entrances"
INTERFACES_KEY = "interfaces"
OMITTED_KEY = "omitted"
BUILT_KEY = "built"
BUILT_MODULE, BUILT_PARTS = "module", "parts"
OMITTED_ID, OMITTED_REASON = "id", "reason"

# peer_openings' keys: the polygon lists, then the step-off lists parallel to them (present with s5's heads).
OPEN_RISERS, OPEN_WELLS, OPEN_ARRIVAL, OPEN_DECK = "risers", "wells", "arrival", "deck"
POLYGON_KEYS = (OPEN_RISERS, OPEN_WELLS, OPEN_ARRIVAL, OPEN_DECK)
OPEN_WELL_STEPS, OPEN_ARRIVAL_STEPS, OPEN_DECK_STEPS = "wellSteps", "arrivalSteps", "deckSteps"
STEP_OFF_TOL = 0.01   # metres: a step-off this close to an edge of its opening stands on it


class StepOff(NamedTuple):
    """Where people step off the floor onto a stair: plan studs, and the plan yaw of the way down (s5's step_off)."""
    x: float
    y: float
    yaw: float


Openings = dict[str, Union[list[Polygon], list[StepOff]]]

FULL_TURN, HALF_TURN = 360.0, 180.0
AXIS_TOL_DEG = 0.5    # a column within this of an exit's axis stands on it (columns sit on the 15-degree grid)

# --- the omitted archive objects (answer 14, as corrected by d2's settlement) --------------------------------------
ARRIVAL_COLUMN = "stadium.perimeter_column.017"  # "Perimeter facade column 19", on the arrival axis (archive 270)
FASCIA_ID = "stadium.perimeter_fascia.%03d"
ARRIVAL_FASCIAS = range(59, 63)  # the fascia arcs 264 to 276 degrees, where the arrival portal stands
OMIT_COLUMN_REASON = "answer 14: the arrival portal stands in place of perimeter column 19"
OMIT_FASCIA_REASON = "answer 14: the arrival portal replaces the drum's glazing across its width"
# answer 64: the columns standing on the twelve exits' axes (15 + 30k degrees) go, so each exit is one clear 5 m
# opening; checks confirm every id here stands on an exit axis and that no other column does
EXIT_COLUMNS = tuple("stadium.perimeter_column.%03d" % n for n in (2, 4, 6, 7, 9, 11, 13, 14, 16, 18, 20, 21))
OMIT_EXIT_COLUMN_REASON = "answer 64: each exit is one clear 5 m opening; the column on its axis is dropped"
ROLE_FASCIA, FASCIA_START = "perimeter_fascia", "start_deg"   # the archive's fascia arcs and their first angle
OMIT_JOINT_FASCIA_REASON = "answers 88 and 89: the tower's joint opens the drum's glazing across its arc"

# --- s3's risers: seoul_production.riser_boxes(ctx), required ------------------------------------------------------
PRODUCTION = "seoul_production"
RISER_BOXES = "riser_boxes"
RISER_CENTRE, RISER_SIZE, RISER_YAW = "C", "S", "Yaw"  # riser_boxes' record fields: plan studs and plan degrees

# --- s5's stair heads: seoul_below.stadium_heads(ctx) when that file has it (docs/builders/s2.md "Interfaces") ------
BELOW = "seoul_below"
STADIUM_HEADS = "stadium_heads"
HEADS_CONCOURSE, HEADS_ARRIVAL, HEADS_DECK_LIFT, HEADS_DECK_SPIRAL = "concourse", "arrival", "deck_lift", "deck_spiral"
HEAD_NAME, HEAD_POLY, HEAD_STEP_OFF, HEAD_PIECES = "name", "poly", "step_off", "pieces"
STEP_X, STEP_Y, STEP_YAW = "x", "y", "yaw"

# --- s4's joints: seoul_towers.joint(ctx, name) when that file has it (docs/builders/s2.md "Interfaces") ----------
TOWERS = "seoul_towers"
TOWER_JOINT = "joint"
# a joint record's fields (s4's seoul_towers_joint names; plan studs, z in studs above the street)
J_CENTRE, J_FACE, J_OPENING, J_SEAM, J_CRESCENT, J_GAPS = "centre", "face", "opening", "seam", "crescent", "gaps"
J_RING, J_TERRACE, J_ARCH = "ring", "terrace", "arch_spring"
O_HALF, O_EDGES, O_WIDTH = "halfDeg", "edges", "width"
R_OUTLINE, R_TOP = "outline", "topZ"
T_Z, T_ENDS, E_INNER, E_OUTER = "z", "ends", "inner", "outer"
JOINT_FIELDS = (J_CENTRE, J_FACE, J_OPENING, J_SEAM, J_CRESCENT, J_GAPS, J_RING, J_TERRACE, J_ARCH)
TOWER_NAMES = ("NEEDLE", "GUST", "SKY GATE")   # the towers (seoul_plan.TOWER_NAMES' names), the keys of joint()


class Joint(NamedTuple):
    """A joint: its dims.GALLERIES key and bearing, the tower standing there and that tower's joint record."""
    key: str
    deg: float
    name: str
    record: dict[str, Any]


# --- the joints' stand-in (PROVISIONAL until s4's joint() is here): s4's values from seoul_towers.joint on s4-loft
# 507b7968 (plan studs) that the stand-in cannot derive, GUST's and SKY GATE's mirrored across the arrival axis (plan
# y -200) as answer 109 swaps their sides; the rest it derives from dims ------------------------------------------
S4_SOURCE = "s4-loft 507b7968, GUST and SKY GATE mirrored by answer 109"
JOINT_CENTRE = {"NEEDLE": (2096.34, -200.0), "GUST": (1507.03, 134.24), "SKY GATE": (1497.0, -551.61)}
JOINT_FACE = {"NEEDLE": ((1974.2, -284.62), (1974.2, -115.38)),        # the face's end points, CCW
              "GUST": ((1641.02, 58.58), (1505.56, -19.63)),
              "SKY GATE": ((1484.05, -400.32), (1634.49, -487.17))}
JOINT_ENDS = {"NEEDLE": (((1955.8, -224.13), (1945.06, -277.22)), ((1955.8, -175.87), (1945.06, -122.78))),
              "GUST": (((1611.45, 41.17), (1684.41, 56.47)), ((1535.41, -2.73), (1485.69, -58.27))),
              "SKY GATE": (((1552.73, -410.51), (1513.39, -376.56)), ((1591.33, -432.79), (1640.4, -449.89)))}
# each terrace end's (inner, outer) points, CCW about the stadium's centre
JOINT_TOP = 40.0          # studs: the foot ring's top and the terrace floor (s4's TERRACE_Z, the lobby's top)
RING_ARC_STEP = 10.0      # degrees: the stand-in ring's arcs about the tower's centre, a point at least this often

# --- s5's concourse stair wells (PROVISIONAL until stadium_heads is here) -------------------------------------------
WELL_DEGS = (60.0, 180.0, 300.0)  # three straight tangential wells, centred on these archive angles
WELL_R0, WELL_R1 = 64.7, 69.0     # their radial band, clear of the perimeter columns' inner faces (73.05)
WELL_LEN = 19.8                   # 66 studs: 20 risers of tread 3 studs plus a 6-stud landing

# --- s5's arrival stair well (PROVISIONAL until stadium_heads is here; answer 46) ---------------------------------
ARRIVAL_DEG = dims.ARRIVAL[1]     # on the arrival axis
ARRIVAL_R0, ARRIVAL_R1 = 56.0, 74.0   # from the drum's inner side in toward corridor D (answer 46)
ARRIVAL_WELL_W = 4.3              # 12 studs clear plus two 0.35 m walls

# --- the deck's two openings (PROVISIONAL until stadium_heads is here) ----------------------------------------------
STAGE_LIFT_ID = "stage.access_lift.001"  # the archive's lift footprint
SPIRAL_CENTRE = (-3.6, -1.0)      # the spiral stair's opening, beside the lift (answer 45), inside OPENINGS_INSIDE_R,
                                  # a house aisle (Plan.luau CLEAR_AISLE) clear between its guard and the lift's trim
SPIRAL_SIDE = 3.6                 # its square opening

# --- the omitted list's settled ids and the section's own share of the archive -------------------------------------
S2_PREFIXES = ("stadium.", "stage.", "operations.exit_threshold.")
S2_IDS = ("site.grade_slab.001", "site.concourse_slab.001", "site.drainage_channel.001")
# stage.* objects below the deck are s5's (the working lift and the pit, docs/builders/s2.md)
S5_STAGE_IDS = (STAGE_LIFT_ID, "stage.stage_service_pit.001")

# --- answer 39 item 6's part budgets: (label, parts, the modules charged) -----------------------------------------
BUDGETS = (("drum, concourse and entrances", 6500, (DRUM, ENTRANCES, LOBBY)),
           ("floor and DJ platform", 3000, (FLOOR, STAGE)))
BUDGET_LIMIT = 1.5    # a group fails above this many times its budget
MAX_LISTED = 5        # offenders listed per failing check

# --- the walkability round every stair and lift head (seoul_stadium_checks.walk_round) ------------------------------
PLAN_DOOR_H, PLAN_CLEAR_AISLE = "DOOR_H", "CLEAR_AISLE"   # Plan.luau's door height and aisle minimum, studs (rules.md
                                                          # "Clearance standard": aisles at least 6 studs)
STAGE_OPENINGS, STAGE_STEP_OFF = "openings", "stepOff"    # seoul_stadium_stage's record fields (its docstring)
WELL_HEAD_NAME = "concourse well at archive %03.0f deg"
ARRIVAL_HEAD_NAME = "arrival well"
DECK_LIFT_NAME, DECK_SPIRAL_NAME = "deck lift", "deck spiral stair"
DECK_JOINT_NAME = "deck lift and spiral stair (one opening)"
OWN_STEM = os.path.splitext(os.path.basename(__file__))[0]   # this section's script stem in seoul_plan.SECTIONS


# --- the section modules -------------------------------------------------------------------------------------------
def sibling(name: str, log: Optional[Log] = print) -> Optional[ModuleType]:
    """The section module, or None (printing `PENDING <name>`) while its file is not yet written. An error inside a
    present module raises."""
    if importlib.util.find_spec(name) is None:
        if log is not None:
            log("%s %s: not yet written, skipped" % (PENDING, name))
        return None
    return importlib.import_module(name)


def _merge(out: dict[str, Any], extras: dict[str, Any], name: str) -> None:
    if not isinstance(extras, dict):
        raise TypeError("seoul_stadium: %s.build returned %s, not a dict" % (name, type(extras).__name__))
    for key, value in extras.items():
        if key == OMITTED_KEY:
            out.setdefault(OMITTED_KEY, []).extend(value)
        elif key in out:
            raise ValueError("seoul_stadium: %s returns %r, which the section already has" % (name, key))
        else:
            out[key] = value


def omitted(ctx: Any) -> list[dict[str, str]]:
    out = [{OMITTED_ID: ARRIVAL_COLUMN, OMITTED_REASON: OMIT_COLUMN_REASON}]
    out += [{OMITTED_ID: FASCIA_ID % n, OMITTED_REASON: OMIT_FASCIA_REASON} for n in ARRIVAL_FASCIAS]
    out += [{OMITTED_ID: c, OMITTED_REASON: OMIT_EXIT_COLUMN_REASON} for c in EXIT_COLUMNS]
    out += [{OMITTED_ID: f, OMITTED_REASON: OMIT_JOINT_FASCIA_REASON} for f in _joint_fascias(ctx)]
    return out


def _joint_fascias(ctx: Any) -> list[str]:
    """The archive's fascia arcs a joint's arc reaches (its half-angle either side of its bearing)."""
    out = []
    for obj in ctx.role(ROLE_FASCIA):
        a0 = obj["geometry"][FASCIA_START]
        for _, deg, _ in dims.GALLERIES:
            off = (a0 - deg + HALF_TURN) % FULL_TURN - HALF_TURN
            if off < dims.JOINT_HALF_DEG and off + dims.BAY_DEG > -dims.JOINT_HALF_DEG:
                out.append(obj["id"])
    return out


def _check_exit_columns(ctx: Any) -> list[Check]:
    """Answer 64's list matches the archive: each dropped column stands on an exit's axis, and no kept one does."""
    exit_degs = [deg for _, deg, _ in dims.EXITS]

    def on_exit(obj: dict[str, Any]) -> bool:
        x, y = obj["geometry"]["center"][:2]
        a = math.degrees(math.atan2(y, x)) % FULL_TURN
        return any(abs((a - d + HALF_TURN) % FULL_TURN - HALF_TURN) < AXIS_TOL_DEG for d in exit_degs)

    cols = ctx.role("perimeter_column")
    on = sorted(o["id"] for o in cols if on_exit(o))
    return [(on == sorted(EXIT_COLUMNS), "answer 64: the columns on the exit axes are exactly the dropped ones (%d)"
             % len(on))]


def interfaces(ctx: Any) -> dict[str, float]:
    """The numbers peers read, in plan studs (s3's keys)."""
    return {
        "washR": ctx.studs(dims.INNER_FASCIA_R),
        "washZ0": ctx.z(dims.CONCOURSE_CLEAR),
        "washZ1": ctx.z(dims.CONCOURSE_ROOF_TOP),
        "drumTop": ctx.z(dims.DRUM_TOP),
        "finR": ctx.studs(dims.FIN_R1),
        "glazingR": ctx.studs(dims.GLAZING_R + dims.GLAZING_T / 2),
        "slabBottom": ctx.z(dims.SLAB_BOTTOM),
        "deckTop": ctx.z(dims.STAGE_TOP),
        "deckBottom": ctx.z(dims.DECK_BOTTOM),
        "deckOpeningR": ctx.studs(dims.OPENINGS_INSIDE_R),
    }


def section(ctx: Any) -> dict[str, Any]:
    w = ctx.rows()
    openings = peer_openings(ctx)
    joints_at(ctx, log=print)
    extras: dict[str, Any] = {OMITTED_KEY: omitted(ctx)}
    built: list[dict[str, Any]] = []
    for name in SIBLINGS:
        mod = sibling(name)
        if mod is None:
            continue
        before = w.count()
        _merge(extras, mod.build(ctx, w, openings), name)
        built.append({BUILT_MODULE: name, BUILT_PARTS: w.count() - before})
    out: dict[str, Any] = w.tables()
    out[ENTRANCES_KEY] = []
    out[INTERFACES_KEY] = interfaces(ctx)
    out[BUILT_KEY] = built
    for key, value in extras.items():
        if key in out and key != ENTRANCES_KEY:
            raise ValueError("seoul_stadium: a module returns %r, which the section already has" % key)
        out[key] = value
    return out


# --- the peers' openings -------------------------------------------------------------------------------------------
def _risers(ctx: Any) -> list[Polygon]:
    """s3's riser openings from seoul_production.riser_boxes(ctx); an ImportError when that module or function is
    absent (the slab is never cut at a stand-in)."""
    mod = sibling(PRODUCTION, log=None)
    if mod is None or not hasattr(mod, RISER_BOXES):
        raise ImportError("seoul_stadium: the risers need %s.%s (s3's), which is not here" % (PRODUCTION, RISER_BOXES))
    return [geom.rect(b[RISER_CENTRE][0], b[RISER_CENTRE][1], b[RISER_SIZE][0], b[RISER_SIZE][1], b[RISER_YAW])
            for b in getattr(mod, RISER_BOXES)(ctx)]


def radial_rect(ctx: Any, deg: float, r0: float, r1: float, across: float) -> Polygon:
    """A rectangle r0..r1 out along archive angle deg, `across` wide (archive metres), in plan studs."""
    r = (r0 + r1) / 2
    a = math.radians(deg)
    cx, cy = ctx.xy(r * math.cos(a), r * math.sin(a))
    return geom.rect(cx, cy, ctx.studs(r1 - r0), ctx.studs(across), ctx.yaw(deg))


def _deck(ctx: Any) -> list[Polygon]:
    (lx, ly, _), (sx, sy, _), yaw = ctx.box(ctx.objects[STAGE_LIFT_ID])
    sx_, sy_ = ctx.xy(*SPIRAL_CENTRE)
    side = ctx.studs(SPIRAL_SIDE)
    return [geom.rect(lx, ly, sx, sy, yaw), geom.rect(sx_, sy_, side, side, ctx.yaw(0.0))]


def _provisional(ctx: Any, log: Log) -> Openings:
    """The wells', arrival's and deck's PROVISIONAL openings (no step-offs: each consumer's own rule stands in)."""
    log("%s wells: s5's concourse stairs at archive %s deg, r %.1f to %.1f m, %.1f m long" % (
        PROVISIONAL, "/".join("%g" % d for d in WELL_DEGS), WELL_R0, WELL_R1, WELL_LEN))
    out: Openings = {OPEN_WELLS: [radial_rect(ctx, d, WELL_R0, WELL_R1, WELL_LEN) for d in WELL_DEGS]}
    log("%s arrival: s5's arrival stair on archive %g deg, r %.1f to %.1f m, %.2f m wide" % (
        PROVISIONAL, ARRIVAL_DEG, ARRIVAL_R0, ARRIVAL_R1, ARRIVAL_WELL_W))
    out[OPEN_ARRIVAL] = [radial_rect(ctx, ARRIVAL_DEG, ARRIVAL_R0, ARRIVAL_R1, ARRIVAL_WELL_W)]
    log("%s deck: the lift at %s's footprint, the spiral %.1f m square at archive %s" % (
        PROVISIONAL, STAGE_LIFT_ID, SPIRAL_SIDE, SPIRAL_CENTRE))
    out[OPEN_DECK] = _deck(ctx)
    return out


def _polygon(points: Sequence[Sequence[float]], name: str) -> Polygon:
    """A stadium_heads polygon as plan points; a ValueError unless it is counter-clockwise, as the contract has it."""
    poly = [(float(p[0]), float(p[1])) for p in points]
    if len(poly) < geom.MIN_POLYGON_SIDES or geom.polygon_area(poly) <= geom.AREA_EPS or not _is_ccw(poly):
        raise ValueError("seoul_stadium: %s.%s's %s is not a counter-clockwise polygon" % (BELOW, STADIUM_HEADS, name))
    return poly


def _is_ccw(poly: Sequence[geom.Point]) -> bool:
    return sum(p[0] * q[1] - q[0] * p[1] for p, q in zip(poly, list(poly[1:]) + [poly[0]])) > 0


def _step_off(record: dict[str, Any]) -> StepOff:
    s = record[HEAD_STEP_OFF]
    return StepOff(float(s[STEP_X]), float(s[STEP_Y]), float(s[STEP_YAW]))


def heads_openings(heads: dict[str, Any]) -> Openings:
    """The wells', arrival's and deck's openings and step-offs from s5's stadium_heads record (module docstring)."""
    wells = sorted(heads[HEADS_CONCOURSE], key=lambda r: r[HEAD_NAME])
    arrival, lift, spiral = heads[HEADS_ARRIVAL], heads[HEADS_DECK_LIFT], heads[HEADS_DECK_SPIRAL]
    pieces = [_polygon(p, "%s piece %d" % (spiral[HEAD_NAME], n)) for n, p in enumerate(spiral[HEAD_PIECES], start=1)]
    return {OPEN_WELLS: [_polygon(r[HEAD_POLY], r[HEAD_NAME]) for r in wells],
            OPEN_WELL_STEPS: [_step_off(r) for r in wells],
            OPEN_ARRIVAL: [_polygon(arrival[HEAD_POLY], arrival[HEAD_NAME])],
            OPEN_ARRIVAL_STEPS: [_step_off(arrival)],
            OPEN_DECK: [_polygon(lift[HEAD_POLY], lift[HEAD_NAME])] + pieces,
            OPEN_DECK_STEPS: [_step_off(spiral)]}


def peer_openings(ctx: Any, log: Log = print) -> Openings:
    out: Openings = {OPEN_RISERS: _risers(ctx)}
    below = sibling(BELOW, log=None)
    if below is not None and hasattr(below, STADIUM_HEADS):
        out.update(heads_openings(getattr(below, STADIUM_HEADS)(ctx)))
    else:
        out.update(_provisional(ctx, log))
    return out


# --- the towers' joints ---------------------------------------------------------------------------------------------
def tower_joint(ctx: Any, name: str, log: Optional[Log] = None) -> dict[str, Any]:
    """The joint record of the tower `name` (module docstring): s4's when seoul_towers has joint(), else the
    stand-in."""
    mod = sibling(TOWERS, log=None)
    if mod is not None and hasattr(mod, TOWER_JOINT):
        return getattr(mod, TOWER_JOINT)(ctx, name)
    if log is not None:
        log("%s joint %s: %s.%s is not here; s4's centre, face ends and terrace ends from %s, ring and terrace at %g "
            "studs, the rest derived" % (PROVISIONAL, name, TOWERS, TOWER_JOINT, S4_SOURCE, JOINT_TOP))
    return _provisional_joint(ctx, name)


def to_archive(ctx: Any, p: Sequence[float]) -> geom.Point:
    """A plan point (studs) in archive metres: ctx.xy inverted."""
    o, ex, ey = ctx.xy(0.0, 0.0), ctx.xy(1.0, 0.0), ctx.xy(0.0, 1.0)
    a, b = (ex[0] - o[0], ex[1] - o[1]), (ey[0] - o[0], ey[1] - o[1])
    det = a[0] * b[1] - a[1] * b[0]
    dx, dy = p[0] - o[0], p[1] - o[1]
    return ((dx * b[1] - dy * b[0]) / det, (a[0] * dy - a[1] * dx) / det)


def archive_angle(ctx: Any, p: Sequence[float]) -> float:
    """A plan point's archive angle about the stadium's centre, degrees in [0, 360)."""
    x, y = to_archive(ctx, p)
    return math.degrees(math.atan2(y, x)) % FULL_TURN


def wrap(deg: float) -> float:
    """An angle in (-180, 180]."""
    a = (deg + HALF_TURN) % FULL_TURN - HALF_TURN
    return HALF_TURN if a == -HALF_TURN else a


def ngon_reach(vertex_r: float, deg: float) -> float:
    """How far the ray at archive angle deg runs to the dims.RING_FACETS-gon of this vertex radius (metres)."""
    half = dims.BAY_DEG / 2
    mid = dims.RING_PHASE + (math.floor((deg - dims.RING_PHASE) / dims.BAY_DEG) + 0.5) * dims.BAY_DEG
    return vertex_r * math.cos(math.radians(half)) / math.cos(math.radians(deg - mid))


def _plan_polar(ctx: Any, r: float, deg: float) -> geom.Point:
    a = math.radians(deg)
    return ctx.xy(r * math.cos(a), r * math.sin(a))


def nearest_gallery(ctx: Any, p: Sequence[float]) -> tuple[str, float]:
    """The dims.GALLERIES key and bearing nearest a plan point's archive angle."""
    a = archive_angle(ctx, p)
    key, deg, _ = min(dims.GALLERIES, key=lambda g: abs(wrap(a - g[1])))
    return key, deg


def towers_by_gallery(ctx: Any, records: dict[str, dict[str, Any]]) -> dict[str, str]:
    """Each joint's key -> the tower whose record's centre is nearest its bearing; a ValueError unless each joint gets
    exactly one tower."""
    out: dict[str, str] = {}
    for name, record in records.items():
        key, _ = nearest_gallery(ctx, record[J_CENTRE])
        if key in out:
            raise ValueError("seoul_stadium: %s and %s both stand nearest joint %s" % (out[key], name, key))
        out[key] = name
    missing = [g[0] for g in dims.GALLERIES if g[0] not in out]
    if len(missing) > 0:
        raise ValueError("seoul_stadium: no tower stands at joint %s" % ", ".join(missing))
    return out


def joints_at(ctx: Any, log: Optional[Log] = None) -> list[Joint]:
    """Per dims.GALLERIES row, the tower standing there and its joint record (module docstring)."""
    records = {name: tower_joint(ctx, name, log) for name in TOWER_NAMES}
    at = towers_by_gallery(ctx, records)
    return [Joint(key, deg, at[key], records[at[key]]) for key, deg, _ in dims.GALLERIES]


def _stand_in_ring(ctx: Any, name: str, ends: list[dict[str, Any]]) -> list[geom.Point]:
    """The stand-in foot ring with its base: from the first end's outer point an arc about the tower's centre the far
    way round to the second end's outer point (its radius eased between theirs), then the two inner points."""
    c = JOINT_CENTRE[name]
    root = ctx.xy(0.0, 0.0)

    def about(p: Sequence[float]) -> float:
        return math.degrees(math.atan2(p[1] - c[1], p[0] - c[0]))

    a0, a1 = about(ends[0][E_OUTER]), about(ends[1][E_OUTER])
    sweep = (a1 - a0) % FULL_TURN
    if (about(root) - a0) % FULL_TURN < sweep:
        raise ValueError("seoul_stadium: %s's stand-in ring would sweep through the stadium" % name)
    steps = max(1, math.ceil(sweep / RING_ARC_STEP))
    r0, r1 = math.dist(c, ends[0][E_OUTER]), math.dist(c, ends[1][E_OUTER])
    arc = []
    for i in range(steps + 1):
        f = i / steps
        a = math.radians(a0 + f * sweep)
        r = r0 + f * (r1 - r0)
        arc.append((c[0] + r * math.cos(a), c[1] + r * math.sin(a)))
    return arc + [ends[1][E_INNER], ends[0][E_INNER]]


def _provisional_joint(ctx: Any, name: str) -> dict[str, Any]:
    """The stand-in joint record in s4's shape (tower_joint): s4's centre, face ends (set on the end rays at their
    distances, as s4's are the rays' crossings) and terrace ends, the rest derived from dims as s4's joint() derives
    it."""
    import seoul_stadium_drum as drum  # the arch's two joints; loaded here, as the drum imports this module

    key, bearing = nearest_gallery(ctx, JOINT_CENTRE[name])
    rays = [bearing + side * dims.JOINT_HALF_DEG for side in (-1.0, 1.0)]
    edges = [_plan_polar(ctx, ngon_reach(dims.FIN_R0, a), a) for a in rays]
    root = ctx.xy(0.0, 0.0)
    face = [_plan_polar(ctx, math.dist(root, p) / ctx.studs(1.0), a) for p, a in zip(JOINT_FACE[name], rays)]
    seam = [_plan_polar(ctx, dims.FIN_R0, dims.RING_PHASE + k * dims.BAY_DEG) for k in range(dims.RING_FACETS)]
    inside = sorted((wrap(archive_angle(ctx, p) - bearing), p) for p in seam
                    if abs(wrap(archive_angle(ctx, p) - bearing)) < dims.JOINT_HALF_DEG)
    plinth = dims.outer_apothem() / math.cos(math.radians(dims.BAY_DEG / 2))
    gaps = [math.dist(root, p) - ctx.studs(ngon_reach(plinth, a)) for p, a in zip(face, rays)]
    ends = [{E_INNER: tuple(i), E_OUTER: tuple(o)} for i, o in JOINT_ENDS[name]]
    arch = None
    if key in (drum.ARCH_FROM, drum.ARCH_TO):
        arch = min((e[E_OUTER] for e in ends), key=lambda p: abs(wrap(archive_angle(ctx, p) - dims.ARRIVAL[1])))
    return {J_CENTRE: JOINT_CENTRE[name], J_FACE: face,
            J_OPENING: {O_HALF: dims.JOINT_HALF_DEG, O_EDGES: edges, O_WIDTH: math.dist(*edges)},
            J_SEAM: seam, J_CRESCENT: edges[:1] + [p for _, p in inside] + edges[1:] + face[::-1], J_GAPS: gaps,
            J_RING: {R_OUTLINE: _stand_in_ring(ctx, name, ends), R_TOP: JOINT_TOP},
            J_TERRACE: {T_Z: JOINT_TOP, T_ENDS: ends}, J_ARCH: arch}


def _segment_distance(a: geom.Point, b: geom.Point, p: geom.Point) -> float:
    d = (b[0] - a[0], b[1] - a[1])
    t = ((p[0] - a[0]) * d[0] + (p[1] - a[1]) * d[1]) / (d[0] * d[0] + d[1] * d[1])
    t = min(1.0, max(0.0, t))
    return math.dist(p, (a[0] + t * d[0], a[1] + t * d[1]))


def step_edge(ctx: Any, edges: Sequence[tuple[geom.Point, geom.Point]], step: geom.Point) -> int:
    """The index of the edge nearest the step-off point; a ValueError when none is within STEP_OFF_TOL of it."""
    dists = [_segment_distance(a, b, step) for a, b in edges]
    k = min(range(len(dists)), key=lambda i: dists[i])
    if dists[k] > ctx.studs(STEP_OFF_TOL):
        raise ValueError("seoul_stadium: the step-off %s is %.3f studs from its opening's nearest edge (at most %.3f)"
                         % (step, dists[k], ctx.studs(STEP_OFF_TOL)))
    return k


# --- checks --------------------------------------------------------------------------------------------------------
Decoded = dict[str, list[Any]]


def _col(key: str, name: str) -> int:
    """A field's position in a decoded row (seoul_rows FIELDS)."""
    return rows.FIELDS[key].index(name)


def _decode(tables: dict[str, Any]) -> tuple[Any, Decoded]:
    """The section's row tables through seoul_rows.reader: the reader and its decoded rows (read once per checks)."""
    read = rows.reader(tables)
    return read, read.decoded()


def _sibling_checks(ctx: Any, tables: dict[str, Any]) -> tuple[list[Check], set[str]]:
    out: list[Check] = []
    ran = {b[BUILT_MODULE] for b in tables.get(BUILT_KEY, [])}
    for name in SIBLINGS:
        if name not in ran:
            out.append((True, "%s %s (not yet written): its checks are skipped" % (PENDING, name)))
            continue
        mod = sibling(name)
        if mod is None:
            out.append((False, "%s ran in section() but is gone now" % name))
            continue
        out += mod.checks(ctx, tables)
    return out, ran


def _check_metas(d: Decoded) -> list[Check]:
    meta = _col(rows.KEY_PARTS, "meta")
    bad = [i for i, row in enumerate(d[rows.KEY_PARTS], start=1) if row[meta] <= 0]
    return [(len(bad) == 0, "every part carries a Meta row (%d without: %s)" % (len(bad), bad[:MAX_LISTED]))]


def _s2_ids(ctx: Any) -> set[str]:
    return {k for k in ctx.objects if (k.startswith(S2_PREFIXES) or k in S2_IDS) and k not in S5_STAGE_IDS}


def _check_coverage(ctx: Any, tables: dict[str, Any], d: Decoded, complete: bool) -> list[Check]:
    source = _col(rows.KEY_META, "sourceId")
    used = {m[source] for m in d[rows.KEY_META]}
    left_out = {o[OMITTED_ID] for o in tables.get(OMITTED_KEY, [])}
    mine = _s2_ids(ctx)
    missing = sorted(mine - used - left_out)
    foreign = sorted((used | left_out) & set(ctx.objects) - mine)
    out: list[Check] = [(len(foreign) == 0, "no other builder's archive id (%d: %s)" % (
        len(foreign), foreign[:MAX_LISTED]))]
    if complete:
        out.append((len(missing) == 0, "every s2 archive object built or omitted (%d of %d missing: %s)" % (
            len(missing), len(mine), missing[:MAX_LISTED])))
    else:
        out.append((True, "%s coverage, modules not yet written (%d of %d s2 archive ids unbuilt)" % (
            PENDING, len(missing), len(mine))))
    return out


def _top(models: list[Any], index: int) -> int:
    parent = _col(rows.KEY_MODELS, "parent")
    while index != 0 and models[index - 1][parent] != 0:
        index = models[index - 1][parent]
    return index


def _model_name(models: list[Any], index: int) -> str:
    return "(section)" if index == 0 else models[index - 1][_col(rows.KEY_MODELS, "name")]


def _check_models(d: Decoded) -> list[Check]:
    import seoul_plan  # the core's chunk size (its CHUNK); loaded here so the section's import stays light

    models = d[rows.KEY_MODELS]
    col = _col(rows.KEY_PARTS, "model")
    per_model: dict[int, int] = {}
    per_top: dict[int, int] = {}
    for row in d[rows.KEY_PARTS]:
        per_model[row[col]] = per_model.get(row[col], 0) + 1
        top = _top(models, row[col])
        per_top[top] = per_top.get(top, 0) + 1
    big = sorted((n, _model_name(models, m)) for m, n in per_model.items() if n > seoul_plan.CHUNK)
    out: list[Check] = [(len(big) == 0, "every model at most %d parts (%d over: %s)" % (
        seoul_plan.CHUNK, len(big), big[-MAX_LISTED:]))]
    for top, n in sorted(per_top.items()):
        out.append((True, "%s holds %d parts" % (_model_name(models, top), n)))
    return out


def _check_budgets(tables: dict[str, Any], read: Any) -> list[Check]:
    counts = {b[BUILT_MODULE]: b[BUILT_PARTS] for b in tables.get(BUILT_KEY, [])}
    out: list[Check] = []
    for label, budget, modules in BUDGETS:
        n = sum(counts.get(m, 0) for m in modules)
        out.append((n <= BUDGET_LIMIT * budget, "%s %d parts (answer 39 item 6: about %d, at most %d)" % (
            label, n, budget, BUDGET_LIMIT * budget)))
    out.append((True, "%d parts in all" % read.count()))
    return out


def _check_signs(d: Decoded) -> list[Check]:
    text = _col(rows.KEY_SIGNS, "text")
    bad = [s[text] for s in d[rows.KEY_SIGNS] if rows.MIDDLE_DOT in s[text]]
    return [(len(bad) == 0, "no sign text with the middle dot (%d: %s)" % (len(bad), bad[:MAX_LISTED]))]


def _describe(read: Any, index: int) -> str:
    row = read.part(index)
    meta, model = row[_col(rows.KEY_PARTS, "meta")], row[_col(rows.KEY_PARTS, "model")]
    source = read.meta(meta)["source_id"] if meta > 0 else "(no meta)"
    return "row %d (%s, %s)" % (index, "(section)" if model == 0 else read.model(model)["name"], source)


def _listed(read: Any, offenders: list[tuple[int, int, float]], unit: str) -> str:
    listed = ["%s and %s, %.4f %s" % (_describe(read, i), _describe(read, j), v, unit)
              for i, j, v in offenders[:MAX_LISTED]]
    return ": " + "; ".join(listed) if len(listed) > 0 else ""


def _check_coplanar(read: Any, d: Decoded) -> list[Check]:
    found = sc.coplanar(d[rows.KEY_PARTS], rows.corners)
    offenders = found["offenders"]
    return [(len(offenders) == 0, "no coplanar overlap (%d parts compared, %d cylinders and balls left out; "
             "%d offenders%s)" % (found["checked"], found["skipped"], len(offenders),
                                  _listed(read, offenders, "sq studs")))]


def _check_solids(read: Any, d: Decoded) -> list[Check]:
    found = sc.solids(d[rows.KEY_PARTS], rows.corners)
    offenders = found["offenders"]
    return [(len(offenders) == 0, "no two parts interpenetrate (%d parts compared, %d cylinders and balls left out; "
             "%d offenders%s)" % (found["checked"], found["skipped"], len(offenders),
                                  _listed(read, offenders, "studs deep")))]


def _check_deck_openings(ctx: Any) -> list[Check]:
    centre = ctx.xy(0.0, 0.0)
    limit = ctx.studs(dims.OPENINGS_INSIDE_R)
    deck = peer_openings(ctx, log=lambda _line: None)[OPEN_DECK]
    reach = max(math.dist(centre, p) for poly in deck for p in poly)
    apart = all(_overlap_area(a, b) <= geom.AREA_EPS for i, a in enumerate(deck) for b in deck[i + 1:])
    return [(reach <= limit and apart, "the deck's %d openings apart and inside r %.1f studs (reach %.1f)" % (
        len(deck), limit, reach))]


def _overlap_area(a: Polygon, b: Polygon) -> float:
    clip = geom.clip_convex(a, b)
    return geom.polygon_area(clip) if len(clip) >= geom.MIN_POLYGON_SIDES else 0.0


# --- the walkability round every stair and lift head ----------------------------------------------------------------
WalkSpec = tuple[sc.WalkHead, list[Polygon]]   # a head and the openings round it that block walking (all but its own)


def _strip(poly: Polygon, k: int, depth: float) -> Polygon:
    """The strip `depth` deep off edge k of a CCW polygon, outward, CCW."""
    a, b = poly[k], poly[(k + 1) % len(poly)]
    length = math.dist(a, b)
    n = ((b[1] - a[1]) / length * depth, -(b[0] - a[0]) / length * depth)
    return [a, (a[0] + n[0], a[1] + n[1]), (b[0] + n[0], b[1] + n[1]), b]


def _archive_deg(ctx: Any, poly: Polygon) -> float:
    """The archive angle of a plan polygon's centre round the stadium's."""
    c, o = (sum(p[0] for p in poly) / len(poly), sum(p[1] for p in poly) / len(poly)), ctx.xy(0.0, 0.0)
    return (math.degrees(math.atan2(c[1] - o[1], c[0] - o[0])) - ctx.yaw(0.0)) % FULL_TURN


def _floor_heads(ctx: Any, openings: Openings) -> list[WalkSpec]:
    """The concourse wells' and the arrival well's heads: each well grown by the floor's head reach, the walkway
    LANE_W, the step-off lane LANE_W deep off the floor's step-off side."""
    import seoul_plan  # the house's door height (Plan.luau); loaded here so the section's import stays light
    import seoul_stadium_entrances as ent  # grow; loaded here, as the section modules import this one
    import seoul_stadium_floor as fl

    reach, lane = fl.head_reach(ctx), ctx.studs(fl.LANE_W)
    holes = [p for key in (OPEN_RISERS, OPEN_WELLS, OPEN_ARRIVAL) for p in openings[key]]
    out: list[WalkSpec] = []
    for n, spec in enumerate(fl.head_specs(openings)):
        grown = ent.grow(spec.poly, reach)
        well = n < len(openings[OPEN_WELLS])
        name = WELL_HEAD_NAME % _archive_deg(ctx, spec.poly) if well else ARRIVAL_HEAD_NAME
        head = sc.WalkHead(name, [spec.poly], [grown], lane, _strip(grown, fl.step_side(ctx, spec), lane),
                           ctx.z(dims.SLAB_TOP), fl.INLAY_RISE, seoul_plan.CP["P"][PLAN_DOOR_H])
        out.append((head, [p for p in holes if p is not spec.poly]))
    return out


def _deck_heads(ctx: Any, openings: Openings, tables: dict[str, Any]) -> list[WalkSpec]:
    """The deck's heads: the lift's footprint grown by the stage's trim, the spiral stair's pieces by its trim and
    guard shoe; one head when the two touch (one opening, one guard), else two. The walkway is the house's aisle
    minimum; the spiral's step-off lane LANE_W deep off the edge the stage's step-off stands on."""
    import seoul_plan
    import seoul_stadium_entrances as ent
    import seoul_stadium_floor as fl
    import seoul_stadium_stage as stage  # its trim and shoe widths and the step-off it built with

    record = tables.get(stage.RECORD_KEY)
    if record is None:
        return []
    deck = openings[OPEN_DECK]
    lift = ent.grow(deck[0], ctx.studs(stage.TRIM_W))
    stair = [ent.grow(p, ctx.studs(stage.TRIM_W + stage.SHOE_D)) for p in deck[1:]]
    step = record[STAGE_OPENINGS][STAGE_STEP_OFF]
    edges = [(i, j) for i, p in enumerate(deck[1:]) for j in range(len(p))]
    i, j = edges[step_edge(ctx, [(deck[1 + i][j], deck[1 + i][(j + 1) % len(deck[1 + i])]) for i, j in edges],
                           (step[0], step[1]))]
    lane = _strip(stair[i], j, ctx.studs(fl.LANE_W))
    kw = {"walk": seoul_plan.CP["P"][PLAN_CLEAR_AISLE], "floor": ctx.z(dims.STAGE_TOP), "flush": fl.INLAY_RISE,
          "height": seoul_plan.CP["P"][PLAN_DOOR_H]}
    if any(sc.polygon_distance(lift, p) <= sc.OWN_TOL for p in stair):
        return [(sc.WalkHead(DECK_JOINT_NAME, list(deck), [lift] + stair, lane=lane, **kw), [])]
    return [(sc.WalkHead(DECK_LIFT_NAME, [deck[0]], [lift], lane=None, **kw), list(deck[1:])),
            (sc.WalkHead(DECK_SPIRAL_NAME, list(deck[1:]), stair, lane=lane, **kw), [deck[0]])]


def _peer_blockers(ctx: Any) -> tuple[list[sc.Blocker], dict[str, Any], str]:
    """Every other section's part rows as Blockers (owner its SeoulPlan key), from the tables ctx holds when these
    checks run; a reader per section counted; and a note naming each other section, counted or not and why."""
    import seoul_plan  # the sections' keys and order; loaded here so the section's import stays light

    found: list[sc.Blocker] = []
    readers: dict[str, Any] = {}
    notes: list[str] = []
    for key, stem in seoul_plan.SECTIONS:
        if stem == OWN_STEM:
            continue
        table = ctx.tables.get(key)
        if table is None:
            notes.append("%s not run before these checks, not counted" % key)
        elif rows.KEY_PARTS not in table:
            notes.append("%s %s, nothing counted" % (key, "not yet written" if len(table) == 0 else "has no part rows"))
        else:
            read = rows.reader(table)
            readers[key] = read
            found += sc.blockers(read.decoded()[rows.KEY_PARTS], rows.corners, owner=key)
            notes.append("%s's %d parts counted" % (key, read.count()))
    return found, readers, "; ".join(notes)


def _blocker_name(readers: dict[str, Any], b: Optional[sc.Blocker]) -> str:
    """A blocker for a walk line: an opening, the section's own row described, or another section's likewise."""
    if b is None or b.row == 0:
        return "an opening"
    described = _describe(readers[b.owner], b.row)
    return described if b.owner == sc.OWN_SECTION else "%s %s" % (b.owner, described)


def _blocker_row(b: sc.Blocker) -> str:
    return "row %d" % b.row if b.owner == sc.OWN_SECTION else "%s row %d" % (b.owner, b.row)


def _check_walk(ctx: Any, tables: dict[str, Any], read: Any, d: Decoded) -> list[Check]:
    """The walkability round every stair and lift head (seoul_stadium_checks.walk_round), a line per head."""
    openings = peer_openings(ctx, log=lambda _line: None)
    peers, readers, note = _peer_blockers(ctx)
    readers[sc.OWN_SECTION] = read
    parts = sc.blockers(d[rows.KEY_PARTS], rows.corners) + peers
    out: list[Check] = []
    deck = _deck_heads(ctx, openings, tables)
    if len(deck) == 0:
        out.append((True, "%s the deck's heads: the stage's record is not in the section (its module not yet "
                    "written), skipped" % PENDING))
    for head, holes in _floor_heads(ctx, openings) + deck:
        r = sc.walk_round(head, parts + [sc.opening(p) for p in holes])
        lane = ("none" if head.lane is None else "clear" if len(r.lane_hits) == 0
                else "blocked by %s" % ", ".join(_blocker_row(b) for b in r.lane_hits[:MAX_LISTED]))
        out.append((r.ok, "walkable round the %s: clearance %.2f studs (at least %g; nearest %s), step-off lane %s, "
                    "ring of %d samples %s; other sections: %s" % (
                        head.name, r.clearance, head.walk, _blocker_name(readers, r.nearest), lane, r.samples,
                        "clear" if r.ring_hits == 0 else "%d on a blocker" % r.ring_hits, note)))
    return out


def _section_checks(ctx: Any, tables: dict[str, Any], complete: bool) -> list[Check]:
    joints = importlib.import_module(JOINTS_MODULE)  # loaded here: it imports this module
    read, d = _decode(tables)
    return (_check_metas(d) + _check_coverage(ctx, tables, d, complete) + _check_models(d)
            + _check_budgets(tables, read) + _check_signs(d) + _check_coplanar(read, d)
            + _check_solids(read, d) + _check_deck_openings(ctx) + _check_exit_columns(ctx)
            + joints.checks(ctx, read, d) + _check_walk(ctx, tables, read, d))


def checks(ctx: Any, tables: dict[str, Any]) -> list[Check]:
    out, ran = _sibling_checks(ctx, tables)
    return out + _section_checks(ctx, tables, complete=ran == set(SIBLINGS))
