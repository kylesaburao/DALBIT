#!/usr/bin/env python3
"""The shared tower kit's values (brief 60; docs/detail-notes/60-towers/kit.md): every size, finish key and name the
kit's pieces and the three tower modules (seoul_tower_gust, seoul_tower_needle, seoul_tower_skygate) read, each
defined once here. Pure Python 3, stdlib plus the owners it reads from.

Units: plan studs; z is above the street. Counts (PIER_SLOTS, EAVE_SEGS, BRACKET_TIERS, SHRUBS) are ints; NIGHT_DARK_SHARE is
a share of slots (0..1).

What it owns
- The sizes, read once from Kit.SeoulTowerKit (studio/build/Kit.luau) by seoul_stadium_checks.kit_number, so a value
  changes in Kit only: GLASS_SET, PIER_SLOTS, SLOT_W, BAND_H, BAND_PROUD, BAND_LIFT, BAND_LIFT_RUN, BAND_TIP,
  EAVE_SEGS, EDGE_BRONZE_H, EDGE_BRONZE_D, BAND_LINE_H, BAND_LINE_SET, CAP_T, BRACKET_TIERS, BRACKET_STEP,
  BRACKET_TIER_H, LATTICE_CELL, SCREEN_SET, FRAME_W, NIGHT_PANEL_H, NIGHT_DARK_SHARE, SEAL_SIZE, SEAL_DEPTH,
  SEAL_RELIEF, SEAL_FRAME_W,
  ROOF_STONE_T, ROOF_STONE_PROJ, ROOF_WRAP_PROJ, ROOF_LIFT, ROOF_LIFT_RUN, ROOF_TIP, CROWN_ROOF_PROJ, FINIAL_RING_H,
  PILASTER_COVER, COLLAR_PROUD, SHRUBS, SHRUB_W, SHRUB_H, SHOW_EAVE_ON, SHOW_CHAMFER_ON, JOINT_PITCH,
  JOINT_PITCH_WIDE, JOINT_CAP, JOINT_H, JOINT_D, GRADE_Z_GUST, GRADE_Z_NEEDLE, GRADE_Z_SKYGATE.
  KIT_NAMES lists them; INT_NAMES the counts among them.
- Sizes shared by meaning, read from their owners rather than restated: LATTICE_BAR (the stadium's louvre blade,
  seoul_stadium_wall_dims.LOUVRE_T); ACCENT_LINE_W, ACCENT_LINE_T (the cool-white line's breadth and proudness, the
  stadium wall's line, seoul_stadium_wall_lines.LINE_W, LINE_T); GLOW_LINE_W, GLOW_LINE_T (the warm line under a band,
  the roof's edge light, seoul_roof_dims.EDGE_LIGHT_W, EDGE_LIGHT_T); PLANTER_H (a planter's height, the house's
  guard height: Plan.BALUSTRADE_H, through context_plan's P); LAWN_INSET, LAWN_H (a planter's lawn in from the
  stone's edge, and its height: context_plan.DETAIL's lawn). All already studs.
- The finish keys (seoul_rows finish keys). The K: entries are named Kit.SeoulTowers.Finish entries, so a
  colour the user changes drops into Kit with no code change: STONE (the tower stone), BAND (the band), ACCENT (the
  cold cyan show lines on eaves and chamfers), GLOW (the warm lines and lit screens), SEAL (the seal block),
  SEAL_STROKE_FINISH (the seal's steady strokes, a low-value Neon so the glow fills no gap). WHITE is the towers'
  existing Tower white (K:SeoulTowers.TowerWhite). The palette ones: BRONZE (P:Fin, approved), BAND_LINE (P:Brass,
  the band's recessed line), GLASS, DARK_SCREEN (a dark slot's screen, P:Hood), LAWN (P:Lawn) and FOLIAGE
  (P:Foliage), a planter's lawn and shrubs.
- The piece names (PIECE_*, PIECES): a Sink counts parts per piece and refuses any other name.
- The locks (docs/ops/gates.md "Structural lock"): PIECE_FLAGS, the flags every part of each piece carries (LOCKED,
  seoul_rows.FLAG_STRUCTURAL, for structure, facade and glass; FACADE_TRIM, decor and structural, for the lattice);
  EDITABLE_FINISHES, the finishes of parts that give light, which stay editable in any piece and need none; planting
  (the planter's lawn and shrubs) locks with its piece. A Sink refuses a part without the flags required_flags gives.
- The lattice patterns (PATTERN_BITSAL for GUST, PATTERN_AJASAL for NEEDLE, PATTERN_TTEULSAL for SKY GATE,
  PATTERN_X for GUST's junction screens; PATTERNS).
- The tower keys (TOWER_NEEDLE, TOWER_GUST, TOWER_SKYGATE; TOWER_KEYS) and Korean names (HANGUL), from
  seoul_towers_values.TOWERS.
- The face-query kinds (EDGE_STONE, EDGE_BAND, EDGE_FIN, EDGE_COLLAR, EDGE_RECESS; EDGE_KINDS), shared by
  seoul_towerkit_spec's Proud solids and seoul_towerkit_face's edges.
- The cut kinds (CUT_STONE, CUT_OPEN; CUT_KINDS): seoul_towerkit_spec.Cut's kind. SLOT_RECESS: a slot's pocket depth
  behind the pier face (the skin's RECESS), which the face query reads an open cut as.
- PANEL: the CityLights panel name (context_plan.CITY["panel"], through seoul_towers_values), which the lit screens'
  glow panels carry. CHUNK_CAP, MIN_SIZE, MAX_SIZE: seoul_towers_values' part limits.

API
    kit(name) -> float: Kit.SeoulTowerKit.<name> (ValueError when Kit doesn't assign it exactly once)
    kit_int(name) -> int: the same, for a count (ValueError when it isn't whole)
    required_flags(piece, finish) -> str: the flags a part of `piece` in `finish` carries at least: PIECE_FLAGS[piece],
        or none for an EDITABLE_FINISHES finish (ValueError on a piece outside PIECES)

The suite: python3 studio/context/tests/seoul_towerkit_values_test.py
"""
from __future__ import annotations

