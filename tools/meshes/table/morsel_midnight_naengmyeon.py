"""One bite of a plated dish held up (recipe Morsel; the dump's morsel_midnight_naengmyeon): a lift of cold buckwheat
noodles (naengmyeon), built by the dish's own modeller (m2) through table/_morsel.py plated_stages, one mesh per
bite stage, bitten (n - k) / n; gone at b0."""
from . import _morsel

ITEM_ID = "morsel_midnight_naengmyeon"
NAME = "ColdNoodleBite"
TEX_SIZE = _morsel.TEX_SIZE


def build(ctx):
    return _morsel.plated_stages(ctx)
