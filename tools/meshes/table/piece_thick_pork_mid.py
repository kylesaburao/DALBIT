"""A held bite of the thick Pork cut (samgyeopsal), a bite midway between MinPiece and BiteMax of the strip (the live
Piece selector's item): a stage per bite left, cut square from the strip's middle in its draw. Its share comes from
the dump's variant. See _meat.held."""
from . import _meat, meat_thick_pork as strip

LENGTH = "mid"  # the dump's variant.length this module builds
NAME = _meat.piece_name(strip, LENGTH)
TEX_SIZE = strip.TEX_SIZE
ATLAS_UV = strip.ATLAS_UV


def build(ctx):
    return _meat.held(ctx, NAME, strip, LENGTH)
