"""A quarter-strip bite of the thin Beef cut held by a diner (brief 73: every strip is cut into bites on the grill):
a stage per bite left. See _meat."""
from . import _meat, meat_thin_beef

NAME = "PieceThinBeef"
TEX_SIZE = 1024
ATLAS_UV = "item"


def build(ctx):
    return _meat.build(ctx, NAME, "thin", "Beef", _meat.PIECE_BITE, meat_thin_beef.SEED, held=True, bitten=True)
