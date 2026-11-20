"""Seasoned bean sprouts (kongnamul muchim) in the banchan bowl, a stage per portion left (p<k>). See _banchan."""
from . import _banchan, _banchan_kinds, _banchan_look

NAME = "BanchanSprouts"
BOWL = "BanchanBowl"  # the bowl every banchan dish shares (one upload, its own texture set)
TEX_SIZE = 1024
ATLAS_UV = "item"
SEED = 43  # the pile's draw


def build(ctx):
    kind = _banchan_kinds.KINDS["sprout"](ctx.values, ctx.values["Models"])
    return _banchan.build(ctx, kind, _banchan_look.colours(ctx, kind), SEED, BOWL, NAME)
