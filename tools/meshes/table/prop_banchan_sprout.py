"""The prop banchan dish of bean sprouts (Props.banchan): banchan_sprout's full dish, the same uploads (bowl and food), as its
one stage. See _banchan."""
from . import _banchan, _banchan_kinds, _banchan_look, banchan_sprout as dish

SRC = "banchan_sprout"  # the dish item whose full stage this prop shows
NAME = "Prop" + dish.NAME
TEX_SIZE = dish.TEX_SIZE
ATLAS_UV = dish.ATLAS_UV


def build(ctx):
    kind = _banchan_kinds.KINDS["sprout"](ctx.values, ctx.values["Models"])
    full = ctx.specs["items"][SRC]["stages"][0]["name"]
    return _banchan.build(ctx, kind, _banchan_look.colours(ctx, kind), dish.SEED, dish.BOWL, dish.NAME, src=SRC,
                          only={full: ctx.stages[0]})
