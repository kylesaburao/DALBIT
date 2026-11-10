"""The stadium walls' white show lines: their naming contract (brief 56 items 49 to 63; w1's contract,
docs/detail-notes/56-stadium-walls/contract.md). Every emitter that builds a line (the outer wall, the inner wall,
the towers' base rings) and the module that publishes the lines as show runs (seoul_stadium_wall_line_runs) read
their names, grouping and section here. Pure: it reads seoul_show_runs (the run ids' form and the roles' run table), the dims modules and the forks'
strip sources (seoul_towers_frame_values, seoul_rows), and writes nothing.
The suite: python3 studio/context/tests/seoul_stadium_wall_lines_test.py

Roles (seoul_show_runs' *_ROLE names; ROLES in their domains' export order, after the forks'):
- the drum's, one run per drum sector (DRUM_ROLES, Stadium section): BASE_GROOVE the lit flutes in the outer base
  (item 50), BAND the chasing band at the concourse roof line (item 51), LOUVRE_EDGE each louvre's inner edge (item
  52), RING_LINE the ring beam's underside (item 55), INNER_PIER up the inner piers facing the crowd (item 58);
- the arch's, one run (ARCH_ROLES, Stadium section): ARCH_LINE the arch's broad line (item 56);
- the towers' base rings', one run per tower ring (TOWER_ROLES, Towers section): RING_BAND, RING_LOUVRE and
  RING_GROOVE (item 59).
Grouping:
- A drum sector is one of SECTOR_COUNT equal arcs numbered clockwise from the arrival's bearing, the rig's sectors
  (seoul_production's): two per span between the towers' joints, their boundaries on each joint's bearing and midway
  between joints. A bearing on a boundary belongs to the sector clockwise of it (sector_of).
- A tower ring's number is its joint's place in dims.GALLERIES (ring_number(gallery key); seoul_stadium.joints_at
  names the gallery each tower stands at).
Each run:
- its id run_id(role, n), house.stadium.<role>.NNN (seoul_show_runs.STADIUM_RUN_ID), for the ring lines too, so every
  line's domain exports with the stadium's, after the forks';
- its model line_model(role, n), stream STREAM (persistent), holding that run's strips and nothing else, at most
  seoul_plan.CHUNK of them, in sample order: one strip part per sample, so the runs module stamps ShowSample 1, 2, ...
  in the model's row order. Samples run clockwise, as the rig's do: a drum run's from its sector's counter-clockwise
  end (sector_span), the arch's from its counter-clockwise spring, a tower ring's about its tower's centre from the
  ring's counter-clockwise end;
- every strip: finish WHITE (Tower white, as the forks' strips) with flags LIT (decor, no shadow), LINE_T proud of
  its face and breadth(role) across (LINE_W, or BAND_H for a broad role), lengthwise along its line; its Meta
  (run_id(role, n), GROUP, STRIP_COMPONENT, the model's name).
The strips are built lit, so they stay steadily lit until the show drives them.

API
    BASE_GROOVE, BAND, LOUVRE_EDGE, RING_LINE, ARCH_LINE, INNER_PIER, RING_BAND, RING_LOUVRE, RING_GROOVE: the roles.
    ROLES, DRUM_ROLES, ARCH_ROLES, TOWER_ROLES, STADIUM_ROLES (DRUM_ROLES and ARCH_ROLES), BROAD_ROLES.
    RUNS: {role: (topology, count)} (seoul_show_runs.WALL_LINE_RUNS). count(role) -> int.
    run_id(role, n) -> str; run_ids(role) -> [str]; line_model(role, n) -> str. Each raises ValueError on an unknown
        role or an n outside 1..count(role).
    SECTOR_COUNT, SECTOR_DEG, SECTOR_START; sector_of(bearing) -> n; sector_span(n) -> (ccw end, cw end) bearings.
    RING_GALLERIES; ring_number(gallery key) -> n.
    GROUP, STRIP_COMPONENT, STREAM, WHITE, LIT, LINE_W, LINE_T, BROAD, BAND_H; breadth(role) -> studs.
"""
from __future__ import annotations

import math

import seoul_roof_dims as rdims
import seoul_rows as rows
import seoul_show_runs as show_runs
import seoul_stadium_dims as dims
import seoul_towers_frame_values as frame_values

# --- the roles (seoul_show_runs owns the names and the run table) -----------------------------------------------------
BASE_GROOVE = show_runs.BASE_GROOVE_ROLE
BAND = show_runs.BAND_ROLE
LOUVRE_EDGE = show_runs.LOUVRE_EDGE_ROLE
RING_LINE = show_runs.RING_LINE_ROLE
ARCH_LINE = show_runs.ARCH_LINE_ROLE
INNER_PIER = show_runs.INNER_PIER_ROLE
RING_BAND = show_runs.RING_BAND_ROLE
RING_LOUVRE = show_runs.RING_LOUVRE_ROLE
RING_GROOVE = show_runs.RING_GROOVE_ROLE

