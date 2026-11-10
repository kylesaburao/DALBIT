"""The Seoul 2100 stadium shell's section (brief 42, s2): the facade seoul_plan.py loads as `seoul_stadium`. It owns
the section's assembly (one rows writer through the five section modules, in order), the openings other builders cut
into s2's floors (`peer_openings`), the towers' joints with the drum (`tower_joint`, s4's), the numbers peers read
(`interfaces`), the archive objects deliberately not built (`omitted`), and the section's checks across modules.

API (seoul_plan's section contract):
- section(ctx) -> dict: w = ctx.rows(); openings = peer_openings(ctx); each tower's joint (joints_at through
  tower_joint, printing a PROVISIONAL line per tower while s4's is not here); then seoul_stadium_floor,
  seoul_stadium_drum, seoul_stadium_entrances, seoul_stadium_lobby, seoul_stadium_stage, seoul_stadium_wall and
  seoul_stadium_wall_forks, each
  `build(ctx, w, openings) -> dict` of extra tables, in that order. Returns w.tables() plus every module's extra tables
  (a key two modules return is an error, except OMITTED, whose lists are joined), every part locked (FLAG_STRUCTURAL)
  but the stage's fixtures (seoul_stadium_stage.UNLOCKED_MODELS: the DJ sets and their reveals), plus:
    entrances   the entrances module's records {key, sourceId, kind, x, y, inX, inY, yaw, width} ([] until it exists)
    interfaces  plan studs peers read: washR, washZ0, washZ1 (s3's wash mounts on the concourse roof's inner fascia),
                drumTop, finR (the fins' outer radius), glazingR (the glazing's outer face), slabBottom, deckTop,
                deckBottom, deckOpeningR (s5's heads stay inside it), djStandR (the archive counters' stand ring,
                seoul_stadium_djgear.dj_stand_r); brief 53's podium: stageR (dims.PODIUM_R), parapetR (its parapet's
                inner face, dims.PARAPET_INNER_R), parapetCentreR (its centreline, where the stage jets stand),
                parapetTop (its top), djSets (seoul_stadium_djsets.dj_sets: the two DJ sets and their stands, the main
                one first), djWalkR0 and djWalkR1 (the DJs' walk band: seoul_stadium_djsets.dj_walk_r -/+ Plan.luau's
                CLEAR_AISLE / 2), djWalkVia (the plan yaw of the side the DJs walk round, dims.DJ_WALK_VIA_DEG)
                and, with the stage built, djApproach (seoul_stadium_djsets.approach: each stand's walk from the
                spiral stair's step-off)
    omitted     [{id, reason}]: archive objects deliberately not built (omitted(ctx))
    built       [{module, parts}]: the modules that ran, in order, and the Parts rows each added (rows are appended
                in that order, so module k owns the rows after the first k - 1 modules' counts)
  A module whose file is not yet written prints `PENDING <module>` and is skipped. Without s5's heads
  (peer_openings raises HeadsMissing) it builds no module and returns entrances, interfaces, omitted, built ([]) and
  MISSING_KEY (the missing interface's name, BELOW.STADIUM_HEADS), printing one line saying so.
- peer_openings(ctx, log=print) -> Openings: plan-stud convex polygons (CCW vertex lists), a list per POLYGON_KEYS
  key: OPEN_RISERS (s3's eight service risers), OPEN_WELLS (s5's three concourse stair wells, in its records' name
  order), OPEN_ARRIVAL (s5's arrival stair well), OPEN_DECK (the deck's opening: the spiral stair's opening
  as convex pieces whose union is the opening, none overlapping), and the
  step-offs, each list parallel to its polygons: OPEN_WELL_STEPS, OPEN_ARRIVAL_STEPS and OPEN_DECK_STEPS (the
  spiral's one), as StepOff records. The wells, the arrival well and the deck come only from s5's
  seoul_below.stadium_heads(ctx) (heads_openings); an absent seoul_below, or one without stadium_heads, raises
  HeadsMissing. The risers come only from s3's seoul_production.riser_boxes(ctx); an absent seoul_production, or one
  without riser_boxes, raises ImportError. OPEN_LOBBIES (always present, not one of POLYGON_KEYS, possibly empty):
  the concourse slab's pieces under the towers' lobby floors (seoul_stadium_joints.lobby_cuts on tower_lobbies'
  outlines), [] while s4's lobby module is not here; `log` prints only LOBBY_PROVISIONAL then (the seam alone stops
  the slab).
- heads_openings(heads) -> Openings: the wells', arrival's and deck's keys above from a stadium_heads record (s5's
  contract: "concourse" and "arrival" records {name, poly, step_off {x, y, yaw}},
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
  arch_spring (the outer end nearer the arrival, for the two towers beside the entrance arch, which springs from
  their joints' edges, seoul_stadium_drum.Arch; None for the other). The stand-in's ring outline is an arc about the
  centre through the terrace ends' outer points, closed by the line between their inner points (s4's follows the
  tower's base), its face the face's two end points; the rest is s4's.
- tower_lobbies(ctx, log=None) -> dict[name, Lobby] or None: each tower's lobby floor from s4's
  seoul_towers_lobby_design_plan.design_lobby(ctx, name), one call per TOWER_NAMES name (s4's nameEn), keyed by it:
  Lobby(outline: its "lobby" polygon, plan studs; z0, z1: its "z" floor_bottom and floor_top). None, printing
  LOBBY_PROVISIONAL through `log`, while that module is not here; the module here without design_lobby raises
  ImportError. A name s4 does not know raises its ValueError.
- joints_at(ctx, log=None) -> list[Joint]: per dims.GALLERIES row, in its order, Joint(key, deg, name, record): the
  tower standing there and its record. Which tower stands at which bearing follows the data: towers_by_gallery(ctx,
  records) puts each tower at the joint bearing nearest its record's centre (a ValueError unless each joint gets one).
- radial_rect(ctx, deg, r0, r1, across) -> plan polygon: the rectangle r0..r1 out along archive angle deg, `across`
  wide, centred on the ray (archive metres).
- step_edge(ctx, edges, step) -> int: the index of the edge (a pair of plan points) nearest a step-off point; a
  ValueError when none lies within STEP_OFF_TOL of it (the floor's and the stage's open side).
- checks(ctx, tables) -> list[(bool, str)]: when the table carries MISSING_KEY, exactly one FAIL naming the missing
  interface (seoul_below.stadium_heads) and nothing else; otherwise each module's checks(ctx, tables), then the
  section's (_section_checks: metas, the lock, coverage, models, budgets, signs, no coplanar overlap, no two parts
  interpenetrating, the deck's openings, the exit columns, seoul_stadium_joints' checks on every part (the joints'
  half-angles against s4's, the towers' footprints and foot rings clear, each joint's arc and lanes walkable, no slab
  under a tower's lobby floor), and seoul_stadium_walk's walkability round every stair head, and
  seoul_stadium_heads' match of each opening to its Heads points and its check that no part stands in a Below stair's
  treads), which read the encoded row tables only through seoul_rows.reader(tables).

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
WALL = "seoul_stadium_wall"              # brief 56: the outer wall (piers, louvres, ring, joint and arch beams)
FORKS = "seoul_stadium_wall_forks"       # brief 56: the forks from the ring beam to the roof's mouth edge beams
FORK_RUNS = "seoul_stadium_wall_fork_runs"   # brief 56 item 17: the forks' white lines as show runs (after FORKS)
JOINTS_MODULE = "seoul_stadium_joints"   # the joints' geometry and checks (not a section module: it writes no rows)
WALK_MODULE = "seoul_stadium_walk"       # the walkability round every stair head (a check, writes no rows)
HEADS_MODULE = "seoul_stadium_heads"     # each opening against s5's Heads points, and Below's treads clear (a check)
# The lobby's ceiling reads the entrances' parts from the writer; the wall and its forks read no peer's rows; the fork
# runs read the forks' line models.
SIBLINGS = (FLOOR, DRUM, ENTRANCES, LOBBY, STAGE, WALL, FORKS, FORK_RUNS)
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
OPEN_LOBBIES = "lobbies"   # the concourse slab's pieces under the towers' lobby floors (answer 113 item 4)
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
OMIT_PIER_COLUMN_REASON = "brief 56 item 13: an outer pier at grade stands on this column's line, in its place"
OMIT_ARRIVAL_JAMB_REASON = "brief 56 item 37: the arrival's piers at 264 and 276 replace its portal jambs"

# --- s3's risers: seoul_production.riser_boxes(ctx), required ------------------------------------------------------
PRODUCTION = "seoul_production"
RISER_BOXES = "riser_boxes"
RISER_CENTRE, RISER_SIZE, RISER_YAW = "C", "S", "Yaw"  # riser_boxes' record fields: plan studs and plan degrees

# --- s5's stair heads: seoul_below.stadium_heads(ctx), required (docs/builders/s2.md "Interfaces") -----------------
BELOW = "seoul_below"
STADIUM_HEADS = "stadium_heads"
MISSING_KEY = "missing"   # the section table's key naming the missing interface when section() built nothing
HEADS_CONCOURSE, HEADS_ARRIVAL, HEADS_DECK_SPIRAL = "concourse", "arrival", "deck_spiral"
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


# --- s4's lobby floors: seoul_towers_lobby_design_plan.design_lobby(ctx, name) per TOWER_NAMES name ---------------
LOBBY_PLAN = "seoul_towers_lobby_design_plan"
DESIGN_LOBBY = "design_lobby"
P_LOBBY, P_Z = "lobby", "z"                # design_lobby's lobby floor outline and its z values
Z_FLOOR_BOTTOM, Z_FLOOR_TOP = "floor_bottom", "floor_top"
LOBBY_PROVISIONAL = ("%s lobbies: %s is not here; the concourse slab stops at the seam inside each joint's arc, cut by "
                     "no lobby outline" % (PROVISIONAL, LOBBY_PLAN))


class Lobby(NamedTuple):
    """A tower's lobby floor (s4's design_lobby): its outline (plan studs, CCW) and its slab's bottom and top."""
    outline: Polygon
    z0: float
    z1: float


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

