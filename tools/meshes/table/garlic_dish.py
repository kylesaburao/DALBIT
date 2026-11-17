"""Sliced garlic, a grill side in the banchan bowl, a stage per portion left (p<k>). See _banchan."""
from . import _banchan, _banchan_kinds, _banchan_look

NAME = "SlicedGarlic"
BOWL = "BanchanBowl"  # the bowl every banchan dish shares (one upload, its own texture set)
TEX_SIZE = 1024
ATLAS_UV = "item"
SEED = 45  # the pile's draw


def build(ctx):
    kind = _banchan_kinds.KINDS["garlic"](ctx.values, ctx.values["Models"])
    return _banchan.build(ctx, kind, _banchan_look.colours(ctx, kind), SEED, BOWL, NAME)
