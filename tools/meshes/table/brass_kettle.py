"""The makgeolli kettle (recipe BrassKettle; it pours into brass bowls): a squat pear-bellied kettle of turned and
hammered brass on a foot ring, a domed lid with a knob, a straight spout and a wire bail over the lid between two lugs.
The drink is unseen inside (its liquid mesh still moves with setFill). Stages by fill (shots): chilled, raised glossy
beads of condensation stand on the polished belly, most of them crowding under the shoulder (no level shows through
the opaque brass), thinning as it warms; once poured, a milky drop at the spout's mouth and its trail under the spout,
and one translucent run down the belly under the spout, the milk thin and warm over the brass, longer with each
pour, ending in a bead; empty, the last sparse beads and, where the trail and run dried, a faint dull stain.

Meshes: the kettle (body, lid, spout, bail and lugs), the drink (liquid), one overlay per stage. Sizes from
Kit.Food.Models.Kettle."""
from table import _vessels as vs

NAME = "BrassKettle"
ITEM_ID = "brass_kettle"
KEY = "Kettle"  # Kit.Food.Models' entry (FoodDrinks.brassKettle)
SPOUT_BEND = 0.06  # the spout's bow: nearly straight
GROOVES = (0.12, 0.9)  # incised rings round the belly, height shares of the body
# render framing only (centre in studs, width, azimuth, elevation)
DETAILS = (
    ("spout and drip", (0.4, 0.3, 0.0), 0.26, 0, 10),
    ("bail and lid", (0.0, 0.48, 0.0), 0.5, 30, 25),
    ("the beads", (0.0, 0.2, 0.0), 0.6, 60, 5),
)


def build(ctx):
    return vs.pourer(ctx, KEY, vs.WARE_BRASS, vs.HANDLE_BAIL, SPOUT_BEND, grooves=GROOVES)