# --- the stage spiral's core (s5's: the archive's access footprint below the deck) ---------------------------------
STAGE_CORE_ID = "stage.access_lift.001"

# --- the omitted list's settled ids and the section's own share of the archive -------------------------------------
S2_PREFIXES = ("stadium.", "stage.", "operations.exit_threshold.")
S2_IDS = ("site.grade_slab.001", "site.concourse_slab.001", "site.drainage_channel.001")
# stage.* objects below the deck are s5's (the spiral's core and the pit, docs/builders/s2.md)
S5_STAGE_IDS = (STAGE_CORE_ID, "stage.stage_service_pit.001")

# --- answer 39 item 6's part budgets: (label, parts, the modules charged) -----------------------------------------
WALL_BUDGET = 3992    # brief 56 item 30: the outer wall's own line, at the count it builds (seoul_stadium_wall_checks)
FORKS_BUDGET = 4089   # brief 56 item 30: the forks' own line, at the count they build (seoul_stadium_wall_forks)
BUDGETS = (("drum, concourse and entrances", 6500, (DRUM, ENTRANCES, LOBBY)),
           ("outer wall (brief 56 item 30, its own line)", WALL_BUDGET, (WALL,)),
           ("the wall's forks (brief 56 item 30, their own line)", FORKS_BUDGET, (FORKS,)),
           ("floor and DJ platform", 3000, (FLOOR, STAGE)))