import sys
from pathlib import Path
from types import MappingProxyType

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_roof_dims as RD  # noqa: E402
import seoul_rows as SR  # noqa: E402
import seoul_stadium_checks as SC  # noqa: E402
import seoul_stadium_wall_dims as WD  # noqa: E402
import seoul_stadium_wall_lines as WL  # noqa: E402
import seoul_towers_values as TV  # noqa: E402

KIT_TABLE = "SeoulTowerKit"
TOWERS_TABLE = "SeoulTowers"   # Kit.SeoulTowers, whose Finish table holds the kit's K: finishes


def kit(name: str) -> float:
    """Kit.SeoulTowerKit.<name> as a number."""
    return SC.kit_number(KIT_TABLE, name)


def kit_int(name: str) -> int:
    """Kit.SeoulTowerKit.<name> as a count."""
    value = kit(name)
    if value != int(value):
        raise ValueError("seoul_towerkit_values: Kit.%s.%s is %r, not a whole count" % (KIT_TABLE, name, value))
    return int(value)


# ---------------------------------------------------------------------------------------------------- sizes (Kit)
INT_NAMES = ("PIER_SLOTS", "EAVE_SEGS", "BRACKET_TIERS", "SHRUBS", "SHOW_EAVE_ON", "SHOW_CHAMFER_ON", "JOINT_CAP")
KIT_NAMES = (
    "GLASS_SET", "PIER_SLOTS", "SLOT_W",
    "BAND_H", "BAND_PROUD", "BAND_LIFT", "BAND_LIFT_RUN", "BAND_TIP", "EAVE_SEGS", "EDGE_BRONZE_H", "EDGE_BRONZE_D",
    "BAND_LINE_H", "BAND_LINE_SET",
    "CAP_T",
    "BRACKET_TIERS", "BRACKET_STEP", "BRACKET_TIER_H",
    "LATTICE_CELL", "SCREEN_SET", "FRAME_W", "NIGHT_PANEL_H", "NIGHT_DARK_SHARE",
    "SEAL_SIZE", "SEAL_DEPTH", "SEAL_RELIEF", "SEAL_FRAME_W",
    "ROOF_STONE_T", "ROOF_STONE_PROJ", "ROOF_WRAP_PROJ", "ROOF_LIFT", "ROOF_LIFT_RUN", "ROOF_TIP", "CROWN_ROOF_PROJ",
    "FINIAL_RING_H", "PILASTER_COVER",
    "COLLAR_PROUD",
    "SHRUBS", "SHRUB_W", "SHRUB_H",
    "SHOW_EAVE_ON", "SHOW_CHAMFER_ON",
    "JOINT_PITCH", "JOINT_PITCH_WIDE", "JOINT_CAP", "JOINT_H", "JOINT_D",
    "GRADE_Z_GUST", "GRADE_Z_NEEDLE", "GRADE_Z_SKYGATE",
)

