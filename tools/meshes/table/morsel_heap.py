"""One bite of seasoned spinach (sigeumchi namul) held up on chopsticks (recipe Morsel; the dump's morsel_heap): a
wad of three of the dish's own pieces (table/_banchan_kinds.py and _banchan_look.py) lying across one another, fitted
to the parts piece's footprint and pressed down to its height (the parts lay two broad leaves flat: a uniform fit
would keep the wad's height and lose most of that footprint), one mesh per bite stage, bitten (n - k) / n; gone at
b0. See table/_morsel.py."""
from . import _morsel

ITEM_ID = "morsel_heap"
NAME = "SpinachBite"
TEX_SIZE = _morsel.TEX_SIZE
KEY = "heap"  # the banchan piece kind
SEED = 7  # the piece's draw
COUNT = 3  # leaf clusters pressed together: a chopstick wad of spinach has body, not one sheet
APART = 1.0  # each lies this many cluster radii (Pieces.heap.R) to the side of the one before: overlapping, spread
LIFT = 0.15  # each lies this share of the first's height above the one before (draped over it, not stacked)


def build(ctx):
    apart = APART * ctx.values["Models"]["Pieces"][KEY]["R"]
    return _morsel.held_stages(ctx, lambda name: _morsel.banchan_piece(ctx, name, KEY, SEED, COUNT, apart, LIFT),
                               press=True)
