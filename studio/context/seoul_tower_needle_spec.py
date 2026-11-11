#!/usr/bin/env python3
"""NEEDLE's (바늘) numbers and laws: brief 60 item 7 at scale 1.0, item 10's seal, item 13's collar and item 16's
entries, with the corrections of 2026-11-10 (the collar to the drum's top, the drum-side fin from the collar's top, the
east door, the terrace on the collar's top, the sky floor as an empty envelope shell) and the accepted massing's
courses (brief 60, below: its numbers x10). Pure data and laws: no rows.
seoul_tower_needle_plan turns it into plan geometry and seoul_tower_needle composes the kit's pieces from that.

Units: plan studs, z above the street.

The compass. Plan coordinates read like a map seen from above: plan x -> world +X, plan y -> world -Z, so a positive
plan angle turns anticlockwise seen from above (seoul_towers_loft's twist is "CCW positive seen from above", and GUST's
positive quarter turn is the README's "anticlockwise seen from above"). Clockwise is the negative plan angle. NEEDLE
stands on bearing 0 from the drum's centre, so its drum side, the face the arrival sees, is plan -x, and the fins run
clockwise from it:

    fin 0  west  (plan -x, the drum side)  from the collar's top (67) to 2,600
    fin 1  north (plan +y)                 from the street to 2,200
    fin 2  east  (plan +x)                 from the street to 1,800
    fin 3  south (plan -y)                 from the street to 1,400

The courses (brief 60: "'needle real' is missing significant details in the column compared to needle massing"; the
massing is the base look). The accepted massing (TestPlace's Massing59_K, exported at 1/10 about the drum's centre and
read x10) stacks the shaft in COURSES: each a prism, its width and corner chamfer item 7's taper at the course's
mid-height (the export agrees within MASSING_W_TOL and MASSING_CHAMFER_TOL, its 1/10 rounding), so each course steps in
from the one below by about 2.9 a side and its chamfer grows course by course. Five 144-tall courses fill each of the
lower three blocks and five 150-tall ones the top block. The massing has no ledge parts: the ledge is the setback's
own top, which the build covers with the kit's cap. Between the blocks the courses leave a gap ROOF_STONE_T tall, and
the roof stones fill it (ROOF_STONE_Z): each stands on the course under the gap, its top at item 7's height, where the
course over it stands. The massing's fins are single smooth wedges whose outer line is item 7's (FIN_PROJ past the
straight taper at the street, meeting it at the fin's top), so each fin is built one piece per course from that
course's face out to that line (fin_pieces): its projection past the course face grows at each step and shrinks up the
course.

API
    COURSES ((z0, z1, w, chamfer), ...): the massing's courses, bottom up
    SPANS ((z0, z1), ...): each course's heights, as COURSES has them
    ROOF_STONE_Z (z, ...): the roof stones' undersides: the gaps between the courses, each ROOF_STONE_T tall
    LEDGE_Z (z, ...): the course steps the kit's cap covers: every height where one course stands on the next
    course_at(z, below=False) -> int: the span holding z (z0 <= z < z1; with below, z0 < z <= z1); in a roof stone's
        gap the course over it (with below, the course under it); the bottom span below the street, the top span at
        and above TOP_Z
    width_at(z, below=False), chamfer_at(z, below=False): that course's square width and corner chamfer share: item
        7's taper at the course's mid-height (taper_at, the chamfer likewise)
    taper_at(z): item 7's straight taper, SHAFT_FOOT at the street to SHAFT_TOP at TOP_Z (the fins' outer line)
    fin_proj(top, z): a fin's projection past the straight taper, FIN_PROJ * (1 - z / top), 0 at and above its top
    fin_tip(k, z): fin k's outer line, its distance from the shaft's centre: taper_at(z) / 2 + fin_proj
    fin_pieces(k) -> (FinPiece(i, z0, z1, proj0, proj1), ...): fin k per course i, from fin_start(k), each projecting
        from its course's face to fin_tip, up to FIN_TOPS[k] or where fin_tip meets the course's face, whichever
        is lower. Near its top the line can meet one course's face and stand past the next, narrower one: the fin
        then stops and starts again on that course, as the massing's one wedge shows there
    fin_end(k): the top of fin k's last piece
    fin_reach(k, z, below=False): fin k's projection past its course's face at z (fin_tip less half width_at)
    fin_start(k): COLLAR_TOP for the drum-side fin, 0 for the others
    fin_normal(k, bearing) -> unit plan vector: fin k's face normal, k quarter turns clockwise from the drum side
    fins_at(z) -> [k]: the fins standing at z (a piece with z0 <= z < z1)
    wrap_reach(k, z): fin k's outer line at the roof stone's underside z, past the face of the course standing on the
        stone's top (z + ROOF_STONE_T): the fin's section the stone wraps (the massing's wedge runs on through it)
    roof_wraps(z) -> [k]: the fins the roof stone at z wraps: those standing on its top whose wrap (wrap_reach plus
        ROOF_WRAP_PROJ) passes the stone's ring (ROOF_STONE_PROJ past that face); the rest sit inside the ring, as
        the massing's own blocks round them do
    skin_spans() -> [(z0, z1)]: the skin's heights per span: the lowest from the collar's top (the collar is solid
        stone below it), each other from its foot, to its top: the skin never runs past a ledge or a roof stone
    TIERS ((w, z0, z1), ...), FINIAL_*: the crown, each piece standing on the one below
    sky_shell(ctx) -> SkyShell: the 800 m sky floor as an envelope shell (the sky modules' level and kind)
    terrace_storey() -> int: the lift's figure for a stop at TERRACE_Z (seoul_towers_lift.storey)
    core() -> ((dx, dy), cars): the lobby's lift core, on the centre (seoul_towers_lift)
"""
from __future__ import annotations