# form and rhythm
GLASS_SET = kit("GLASS_SET")
PIER_SLOTS = kit_int("PIER_SLOTS")
SLOT_W = kit("SLOT_W")
# band and eave
BAND_H = kit("BAND_H")
BAND_PROUD = kit("BAND_PROUD")
BAND_LIFT = kit("BAND_LIFT")
BAND_LIFT_RUN = kit("BAND_LIFT_RUN")
BAND_TIP = kit("BAND_TIP")
EAVE_SEGS = kit_int("EAVE_SEGS")
EDGE_BRONZE_H = kit("EDGE_BRONZE_H")
EDGE_BRONZE_D = kit("EDGE_BRONZE_D")
BAND_LINE_H = kit("BAND_LINE_H")
BAND_LINE_SET = kit("BAND_LINE_SET")
# cap
CAP_T = kit("CAP_T")
# bracket
BRACKET_TIERS = kit_int("BRACKET_TIERS")
BRACKET_STEP = kit("BRACKET_STEP")
BRACKET_TIER_H = kit("BRACKET_TIER_H")
# slot and lattice
LATTICE_CELL = kit("LATTICE_CELL")
SCREEN_SET = kit("SCREEN_SET")
FRAME_W = kit("FRAME_W")
NIGHT_PANEL_H = kit("NIGHT_PANEL_H")
NIGHT_DARK_SHARE = kit("NIGHT_DARK_SHARE")
# seal
SEAL_SIZE = kit("SEAL_SIZE")
SEAL_DEPTH = kit("SEAL_DEPTH")
SEAL_RELIEF = kit("SEAL_RELIEF")
SEAL_FRAME_W = kit("SEAL_FRAME_W")
# roof stone and crown
ROOF_STONE_T = kit("ROOF_STONE_T")
ROOF_STONE_PROJ = kit("ROOF_STONE_PROJ")
ROOF_WRAP_PROJ = kit("ROOF_WRAP_PROJ")
ROOF_LIFT = kit("ROOF_LIFT")
ROOF_LIFT_RUN = kit("ROOF_LIFT_RUN")
ROOF_TIP = kit("ROOF_TIP")
CROWN_ROOF_PROJ = kit("CROWN_ROOF_PROJ")
FINIAL_RING_H = kit("FINIAL_RING_H")
# fin and pilaster
PILASTER_COVER = kit("PILASTER_COVER")
# collar
COLLAR_PROUD = kit("COLLAR_PROUD")
# planter
SHRUBS = kit_int("SHRUBS")
SHRUB_W = kit("SHRUB_W")
SHRUB_H = kit("SHRUB_H")
SHOW_EAVE_ON = kit_int("SHOW_EAVE_ON")
SHOW_CHAMFER_ON = kit_int("SHOW_CHAMFER_ON")
JOINT_PITCH = kit("JOINT_PITCH")
JOINT_PITCH_WIDE = kit("JOINT_PITCH_WIDE")
JOINT_CAP = kit_int("JOINT_CAP")
JOINT_H = kit("JOINT_H")
JOINT_D = kit("JOINT_D")
GRADE_Z_GUST = kit("GRADE_Z_GUST")
GRADE_Z_NEEDLE = kit("GRADE_Z_NEEDLE")
GRADE_Z_SKYGATE = kit("GRADE_Z_SKYGATE")

# ---------------------------------------------------------------------------------------------------- sizes (owners)
LATTICE_BAR = WD.LOUVRE_T          # the lattice's bar section: the stadium's louvre blade
ACCENT_LINE_W = WL.LINE_W          # the cool-white line's breadth: the stadium wall's line
ACCENT_LINE_T = WL.LINE_T          # its proudness
GLOW_LINE_W = RD.EDGE_LIGHT_W      # the warm line under a band: the roof's edge light
GLOW_LINE_T = RD.EDGE_LIGHT_T
# the slot's pane and its glow and back panels (b1's skin), read from their owners
GLASS_T = SC.kit_number("Detail", "GLASS_T")      # a slot's pane: the house's glass (Kit.Detail.GLASS_T)
SCREEN_PANEL_T = TV.DETAIL["floor"]["lit_t"]      # a slot's glow panels and back: the city's lit panel
# a slot's pocket depth behind the pier face: the glass's set, the screen's set, its frame, the glow panel and the
# back (the skin's RECESS; the face query reads an open cut this deep)
SLOT_RECESS = GLASS_SET + SCREEN_SET + FRAME_W + 2 * SCREEN_PANEL_T

