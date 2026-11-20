"""The tea cup (recipe TeaCup; the celadon pot pours into it): a small handle-less Korean celadon cup on a foot ring,
glazed jade green with a fine crackle, a sanggam band of white slip lines and roundels inlaid under the rim, the foot
ring left unglazed. Stages by fill (two sips): the tea per stage shaped to the cup, from the parts' Liquid bottom up
(the opaque cup hides what is under its surface); hot, so no condensation; each sip
leaves a faint tide line where the level stood; empty, a last pool of tea with a roasted barley grain or two.

Meshes: the cup (own_maps), the drink per stage (liquid), an overlay
on the stages after the first. Sizes from Kit.Food.Models.Cup."""
from table import _vessels as vs

NAME = "CeladonCup"
ITEM_ID = "tea_cup"
KEY = "Cup"  # Kit.Food.Models' entry (FoodDrinks.teaCup)
INLAY = (0.72, 8)  # the sanggam band: its height share from the bowl's foot to its rim, roundels round it
# render framing only (centre in studs, width, azimuth, elevation)
DETAILS = (
    ("inlay and rim", (0.0, 0.17, 0.0), 0.3, 20, 15),
    ("inside, empty", (0.0, 0.12, 0.0), 0.3, 30, 60),
)


def build(ctx):
    return vs.footed(ctx, KEY, vs.WARE_CELADON, inlay=INLAY)
