"""The makgeolli bowl (recipe BrassBowl; the brass kettle pours into it): a wide shallow bowl of turned and hammered
brass (yugi) on a low foot ring, two incised rings under the rim. Stages by fill (two sips): the milky drink per stage
shaped to the bowl; the outside stays polished brass (the opaque wall never shows the level); the drained wall inside
keeps a thin milky film of the drink, streaked down, the brass showing through, with a ring where each level stood;
empty, a patchy puddle of settled lees in the middle of the brass floor.
Its rim is turned at the parts' outline (vs.parts_rim: the 14-block lip ring's flats and corners).

Meshes: the bowl (own_maps), the drink per stage (liquid), one overlay
per stage. Sizes from Kit.Food.Models.Bowl."""
from table import _vessels as vs

NAME = "BrassBowl"
ITEM_ID = "brass_bowl"
KEY = "Bowl"  # Kit.Food.Models' entry (FoodDrinks.brassBowl)
GROOVES = (0.78, 0.86)  # incised rings, height shares from the bowl's foot to its rim
# render framing only (centre in studs, width, azimuth, elevation)
DETAILS = (
    ("inside, drained", (0.0, 0.1, 0.0), 0.5, 30, 55),
    ("rim and grooves", (0.2, 0.13, 0.0), 0.2, 10, 10),
)


def build(ctx):
    return vs.footed(ctx, KEY, vs.WARE_BRASS, grooves=GROOVES, rim_from_box=True)
