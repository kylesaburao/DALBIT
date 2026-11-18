"""One bite of seasoned bean sprouts (kongnamul muchim) held up on chopsticks (recipe Morsel; the dump's
morsel_sprout): the dish's own piece (table/_banchan_kinds.py and _banchan_look.py), fitted to the parts piece's box,
one mesh per bite stage, bitten (n - k) / n; gone at b0. See table/_morsel.py."""
from . import _morsel

ITEM_ID = "morsel_sprout"
NAME = "SproutBite"
TEX_SIZE = _morsel.TEX_SIZE
KEY = "sprout"  # the banchan piece kind
SEED = 7  # the piece's draw
COUNT = 2  # sprouts held together, as the parts morsel's two
APART = 0.03  # studs between them


def build(ctx):
    return _morsel.held_stages(ctx, lambda name: _morsel.banchan_piece(ctx, name, KEY, SEED, COUNT, APART))
