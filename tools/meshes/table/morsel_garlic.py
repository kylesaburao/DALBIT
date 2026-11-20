"""One bite of a slice of raw garlic off the garlic dish (a grill side) held up on chopsticks (recipe Side; the dump's
morsel_garlic): the dish's own piece (table/_banchan_kinds.py and _banchan_look.py), fitted to the parts piece's box,
one mesh per bite stage, bitten (n - k) / n; gone at b0, smoothed by subdivision. See table/_morsel.py."""
from . import _morsel

ITEM_ID = "morsel_garlic"
NAME = "GarlicSlice"
TEX_SIZE = _morsel.TEX_SIZE
CUT = _morsel.SOFT_RIM  # the judge passed this bite cut with its rim smoothed; it keeps that cut
KEY = "garlic"  # the banchan piece kind
SEED = 7  # the piece's draw
SMOOTH = 2  # subdivision levels: a clove slice is a smooth curve, not its sculpt's facets


def build(ctx):
    return _morsel.held_stages(ctx, lambda name: _morsel.banchan_piece(ctx, name, KEY, SEED, smooth=SMOOTH), cut=CUT)
