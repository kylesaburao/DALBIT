"""The coupe (recipe Coupe; ECLIPSE, and GRAMOPHONE in coupe_gramophone; the champagne tower's coupes are another
item): a broad shallow bowl on a slim stem and a domed foot, the glass thicker where the bowl meets the stem. Stages by
fill (three sips): the drink in the curved bowl is its own mesh per stage, shaped to the bowl at that level; a light
chill of condensation on the bowl, thinning; once sipped a rim smudge and drops on the drained bowl; empty, a last
pool of the drink in the bottom of the bowl (this item's own upload).

Meshes: the glass body (own_maps, vessel), the drink per stage (liquid), one neutral overlay per stage, the last film.
Sizes from Kit.Food.Models.Coupe (FoodDrinks.stemmedVessel's foot, stem and bowl curve)."""
from table import _vessels as vs

NAME = "CoupeGlass"
ITEM_ID = "coupe"
KEY = "Coupe"  # Kit.Food.Models' entry (FoodDrinks.coupe)
FILM = "Plum"  # the last film's upload token for this item's drink
# render framing only (centre in studs, width, azimuth, elevation)
DETAILS = (
    ("bowl and rim", (0.0, 0.34, 0.0), 0.46, 25, 25),
    ("stem and foot", (0.0, 0.12, 0.0), 0.3, 20, 10),
)


def build(ctx, film=FILM):
    """Every mesh of the item; `film` names its last film's upload (a drink variant passes its own)."""
    return vs.footed(ctx, KEY, vs.WARE_GLASS, film)
