"""A quarter-strip bite of the thick Beef cut held by a diner (brief 73): a stage per bite left. See _meat."""
from . import _meat, meat_thick_beef

NAME = "PieceThickBeef"
TEX_SIZE = 1024
ATLAS_UV = "item"


def build(ctx):
    return _meat.build(ctx, NAME, "thick", "Beef", _meat.PIECE_BITE, meat_thick_beef.SEED, held=True, bitten=True)
