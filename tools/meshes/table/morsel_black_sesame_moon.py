"""One bite of a plated dish held up (recipe Morsel; the dump's morsel_black_sesame_moon): a spoonful of black sesame
pudding, built by the dish's own modeller (m3) through table/_morsel.py plated_stages, one mesh per bite stage,
bitten (n - k) / n; gone at b0."""
from . import _morsel

ITEM_ID = "morsel_black_sesame_moon"
NAME = "SesamePuddingBite"
TEX_SIZE = _morsel.TEX_SIZE


def build(ctx):
    return _morsel.plated_stages(ctx)