# a planter's layers (seoul_towerkit_planter), read from their owners
PLANTER_H = TV.CP["P"]["BALUSTRADE_H"]            # the planter stands a guard's height: its edge is the guard
LAWN_INSET = TV.DETAIL["lawn"]["inset"]           # the house's lawns: in from the edge
LAWN_H = TV.DETAIL["lawn"]["h"]                   # and their height

CHUNK_CAP = TV.CHUNK_CAP           # parts a chunk model holds at most
MIN_SIZE = TV.MIN_SIZE             # the smallest part side
MAX_SIZE = TV.MAX_SIZE             # the largest part side

# ---------------------------------------------------------------------------------------------------- finishes
# The K: entries are named entries in Kit.SeoulTowers.Finish, so a colour changes in Kit only.
_K = SR.FINISH_KIT + TOWERS_TABLE + SR.FINISH_KIT_SEP
# the layered material palette's roles (brief 60): each piece writes the role it is, never a material
PLINTH = _K + "TowerPlinth"        # the base and collar, 0 to the collar's top
STONE = _K + "TowerStone"          # the main piers and stone faces
FIN = _K + "TowerFin"              # fins, pilasters, SKY GATE's legs and lintel faces
BAND = _K + "TowerBand"            # bands, eaves, roof stones; the top segment's pier returns (height grading)
SOFFIT = _K + "TowerSoffit"        # undersides, soffits and service faces only
JOINT = _K + "TowerJoint"          # the pier faces' recessed panel joints
SLAB_EDGE = SOFFIT                 # a floor slab's edge seen behind the glass (GUST's MOONLIGHT storey): a service face
ACCENT = _K + "TowerAccent"
GLOW = _K + "TowerGlow"
SEAL = _K + "TowerSeal"
SEAL_STROKE_FINISH = _K + "TowerSealStroke"
WHITE = _K + "TowerWhite"
BRONZE = _K + "TowerBronze"        # brackets and lattice frames
BAND_LINE = SR.FINISH_PALETTE + "Brass"
GLASS = _K + "TowerGlass"          # the slot glass: smoked charcoal
DARK_SCREEN = SR.FINISH_PALETTE + "Hood"
LAWN = SR.FINISH_PALETTE + "Lawn"
FOLIAGE = SR.FINISH_PALETTE + "Foliage"
_ACCENT_METAL = "TowerAccentMetal"   # + a tower key: that tower's accent metal finish
FINISHES = (PLINTH, STONE, FIN, BAND, SOFFIT, JOINT, ACCENT, GLOW, SEAL, SEAL_STROKE_FINISH, WHITE, BRONZE, BAND_LINE,
            GLASS, DARK_SCREEN, LAWN, FOLIAGE)   # each tower's accent metal is appended below (accent_metal)

# ---------------------------------------------------------------------------------------------------- pieces
PIECE_BAND = "band"
PIECE_EAVE = "eave"
PIECE_CAP = "cap"
PIECE_BRACKET = "bracket"
PIECE_SLOT = "slot"
PIECE_LATTICE = "lattice"
PIECE_SEAL = "seal"
PIECE_FIN = "fin"
PIECE_ROOFSTONE = "roofstone"
PIECE_CROWN = "crown"
PIECE_COLLAR = "collar"
PIECE_JUNCTION = "junction"
PIECE_SHOW = "show"
PIECE_PLANTER = "planter"
PIECE_STAIR = "stair"
PIECES = (PIECE_BAND, PIECE_EAVE, PIECE_CAP, PIECE_BRACKET, PIECE_SLOT, PIECE_LATTICE, PIECE_SEAL, PIECE_FIN,
          PIECE_ROOFSTONE, PIECE_CROWN, PIECE_COLLAR, PIECE_JUNCTION, PIECE_SHOW, PIECE_PLANTER, PIECE_STAIR)

# ---------------------------------------------------------------------------------------------------- locks
# docs/ops/gates.md "Structural lock": inside DalbitSeoul every part is locked but those that give light, planting
# too. Every piece is listed, so a new piece can't skip its flag (the Sink refuses a part without it).
LOCKED = SR.FLAG_STRUCTURAL
FACADE_TRIM = SR.FLAG_DECOR + SR.FLAG_STRUCTURAL   # the lattice: no collision, locked
PIECE_FLAGS = MappingProxyType({**{piece: LOCKED for piece in PIECES}, PIECE_LATTICE: FACADE_TRIM})
# light (the warm lines and lit screens, the cool show lines): editable in any piece
EDITABLE_FINISHES = (GLOW, ACCENT)


