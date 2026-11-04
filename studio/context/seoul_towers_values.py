#!/usr/bin/env python3
"""The towers' shared values (brief 42, s4): the house values, Kit's details, the names and the archive's towers that
seoul_towers, seoul_towers_facade and seoul_towers_gallery all read, each defined once here (seoul_towers re-exports
them for the towers' other modules).

    CP, TIER, DETAIL, CITY      context_plan's namespace and its TIER, DETAIL and CITY tables
    FLOOR, LOBBY_TOP, MULLION_PITCH, FACADE_SEED     the house floor step, the lobby's top, the mullion pitch, the seed
    kit_scalar(name)            a plain number of Kit.Detail from Kit's text; SET, KIT_GLASS_T, MULLION_W, MULLION_D,
                                BRASS_LINE(_D), COVE_D, COVE_DROP, COVE_T, GLOW_W, DIFFUSER_T: Kit.Detail's values
    GROUP, ATTR_*, FIN_*, LIGHT_COVE, ROLE_*, COVE_NAMES     names
    TOWERS, FRAME_IDS           the towers' archive objects and keys
    FACADE_DIGITS, CHUNK_CAP, MAX_SIZE, MIN_SIZE      the tables' places and the part limits
    part_col(name)              a Parts column's index in the encoded rows (seoul_rows.COLUMNS)
"""
import re
import runpy
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(HERE.parent / "gates"))
import seoul_rows as SR  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402
from kit_source import kit_text  # noqa: E402

CP = runpy.run_path(str(HERE / "context_plan.py"), run_name="notmain")
TIER, DETAIL, CITY = CP["TIER"], CP["DETAIL"], CP["CITY"]

# ---------------------------------------------------------------------------------------------------- house values
FLOOR = CP["OWN_TOWER_FLOOR"]                       # the house floor step (Plan Z_MAIN - Z_LOWER)
LOBBY_TOP = CP["OWN"]["lobby_floors"] * FLOOR       # the house lobby's double height (the own tower's podium)
MULLION_PITCH = CP["PLAIN_MULLION"]                 # the house's mullion spacing on a plain curtain wall
FACADE_SEED = CP["SEED"]                            # per-tower seeds derive from it, as the city's
_KIT = kit_text()


def kit_scalar(name):
    """A plain number of Kit.Detail in Kit's text (as district_plan.kit_scalar)."""
    return float(re.search(r"^\t" + name + r" = (-?[\d.]+),", _KIT, re.M).group(1))


SEAM_W = kit_scalar("SEAM_W")
SET = 2 * SEAM_W / 10          # Kit.Detail.COPLANAR_SET: 2 * COPLANAR_TOL, COPLANAR_TOL = JOINT_TOL = SEAM_W / 10
KIT_GLASS_T = kit_scalar("GLASS_T")
MULLION_W = kit_scalar("MULLION")           # Kit.Detail.MULLION: a mullion's face width
MULLION_D = 2 * KIT_GLASS_T                 # Kit.Detail.MULLION_D: twice the glass
BRASS_LINE = kit_scalar("BRASS_LINE")
BRASS_LINE_D = kit_scalar("BRASS_LINE_D")
COVE_D = kit_scalar("COVE_D")
COVE_DROP = kit_scalar("COVE_DROP")
COVE_T = kit_scalar("WALL_SHELF_T")         # Kit.Detail.COVE_T = WALL_SHELF_T
GLOW_W = kit_scalar("GLOW_W")
DIFFUSER_T = kit_scalar("DIFFUSER_T")

# ---------------------------------------------------------------------------------------------------- names
GROUP = TR.GROUP
ATTR_SOURCE, ATTR_GROUP, ATTR_COMPONENT, ATTR_PLACEMENT = (  # SeoulNames.Attr's names
    "SourceObjectId", "SemanticGroup", "ComponentType", "PlacementGroup")
P, F = SR.FINISH_PALETTE, SR.FINISH_CONTEXT
FIN_GLASS, FIN_CLEAR, FIN_FIN, FIN_SLAB = F + "TowerGlass", P + "Glass", P + "Fin", F + "SlabEdge"
FIN_GLOW, FIN_HOOD, FIN_BRASS = P + "Glow", P + "Hood", P + "Brass"
FIN_CONCRETE, FIN_STONE = P + "Concrete", P + "Stone"   # Stone: the house lobby floor (Shophouse's LobbyFloor)
LIGHT_COVE = SR.LIGHT_KIT + "Cove"          # Kit.Light.Cove, as Fitout.cove lights its strip
ROLE_FOUNDATION, ROLE_POST, ROLE_LINTEL, ROLE_JAMB = (
    "tower_foundation", "aperture_post", "aperture_lintel", "portal_jamb")

# The towers (answer 26): key, letter, Korean and English names, the archive's loft, foundation and gallery, and the
# gallery's model (s2's entrance keys). Order: A, B, C; the ordinal (1-based) seeds the facade.
TOWERS = (
    ("Needle", "A", "바늘", "NEEDLE", "skyscrapers.tower_mass_A.001", "skyscrapers.tower_foundation.001",
     "skyscrapers.podium_gallery.001", "GalleryA"),
    ("Gust", "B", "바람", "GUST", "skyscrapers.tower_mass_B.001", "skyscrapers.tower_foundation.002",
     "skyscrapers.podium_gallery.002", "GalleryB"),
    ("SkyGate", "C", "하늘문", "SKY GATE", "skyscrapers.tower_mass_C.001", "skyscrapers.tower_foundation.003",
     "skyscrapers.podium_gallery.003", "GalleryC"),
)
FRAME_IDS = ("skyscrapers.aperture_post.001", "skyscrapers.aperture_post.002", "skyscrapers.aperture_lintel.001")

# ---------------------------------------------------------------------------------------------------- decisions
FACADE_DIGITS = 3            # seoul_plan.DIGITS: the generated tables' places; rings are rounded so the count sees
                             # the numbers Luau reads
CHUNK_CAP = 1000             # seoul_plan.CHUNK: parts a chunk model holds at most (the brief's "about 1,000")
MAX_SIZE = 2048              # Roblox's largest part size on any axis
MIN_SIZE = TR.MIN_LEG        # the smallest part side a check accepts (the helpers' degenerate limit)
COVE_NAMES = ("CoveLedge", "CoveLip", "CoveGlow")   # Fitout.cove's part names


def part_col(name):
    """A Parts column's index in the encoded rows."""
    return SR.COLUMNS[SR.KEY_PARTS].index(name)
