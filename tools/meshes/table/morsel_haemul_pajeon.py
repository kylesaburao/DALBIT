"""One bite of a plated dish held up (recipe Morsel; the dump's morsel_haemul_pajeon): a torn piece of seafood pancake
(haemul pajeon), built by the dish's own modeller (m3) through table/_morsel.py plated_stages, one mesh per bite
stage, bitten (n - k) / n; gone at b0."""
from . import _morsel

ITEM_ID = "morsel_haemul_pajeon"
NAME = "SeafoodPancakeBite"
TEX_SIZE = _morsel.TEX_SIZE


def build(ctx):
    return _morsel.plated_stages(ctx)
