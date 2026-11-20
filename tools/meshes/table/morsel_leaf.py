"""One bite of kimchi (napa cabbage in chilli paste) held up on chopsticks (recipe Morsel; the dump's morsel_leaf):
the dish's own piece (table/_banchan_kinds.py and _banchan_look.py), fitted to the parts piece's box, one mesh per
bite stage, bitten (n - k) / n; gone at b0. See table/_morsel.py.

Held up close, three things differ from the dish:
- m1's look shows the bare napa stem (its Rib colour pulled STEM_COAT toward the paste, about (200, 115, 95)) through
  the paste's thin patches, a few patches across a piece this size: pale pink blotches. The napa colour is pulled
  almost all the way to the paste first (banchan_piece's tint), so the patches are only a faint redder mottle.
- The bite's cut face is the napa flesh stained by the chilli: a warm cream-orange shading to the paste's red, matte,
  not the pale napa colour.
- The piece is narrower for its length than the parts' two near-square layers, so it is fitted to the parts' box on
  each plan side (fit_to_box fill), and smoothed once so the stem's cut end is a soft edge, not a squared block."""
from . import _banchan_kinds, _held, _morsel

ITEM_ID = "morsel_leaf"
NAME = "KimchiBite"
TEX_SIZE = _morsel.TEX_SIZE
KEY = "leaf"  # the banchan piece kind
SEED = 7  # the piece's draw
NAPA = _morsel.INSIDE[KEY][0]  # the napa colour's slot, which the look's bare stem starts from
STAIN = 0.9  # the share the napa colour is pulled toward the paste (_banchan_kinds.FOOD)
TINT = {NAPA: (_banchan_kinds.FOOD, STAIN)}
FLESH = (232, 178, 120)  # 0-255: napa flesh stained by chilli oil, a warm cream-orange (no Kit colour names it)
FLESH_RED = 0.3  # the cut face's second colour: FLESH this far toward the paste's red
FLESH_ROUGH = 0.85  # the cut face is wet fibre, matte beside the paste's coat
SMOOTH = 1  # subdivision levels


def build(ctx):
    kind = _banchan_kinds.KINDS[KEY](ctx.values, ctx.values["Models"])
    paste = _morsel.banchan_colours(ctx, kind)[_banchan_kinds.FOOD]
    red = [a + (b - a) * FLESH_RED for a, b in zip(FLESH, paste)]

    def make(name):
        obj, _ = _morsel.banchan_piece(ctx, name, KEY, SEED, smooth=SMOOTH, tint=TINT)
        return obj, _held.flat_material(name + "Flesh", list(FLESH), red, _morsel.INSIDE_SCALE, FLESH_ROUGH)

    return _morsel.held_stages(ctx, make, fill=True)