import math
import sys
from dataclasses import dataclass
from pathlib import Path
from typing import Any, Optional, Tuple

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_stadium_dims as SDIM  # noqa: E402
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_glyphs as GLY  # noqa: E402
import seoul_towerkit_values as KV  # noqa: E402
import seoul_towers_values as TV  # noqa: E402

TOWER_KEY = KV.TOWER_NEEDLE
NAME_KEY = GLY.NAME_NEEDLE           # the seal's 바늘
PATTERN = KV.PATTERN_AJASAL          # item 9: the 亞-shaped lattice
ACCENT = KV.accent_metal(TOWER_KEY)  # the layered palette: NEEDLE's accent metal (eave lips, finial ring)
GRADE_Z = KV.grade_z(TOWER_KEY)      # the layered palette: skin spans from here up are graded
M_PER_STUD = TV.CP["M_PER_STUD"]

# ---------------------------------------------------------------------------------------------------- the shaft
SHAFT_FOOT = 550.0                   # item 7: square at the street
SHAFT_TOP = 430.0                    # item 7: square at TOP_Z
TOP_Z = 3000.0                       # item 7: the shaft's top, the crown's foot
CHAMFER_FOOT = 0.15                  # item 7: the corner chamfer's share at the street
CHAMFER_TOP = F.CHAMFER_OCTAGON      # item 7: a regular octagon at TOP_Z

# the massing's courses (module docstring): (z0, z1, width, chamfer share), from Massing59_K x10
COURSES: Tuple[Tuple[float, float, float, float], ...] = (
    (0.0, 144.0, 547.11, 0.15343),
    (144.0, 288.0, 541.34, 0.16029),
    (288.0, 432.0, 535.62, 0.16714),
    (432.0, 576.0, 529.85, 0.17400),
    (576.0, 720.0, 524.08, 0.18086),
    (750.0, 894.0, 517.11, 0.18916),
    (894.0, 1038.0, 511.36, 0.19601),
    (1038.0, 1182.0, 505.62, 0.20286),
    (1182.0, 1326.0, 499.83, 0.20973),
    (1326.0, 1470.0, 494.08, 0.21659),
    (1500.0, 1644.0, 487.12, 0.22488),
    (1644.0, 1788.0, 481.35, 0.23174),
    (1788.0, 1932.0, 475.59, 0.23860),
    (1932.0, 2076.0, 469.86, 0.24544),
    (2076.0, 2220.0, 464.09, 0.25231),
    (2250.0, 2400.0, 457.01, 0.26074),
    (2400.0, 2550.0, 451.01, 0.26788),
    (2550.0, 2700.0, 445.01, 0.27503),
    (2700.0, 2850.0, 438.99, 0.28218),
    (2850.0, 3000.0, 433.01, 0.28931),
)
MASSING_W_TOL = 0.025                # studs: a course's width: the export's 1/10 rounding x10 on each side, and
                                     # this table's 0.01
