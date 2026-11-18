"""The thin cut (chadolbaegi), a whole strip in its Beef marbling, laid on a plate or the grill: one stage, tinted as it
cooks. See _meat."""
from . import _meat

NAME = "MeatThinBeef"
SEED = 11  # the draw, shared with the piece_thin_beef_* bites (each is cut from this strip)
PIECE = _meat.PIECE_STRIP
BITTEN = False  # whether the bitten stages are planned (so the held piece shares the atlas UVs)
TEX_SIZE = 1024
ATLAS_UV = "item"


def build(ctx):
    return _meat.build(ctx, NAME, "thin", "Beef", PIECE, SEED, held=False, bitten=BITTEN)
