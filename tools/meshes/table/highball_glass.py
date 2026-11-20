"""The highball (recipe HighballGlass; FULL MOON, and BLUE HOUR in highball_glass_blue_hour): a tall straight glass,
slightly tapered, with a thick base and a rolled rim, three ice cubes stacked in the drink with the top one floating
canted, breaking the surface. Stages by fill (four sips): the glass beads with condensation up to the level, thinning
as it warms; the fizz clings inside the glass and films the surface, going flat; once sipped a smudge on the rim and
drops on the drained wall; the cubes settle and melt smaller each stage, the top one still breaking the surface, and
lean on each other when it is empty; empty, a last film of the drink on the floor (this item's own upload).

Meshes: the glass body (own_maps), the drink (liquid), the ice per stage, one neutral overlay per stage
(Wet<stage>), the last film. Sizes from Kit.Food.Models.Highball and the dump's Ice pieces (table/_vessels.py)."""
from table import _vessels as vs

NAME = "StraightGlass"
ITEM_ID = "highball_glass"
KEY = "Highball"  # Kit.Food.Models' entry (FoodDrinks.highballGlass)
FILM = "Gold"  # the last film's upload token for this item's drink
# render framing only (centre in studs, width, azimuth, elevation)
DETAILS = (
    ("ice and rim", (0.0, 0.42, 0.0), 0.3, 25, 20),
    ("the floor, empty", (0.0, 0.1, 0.0), 0.32, 30, 40),
)


def build(ctx, film=FILM):
    """Every mesh of the item; `film` names its last film's upload (a drink variant passes its own)."""
    return vs.straight_glass(ctx, KEY, film, bubbles=vs.FIZZ)
