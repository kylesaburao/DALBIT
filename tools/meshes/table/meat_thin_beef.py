"""The thin cut (chadolbaegi) in its Beef marbling, laid on a plate or the grill: one stage, tinted as it cooks. Its
meshes are also piece_thin_beef's whole stage, so it plans the bitten stages too (the same atlas UVs). See _meat."""
from . import _meat

NAME = "MeatThinBeef"
SEED = 11  # the draw, shared with piece_thin_beef
PIECE = _meat.PIECE_STRIP
BITTEN = True  # whether the bitten stages are planned (so the held piece shares the atlas UVs)
TEX_SIZE = 1024
ATLAS_UV = "item"


def build(ctx):
    return _meat.build(ctx, NAME, "thin", "Beef", PIECE, SEED, held=False, bitten=BITTEN)
