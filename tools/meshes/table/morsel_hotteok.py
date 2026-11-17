"""One bite of a plated dish held up (recipe Morsel; the dump's morsel_hotteok): a wedge of sweet filled pancake
(hotteok), built by the dish's own modeller (m3) through table/_morsel.py plated_stages, one mesh per bite stage,
bitten (n - k) / n; gone at b0."""
from . import _morsel

ITEM_ID = "morsel_hotteok"
NAME = "SweetPancakeBite"
TEX_SIZE = _morsel.TEX_SIZE


def build(ctx):
    return _morsel.plated_stages(ctx)
