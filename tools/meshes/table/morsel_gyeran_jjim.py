"""One bite of a plated dish held up (recipe Morsel; the dump's morsel_gyeran_jjim): a spoonful of steamed egg (gyeran
jjim), built by the dish's own modeller (m4) through table/_morsel.py plated_stages, one mesh per bite stage,
bitten (n - k) / n; gone at b0."""
from . import _morsel

ITEM_ID = "morsel_gyeran_jjim"
NAME = "SteamedEggBite"
TEX_SIZE = _morsel.TEX_SIZE


def build(ctx):
    return _morsel.plated_stages(ctx)
