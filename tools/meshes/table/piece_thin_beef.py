"""A thin slice held by a diner (it is taken whole): a stage per bite left, its whole stage meat_thin_beef's meshes. See _meat."""
from . import _meat, meat_thin_beef

NAME = "PieceThinBeef"
TEX_SIZE = 1024
ATLAS_UV = "item"


def build(ctx):
    return _meat.build(ctx, meat_thin_beef.NAME, "thin", "Beef", _meat.PIECE_STRIP, meat_thin_beef.SEED, held=True, bitten=True)
