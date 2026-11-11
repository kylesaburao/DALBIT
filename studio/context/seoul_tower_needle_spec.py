#!/usr/bin/env python3
"""NEEDLE's (바늘) numbers and laws: brief 60 item 7 at scale 1.0, item 10's seal, item 13's collar and item 16's
entries, with the corrections of 2026-11-10 (the collar to the drum's top, the drum-side fin from the collar's top, the
east door, the terrace on the collar's top, the sky floor as an empty envelope shell). Pure data and laws: no rows.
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

API
    width_at(z), chamfer_at(z): the shaft's square width and corner chamfer share, linear from the street to TOP_Z
    fin_proj(top, z): a fin's projection past the shaft face, FIN_PROJ * (1 - z / top), 0 at and above its top
    fin_start(k): COLLAR_TOP for the drum-side fin, 0 for the others
    fin_normal(k, bearing) -> unit plan vector: fin k's face normal, k quarter turns clockwise from the drum side
    fins_at(z) -> [k]: the fins standing at z (fin_start(k) <= z < FIN_TOPS[k])
    roof_wraps(z) -> [k]: the fins the roof stone at z wraps: those standing there whose projection at the stone's top
        (z + ROOF_STONE_T) is greater than ROOF_STONE_PROJ; the rest sit inside its ring
    skin_spans() -> [(z0, z1)]: the skin's heights per block: the lowest from the collar's top (the collar is solid
        stone below it), each other from above the roof stone under it, to the roof stone's underside over it or TOP_Z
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
from typing import Any, Tuple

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
ROOF_STONE_Z = (750.0, 1500.0, 2250.0)   # item 7: the pagoda roof stones' undersides, between the blocks
BLOCKS: Tuple[Tuple[float, float], ...] = tuple(zip((0.0,) + ROOF_STONE_Z, ROOF_STONE_Z + (TOP_Z,)))

# ---------------------------------------------------------------------------------------------------- the fins
FIN_THICK = 120.0                    # item 7
FIN_PROJ = 140.0                     # item 7: at the street, tapering to 0 at the fin's top
FIN_TOPS = (2600.0, 2200.0, 1800.0, 1400.0)   # item 7: the drum side first, then clockwise seen from above
FIN_DRUM = 0                         # the drum-side fin's index in FIN_TOPS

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


def width_at(z: float) -> float:
    return _lerp(SHAFT_FOOT, SHAFT_TOP, z)


def chamfer_at(z: float) -> float:
    return _lerp(CHAMFER_FOOT, CHAMFER_TOP, z)


def fin_proj(top: float, z: float) -> float:
    return FIN_PROJ * max(0.0, 1.0 - z / top)


def fin_start(k: int) -> float:
    return COLLAR_TOP if k == FIN_DRUM else 0.0


def fin_normal(k: int, bearing: float) -> Tuple[float, float]:
    """Fin k's outward face normal: the drum side (bearing + 180) turned k quarter turns clockwise seen from above."""
    a = math.radians(bearing + 180.0 - 90.0 * k)
    return (math.cos(a), math.sin(a))


def fins_at(z: float) -> list[int]:
    return [k for k, top in enumerate(FIN_TOPS) if fin_start(k) <= z < top]


def roof_wraps(z: float) -> list[int]:
    """The fins the roof stone at z wraps (b3's rule): those standing there that project past the stone's own
    projection at its top; any other sits inside the ring."""
    top = z + KV.ROOF_STONE_T
    return [k for k in fins_at(z) if fin_proj(FIN_TOPS[k], top) > KV.ROOF_STONE_PROJ]


def skin_spans() -> list[Tuple[float, float]]:
    """Each block's skin: from the collar's top (the lowest; below it the solid collar is the wall) or the roof stone
    under it, to the roof stone over it or TOP_Z."""
    return [(_skin_foot(z0), z1) for z0, z1 in BLOCKS]


def _skin_foot(z0: float) -> float:
    if z0 < COLLAR_TOP:
        return COLLAR_TOP
    return z0 + KV.ROOF_STONE_T if z0 in ROOF_STONE_Z else z0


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