MASSING_CHAMFER_TOL = 1e-4           # a course's chamfer share in the export, its rounding
SPANS: Tuple[Tuple[float, float], ...] = tuple((c[0], c[1]) for c in COURSES)
# item 7's pagoda roof stones, between the blocks: the massing's course gaps, their undersides
ROOF_STONE_Z: Tuple[float, ...] = tuple(a[1] for a, b in zip(SPANS, SPANS[1:]) if a[1] < b[0])
LEDGE_Z: Tuple[float, ...] = tuple(a[1] for a, b in zip(SPANS, SPANS[1:]) if a[1] == b[0])

# ---------------------------------------------------------------------------------------------------- the fins
FIN_THICK = 120.0                    # item 7
FIN_PROJ = 140.0                     # item 7: at the street, tapering to 0 at the fin's top
FIN_TOPS = (2600.0, 2200.0, 1800.0, 1400.0)   # item 7: the drum side first, then clockwise seen from above
FIN_DRUM = 0                         # the drum-side fin's index in FIN_TOPS


@dataclass(frozen=True)
class FinPiece:
    """One course's piece of a fin: course i, its heights, its projection past the course's face at each."""

    i: int
    z0: float
    z1: float
    proj0: float
    proj1: float

# ---------------------------------------------------------------------------------------------------- the crown
TIERS = ((470.0, TOP_Z, 3100.0), (400.0, 3100.0, 3200.0), (320.0, 3200.0, 3290.0))   # item 7: octagons (w, z0, z1)
HEIGHT_M = 1000.0                    # item 4: NEEDLE's archive height
FINIAL_D = 140.0                     # item 7: the bronze octagon
FINIAL_RING_D = 170.0                # item 7: its ring
FINIAL_Z0 = TIERS[-1][2]
FINIAL_TOP = HEIGHT_M / M_PER_STUD   # the director's call: the finial's top is 1,000 m; the mast goes

# ---------------------------------------------------------------------------------------------------- the collar
COLLAR_Z0 = 0.0
COLLAR_TOP = SDIM.DRUM_TOP / M_PER_STUD   # the user: "The drum's top, 67"

# ---------------------------------------------------------------------------------------------------- the seal
SEAL_Z = 2850.0                      # item 10: high on the drum-side face, facing the arrival

# ---------------------------------------------------------------------------------------------------- entries
DOOR_FIN = 2                         # the director's call: one door on the east face, beside the east fin
DOOR_TOWARD = (0.0, 1.0)             # on the fin's north side, where the promenade's link (seoul_landscape
                                     # promenade_needle) reaches NEEDLE's walk; the yard's link reaches the south
TERRACE_Z = COLLAR_TOP               # the user: "Rebuild on the collar top"
TERRACE_LEDGE = KV.COLLAR_PROUD      # the ledge is the collar's top: as wide as the collar is proud


def _lerp(a: float, b: float, z: float) -> float:
    return a + (b - a) * z / TOP_Z


def taper_at(z: float) -> float:
    return _lerp(SHAFT_FOOT, SHAFT_TOP, z)


def course_at(z: float, below: bool = False) -> int:
    """The span holding z; in a gap the course over it, or with below the course under it."""
    if below:
        under = [i for i, (z0, _) in enumerate(SPANS) if z0 < z]
        return under[-1] if len(under) > 0 else 0
    over = [i for i, (_, z1) in enumerate(SPANS) if z < z1]
    return over[0] if len(over) > 0 else len(SPANS) - 1


def _mid(i: int) -> float:
    return (COURSES[i][0] + COURSES[i][1]) / 2


def width_at(z: float, below: bool = False) -> float:
    return taper_at(_mid(course_at(z, below)))


