"""A quarter-strip bite of the thick Pork cut held by a diner (brief 73): a stage per bite left. See _meat."""
from . import _meat, meat_thick_pork

NAME = "PieceThickPork"
TEX_SIZE = 1024
ATLAS_UV = "item"


def build(ctx):
    return _meat.build(ctx, NAME, "thick", "Pork", _meat.PIECE_BITE, meat_thick_pork.SEED, held=True, bitten=True)
