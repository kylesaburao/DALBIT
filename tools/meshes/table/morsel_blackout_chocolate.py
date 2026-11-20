"""One bite of a plated dish held up (recipe Morsel; the dump's morsel_blackout_chocolate): a forkful of the chocolate
dome, built by the dish's own modeller (m3) through table/_morsel.py plated_stages, one mesh per bite stage, bitten
(n - k) / n; gone at b0. The shard of shell the dish stands upright on its cake is laid down flat on it (held up, an
upright shard reads as a stray plate)."""
from . import _morsel

ITEM_ID = "morsel_blackout_chocolate"
NAME = "ChocolateDomeBite"
TEX_SIZE = _morsel.TEX_SIZE
CUT = _morsel.SOFT_RIM  # the judge passed this bite cut with its rim smoothed; it keeps that cut


def build(ctx):
    return _morsel.plated_stages(ctx, lay_flat_bits=True, cut=CUT)
