"""The celadon pot (recipe Teapot; it pours barley tea into celadon cups): a round-bellied Korean celadon pot on a foot
ring, glazed jade green with a fine crackle and a sanggam band on its shoulder, a domed lid with a knob, a spout bowed
up from the belly and a strap loop handle on the far side; the foot ring unglazed. The tea is unseen inside (its liquid
mesh still moves with setFill). Stages by fill (shots): full, the pot as it comes; each pour leaves a drop of tea at
the spout's mouth and its trail under the spout, and one translucent run of tea down the belly under the spout,
longer with each pour, ending in a bead; empty, the trail and the run dried to a thin film.

Meshes: the pot (body, lid, spout, handle), the drink (liquid), one overlay per poured stage (Wet<Level>).
Sizes from Kit.Food.Models.Teapot."""
from table import _vessels as vs

NAME = "CeladonPot"
ITEM_ID = "teapot"
KEY = "Teapot"  # Kit.Food.Models' entry (FoodDrinks.teapot)
SPOUT_BEND = 0.2  # the spout bows up from the belly
INLAY = (0.78, 10)  # the sanggam band: its height share of the body, roundels round it
# render framing only (centre in studs, width, azimuth, elevation)
DETAILS = (
    ("spout and drip", (0.34, 0.22, 0.0), 0.24, 0, 10),
    ("inlay and lid", (0.0, 0.27, 0.0), 0.45, 20, 15),
    ("the run", (0.2, 0.1, 0.0), 0.3, 0, 10),
)


def build(ctx):
    return vs.pourer(ctx, KEY, vs.WARE_CELADON, vs.HANDLE_LOOP, SPOUT_BEND, inlay=INLAY)
