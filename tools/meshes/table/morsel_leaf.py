"""One bite of kimchi (napa cabbage in chilli paste) held up on chopsticks (recipe Morsel; the dump's morsel_leaf):
the dish's own piece (table/_banchan_kinds.py and _banchan_look.py), fitted to the parts piece's box, one mesh per
bite stage, bitten (n - k) / n; gone at b0. See table/_morsel.py.

Held up close, the dish's pale napa colour (its Rib) reads wrong twice: where the paste thins on the stem it shows as
a pale pink-cream blotch, and the bite's cut face (the napa inside) is stark white against the red. So the napa colour
is pulled toward the paste first (banchan_piece's tint): the thin patches become a darker, redder mottle and the cut
face a warm cream-orange, the napa flesh stained by the chilli."""
from . import _banchan_kinds, _morsel

ITEM_ID = "morsel_leaf"
NAME = "KimchiBite"
TEX_SIZE = _morsel.TEX_SIZE
KEY = "leaf"  # the banchan piece kind
SEED = 7  # the piece's draw
NAPA = _morsel.INSIDE[KEY][0]  # the napa colour's slot, which the look's bare stem and the cut face both start from
STAIN = 0.3  # the share the napa colour is pulled toward the paste (_banchan_kinds.FOOD)
TINT = {NAPA: (_banchan_kinds.FOOD, STAIN)}


def build(ctx):
    return _morsel.held_stages(ctx, lambda name: _morsel.banchan_piece(ctx, name, KEY, SEED, tint=TINT))