BUDGET_LIMIT = 1.5    # a group fails above this many times its budget
MAX_LISTED = 5        # offenders listed per failing check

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
    out += [{OMITTED_ID: c, OMITTED_REASON: OMIT_PIER_COLUMN_REASON} for c in _pier_columns(ctx)]
    out += [{OMITTED_ID: j, OMITTED_REASON: OMIT_ARRIVAL_JAMB_REASON} for j in _arrival_jambs()]
    return out


def _arrival_jambs() -> list[str]:
    """The entrances' house ids of the arrival's two portal jambs, which its piers replace."""
    import seoul_stadium_entrances as ent  # loaded here: it imports this module

    return [ent.ARRIVAL_JAMB_ID % n for n in range(1, len(ent.ARRIVAL_JAMB_SIDES) + 1)]


def _pier_columns(ctx: Any) -> list[str]:
    """The archive's perimeter columns standing on the line of an outer pier at grade (seoul_stadium_wall_grid)."""
    import seoul_stadium_wall_grid as grid  # loaded here: the grid reads the drum, which imports this module

    grade = [p.bearing for p in grid.table(ctx) if p.kind in grid.GRADE_KINDS]
    out = []
    for obj in ctx.role("perimeter_column"):
        x, y = obj["geometry"]["center"][:2]
        a = math.degrees(math.atan2(y, x)) % FULL_TURN
        if any(abs(wrap(a - d)) < AXIS_TOL_DEG for d in grade):
            out.append(obj["id"])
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


