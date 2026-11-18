"""The stemmed glass (recipe StemGlass; HALO, no alcohol): a tulip bowl, deeper and narrower than the coupe, on a slim
stem and a domed foot. Stages by fill (three sips): the drink per stage shaped to the bowl; a light chill of
condensation, thinning; once sipped a rim smudge and drops on the drained bowl; empty, a last pool of the drink.

Meshes: the glass body (own_maps, vessel), the drink per stage (liquid), one neutral overlay per stage, the last film.
Sizes from Kit.Food.Models.Stem."""
from table import _vessels as vs

NAME = "StemGlass"
ITEM_ID = "stem_glass"
KEY = "Stem"  # Kit.Food.Models' entry (FoodDrinks.stemGlass)
FILM = "Rose"  # the last film's upload token for this item's drink
# render framing only (centre in studs, width, azimuth, elevation)
DETAILS = (
    ("bowl and rim", (0.0, 0.4, 0.0), 0.34, 25, 25),
    ("stem and foot", (0.0, 0.12, 0.0), 0.28, 20, 10),
)


def build(ctx, film=FILM):
    return vs.footed(ctx, KEY, vs.WARE_GLASS, film)
