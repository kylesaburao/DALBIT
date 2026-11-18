"""The empty setting's sealed green bottle (Props.bottle in green glass: shelves, bars and tables before anyone sits):
the green bottle's form and dress (soju_bottle) at the prop's own size, full and capped. One stage. See
_bottles.sealed."""
from table import _bottles as bt
from table import soju_bottle

NAME = "SealedGreenBottle"
ITEM_ID = "prop_bottle_soju"
SEGMENTS = 48  # round the axis: smooth at this size, light enough for a shelf of them
CONTENTS = (0.18, -0.1)  # the clear contents brighten the green glass below their level (value, saturation)
DETAILS = (("cap and shoulder", (0.0, 0.78, 0.0), 0.42, 60, 15),)


def build(ctx):
    return bt.sealed(ctx, {
        "values": ctx.values["Models"]["Soju"], "cap": "screw", "knurls": soju_bottle.KNURLS,
        "knurl_depth": soju_bottle.KNURL_DEPTH, "cap_finish": "Food.Models.Finish.Cap", "paper": "Palette.Ceramic",
        "ink": "Palette.Hood", "band": "Food.Models.Finish.LabelBand", "mark": "crescent", "contents": CONTENTS,
    }, SEGMENTS)