def clear_aisle() -> float:
    """Plan.luau's aisle minimum, studs (rules.md "Clearance standard")."""
    import seoul_plan  # the house's Plan.luau values; loaded here so the section's import stays light
    import seoul_stadium_walk as walk

    return float(seoul_plan.CP["P"][walk.PLAN_CLEAR_AISLE])


def interfaces(ctx: Any, stage_record: Optional[dict[str, Any]] = None) -> dict[str, Any]:
    """The values peers read, in plan studs (s3's keys); djApproach only with the stage's record (its step-off)."""
    import seoul_stadium_djgear as gear
    import seoul_stadium_djsets as djsets
    import seoul_stadium_stage as stage  # here: it imports this module for its opening keys

    walk_r, aisle = djsets.dj_walk_r(ctx), clear_aisle()
    out: dict[str, Any] = {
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
        "djStandR": gear.dj_stand_r(ctx),
        "stageR": ctx.studs(dims.PODIUM_R),
        "parapetR": ctx.studs(dims.PARAPET_INNER_R),
        "parapetCentreR": ctx.studs(dims.PARAPET_CENTRE_R),
        "parapetTop": ctx.z(stage.parapet_top(ctx)),
        "djSets": djsets.dj_sets(ctx),
        "djWalkR0": walk_r - aisle / 2,
        "djWalkR1": walk_r + aisle / 2,
        "djWalkVia": ctx.yaw(dims.DJ_WALK_VIA_DEG),
    }
    if stage_record is not None:
        ops = stage_record[stage.REC_OPENINGS]
        out["djApproach"] = djsets.approach(ctx, ops[stage.REC_STEP_OFF], ops[stage.REC_STEP_OFF_YAW])
    return out


def _missing_section(ctx: Any, w: Any, error: HeadsMissing) -> dict[str, Any]:
    """The section without s5's heads: no module built, the missing interface named (checks fails on it)."""
    print("%s: %s; no section module built" % (OWN_STEM, error))
    out: dict[str, Any] = w.tables()
    out.update({ENTRANCES_KEY: [], INTERFACES_KEY: interfaces(ctx), OMITTED_KEY: omitted(ctx), BUILT_KEY: [],
                MISSING_KEY: "%s.%s" % (BELOW, STADIUM_HEADS)})
    return out


def section(ctx: Any) -> dict[str, Any]:
    w = ctx.rows()
    try:
        openings = peer_openings(ctx)
    except HeadsMissing as error:
        return _missing_section(ctx, w, error)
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
    w.structural_all(except_models=_unlocked_models(extras))
    out: dict[str, Any] = w.tables()
    out[ENTRANCES_KEY] = []
    stage = sibling(STAGE, log=None)
    out[INTERFACES_KEY] = interfaces(ctx, extras.get(stage.RECORD_KEY) if stage is not None else None)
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
    """A rectangle r0..r1 out along archive angle deg, `across` wide, centred on the ray (archive metres), in plan
    studs."""
    r = (r0 + r1) / 2
    a = math.radians(deg)
    cx, cy = ctx.xy(r * math.cos(a), r * math.sin(a))
    return geom.rect(cx, cy, ctx.studs(r1 - r0), ctx.studs(across), ctx.yaw(deg))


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
    arrival, spiral = heads[HEADS_ARRIVAL], heads[HEADS_DECK_SPIRAL]
    pieces = [_polygon(p, "%s piece %d" % (spiral[HEAD_NAME], n)) for n, p in enumerate(spiral[HEAD_PIECES], start=1)]
    return {OPEN_WELLS: [_polygon(r[HEAD_POLY], r[HEAD_NAME]) for r in wells],
            OPEN_WELL_STEPS: [_step_off(r) for r in wells],
            OPEN_ARRIVAL: [_polygon(arrival[HEAD_POLY], arrival[HEAD_NAME])],
            OPEN_ARRIVAL_STEPS: [_step_off(arrival)],
            OPEN_DECK: pieces,
            OPEN_DECK_STEPS: [_step_off(spiral)]}


class HeadsMissing(ImportError):
    """s5's seoul_below.stadium_heads is not here: the wells, the arrival well and the deck have no openings."""