def chamfer_at(z: float, below: bool = False) -> float:
    return _lerp(CHAMFER_FOOT, CHAMFER_TOP, _mid(course_at(z, below)))


def fin_proj(top: float, z: float) -> float:
    return FIN_PROJ * max(0.0, 1.0 - z / top)


def fin_tip(k: int, z: float) -> float:
    return taper_at(z) / 2 + fin_proj(FIN_TOPS[k], z)


def fin_start(k: int) -> float:
    return COLLAR_TOP if k == FIN_DRUM else 0.0


def _piece(k: int, i: int) -> Optional[FinPiece]:
    """Fin k's piece on course i, or None where the fin doesn't reach past that course's face."""
    (c0, c1), half = SPANS[i], taper_at(_mid(i)) / 2
    z0, z1 = max(fin_start(k), c0), min(FIN_TOPS[k], c1)
    p0, p1 = fin_tip(k, z0) - half, fin_tip(k, z1) - half
    if z0 >= z1 or p0 <= 0.0:
        return None
    if p1 < 0.0:   # the outer line meets the course's face inside the course: the fin ends there
        z1, p1 = z0 + (z1 - z0) * p0 / (p0 - p1), 0.0
    return FinPiece(i, z0, z1, p0, p1)


def fin_pieces(k: int) -> Tuple[FinPiece, ...]:
    out = []
    for i in range(len(SPANS)):
        piece = _piece(k, i)
        if piece is None:
            if len(out) > 0:
                break
            continue
        out.append(piece)
    return tuple(out)


def fin_end(k: int) -> float:
    return fin_pieces(k)[-1].z1


def fin_reach(k: int, z: float, below: bool = False) -> float:
    return fin_tip(k, z) - width_at(z, below) / 2


def fin_normal(k: int, bearing: float) -> Tuple[float, float]:
    """Fin k's outward face normal: the drum side (bearing + 180) turned k quarter turns clockwise seen from above."""
    a = math.radians(bearing + 180.0 - 90.0 * k)
    return (math.cos(a), math.sin(a))


def fins_at(z: float) -> list[int]:
    return [k for k in range(len(FIN_TOPS)) if any(p.z0 <= z < p.z1 for p in fin_pieces(k))]


def wrap_reach(k: int, z: float) -> float:
    return fin_tip(k, z) - width_at(z + KV.ROOF_STONE_T) / 2


def roof_wraps(z: float) -> list[int]:
    """The fins the roof stone at z wraps (the massing's): those standing on its top whose wrap passes the ring, both
    measured from the face of the course over it; any other sits inside the ring."""
    top = z + KV.ROOF_STONE_T
    return [k for k in fins_at(top) if wrap_reach(k, z) + KV.ROOF_WRAP_PROJ > KV.ROOF_STONE_PROJ]


def skin_spans() -> list[Tuple[float, float]]:
    """Each span's skin: from the collar's top (the lowest; below it the solid collar is the wall) or its foot (a
    ledge or a roof stone's top), to its top."""
    return [(max(z0, COLLAR_TOP), z1) for z0, z1 in SPANS]


@dataclass(frozen=True)
class SkyShell:
    """Item 16: the sky floor as an empty envelope shell with its lift stop kept (b2 switches the core to read it)."""

    kind: str
    level_m: float
    z: float
    j: int
    storey: int
    top: float


def sky_shell(ctx: Any) -> SkyShell:
    import seoul_towers_lift as LIFT   # loaded here: the lift and sky modules load the towers' section
    import seoul_towers_sky_floor as SKF
    import seoul_towers_sky_values as SKV

    z, j = SKF.level(ctx, TOWER_KEY, SKV.DESIGN_LEVEL_M)
    return SkyShell(SKV.KIND_ENVELOPE, SKV.DESIGN_LEVEL_M[TOWER_KEY], z, j, LIFT.storey(z), z + SKV.BAND_H)


def terrace_storey() -> int:
    import seoul_towers_lift as LIFT

    return int(LIFT.storey(TERRACE_Z))


def core() -> Tuple[Tuple[float, float], int]:
    import seoul_towers_lift as LIFT

    return LIFT.DESIGN_CORE_OFFSET[TOWER_KEY], LIFT.LIFTS
