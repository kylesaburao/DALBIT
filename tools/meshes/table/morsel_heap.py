"""One bite of seasoned spinach (sigeumchi namul) held up on chopsticks (recipe Morsel; the dump's morsel_heap): a
wad of three of the dish's own pieces (table/_banchan_kinds.py and _banchan_look.py), fitted to the parts piece's box,
one mesh per bite stage, bitten (n - k) / n; gone at b0. See table/_morsel.py."""
from . import _morsel

ITEM_ID = "morsel_heap"
NAME = "SpinachBite"
TEX_SIZE = _morsel.TEX_SIZE
KEY = "heap"  # the banchan piece kind
SEED = 7  # the piece's draw
COUNT = 3  # leaf clusters pressed together: a chopstick wad of spinach has body, not one sheet
APART = 0.012  # studs each lies to the side of the one before
LIFT = 0.5  # each lies this share of the first's height above the one before


def build(ctx):
    return _morsel.held_stages(ctx, lambda name: _morsel.banchan_piece(ctx, name, KEY, SEED, COUNT, APART, LIFT))