def _heads(ctx: Any) -> dict[str, Any]:
    """s5's stadium_heads record; HeadsMissing when seoul_below or its stadium_heads is absent."""
    below = sibling(BELOW, log=None)
    if below is None or not hasattr(below, STADIUM_HEADS):
        raise HeadsMissing("seoul_stadium: the wells, the arrival well and the deck need %s.%s (s5's), which is not "
                           "here" % (BELOW, STADIUM_HEADS))
    return getattr(below, STADIUM_HEADS)(ctx)


def peer_openings(ctx: Any, log: Log = print) -> Openings:
    """The openings in s2's floors (module docstring); `log` prints only LOBBY_PROVISIONAL, while s4's is not here."""
    out: Openings = {OPEN_RISERS: _risers(ctx)}
    out.update(heads_openings(_heads(ctx)))
    out[OPEN_LOBBIES] = _lobby_openings(ctx, log)
    return out


def _lobby_openings(ctx: Any, log: Log) -> list[Polygon]:
    lobbies = tower_lobbies(ctx, log)
    if lobbies is None:
        return []
    joints = importlib.import_module(JOINTS_MODULE)  # loaded here: it imports this module
    return joints.lobby_cuts(ctx, [lobby.outline for lobby in lobbies.values()])


def tower_lobbies(ctx: Any, log: Optional[Log] = None) -> Optional[dict[str, Lobby]]:
    """Each tower's lobby floor from s4's design_lobby (module docstring), or None while s4's is not here."""
    plan = sibling(LOBBY_PLAN, log=None)
    if plan is None:
        if log is not None:
            log(LOBBY_PROVISIONAL)
        return None
    if not hasattr(plan, DESIGN_LOBBY):
        raise ImportError("seoul_stadium: %s is here without %s(ctx, name)" % (LOBBY_PLAN, DESIGN_LOBBY))
    out: dict[str, Lobby] = {}
    for name in TOWER_NAMES:
        lobby = getattr(plan, DESIGN_LOBBY)(ctx, name)
        z = lobby[P_Z]
        out[name] = Lobby([(float(p[0]), float(p[1])) for p in lobby[P_LOBBY]], float(z[Z_FLOOR_BOTTOM]),
                          float(z[Z_FLOOR_TOP]))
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


def _unlocked_models(table: dict[str, Any]) -> list[int]:
    """The Models the structural lock leaves editable, from the stage's record in table (none without the stage)."""
    stage = sibling(STAGE, log=None)
    record = table.get(stage.RECORD_KEY) if stage is not None else None
    return stage.unlocked_models(record) if record is not None else []


def _check_locked(tables: dict[str, Any], d: Decoded) -> list[Check]:
    models, parts, excepted = d[rows.KEY_MODELS], d[rows.KEY_PARTS], _unlocked_models(tables)
    bad = rows.unlocked_rows(models, parts, except_models=excepted)
    return [(len(bad) == 0, "structural lock: every part carries the flag but the %d fixture models' (%d of %d rows in "
             "scope, %d without: %s)" % (len(excepted), len(rows.scope_rows(models, parts, except_models=excepted)),
                                         len(parts), len(bad), bad[:MAX_LISTED]))]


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


def _section_checks(ctx: Any, tables: dict[str, Any], complete: bool) -> list[Check]:
    joints = importlib.import_module(JOINTS_MODULE)  # loaded here: it imports this module
    walk = importlib.import_module(WALK_MODULE)  # likewise
    heads = importlib.import_module(HEADS_MODULE)  # likewise
    read, d = _decode(tables)
    return (_check_metas(d) + _check_locked(tables, d) + _check_coverage(ctx, tables, d, complete) + _check_models(d)
            + _check_budgets(tables, read) + _check_signs(d) + _check_coplanar(read, d)
            + _check_solids(read, d) + _check_deck_openings(ctx) + _check_exit_columns(ctx)
            + joints.checks(ctx, read, d) + walk.checks(ctx, tables, read, d) + heads.checks(ctx, read, d))


def checks(ctx: Any, tables: dict[str, Any]) -> list[Check]:
    missing = tables.get(MISSING_KEY)
    if missing is not None:
        return [(False, "the stadium needs %s (s5's stair heads), which is not here: no section module built, no "
                 "other check run" % missing)]
    out, ran = _sibling_checks(ctx, tables)
    return out + _section_checks(ctx, tables, complete=ran == set(SIBLINGS))
