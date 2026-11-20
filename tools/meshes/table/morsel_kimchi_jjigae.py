"""One bite of a stew held up (recipe Morsel; the dump's morsel_kimchi_jjigae): a spoonful of kimchi stew
(kimchi jjigae), built by the dish's own modeller (m4) through table/_morsel.py plated_stages, one mesh per bite
stage, bitten (n - k) / n; gone at b0."""
from . import _morsel

ITEM_ID = "morsel_kimchi_jjigae"
NAME = "KimchiStewBite"
TEX_SIZE = _morsel.TEX_SIZE


def build(ctx):
    return _morsel.plated_stages(ctx, cut=_morsel.WHOLE)
