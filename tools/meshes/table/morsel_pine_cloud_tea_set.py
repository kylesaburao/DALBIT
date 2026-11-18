"""One bite of a plated dish held up (recipe Morsel; the dump's morsel_pine_cloud_tea_set): a honey cookie off the tea
set (yakgwa), built by the dish's own modeller (m3) through table/_morsel.py plated_stages, one mesh per bite
stage, bitten (n - k) / n; gone at b0."""
from . import _morsel

ITEM_ID = "morsel_pine_cloud_tea_set"
NAME = "YakgwaBite"
TEX_SIZE = _morsel.TEX_SIZE


def build(ctx):
    return _morsel.plated_stages(ctx)
