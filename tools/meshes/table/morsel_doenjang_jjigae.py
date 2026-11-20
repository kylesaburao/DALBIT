"""One bite of a stew held up (recipe Morsel; the dump's morsel_doenjang_jjigae): a spoonful of soybean-paste
stew (doenjang jjigae), built by the dish's own modeller (m4) through table/_morsel.py plated_stages, one mesh per
bite stage, bitten (n - k) / n; gone at b0."""
from . import _morsel

ITEM_ID = "morsel_doenjang_jjigae"
NAME = "SoybeanStewBite"
TEX_SIZE = _morsel.TEX_SIZE
CUT = _morsel.SOFT_RIM  # the judge passed this bite cut with its rim smoothed; it keeps that cut


def build(ctx):
    return _morsel.plated_stages(ctx, cut=CUT)
