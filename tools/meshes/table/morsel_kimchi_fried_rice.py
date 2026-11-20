"""One bite of a plated dish held up (recipe Morsel; the dump's morsel_kimchi_fried_rice): a spoonful of kimchi fried
rice, built by the dish's own modeller (m2) through table/_morsel.py plated_stages, one mesh per bite stage, bitten
(n - k) / n; gone at b0."""
from . import _morsel

ITEM_ID = "morsel_kimchi_fried_rice"
NAME = "FriedRiceBite"
TEX_SIZE = _morsel.TEX_SIZE


def build(ctx):
    return _morsel.plated_stages(ctx)
