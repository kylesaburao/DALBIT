"""The thick cut, a whole strip in its Beef marbling, laid or grilled: one stage, tinted as it cooks. See _meat."""
from . import _meat

NAME = "MeatThickBeef"
SEED = 31  # the draw, shared with piece_thick_beef (a bite is cut from this strip)
PIECE = _meat.PIECE_STRIP
BITTEN = False  # whether the bitten stages are planned (so the held piece shares the atlas UVs)
TEX_SIZE = 1024
ATLAS_UV = "item"


def build(ctx):
    return _meat.build(ctx, NAME, "thick", "Beef", PIECE, SEED, held=False, bitten=BITTEN)
