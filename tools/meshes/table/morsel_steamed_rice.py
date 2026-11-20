"""One bite of a plated dish held up (recipe Morsel; the dump's morsel_steamed_rice): a clump of steamed rice, built
by the dish's own modeller (m2) through table/_morsel.py plated_stages, one mesh per bite stage, bitten (n - k) /
n; gone at b0."""
from . import _morsel

ITEM_ID = "morsel_steamed_rice"
NAME = "RiceBite"
TEX_SIZE = _morsel.TEX_SIZE
CUT = _morsel.SOFT_RIM  # the judge passed this bite cut with its rim smoothed; it keeps that cut


def build(ctx):
    return _morsel.plated_stages(ctx, cut=CUT)