RUNS = show_runs.WALL_LINE_RUNS
ROLES = tuple(RUNS)
DRUM_ROLES = (BASE_GROOVE, BAND, LOUVRE_EDGE, RING_LINE, INNER_PIER)
ARCH_ROLES = (ARCH_LINE,)
TOWER_ROLES = (RING_BAND, RING_LOUVRE, RING_GROOVE)
STADIUM_ROLES = DRUM_ROLES + ARCH_ROLES
BROAD_ROLES = (BAND, ARCH_LINE, RING_BAND)     # items 51, 56 and 59: the broad lines

# --- the grouping -----------------------------------------------------------------------------------------------------
FULL_TURN = 360.0
SECTOR_COUNT = 2 * len(dims.GALLERIES)         # two per span between the towers' joints
SECTOR_DEG = FULL_TURN / SECTOR_COUNT
SECTOR_START = dims.ARRIVAL[1]                 # sector 1's counter-clockwise end, on the arrival's axis
ANGLE_TOL = 1e-6                               # degrees: a bearing this close to a boundary lies on it
RING_GALLERIES = tuple(key for key, _, _ in dims.GALLERIES)

# --- the strips -------------------------------------------------------------------------------------------------------
GROUP = show_runs.STADIUM_GROUP                # the strips' Meta group (seoul_stadium_wall_forks.GROUP's)
STRIP_COMPONENT = "wall_line"                  # the strips' Meta component
MODEL = "WallLine%s%02d"                       # a run's model: its role in PascalCase and n
STREAM = rows.STREAM_PERSISTENT                # the forks' line models' stream
WHITE, LIT = frame_values.WHITE, frame_values.LIT   # the forks' strips' Tower white, decor, no shadow
LINE_W = frame_values.STRIP                    # the forks' strip width (seoul_stadium_wall_forks.STRIP_W)
LINE_T = rdims.EDGE_LIGHT_T                    # proud of its face, the forks' (seoul_stadium_wall_forks.STRIP_T)
BROAD = 3                                      # items 51 and 56: a broad line is this many strips across
BAND_H = BROAD * LINE_W                        # a broad line's breadth: the band's height, the arch line's width


def count(role: str) -> int:
    """The runs role has (ValueError on an unknown role)."""
    if role not in RUNS:
        raise ValueError("seoul_stadium_wall_lines: %r is not a wall line role (%s)" % (role, ", ".join(ROLES)))
    return RUNS[role][1]


def _check(role: str, n: int) -> None:
    if not 1 <= n <= count(role):
        raise ValueError("seoul_stadium_wall_lines: %s has runs 1 to %d, not %r" % (role, count(role), n))


def run_id(role: str, n: int) -> str:
    """Run n of role's id, house.stadium.<role>.NNN."""
    _check(role, n)
    return show_runs.STADIUM_RUN_ID % (role, n)


def run_ids(role: str) -> list[str]:
    """Every run id of role, from 1."""
    return [run_id(role, n) for n in range(1, count(role) + 1)]


def line_model(role: str, n: int) -> str:
    """Run n of role's model name: WallLine<Role><NN>."""
    _check(role, n)
    return MODEL % ("".join(w.capitalize() for w in role.split("_")), n)


def sector_of(bearing: float) -> int:
    """The drum sector (1..SECTOR_COUNT) holding an archive bearing; a boundary bearing is the clockwise sector's."""
    cw = (SECTOR_START - bearing) % FULL_TURN
    return int(math.floor((cw + ANGLE_TOL) / SECTOR_DEG)) % SECTOR_COUNT + 1


def sector_span(n: int) -> tuple[float, float]:
    """Sector n's counter-clockwise and clockwise ends, archive bearings in [0, 360): its samples run from the first."""
    if not 1 <= n <= SECTOR_COUNT:
        raise ValueError("seoul_stadium_wall_lines: the sectors are 1 to %d, not %r" % (SECTOR_COUNT, n))
    ccw = (SECTOR_START - (n - 1) * SECTOR_DEG) % FULL_TURN
    return ccw, (ccw - SECTOR_DEG) % FULL_TURN


def ring_number(gallery: str) -> int:
    """A tower ring's run number: its joint's place in dims.GALLERIES, from 1."""
    if gallery not in RING_GALLERIES:
        raise ValueError("seoul_stadium_wall_lines: %r is not a gallery (%s)" % (gallery, ", ".join(RING_GALLERIES)))
    return RING_GALLERIES.index(gallery) + 1


def breadth(role: str) -> float:
    """A role's strip breadth across its line: BAND_H for a broad role, else LINE_W."""
    count(role)                                # raises on an unknown role
    return BAND_H if role in BROAD_ROLES else LINE_W
