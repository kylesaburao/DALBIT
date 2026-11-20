"""One bite of seasoned bean sprouts (kongnamul muchim) held up on chopsticks (recipe Morsel; the dump's
morsel_sprout): the dish's own piece (table/_banchan_kinds.py and _banchan_look.py), fitted to the parts piece's box,
one mesh per bite stage, bitten (n - k) / n; gone at b0. See table/_morsel.py.

The sprouts are held side by side with their bean heads at one end, and the bite takes the root end: the last bite
still shows the heads. Their fine roots (thin tapering tubes standing off the stems' ends like needles, which the
parts sprouts do not have) are left off. None rests on another, so a stem the bite shortens stays where it lies, and
only a shaving far smaller than a stem's remainder counts as one."""
from . import _banchan_kinds, _morsel

ITEM_ID = "morsel_sprout"
NAME = "SproutBite"
TEX_SIZE = _morsel.TEX_SIZE
KEY = "sprout"  # the banchan piece kind
SEED = 7  # the piece's draw
COUNT = 2  # sprouts held together, as the parts morsel's two
APART = 0.03  # studs between them
HEAD = _banchan_kinds.HEAD  # the bean head's slot; _banchan_look names a kind's materials key + slot
STEM = _banchan_kinds.STEM  # the stem's and the root's slot
ROOT = 0.1  # a stem-material part under this share of the largest one's box is a root
SLIVER = 0.02  # a cut stem's pieces under this share of its box are shavings between teeth
CUT = _morsel.Cut(drop_loose=False, sliver=SLIVER, keep=KEY + HEAD)


def build(ctx):
    def make(name):
        obj, inside = _morsel.banchan_piece(ctx, name, KEY, SEED, COUNT, APART, align=HEAD)
        _morsel.remove_parts(obj, KEY + STEM, ROOT)
        return obj, inside

    return _morsel.held_stages(ctx, make, cut=CUT)
