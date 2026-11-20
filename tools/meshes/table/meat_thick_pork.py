"""The thick cut (samgyeopsal), a whole strip in its Pork marbling, laid or grilled: one stage, tinted as it cooks. See _meat."""
from . import _meat

NAME = "MeatThickPork"
SEED = 21  # the draw, shared with the piece_thick_pork_* bites (each is cut from this strip)
PIECE = _meat.PIECE_STRIP
BITTEN = False  # whether the bitten stages are planned (so the held piece shares the atlas UVs)
TEX_SIZE = 1024
ATLAS_UV = "item"


def build(ctx):
    return _meat.build(ctx, NAME, "thick", "Pork", PIECE, SEED, held=False, bitten=BITTEN)