def required_flags(piece: str, finish: str) -> str:
    """The flags a part of `piece` in `finish` carries at least (module docstring)."""
    if piece not in PIECE_FLAGS:
        raise ValueError("seoul_towerkit_values.required_flags: unknown piece %r (PIECES)" % (piece,))
    return "" if finish in EDITABLE_FINISHES else PIECE_FLAGS[piece]

# ---------------------------------------------------------------------------------------------------- patterns
PATTERN_BITSAL = "bitsal"         # GUST: the diagonal lattice
PATTERN_AJASAL = "ajasal"         # NEEDLE: the 亞-shaped lattice
PATTERN_TTEULSAL = "tteulsal"     # SKY GATE: the open square lattice
PATTERN_X = "x"                   # GUST's junction: one X per screen panel, corner to corner
PATTERNS = (PATTERN_BITSAL, PATTERN_AJASAL, PATTERN_TTEULSAL, PATTERN_X)

# ---------------------------------------------------------------------------------------------------- show roles
# the item 14 show lines' run roles (seoul_show_runs.TOWER_RUNS keys; run ids house.<Tower>.<role>.NNN)
SHOW_EAVE = "eave_line"           # the cool line along each band's lifted top edge
SHOW_CHAMFER = "chamfer_line"     # the cool line up each chamfer face
SHOW_ROLES = (SHOW_EAVE, SHOW_CHAMFER)
# the roles switched on in Kit (SHOW_EAVE_ON, SHOW_CHAMFER_ON): show_line draws only these, so where the cool line
# runs is a Kit value, not code in the towers
SHOW_ROLES_ON = tuple(r for r, on in ((SHOW_EAVE, SHOW_EAVE_ON), (SHOW_CHAMFER, SHOW_CHAMFER_ON)) if on)

# ---------------------------------------------------------------------------------------------------- towers
_KEY, _HANGUL = 0, 2               # seoul_towers_values.TOWERS columns: key, letter, Korean, ...
TOWER_NEEDLE, TOWER_GUST, TOWER_SKYGATE = (t[_KEY] for t in TV.TOWERS)
TOWER_KEYS = (TOWER_NEEDLE, TOWER_GUST, TOWER_SKYGATE)
HANGUL = {t[_KEY]: t[_HANGUL] for t in TV.TOWERS}

# ---------------------------------------------------------------------------------------------------- face kinds
EDGE_STONE = "stone"
EDGE_BAND = "band"
EDGE_FIN = "fin"
EDGE_COLLAR = "collar"
EDGE_RECESS = "recess"
EDGE_KINDS = (EDGE_STONE, EDGE_BAND, EDGE_FIN, EDGE_COLLAR, EDGE_RECESS)

# ---------------------------------------------------------------------------------------------------- cut kinds
CUT_STONE = "stone"               # a cut the skin fills with stone (a surround)
CUT_OPEN = "open"                 # a cut the skin leaves open (a door or passage), its opening lined with stone
CUT_KINDS = (CUT_STONE, CUT_OPEN)

# ---------------------------------------------------------------------------------------------------- night
PANEL = TV.CITY["panel"]           # the CityLights panel name a lit screen's glow panels carry


# ---------------------------------------------------------------------------------------------------- per tower
GRADE_Z = {TOWER_GUST: GRADE_Z_GUST, TOWER_NEEDLE: GRADE_Z_NEEDLE, TOWER_SKYGATE: GRADE_Z_SKYGATE}


def accent_metal(tower_key: str) -> str:
    """The tower's accent metal finish (its eaves' lifted lips, its seal's frame, its finial ring)."""
    if tower_key not in TOWER_KEYS:
        raise ValueError("seoul_towerkit_values.accent_metal: %r is not a tower key %r" % (tower_key, TOWER_KEYS))
    return _K + _ACCENT_METAL + tower_key


def grade_z(tower_key: str) -> float:
    """Where the tower's top segment starts (height grading: its piers' slot returns turn BAND above it)."""
    if tower_key not in GRADE_Z:
        raise ValueError("seoul_towerkit_values.grade_z: %r is not a tower key %r" % (tower_key, TOWER_KEYS))
    return GRADE_Z[tower_key]


def joint_pitch(joints_at_base: int) -> float:
    """The panel joints' pitch for a tower: JOINT_PITCH, or JOINT_PITCH_WIDE when JOINT_PITCH would give the tower
    more than JOINT_CAP joint parts (joints_at_base: the tower's joint count at JOINT_PITCH)."""
    return JOINT_PITCH if joints_at_base <= JOINT_CAP else JOINT_PITCH_WIDE


FINISHES = FINISHES + tuple(accent_metal(k) for k in TOWER_KEYS)
