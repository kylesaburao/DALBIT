"""The empty setting's sealed brown bottle (Props.bottle in brown glass: shelves, bars and tables before anyone sits):
the brown bottle's form and dress (brown_bottle) at the prop's own size, full and crown-capped. One stage. See
_bottles.sealed."""
from table import _bottles as bt

NAME = "SealedBrownBottle"
ITEM_ID = "prop_bottle_brown"
SEGMENTS = 48  # round the axis: smooth at this size, light enough for a shelf of them
CONTENTS = (-0.22, 0.1)  # the amber contents deepen the brown glass below their level (value, saturation)
DETAILS = (("crown cap and shoulder", (0.0, 0.78, 0.0), 0.42, 60, 15),)


def build(ctx):
    return bt.sealed(ctx, {
        "values": ctx.values["Models"]["BrownBottle"], "cap": "crown", "cap_finish": "Food.Models.Finish.CrownCap",
        "paper": "Palette.Ceramic", "ink": "Palette.Hood", "band": "Palette.Brass", "mark": "ring",
        "contents": CONTENTS,
    }, SEGMENTS)
