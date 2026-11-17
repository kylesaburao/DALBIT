"""The thick cut (samgyeopsal), a whole strip in its Pork marbling, laid or grilled: one stage, tinted as it cooks. See _meat."""
from . import _meat

NAME = "MeatThickPork"
SEED = 21  # the draw, shared with piece_thick_pork (a bite is cut from this strip)
TEX_SIZE = 1024
ATLAS_UV = "item"


def build(ctx):
    return _meat.build(ctx, NAME, "thick", "Pork", _meat.PIECE_STRIP, SEED, held=False, bitten=False)
